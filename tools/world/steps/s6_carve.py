"""Helper of s6_rivers: water cuts, carries and lays down. Works on any grid: the whole world or a piece of it.

Rivers cut by  E = K * sqrt(Q) * slope  (stream power, Q in m3 a year, K in 1/a and by hardness of the rock), solved backwards in time (Braun and
Willett 2013), and lay part of what they carry down again on the way (G, Yuan and others 2019). What they carry fills lakes from the inflow,
then closed basins as flat pans, then builds deltas into the sea. What was taken away makes the crust float up, what was laid down pushes it in."""
import heapq, threading
import numpy as np
from numba import njit, prange
from s6_flow import DX, DY, ways, gather, hollows, roots


alone = threading.Lock()          # parallel loops of numba must not run in two threads at once


@njit(cache=True, nogil=True)
def pull(far, w, down, order):
    """Distance from every cell to the one it drains to, m."""
    out = np.ones(len(down), np.float32)
    for c in order:
        p = down[c]
        if p < 0: continue
        r = c // w; dr, dx = p // w - r, (p % w - c % w + 1) % w - 1
        for k in range(8):
            if DY[k] == dr and DX[k] == dx: out[c] = far[r, k]; break
    return out


@njit(cache=True, nogil=True)
def cut(h0, down, order, F, wide, area, G, dist, steep, rounds):
    """One step of time. h0 ground (already lifted), F how strongly each cell is tied to the one below (K sqrt(Q) dt / dist), wide m2 that drain through a cell.
    steep: no slope stays steeper than this. Gives the new ground and, for every cell, the m3 of ground that arrive at it from above.
    The water's height is carried along from below: once a river has cut through the dam of a lake, the lake is gone and the river goes on cutting in its floor."""
    h = h0.copy(); load = np.zeros(len(h0), np.float64); water = h0.copy(); n = len(order)
    for it in range(rounds):
        most = 0.
        for i in range(n):
            c = order[i]; p = down[c]
            if p < 0: water[c] = h0[c]; continue
            below = water[p]
            if below >= h0[c]: x = h0[c] + min(load[c] / area[c], (below - h0[c]) * .98)              # under water: only laying down
            else:
                x = (h0[c] + F[c] * below + G * load[c] / wide[c]) / (1 + F[c]); x = min(x, below + steep * dist[c]); x = min(x, h0[c] + load[c] / area[c])
            most = max(most, abs(x - h[c])); h[c] = x; water[c] = max(x, below)
        load[:] = 0
        for i in range(n - 1, -1, -1):
            c = order[i]; p = down[c]
            if p >= 0: load[p] += max(load[c] + (h0[c] - h[c]) * area[c], 0.)
        if most < .5: break
    return h, load


@njit(cache=True, nogil=True)
def pan(h, load, pits, area, hh, w, wave, root):
    """Ground that arrives in a closed basin fills it from the bottom, level but for `wave` (m). root: the pit every cell drains to."""
    for p in pits:
        v = load[p]
        if v <= 0: continue
        heap = [(h[p], np.int32(p))]; seen = {np.int32(p)}; cells = [np.int32(0)]; cells.pop(); a = 0.; lev = h[p]
        while heap:
            z, c = heapq.heappop(heap)
            if z < lev - .01:
                if root[c] != p: v = 0.; break                 # over the pass: the basin is full, the rest will run out of it
                if v < (lev - z) * area[c]: v = 0.; break      # a small hollow in its own floor
                v -= (lev - z) * area[c]
            if z > lev:
                if v < (z - lev) * a: break
                v -= (z - lev) * a; lev = z
            cells.append(c); a += area[c]; r, x = c // w, c % w
            for k in range(8):
                rr = r + DY[k]
                if rr < 0 or rr >= hh: continue
                q = np.int32(rr * w + (x + DX[k]) % w)
                if q in seen: continue
                seen.add(q); heapq.heappush(heap, (h[q], q))
        if a > 0: lev += v / a
        for c in cells: h[c] = max(h[c], lev + wave[c])


@njit(cache=True, nogil=True)
def lake_floors(h, h0, z, level, ends, area, hh, wave, deep=1.):
    """cut() lets a river lay its load down along its own line, which in a lake would grow into a wall. Here all that came down in one lake (ground z under the height `level` at which
    water leaves it) is spread over its floor, the deepest places first, as mud does.
    wave: how uneven such a floor is (m): old river arms, natural banks and fans. On a dead flat one water would run straight as a ruler."""
    n = len(h); w = n // hh; seen = np.zeros(n, np.uint8); cells = np.empty(n, np.int32)
    for s in range(n):
        if seen[s] or ends[s] or level[s] <= z[s] + deep: continue
        m = 1; i = 0; cells[0] = s; seen[s] = 1; top = level[s]; v = 0.
        while i < m:
            c = cells[i]; i += 1
            if h[c] > h0[c]: v += (h[c] - h0[c]) * area[c]; h[c] = h0[c]
            r, x = c // w, c % w
            for k in range(8):
                rr = r + DY[k]
                if rr < 0 or rr >= hh: continue
                o = rr * w + (x + DX[k]) % w
                if not seen[o] and not ends[o] and level[o] == top and level[o] > z[o]: seen[o] = 1; cells[m] = o; m += 1
        if v <= 0: continue
        t = np.sort(h[cells[:m]]); a = np.cumsum(area[cells[:m]][np.argsort(h[cells[:m]])]); lev = t[-1] + v / a[-1]; u = v
        for i in range(m - 1):
            if u <= (t[i + 1] - t[i]) * a[i]: lev = t[i] + u / a[i]; break
            u -= (t[i + 1] - t[i]) * a[i]
        else: lev = t[-1] + u / a[-1]
        for i in range(m): c = cells[i]; h[c] = max(h[c], min(lev + wave[c], max(top, lev)))


@njit(cache=True, nogil=True)
def delta(h, load, sea, area, far, rough, zero, keep, slope, reach, top, waves=0.):
    """Ground that arrives at the sea builds outward from the mouth, nearest water first, up to `top` m above the sea's height `zero` (below it: waves keep the shelf that deep).
    keep: share that stays near the coast, the rest goes down to the deep sea. waves: m3 that waves and tides take from every mouth, so that rivers with little mud keep open bays. slope: how the building's top falls seaward. rough: what makes lobes uneven."""
    hh = len(far); n = len(h); w = n // hh; new = np.zeros(n, np.float32); seen = np.zeros(n, np.int32); tag = 0
    for m in range(n):
        v = load[m] * keep - waves
        if not sea[m] or v <= 0: continue
        room = (zero + top - h[m]) * area[m]
        if room > 0: t = min(room, v); h[m] += t / area[m]; new[m] += t / area[m]; v -= t
        if v < .2 * area[m]: continue                                     # little: the waves take it
        heap = [(0., 0., np.int32(m))]; tag += 1; seen[m] = tag; end = min(reach, 4e4 + 2 * np.sqrt(v / 30))
        while heap and v > 0:
            e, d, c = heapq.heappop(heap)
            if d > end: break
            room = (zero + top - slope * d - h[c]) * area[c]
            if room > 0: t = min(room, v); h[c] += t / area[c]; new[c] += t / area[c]; v -= t
            r, x = c // w, c % w
            for k in range(8):
                rr = r + DY[k]
                if rr < 0 or rr >= hh: continue
                q = np.int32(rr * w + (x + DX[k]) % w)
                if seen[q] == tag or not sea[q]: continue
                seen[q] = tag; heapq.heappush(heap, (e + far[r, k] * rough[q], d + far[r, k], q))
    return new


@njit(cache=True, nogil=True)
def shores(z, sea, zero, hh):
    """The sea now: what was sea and is still under water, and what sank and lies beside it. Low ground inland is no sea."""
    n = len(z); w = n // hh; out = np.zeros(n, np.uint8); stack = np.empty(n, np.int32); m = 0
    for c in range(n):
        if sea[c] and z[c] <= zero: out[c] = 1; stack[m] = c; m += 1
    while m > 0:
        m -= 1; c = stack[m]; r, x = c // w, c % w
        for k in range(8):
            rr = r + DY[k]
            if rr < 0 or rr >= hh: continue
            q = rr * w + (x + DX[k]) % w
            if not out[q] and z[q] <= zero: out[q] = 1; stack[m] = q; m += 1
    return out


def rebound(load, ns, ew, stiff=25e3, share=.82):
    """How much the crust floats up (m) where `load` m of rock were taken away. stiff: thickness of its stiff part in m. Done on cells of 20 km, it is broad anyway."""
    h, w = load.shape; k = max(1, int(20e3 // ns)); k = k if k > 1 and h % k == 0 and w % k == 0 else 1; a = load.reshape(h // k, k, w // k, k).mean((1, 3)) if k > 1 else load; ns, ew = ns * k, ew * k
    pad = a.shape[0] // 2; b = np.pad(a, ((pad, pad), (0, 0))); D = 7e10 * stiff ** 3 / (12 * (1 - .25 ** 2)); ky = np.fft.fftfreq(b.shape[0], ns) * 2 * np.pi; kx = np.fft.rfftfreq(a.shape[1], ew) * 2 * np.pi
    k4 = (ky[:, None] ** 2 + kx[None] ** 2) ** 2; u = np.fft.irfft2(np.fft.rfft2(b) * share / (1 + D * k4 / (3300 * 9.81)), b.shape)[pad:pad + a.shape[0]].astype('f4')
    if k == 1: return u
    from s6_rivers import bigger
    return bigger(u, k)


@njit(parallel=True, cache=True)
def drawn_out(noise, gy, gx, n):
    """Noise pulled out along the lines across the slope (gy, gx): how folded layers of rock lie, in long bands beside the range. n cells to each side."""
    h, w = noise.shape; out = np.zeros((h, w), np.float32)
    for r in prange(h):
        for c in range(w):
            t = noise[r, c]
            for side in (-1, 1):
                y, x, py, px = float(r), float(c), 0., 0.
                for i in range(n):
                    a, b = int(y + .5), int(x + .5) % w; l = np.hypot(gy[a, b], gx[a, b])
                    if l < 1e-12: break
                    dy, dx = -gx[a, b] / l, gy[a, b] / l
                    if i == 0: dy, dx = dy * side, dx * side
                    elif dy * py + dx * px < 0: dy, dx = -dy, -dx
                    y += dy; x += dx; py, px = dy, dx
                    if y < 0 or y > h - 1: break
                    t += noise[int(y + .5), int(x + .5) % w]
            out[r, c] = t
    return out


def bands(z, cell, seed, wide=12e3, long=160e3, over=90e3):
    """Hard and soft bands of rock along a range, about -1 to 1, weak where the ground has no clear direction (plateaus, lone mountains).
    z the bare mountains, cell m. wide and long: size of a band, over: how coarsely the range's direction is read."""
    from scipy.ndimage import gaussian_filter as gf
    m = ('nearest', 'wrap'); gy, gx = np.gradient(gf(z.astype('f4'), over / 3 / cell, mode=m)); yy, xx, xy = (gf(a, over / cell, mode=m) for a in (gy * gy, gx * gx, gy * gx))
    turn = .5 * np.arctan2(2 * xy, xx - yy); clear = np.hypot(xx - yy, 2 * xy) / (xx + yy + 1e-12); r = np.random.default_rng(seed)      # direction in which the ground falls, on the whole
    with alone: a = drawn_out(gf(r.normal(size=z.shape), max(wide / cell / 3, .5), mode=m).astype('f4'), np.sin(turn).astype('f4'), np.cos(turn).astype('f4'), int(long / cell / 2))
    a = gf(a, .5, mode=m) - gf(a, 3 * wide / cell, mode=m)
    return np.clip(a / np.sqrt(gf(a * a, 60e3 / cell, mode=m) + 1e-9) / 1.6, -1, 1) * np.clip(clear * 1.6 - .3, 0, 1)


class Ground:
    """A piece of land under work. z, lift, K, run, thirst: arrays h x w (m, m/a, 1/a, m/a, m/a), ns m, ew m (one number or by row), rim: cells that never change (the rim of a cut-out piece).
    tough: m a year of runoff under which floods are too rare to cut much (dry lands keep their shape for long).
    humid: m a year of runoff on the average of millions of years, even where it is dry today. It only helps to cut; which basins are closed is for the climate of `run` and `thirst` to say.
    top: how high ground can stand (m). Ridges that the crust lifts over it fall apart as fast as they rise: that is why all summits of a range are about equally high."""
    def __init__(s, z, lift, K, run, thirst, ns, ew, G=.7, steep=.6, cutk=10., zero=0., rim=None, seed=1, wet=None, keep=.3, uneven=.35, shelf=(-25., 1.5e-3), tough=.05, top=None, humid=0.):
        from s6_flow import steps_of
        s.h, s.w = z.shape; s.z = z.astype('f4').ravel().copy(); s.lift, s.K, s.run, s.thirst = (np.broadcast_to(np.asarray(x, 'f4'), z.shape).ravel() for x in (lift, K, run, thirst))
        s.ns, s.ew = float(ns), np.broadcast_to(np.asarray(ew, 'f8'), (s.h,)).copy(); s.far = steps_of(s.ns, s.ew); s.area = np.repeat(s.ns * s.ew, s.w)
        s.G, s.steep, s.cutk, s.zero, s.keep, s.uneven, s.shelf, s.tough = G, steep, cutk, zero, keep, uneven, shelf, tough; s.rim = None if rim is None else rim.ravel(); r = np.random.default_rng(seed); s.rough = r.random(s.h * s.w).astype('f4') ** 2 * 3 + .5
        s.wave = np.zeros(len(s.z), 'f4'); s.humid, s.waves = humid, 0.; s.top = None if top is None else top.ravel(); s.wet = (s.z <= zero).astype('u1') if wet is None else wet.ravel().astype('u1')
        s.room = np.zeros(len(s.z)); s.laid = np.zeros(len(s.z), 'f4'); s.years = 0.; s.gone = np.zeros(len(s.z), 'f4')

    def sea(s):
        from scipy.ndimage import label
        s.wet = shores(s.z, s.wet, s.zero, s.h); n, k = label(s.wet.reshape(s.h, s.w), np.ones((3, 3))); n = n.ravel()                     # pieces of the sea that deltas have cut off are lakes from now on
        if k > 1: size = np.bincount(n, s.area) / 1e6; low = np.full(k + 1, 1e9, 'f4'); np.minimum.at(low, n, s.z); e = n.reshape(s.h, s.w); edge = np.zeros(k + 1, bool); edge[np.concatenate([e[0], e[-1], e[:, 0], e[:, -1]])] = True; s.wet = s.wet * ((size > 2e4) | (low < s.zero - 400) | edge)[n].astype('u1')
        if not s.wet.any() and s.rim is None:                        # a shelf that lies dry from edge to edge: its rivers leave over the edge
            e = np.zeros((s.h, s.w), 'u1'); e[0] = e[-1] = e[:, 0] = e[:, -1] = 1; return e.ravel()
        return s.wet if s.rim is None else (s.wet | s.rim).astype('u1')

    def water(s, rounds=3, quick=False):
        from s6_flow import settle, LEAST
        k = 1 / 3.1557e7; own = s.run * s.area * k; dry = np.maximum(s.thirst + s.run, 0) * s.area * k; known = np.where(s.z > s.zero, s.room, 0)
        s.ends = s.sea(); s.down, s.level, s.order, s.q, s.sink, s.room = settle(s.z, s.ends, np.where(s.ends > 0, 0, own), dry, s.area, s.far, s.cutk, rounds, known, s.uneven, quick, LEAST * 1e6)

    def step(s, years, rounds=5, float_up=True, look=True):
        if look: s.water(quick=True)
        before = s.z.copy(); dist = pull(s.far, s.w, s.down, s.order); wide = gather(s.area, s.down, s.order)
        h0 = s.z + np.where(s.sink > 0, 0, s.lift * years).astype('f4'); closed = (s.sink > 0) & (s.ends == 0); h0[closed] += s.lift[closed] * years
        wet = np.hypot(np.maximum(s.q, 0) * 3.1557e7, s.humid * wide); F = (s.K * np.sqrt(wet) * (wet / (wet + s.tough * wide + 1e-9)) * years / dist).astype('f4')
        h, load = cut(h0, s.down, s.order, F, wide, s.area, s.G, dist, s.steep, rounds); pits = np.nonzero(closed)[0]; pan(h, load, pits, s.area, s.h, s.w, s.wave, roots(s.down, s.order)); lake_floors(h, h0, before, s.level, (s.ends > 0).astype('u1'), s.area, s.h, s.wave)
        sea = (s.ends > 0) & (h <= s.zero) if s.rim is None else (s.ends > 0) & (h <= s.zero) & ~s.rim
        delta(h, load, sea, s.area, s.far, s.rough, s.zero, s.keep, s.shelf[1], 4e5, s.shelf[0], s.waves * years); s.load = load
        change = (h - h0).astype('f4'); s.laid = np.maximum(s.laid + change, 0); s.gone -= change; s.z = h
        if float_up: up = rebound(-change.reshape(s.h, s.w), s.ns, s.ew.mean()).ravel(); s.z = np.where(sea if s.rim is None else sea | s.rim, s.z, s.z + up).astype('f4')          # the floor of the sea sinks under its mud as much as the land beside it floats up, so narrow seas stay open
        s.fall_apart(); s.years += years

    def fall_apart(s, left=.2):
        if s.top is not None: over = s.z - s.top; k = over > 0; s.z[k] = (s.top + left * over)[k]
