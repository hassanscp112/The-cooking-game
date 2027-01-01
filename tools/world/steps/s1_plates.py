"""Plates on a globe, the engine of step 1. Nothing here knows our map; it only knows forces, rock and time.

Every plate carries its own ground in its own frame (a whole grid of cells that turns with it), so ground is never smeared by moving: a coast torn 200 million years ago
still fits the coast across the ocean. Each step (a million years) the plates turn, then for every cell of the globe we ask which plates lie there:
  none      they moved apart: new sea floor, half to each side
  two       one dives. Sea floor under continents, older under younger. What is deep enough is gone, and what was continent is pushed together into mountains
How plates move is not drawn but worked out (Forsyth and Uyeda 1975, Conrad and Lithgow-Bertelloni 2002): sunken sea floor pulls them, ridges push them, the mantle below holds them
(continents with their deep roots most), colliding continents brake. Units: km, millions of years (Myr)."""
import numpy as np
from numba import njit, prange
from .s1_globe import Globe, pix, pixels, KM

P = 60                                       # most plates at one time
THICK, BORN, RIFT, FIRM, HOT, SEED = range(6)  # thickness km; when born (sea floor) or last folded (continent); when last torn; how hard to tear; last hot spot; a fixed random number
K = 6
NEVER = -9999.

# --- laws, each with its unit -----------------------------------------------------------------------------------------------------------------
PULL = 185.          # km/Myr: speed at which a full slab of 60 Myr old floor would sink if nothing held its plate (limit of the real ones: about 12 cm a year)
DRAG = 2.6e-5        # 1/km: hold of the mantle on sea floor, against the bending at a trench (= 1)
KEEL = 4.            # how much more it holds a continent
TRENCH = 9e4         # km of trenches and folding edges at which no new ones are needed (the Earth today: 92,000 with all kinds, Bird 2003)
SUCK = .22           # share of the pull that draws the plate above towards the trench
PUSH = .11          # ridge push against full slab pull
SLAB = 10.           # Myr a slab keeps pulling before it is swallowed
FLOW = 18.           # km/Myr: flow of the mantle towards old sunken slabs, typical
SINK = 110.          # Myr old slabs are felt from the deep
COLLIDE = 9.         # braking between continents, against bending at a trench
SLIDE = .25          # the same along faults
LAZY = 4.            # Myr a plate needs to change its motion
ARC = 45.            # km3 per km and Myr: molten rock that rises behind a trench (real 12 to 100)
WEAR = 4000.         # km Myr: crust x km too thick loses x * x / WEAR km in a Myr; high young ranges fast, old roots hardly (65 km thick at first, 52 after 150 Myr, 47 after 300: Urals, Appalachians)
FULL = 60.           # km: thicker crust flows apart sideways, so a long push makes a wide high plain (Tibet), not a higher one
OCEAN = 7.           # km, thickness of new sea floor
SHARE = .8           # Cordillera: thickening of the edge above a trench, km/Myr at 80 km/Myr
# ----------------------------------------------------------------------------------------------------------------------------------------------


@njit(cache=True)
def _hash(i, j, k, s):
    h = (i * 374761393 + j * 668265263 + k * 2147483647 + s * 1274126177) & 0xffffffff
    h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff; h = ((h ^ (h >> 16)) * 2246822519) & 0xffffffff
    return (h ^ (h >> 15)) & 0xffffffff


@njit(cache=True)
def _grad(h, x, y, z):
    h = h % 12
    if h < 4: a, b = x, y
    elif h < 8: a, b = x, z
    else: a, b = y, z
    return (a if h & 1 == 0 else -a) + (b if h & 2 == 0 else -b)


@njit(cache=True)
def _noise(x, y, z, s):
    i, j, k = int(np.floor(x)), int(np.floor(y)), int(np.floor(z)); x -= i; y -= j; z -= k
    u, v, w = x * x * x * (x * (x * 6 - 15) + 10), y * y * y * (y * (y * 6 - 15) + 10), z * z * z * (z * (z * 6 - 15) + 10)
    r = 0.
    for a in range(2):
        for b in range(2):
            for c in range(2):
                r += (u if a else 1 - u) * (v if b else 1 - v) * (w if c else 1 - w) * _grad(_hash(i + a, j + b, k + c, s), x - a, y - b, z - c)
    return r


@njit(cache=True, parallel=True)
def noise(v, seed, km, octaves, rough):
    """Random hills on the globe. km: size of the largest, each octave half as large and 2 ** -rough as high. Spread about 1."""
    o = np.empty(len(v), np.float32); f0 = KM / km; norm = np.sqrt(np.sum(np.array([2. ** (-2 * rough * q) for q in range(octaves)]))) * .29
    for p in prange(len(v)):
        r = 0.; f = f0; a = 1.
        for q in range(octaves):
            r += a * _noise(v[p, 0] * f + 17.3 * q, v[p, 1] * f - 9.1 * q, v[p, 2] * f + 4.7 * q, seed * 31 + q); f *= 2; a *= 2. ** -rough
        o[p] = r / norm
    return o


def turn(w):
    """Matrix of a turn by the vector w (radians)."""
    a = np.linalg.norm(w)
    if a < 1e-12: return np.eye(3)
    x, y, z = w / a; k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]]); return np.eye(3) + np.sin(a) * k + (1 - np.cos(a)) * k @ k


@njit(cache=True, parallel=True)
def _see(x, n, R, live, mask, big, kind, over, owner, own_i, under, under_i):
    """Which plate lies on top at every cell, and which below."""
    for g in prange(len(x)):
        m = mask[big[g]]; a = -1; ai = 0; b = -1; bi = 0; ka = 0
        for p in live:
            if not (m >> p) & 1: continue
            r = R[p]; i = pix(r[0, 0] * x[g, 0] + r[1, 0] * x[g, 1] + r[2, 0] * x[g, 2], r[0, 1] * x[g, 0] + r[1, 1] * x[g, 1] + r[2, 1] * x[g, 2], r[0, 2] * x[g, 0] + r[1, 2] * x[g, 1] + r[2, 2] * x[g, 2], n)
            k = kind[p, i]
            if k == 0: continue
            if a < 0: a = p; ai = i; ka = k
            elif (k == 2 and ka != 2) or ((k == 2) == (ka == 2) and over[p, a] > 0): b = a; bi = ai; a = p; ai = i; ka = k
            else: b = p; bi = i
        owner[g] = a; own_i[g] = ai; under[g] = b; under_i[g] = bi


@njit(cache=True, parallel=True)
def _where(x, n, R, live, kind, at):
    """Where on the globe every cell of every plate lies now."""
    for p in live:
        r = R[p]
        for i in prange(len(x)):
            if kind[p, i]: at[p, i] = pix(r[0, 0] * x[i, 0] + r[0, 1] * x[i, 1] + r[0, 2] * x[i, 2], r[1, 0] * x[i, 0] + r[1, 1] * x[i, 1] + r[1, 2] * x[i, 2], r[2, 0] * x[i, 0] + r[2, 1] * x[i, 1] + r[2, 2] * x[i, 2], n)
            else: at[p, i] = -1


@njit(cache=True)
def _mask(at, live, big, near16, nb):
    m = np.zeros(nb, np.int64)
    for p in live:
        for i in range(at.shape[1]):
            if at[p, i] >= 0: m[big[at[p, i]]] |= 1 << p
    o = m.copy()
    for c in range(nb):
        for h in near16[c]: o[c] |= m[h]
    return o


@njit(cache=True)
def _sink(at, live, kind, F, owner, near, now, slab, gain, lost):
    """Takes away what lies deeper than one cell under another plate. slab: sunken floor with its weight; gain: km of continent to be pushed together here."""
    for p in live:
        for i in range(at.shape[1]):
            g = at[p, i]
            if g < 0 or owner[g] == p or owner[g] < 0: continue
            ok = False
            for h in near[g]:
                if owner[h] == p: ok = True; break
            if ok: continue
            q = owner[g]
            if kind[p, i] == 2: gain[g] += F[p, THICK, i]; lost[p, q] += 1
            else: slab[g] += np.sqrt(min(max(now - F[p, BORN, i], 1.), 120.) / 60.); gain[g] += .12 * F[p, THICK, i] if F[p, THICK, i] > 11 else 0.
            kind[p, i] = 0; at[p, i] = -1


@njit(cache=True)
def _fill(x, n, R, kind, F, owner, own_i, near, now, dt, speed, cell, seed):
    """New sea floor in the gaps, each half to the plate it touches, and one cell more so that plates always overlap a little."""
    N = len(x); gap = np.flatnonzero(owner < 0); is_gap = np.zeros(N, np.uint8); made = 0
    for g in gap: is_gap[g] = 1
    left = gap.copy(); layer = np.zeros(N, np.int32); first = True; L = 0
    while len(left) and L < 60:
        L += 1; new = np.full(len(left), -1); rest = 0
        for c in range(len(left)):
            g = left[c]; best = 9.; who = -1; same = 0; last = -1
            for h in near[g]:
                q = owner[h]
                if q < 0: continue
                d = (x[g, 0] - x[h, 0]) ** 2 + (x[g, 1] - x[h, 1]) ** 2 + (x[g, 2] - x[h, 2]) ** 2
                if last == -1: last = q; same = 1
                elif q == last: same += 1
                if d < best: best = d; who = q
            new[c] = who
            if L == 1 and same >= 7:                                   # a pinhole from turning the grid, no real gap
                for h in near[g]:
                    if owner[h] == last:
                        r = R[last]; i = pix(r[0, 0] * x[g, 0] + r[1, 0] * x[g, 1] + r[2, 0] * x[g, 2], r[0, 1] * x[g, 0] + r[1, 1] * x[g, 1] + r[2, 1] * x[g, 2], r[0, 2] * x[g, 0] + r[1, 2] * x[g, 1] + r[2, 2] * x[g, 2], n)
                        if kind[last, i] == 0:
                            kind[last, i] = kind[last, own_i[h]]
                            for k in range(K): F[last, k, i] = F[last, k, own_i[h]]
                        is_gap[g] = 2; break
        for c in range(len(left)):
            if new[c] >= 0: owner[left[c]] = new[c]; layer[left[c]] = L
            else: rest += 1
        nl = np.empty(rest, np.int64); j = 0
        for c in range(len(left)):
            if new[c] < 0: nl[j] = left[c]; j += 1
        left = nl
    for g in gap:
        if is_gap[g] != 1 or owner[g] < 0: continue
        p = owner[g]; r = R[p]; i = pix(r[0, 0] * x[g, 0] + r[1, 0] * x[g, 1] + r[2, 0] * x[g, 2], r[0, 1] * x[g, 0] + r[1, 1] * x[g, 1] + r[2, 1] * x[g, 2], r[0, 2] * x[g, 0] + r[1, 2] * x[g, 1] + r[2, 2] * x[g, 2], n)
        for c in range(-1, 8):
            j = i if c < 0 else near[i, c]
            if kind[p, j]: continue
            h = g
            if c >= 0:
                h = pix(r[0, 0] * x[j, 0] + r[0, 1] * x[j, 1] + r[0, 2] * x[j, 2], r[1, 0] * x[j, 0] + r[1, 1] * x[j, 1] + r[1, 2] * x[j, 2], r[2, 0] * x[j, 0] + r[2, 1] * x[j, 1] + r[2, 2] * x[j, 2], n)
                if is_gap[h] != 1: continue
            made += 1; kind[p, j] = 1; F[p, THICK, j] = OCEAN; F[p, BORN, j] = now - dt * max(0., 1 - layer[h] * cell / max(speed[p] * dt * .5, cell)); F[p, RIFT, j] = NEVER; F[p, FIRM, j] = 1.; F[p, HOT, j] = NEVER
            F[p, SEED, j] = (_hash(j, p, int(now), seed) % 65536) / 65536.
    return made


@njit(cache=True)
def _edges(x, owner, near, w):
    """Cells at the edge of two plates: (cell, plate, other plate), direction to the other, closing speed (km/Myr), speed along the edge."""
    c = 0
    for g in range(len(x)):
        for h in near[g]:
            if owner[h] != owner[g] and owner[h] >= 0 and owner[g] >= 0: c += 1; break
    E = np.empty((c, 3), np.int32); D = np.empty((c, 3)); V = np.empty((c, 2)); c = 0
    for g in range(len(x)):
        p = owner[g]
        if p < 0: continue
        q = -1; most = 0
        for h in near[g]:
            o = owner[h]
            if o < 0 or o == p: continue
            k = 0
            for h2 in near[g]: k += owner[h2] == o
            if k > most: most = k; q = o
        if q < 0: continue
        a0 = a1 = a2 = 0.; x0, x1, x2 = x[g, 0], x[g, 1], x[g, 2]
        for h in near[g]:
            for k in near[h]:
                o = owner[k]
                if o == q: a0 += x[k, 0] - x0; a1 += x[k, 1] - x1; a2 += x[k, 2] - x2
                elif o == p: a0 -= x[k, 0] - x0; a1 -= x[k, 1] - x1; a2 -= x[k, 2] - x2
        m = a0 * x0 + a1 * x1 + a2 * x2; a0 -= m * x0; a1 -= m * x1; a2 -= m * x2; l = np.sqrt(a0 * a0 + a1 * a1 + a2 * a2) + 1e-12; a0 /= l; a1 /= l; a2 /= l
        d0, d1, d2 = w[p, 0] - w[q, 0], w[p, 1] - w[q, 1], w[p, 2] - w[q, 2]; v0 = (d1 * x2 - d2 * x1) * KM; v1 = (d2 * x0 - d0 * x2) * KM; v2 = (d0 * x1 - d1 * x0) * KM
        vn = v0 * a0 + v1 * a1 + v2 * a2; E[c, 0] = g; E[c, 1] = p; E[c, 2] = q; D[c, 0] = a0; D[c, 1] = a1; D[c, 2] = a2; V[c, 0] = vn; V[c, 1] = np.sqrt(max(v0 * v0 + v1 * v1 + v2 * v2 - vn * vn, 0.)); c += 1
    return E[:c], D[:c], V[:c]


@njit(cache=True)
def _spread(x, near, src, limit, owner, stay):
    """Nearest of the sources `src` for cells within limit km (going from cell to cell; with stay only on the plate of the source): distance, number in src."""
    N = len(x); d = np.full(N, np.float32(1e9)); s = np.full(N, -1, np.int32); q = np.empty(N * 4, np.int64); a = 0; b = 0
    for k in range(len(src)):
        if s[src[k]] < 0: d[src[k]] = 0; s[src[k]] = k; q[b] = src[k]; b += 1
    while a < b:
        g = q[a]; a += 1; k = s[g]; c = src[k]
        for h in near[g]:
            if stay and owner[h] != owner[c]: continue
            e = np.sqrt((x[h, 0] - x[c, 0]) ** 2 + (x[h, 1] - x[c, 1]) ** 2 + (x[h, 2] - x[c, 2]) ** 2) * KM
            if e < limit and e < d[h] - 1e-3:
                if b < len(q): q[b] = h; b += 1
                d[h] = e; s[h] = k
    return d, s


@njit(cache=True)
def _torque(x, n, E, D, V, role, pull, live, slot, dragA, rim, cell):
    """The forces on all plates as one set of equations for their turning (3 numbers a plate)."""
    m = len(live); A = np.zeros((3 * m, 3 * m)); b = np.zeros(3 * m); dl = cell * .72
    for j in range(m): A[3 * j:3 * j + 3, 3 * j:3 * j + 3] = dragA[j]
    r = np.empty(3); u = np.empty(3)
    for c in range(len(E)):
        g, p, q = E[c]; i, j = 3 * slot[p], 3 * slot[q]; y0, y1, y2 = x[g, 0], x[g, 1], x[g, 2]; d0, d1, d2 = D[c, 0], D[c, 1], D[c, 2]; t = role[c]; k = kt = f = 0.
        r[0] = y1 * d2 - y2 * d1; r[1] = y2 * d0 - y0 * d2; r[2] = y0 * d1 - y1 * d0                                          # arm of a force along d
        u[0] = y1 * r[2] - y2 * r[1]; u[1] = y2 * r[0] - y0 * r[2]; u[2] = y0 * r[1] - y1 * r[0]                              # arm of a force along the edge
        if t == 1: f = PULL * pull[c]; k = 1.                                                          # this plate dives: pulled, and bent
        elif t == 2: f = PULL * SUCK * pull[c]                                                         # the plate above
        elif t == 3: k = COLLIDE; kt = COLLIDE * .5
        elif t == 4: f = -PULL * PUSH
        else: k = kt = SLIDE
        half = .5 if t == 1 else 1.                                                                    # a trench is held half by the plate above, half by the mantle
        for z in range(3):
            b[i + z] += r[z] * f * dl
            for w in range(3):
                h = (k * r[z] * r[w] + kt * u[z] * u[w]) * dl * KM; A[i + z, i + w] += h; A[i + z, j + w] -= h * half
    return A, b


@njit(cache=True)
def _ground(x, near, live, at, owner, kind, F, add, folded, arcfloor, hot, now, dt, seed, T0, ero):
    """Slow changes of the ground itself: arcs grow, pushed together ground thickens, mountains wear down. Gives the volume worn off and room on thin edges."""
    worn = 0.; room = 0.
    for p in live:
        for i in range(at.shape[1]):
            g = at[p, i]
            if g < 0 or owner[g] != p: continue
            t = F[p, THICK, i] + add[g]
            if hot[g]: F[p, HOT, i] = now
            if folded[g] and kind[p, i] == 2: F[p, BORN, i] = now; F[p, FIRM, i] = .55
            if kind[p, i] == 1 and t > 17 and arcfloor[g]: kind[p, i] = 2; F[p, BORN, i] = now; F[p, FIRM, i] = .6; F[p, RIFT, i] = NEVER
            if kind[p, i] == 2:
                if t > 72: worn += t - 72; t = 72.
                if t > T0: d = min((t - T0) ** 2 * ero, .5 * (t - T0)); t -= d; worn += d
                if t < 23: room += 23 - t
            F[p, THICK, i] = t
    return worn, room


@njit(cache=True)
def _settle(live, at, owner, kind, F, share):
    for p in live:
        for i in range(at.shape[1]):
            if at[p, i] >= 0 and kind[p, i] == 2 and F[p, THICK, i] < 23: F[p, THICK, i] += (23 - F[p, THICK, i]) * share


@njit(cache=True)
def _hand(x, n, near, R, a, b, kind, F, piece, at):
    """Gives the cells of plate a that lie in `piece` (a mask on the globe) to plate b."""
    M = np.dot(R[a].T, R[b]); N = len(x); mark = np.zeros(N, np.uint8); here = np.zeros(N, np.uint8)
    for i in range(N):
        if at[a, i] >= 0 and piece[at[a, i]]:
            mark[i] = 1; j = pix(M[0, 0] * x[i, 0] + M[1, 0] * x[i, 1] + M[2, 0] * x[i, 2], M[0, 1] * x[i, 0] + M[1, 1] * x[i, 1] + M[2, 1] * x[i, 2], M[0, 2] * x[i, 0] + M[1, 2] * x[i, 1] + M[2, 2] * x[i, 2], n); here[j] = 1
            for h in near[j]: here[h] = 1
    for j in range(N):
        if not here[j]: continue
        i = pix(M[0, 0] * x[j, 0] + M[0, 1] * x[j, 1] + M[0, 2] * x[j, 2], M[1, 0] * x[j, 0] + M[1, 1] * x[j, 1] + M[1, 2] * x[j, 2], M[2, 0] * x[j, 0] + M[2, 1] * x[j, 1] + M[2, 2] * x[j, 2], n)
        if mark[i] and kind[a, i]:
            if kind[b, j] == 2 and kind[a, i] != 2: continue
            kind[b, j] = kind[a, i]
            for k in range(K): F[b, k, j] = F[a, k, i]
    for i in range(N):
        if mark[i]: kind[a, i] = 0; at[a, i] = -1


@njit(cache=True)
def _dijkstra(x, near, cost, start, allowed):
    """Cheapest way from start to every allowed cell: price, where it came from."""
    N = len(x); d = np.full(N, 1e18); prev = np.full(N, -1, np.int32); hp = np.empty(N * 8, np.float64); hi = np.empty(N * 8, np.int32); m = 0
    d[start] = 0; hp[0] = 0; hi[0] = start; m = 1
    while m:
        k, g = hp[0], hi[0]; m -= 1; lp, li = hp[m], hi[m]; i = 0
        while True:
            c = 2 * i + 1
            if c >= m: break
            if c + 1 < m and hp[c + 1] < hp[c]: c += 1
            if hp[c] < lp: hp[i] = hp[c]; hi[i] = hi[c]; i = c
            else: break
        hp[i] = lp; hi[i] = li
        if k > d[g]: continue
        for h in near[g]:
            if not allowed[h]: continue
            e = k + .5 * (cost[g] + cost[h]) * np.sqrt((x[h, 0] - x[g, 0]) ** 2 + (x[h, 1] - x[g, 1]) ** 2 + (x[h, 2] - x[g, 2]) ** 2) * KM
            if e < d[h] and m < len(hp):
                d[h] = e; prev[h] = g; i = m; m += 1
                while i:
                    c = (i - 1) // 2
                    if hp[c] > e: hp[i] = hp[c]; hi[i] = hi[c]; i = c
                    else: break
                hp[i] = e; hi[i] = h
    return d, prev


@njit(cache=True)
def _label(v, near):
    """Joined parts of equal value (v >= 0): number of the part, size of every part."""
    N = len(v); lab = np.full(N, -1, np.int32); q = np.empty(N, np.int64); size = []; c = 0
    for s in range(N):
        if v[s] < 0 or lab[s] >= 0: continue
        a = 0; b = 1; q[0] = s; lab[s] = c
        while a < b:
            g = q[a]; a += 1
            for h in near[g]:
                if lab[h] < 0 and v[h] == v[s]: lab[h] = c; q[b] = h; b += 1
        size.append(b); c += 1
    return lab, np.array(size if c else [0][:0] + [0], np.int64)


@njit(cache=True)
def _grow(lab, near, todo, times):
    """Gives cells of `todo` without a label the label of a neighbour, ring by ring."""
    N = len(lab); idx = np.empty(N, np.int64); m = 0; seen = np.zeros(N, np.uint8); nxt = np.empty(N, np.int64); new = np.empty(N, lab.dtype)
    for g in range(N):
        if not todo[g] or lab[g] >= 0: continue
        for h in near[g]:
            if lab[h] >= 0: idx[m] = g; m += 1; seen[g] = 1; break
    for t in range(times):
        if m == 0: break
        for c in range(m):
            for h in near[idx[c]]:
                if lab[h] >= 0: new[c] = lab[h]; break
        k = 0
        for c in range(m): lab[idx[c]] = new[c]
        for c in range(m):
            for h in near[idx[c]]:
                if todo[h] and lab[h] < 0 and not seen[h]:
                    ok = False
                    for o in near[h]:
                        if lab[o] >= 0: ok = True; break
                    if ok: seen[h] = 1; nxt[k] = h; k += 1
        idx, nxt = nxt, idx; m = k
    return lab


@njit(cache=True)
def _smear(a, ok, near, times):
    """Spreads a over neighbouring cells of `ok` without losing anything."""
    a = a * ok
    for t in range(times):
        b = np.zeros_like(a)
        for g in range(len(a)):
            if a[g] == 0: continue
            s = a[g] / 9; k = 0
            for h in near[g]:
                if ok[h]: b[h] += s; k += 1
            b[g] += a[g] - s * k
        a = b
    return a


@njit(cache=True)
def _drag(x, owner, ground, slot, m, big, flow, area):
    A = np.zeros((m, 3, 3)); b = np.zeros((m, 3)); e = np.eye(3)
    for g in range(len(x)):
        p = owner[g]
        if p < 0: continue
        k = DRAG * (KEEL if ground[g] == 2 else 1.) * area; j = slot[p]; y = x[g]; f = flow[big[g]]
        for a in range(3):
            for c in range(3): A[j, a, c] += k * KM * (e[a, c] - y[a] * y[c])
        b[j, 0] += k * (y[1] * f[2] - y[2] * f[1]); b[j, 1] += k * (y[2] * f[0] - y[0] * f[2]); b[j, 2] += k * (y[0] * f[1] - y[1] * f[0])
    return A, b


@njit(cache=True)
def _change(at, kind, F, p, mult, rift, firm, now):
    """Ground torn: thinner by mult (map of the globe), marked as torn now."""
    for i in range(at.shape[1]):
        g = at[p, i]
        if g < 0 or kind[p, i] != 2: continue
        F[p, THICK, i] = max(F[p, THICK, i] * mult[g], 9.)
        if rift[g]: F[p, RIFT, i] = now
        F[p, FIRM, i] *= firm[g]


class Plates:
    def __init__(s, seed, n=128, dt=1., say=False):
        s.g = Globe(n); s.n = n; s.N = s.g.N; s.x = s.g.x; s.near = s.g.near; s.cell = s.g.cell; s.rng = np.random.default_rng(seed); s.seed = seed; s.dt = dt; s.say = say
        s.kind = np.zeros((P, s.N), 'u1'); s.F = np.zeros((P, K, s.N), 'f4'); s.at = np.full((P, s.N), -1, 'i4'); s.R = np.stack([np.eye(3)] * P); s.w = np.zeros((P, 3)); s.live = []
        s.over = np.zeros((P, P)); s.torn = np.full((P, P), NEVER); s.touch = np.zeros((P, P)); s.guided = {}; s.born = np.zeros(P); s.t = 0.; s.log = []
        s.c16, s.c32 = Globe(16), Globe(32); s.big = pixels(s.x, 16); s.mid = pixels(s.x, 32); s.slab_up = np.zeros(s.c32.N); s.slab_low = np.zeros(s.c16.N)
        c = np.clip(s.c16.x @ s.c16.x.T, -1, 1); th = np.arccos(c); s.reach = np.exp(-(th / .35) ** 2)
        q = Globe(8); s.deep = pixels(s.x, 8); s.up = pixels(s.c16.x, 8); c = np.clip(q.x @ q.x.T, -1, 1); th = np.arccos(c); k = th * np.exp(-th / .55) / np.maximum(np.sin(th), 1e-6); np.fill_diagonal(k, 0); k[th > 3.1] = 0
        s.pullto = np.stack([k * (q.x[:, a][None] - c * q.x[:, a][:, None]) for a in range(3)])                                          # flow of the mantle at i towards a slab at j
        s.hot = s._points(36, .18); s.hotpower = s.rng.gamma(2., .5, 36); s.dead_heat = []
        s.lump = np.clip(1.05 + .85 * noise(s.x, seed * 10 + 3, 520, 4, .5), .1, 2.6); s.begin()

    def note(s, *a):
        s.log.append((round(s.t), ' '.join(map(str, a))))
        if s.say: print(f'{s.t:5.0f}', *a, flush=True)

    def _points(s, n, far):
        p = []
        while len(p) < n:
            v = s.rng.normal(size=3); v /= np.linalg.norm(v)
            if all(v @ q < np.cos(far) for q in p): p.append(v)
        return np.array(p)

    # ---------------------------------------------------------------------------------------------------------------- the first day
    def begin(s):
        """One great continent of old blocks grown together, a few blocks apart from it, and the floor of one great ocean. Only the start; what we see later is made by what happens."""
        r, x = s.rng, s.x; share = r.uniform(.34, .375)
        c = [s._points(1, 0)[0]]; rad = [r.uniform(1500, 2300)]; head = r.uniform(0, 2 * np.pi); bend = r.uniform(-.5, .5); want = share * 4 * np.pi * KM ** 2 * r.uniform(.86, .96)
        while sum(np.pi * q * q for q in rad) < want * 1.05 and len(c) < 40:
            head += bend + r.normal(0, .5); i = len(c) - 1 if r.random() < .55 else r.integers(len(c)); q = r.uniform(900, 2300); a = head + r.choice([0, 0, 1.3, -1.3]) + r.normal(0, .4)
            e1 = np.cross(c[i], [0, 0, 1.] if abs(c[i][2]) < .9 else [1., 0, 0]); e1 /= np.linalg.norm(e1); e2 = np.cross(c[i], e1); d = (rad[i] + q) * r.uniform(.82, .98) / KM; v = np.cos(d) * c[i] + np.sin(d) * (np.cos(a) * e1 + np.sin(a) * e2)
            if all(np.arccos(np.clip(v @ o, -1, 1)) * KM > .78 * (q + u) for o, u in zip(c, rad)): c.append(v); rad.append(q)
        main = len(c); left = share * 4 * np.pi * KM ** 2 - want
        while left > 2e6 and len(c) < main + 3:
            v = s._points(1, 0)[0]; q = min(r.uniform(700, 1900), max((left / np.pi) ** .5, 500))
            if all(np.arccos(np.clip(v @ o, -1, 1)) * KM > q + u + 1100 for o, u in zip(c, rad)): c.append(v); rad.append(q); left -= np.pi * q * q
            elif r.random() < .02: break
        c, rad = np.array(c), np.array(rad); bent = x + .055 * np.stack([noise(x, s.seed * 10 + k, 2600, 7, .75) for k in range(3)], 1); bent /= np.linalg.norm(bent, axis=1, keepdims=True)
        d = np.arccos(np.clip(bent @ c.T, -1, 1)) * KM - rad * .96; o = np.argsort(d, axis=1)[:, :2]; d1, d2 = np.take_along_axis(d, o, 1).T; block = o[:, 0]
        level = d1 * .75 + 620 * noise(x, s.seed * 10 + 4, 5000, 8, .75); cut = np.quantile(level, share); cont = level < cut; lab, size = _label(np.where(cont, -1, 0).astype('i4'), s.near); cont |= (lab >= 0) & (size[lab] * s.g.area < 4e6); block = np.where(cont, block, -1)
        # seams where the blocks once met. Half of them are ranges of the last time all land came together (up to 330 Myr before our first day: wide, high, by now half worn), the others old scars
        sym = lambda m: np.triu(m, 1) + np.triu(m, 1).T; m = (len(c), len(c)); young = sym(r.random(m)) < .55; age = np.where(young, sym(r.uniform(15, 330, m)), sym(r.uniform(600, 1900, m))); half = sym(r.uniform(150, 420, m)); tall = sym(r.uniform(20, 30, m)); pair = o[:, 0], o[:, 1]
        both = (o[:, 1] < main) == (o[:, 0] < main); w = 2 * half[pair] * (1 + .35 * noise(x, s.seed * 10 + 5, 1500, 4, .6)); seam = both & (d2 < 650) & (d2 - d1 < 1.1 * w); a = np.where(seam, age[pair], r.uniform(1000, 3200, len(c))[o[:, 0]]); belt = seam & young[pair]
        root = np.where(belt, tall[pair] * np.clip(1 + .3 * noise(x, s.seed * 10 + 6, 1100, 5, .6), .2, 1.5) * np.exp(-((d2 - d1) / w) ** 2) * np.clip((650 - d2) / 250, 0, 1), 0); root /= 1 + root * np.where(belt, age[pair], 0) / WEAR
        firm = np.where(belt, .8, np.where(seam, .6, np.where(a < 2000, 1., 1.6))) * (1 + 1.6 * np.clip(-d1 / 900, 0, 1) * ~seam)
        p0 = 0; thick = np.minimum(38.4 + 1.2 * noise(x, s.seed * 10 + 6, 1500, 6, .6) + root, 66)
        wide = 260 * np.exp(.5 * noise(x, s.seed * 10 + 7, 2500, 3, .6)); e = s.g.distance(~cont); thick = np.where(e < wide, 15 + (thick - 15) * np.clip(e / wide, 0, 1) ** .6, thick)
        # plates: the great continent with some sea floor, the blocks apart with theirs, and the floor of the great ocean in pieces
        dm = s.g.distance(cont & (block < main)); near_floor = np.clip(1700 * noise(x, s.seed * 10 + 8, 6500, 3, .8) + 100, 40, 2800); who = np.full(s.N, -1); who[dm < near_floor] = 0; who[cont & (block < main)] = 0; k = 1
        for b in range(main, len(c)): m = cont & (block == b); who[(s.g.distance(m) < r.uniform(60, 900)) & (who < 0)] = k; who[m] = k; k += 1
        seeds = []; free = np.flatnonzero((who < 0) & (dm > 1800))
        for t in range(4000):
            if len(seeds) >= r.integers(5, 8): break
            v = x[r.choice(free)]
            if all(v @ q < np.cos(r.uniform(.6, 1.0)) for q in seeds): seeds.append(v)
        far = np.arccos(np.clip(bent @ np.array(seeds).T, -1, 1)) * r.uniform(.75, 1.3, len(seeds)); f = np.sort(far, 1); who = np.where(who < 0, k + far.argmin(1), who); m = k + len(seeds)
        floor_age = np.clip((f[:, 1] - f[:, 0]) / 2 * KM / 42, 1, 140); floor_age = np.where(who < k, 40 + 12 * noise(x, s.seed * 10 + 9, 3000, 2, .5), floor_age)
        for p in range(m):
            q = who == p; s.kind[p] = np.where(q, np.where(cont, 2, 1), 0); s.F[p, THICK] = np.where(cont, thick, OCEAN); s.F[p, BORN] = -np.where(cont, a, floor_age); s.F[p, RIFT] = NEVER; s.F[p, FIRM] = np.where(cont, firm, 1.); s.F[p, HOT] = NEVER
            s.F[p, SEED] = np.random.default_rng(s.seed * 100 + p).random(s.N)
        s.live = list(range(m)); s.over[:k, k:m] = 1; s.over[k:m, :k] = -1; s.torn[k:m, k:m] = 0
        s.see(); E, D, V = _edges(x, s.owner, s.near, s.w); rim = (E[:, 1] < k) & (E[:, 2] >= k); np.add.at(s.slab_up, s.mid[E[rim, 0]], 450 * s.cell * .72); np.add.at(s.slab_low, s.big[E[rim, 0]], 2500 * s.cell * .72)
        s.note(f'{m} plates, {len(c)} blocks, continents {100 * cont.mean():.0f} %')

    # ---------------------------------------------------------------------------------------------------------------- looking
    def see(s):
        live = np.array(s.live, np.int64); _where(s.x, s.n, s.R, live, s.kind, s.at); mask = _mask(s.at, live, s.big, s.c16.near, s.c16.N)
        s.owner = np.empty(s.N, 'i4'); s.own_i = np.empty(s.N, 'i4'); s.under = np.empty(s.N, 'i4'); s.under_i = np.empty(s.N, 'i4')
        _see(s.x, s.n, s.R, live, mask, s.big, s.kind, s.over, s.owner, s.own_i, s.under, s.under_i); s._read()

    def _read(s): s.ground = np.where(s.owner >= 0, s.kind[np.maximum(s.owner, 0), s.own_i], 0).astype('u1')
    def map(s, k): return s.F[np.maximum(s.owner, 0), k, s.own_i]

    # ---------------------------------------------------------------------------------------------------------------- one step
    def step(s):
        dt, x = s.dt, s.x; s.t += dt
        for p in s.live: s.R[p] = turn(s.w[p] * dt) @ s.R[p]
        s.see(); live = np.array(s.live, np.int64); slab = np.zeros(s.N); gain = np.zeros(s.N); lost = np.zeros((P, P))
        _sink(s.at, live, s.kind, s.F, s.owner, s.near, s.t, slab, gain, lost)
        s.slab_up = s.slab_up * np.exp(-dt / SLAB) + np.bincount(s.mid, slab, s.c32.N) * s.g.area; s.slab_low = s.slab_low * np.exp(-dt / SINK) + np.bincount(s.big, slab, s.c16.N) * s.g.area
        speed = np.zeros(P); speed[s.live] = [np.linalg.norm(s.w[p]) * KM * 1.2 for p in s.live]
        _fill(x, s.n, s.R, s.kind, s.F, s.owner, s.own_i, s.near, s.t, dt, speed, s.cell, s.seed); s.see()
        s.forces(); s.grow(gain); s.touch += lost * s.g.area
        if round(s.t) % 4 == 0: s.events()

    def forces(s):
        x = s.x; s.E, s.D, s.V = E, D, V = _edges(x, s.owner, s.near, s.w); g, p, q = E.T; live = s.live; slot = np.full(P, -1); slot[live] = np.arange(len(live))
        kp = s.ground[g]; h = s.near[g]; other = s.owner[h] == q[:, None]; kq = np.where((other & (s.ground[h] == 2)).sum(1) * 2 >= other.sum(1), 2, 1); age = np.clip(s.t - s.map(BORN), 0, 200); ag = age[g]
        aq = (age[h] * other).sum(1) / np.maximum(other.sum(1), 1); close = V[:, 0] > 3
        # who dives? decided once for two plates, turned round only when the ground says clearly so
        say = np.where((kp == 2) & (kq != 2), 1., np.where((kp != 2) & (kq == 2), -1., np.where((kp != 2), np.clip((aq - ag) / 25, -1, 1) * .5, 0)))
        v = np.zeros((P, P)); n = np.zeros((P, P)); np.add.at(v, (p[close], q[close]), say[close]); np.add.at(n, (p[close], q[close]), 1); v = v - v.T; n = n + n.T; m = n > 250 / s.cell; f = v / np.maximum(n, 1)
        new = m & (s.over == 0); s.over = np.where(new, np.sign(f), s.over); flip = m & (f * s.over < -.55); s.over = np.where(flip, -s.over, s.over); s.over = np.where((n == 0) & (s.over != 0) & (np.abs(s.over) < 2), s.over, s.over)
        dives = np.where(kp == 2, 0, np.where(kq == 2, 1, (s.over[p, q] < 0) * 1)); above = np.where(kq == 2, 0, np.where(kp == 2, 1, (s.over[p, q] > 0) * 1))
        trench = (dives + above > 0); ln = np.bincount(s.mid[g[trench & (dives > 0)]], minlength=s.c32.N) * s.cell * .72; win = lambda a: a + a[s.c32.near].sum(1); s.length = win(s.slab_up) / np.maximum(win(ln), 600)
        L = s.length[s.mid[g]] / (SLAB * 60); young = np.where(dives > 0, ag, aq) < 12
        role = np.where(V[:, 0] > 3, np.where(dives > 0, 1, np.where(above > 0, 2, 3)), np.where(V[:, 0] < -3, 4, np.where((L > .12) & trench & ~young & (s.t - s.torn[p, q] > 15), np.where(dives > 0, 1, 2), np.where((s.t - s.torn[p, q] < 40) | (ag < 15) & (kp == 1) & (kq == 1), 4, 5))))
        s.role, s.kp, s.kq = role, kp, kq; pull = np.minimum(L, 1.25) * np.where(dives > 0, np.sqrt(np.clip(ag, 8, 120) / 60), 1.)
        m = np.bincount(s.up, s.slab_low, 768); flow = (s.pullto @ m).T; flow *= FLOW / max(np.sqrt((flow ** 2).sum(1).mean()), 1e-9); s.flow = flow
        dA, db = _drag(x, s.owner, s.ground, slot, len(live), s.deep, flow, s.g.area); A, b = _torque(x, s.n, E, D, V, role, pull, np.array(live), slot, dA, 0, s.cell); w = np.linalg.solve(A + np.eye(len(b)) * 1e-6 * np.trace(A) / len(b), b + db.ravel()).reshape(-1, 3)
        k = min(1., s.dt / LAZY)
        for j, a in enumerate(live):
            if a in s.guided: continue
            s.w[a] += (w[j] - s.w[a]) * k; f = np.linalg.norm(s.w[a]) * KM
            if f > 170: s.w[a] *= 170 / f
        for a, (parent, rel, until) in s.guided.items():
            if parent in live: s.w[a] = s.w[parent] + s.R[parent] @ rel

    def grow(s, gain):
        """Arcs, folded ground, hot spots, wear."""
        x, t, dt, g = s.x, s.t, s.dt, s.E[:, 0]; cont = s.ground == 2; times = max(1, int((150 / s.cell) ** 2 / .66)); add = _smear(gain, (cont | (gain > 0)).astype('u1'), s.near, times) if gain.any() else gain
        folded = add > .22 * dt; rim = (s.role == 2) & (s.V[:, 0] > 12); arcfloor = np.zeros(s.N, 'u1')
        if rim.any():
            d, k = _spread(x, s.near, g[rim], 420., s.owner, True); ok = k >= 0; v = np.where(ok, s.V[rim, 0][k], 0); seed = s.map(SEED); hill = np.exp(-((d - 165) / 45) ** 2) * ok
            add = add + ARC / 80 * np.minimum(v / 60, 1.4) * hill * (.35 + 1.3 * seed) * s.lump[s.own_i] * dt * np.where(cont, .55, 1); arcfloor[hill > .2] = 1; add += SHARE * v / 80 * np.exp(-(d / 230) ** 2) * ok * cont * dt; folded |= ok & cont & (d < 260) & (v > 35)
        live = np.array(s.live, np.int64); hot = np.zeros(s.N, 'u1'); now = s.map(THICK); over = np.maximum(now + add - FULL, 0) * cont
        if over.any(): add = add + _smear(over, cont.astype('u1'), s.near, max(1, int((40 / s.cell) ** 2 / .66))) - over
        for j, h in enumerate(s.hot):
            i = pixels(h[None], s.n)[0]; near = np.unique(np.concatenate([[i], s.near[i], s.near[s.near[i]].ravel()] + ([s.near[s.near[s.near[i]]].ravel()] if s.cell < 30 else []))); dd = np.linalg.norm(x[near] - h, axis=1) * KM
            pulse = .5 + .9 * (np.sin(t * .9 + j) > 0); z = near[s.ground[near] == 1]; dd = np.linalg.norm(x[z] - h, axis=1) * KM; th = now[z]; add[z] += 5.5 * s.hotpower[j] * pulse * np.exp(-(dd / 45) ** 2) * dt * (th < 30)
            hot[near[np.linalg.norm(x[near] - h, axis=1) * KM < 70]] = 1
        if s.rng.random() < dt / 28:                                                                                   # a plume head comes up: a broad sheet of basalt
            h = s.hot[s.rng.integers(len(s.hot))]; rr = s.rng.uniform(280, 620); d = np.arccos(np.clip(x @ h, -1, 1)) * KM * (1 + .25 * noise(x, int(t) + s.seed * 7, 600, 4, .6)); z = d < rr; add += np.where(z & ~cont, s.rng.uniform(9, 20) * np.clip(1.3 - d / rr, 0, 1), 0); hot[z] = 1; s.note('plume head', 'on land' if cont[np.argmin(d)] else 'in the sea')
        worn, room = _ground(x, s.near, live, s.at, s.owner, s.kind, s.F, add, folded.astype('u1'), arcfloor, hot, t, dt, s.seed, 38.5, dt / WEAR)
        if room > 0: _settle(live, s.at, s.owner, s.kind, s.F, min(worn / room, .005 * dt))

    # ---------------------------------------------------------------------------------------------------------------- what happens now and then
    def area_of(s, p): return (s.owner == p).sum() * s.g.area / 1e6
    def slot(s):
        for p in range(P):
            if p not in s.live: s.kind[p] = 0; s.at[p] = -1; s.over[p] = s.over[:, p] = 0; s.torn[p] = s.torn[:, p] = NEVER; s.touch[p] = s.touch[:, p] = 0; return p
        raise RuntimeError('too many plates')

    def split(s, p, piece):
        """The cells of plate p in `piece` (a mask on the globe) become a plate of their own."""
        q = s.slot(); lab = np.where(s.owner == p, piece.astype('i4'), -1).astype('i4'); lab = _grow(lab, s.near, s.owner != p, 4); m = s.at[p] >= 0; m[m] = lab[s.at[p][m]] == 1
        s.kind[q][m] = s.kind[p][m]; s.F[q][:, m] = s.F[p][:, m]; s.kind[p][m] = 0; s.R[q] = s.R[p]; s.w[q] = s.w[p]; s.over[q] = s.over[p]; s.over[:, q] = s.over[:, p]; s.over[p, q] = s.over[q, p] = 0; s.torn[q] = s.torn[p]; s.torn[:, q] = s.torn[:, p]; s.torn[p, q] = s.torn[q, p] = s.t; s.born[q] = s.t
        s.live = sorted(s.live + [q]); s.see(); return q

    def give(s, a, b, piece=None):
        """Plate a (or a piece of it) grows onto plate b."""
        m = np.ones(s.N, 'u1') if piece is None else _grow(np.where(s.owner == a, piece.astype('i4'), -1).astype('i4'), s.near, s.owner != a, 4).clip(0).astype('u1'); _hand(s.x, s.n, s.near, s.R, a, b, s.kind, s.F, m, s.at)
        if piece is None: s.kind[a] = 0; s.live.remove(a); s.guided.pop(a, None); s.guided = {k: v for k, v in s.guided.items() if v[0] != a}
        s.see(); hole = np.flatnonzero(s.owner < 0)
        if len(hole): _fill(s.x, s.n, s.R, s.kind, s.F, s.owner, s.own_i, s.near, s.t, s.dt, np.full(P, 50.), s.cell, s.seed); s.see()

    def rough(s, k, km=900, oct=7, h=.25): return noise(s.x, s.seed * 1000 + int(s.t) * 7 + k, km, oct, h)

    def cut(s, p, path):
        """Parts a plate falls into along a path: label for every cell of it, sizes."""
        wall = np.zeros(s.N, bool); wall[path] = True; wall[s.near[path].ravel()] = True; v = np.where((s.owner == p) & ~wall, 0, -1).astype('i4'); lab, size = _label(v, s.near)
        keep = np.flatnonzero(size > 40); new = np.full(len(size) + 1, -1, 'i4'); new[keep] = np.arange(len(keep)); lab = new[lab]; return _grow(lab.astype('i4'), s.near, (s.owner == p), 400), len(keep)

    def way(s, prev, to):
        o = [to]
        while prev[o[-1]] >= 0: o.append(prev[o[-1]])
        return np.array(o[::-1])

    def rift(s, p, deep=False):
        """A plate tears: from a hot place three cracks run off at wide angles, along the weakest ground. Two of them (at times all three) become an ocean, the third stays a trough."""
        r = s.rng; mine = s.owner == p; cont = mine & (s.ground == 2); rim = np.zeros(s.N, bool); rim[s.E[s.E[:, 1] == p, 0]] = True; targets = np.flatnonzero(rim & mine); pool = np.flatnonzero((mine if deep else cont) & (s.g.distance(~(mine if deep else cont), 900) > (600 if deep else 500)))
        if len(pool) < 20 or len(targets) < 20: return False
        cost = np.where(s.ground == 2, s.map(FIRM) ** 1.2, .35 + .8 * np.sqrt(np.clip(s.t - s.map(BORN), 0, 150) / 100)) * np.exp(.6 * s.rough(1)); low = s.slab_low / max(s.slab_low.mean(), 1e-9); weight = np.exp(-.8 * (s.reach @ low / s.reach.sum(1))[s.big]) / cost; best = None; total = (cont if not deep else mine).sum()
        for t in range(5):
            j = r.choice(pool, p=weight[pool] / weight[pool].sum()); d, prev = _dijkstra(s.x, s.near, cost, j, mine); c = s.x[j]; e1 = np.cross(c, [0, 0, 1.] if abs(c[2]) < .9 else [1., 0, 0]); e1 /= np.linalg.norm(e1); e2 = np.cross(c, e1); az = np.arctan2(s.x[targets] @ e2, s.x[targets] @ e1); a0 = r.uniform(0, 2 * np.pi); arms = []
            for k in range(3):
                q = targets[np.cos(az - a0 - k * 2 * np.pi / 3) > .5]; q = q[d[q] < 1e17]
                if len(q): to = q[np.argmin(d[q])]; arms.append((d[to], s.way(prev, to)))
            for a in range(len(arms)):
                for b in range(a + 1, len(arms)):
                    path = np.concatenate([arms[a][1], arms[b][1]]); lab, m = s.cut(p, path)
                    if m < 2: continue
                    size = np.bincount(lab[(cont if not deep else mine) & (lab >= 0)], minlength=m) / total; f = np.sort(size)[-2]; score = f - .05 * (arms[a][0] + arms[b][0]) / 1e4 + r.uniform(0, .12)
                    if f > .1 and (best is None or score > best[0]): best = (score, arms, a, b)
        if best is None: return False
        _, arms, a, b = best; three = len(arms) == 3 and r.random() < .3; path = np.concatenate([arms[k][1] for k in range(len(arms)) if three or k in (a, b)]); lab, m = s.cut(p, path); size = np.bincount(lab[mine & (lab >= 0)], minlength=m); order = np.argsort(-size); dead = None
        if not three and len(arms) == 3: o = arms[3 - a - b][1]; dead = o[:int(r.uniform(400, 1700) / s.cell)]
        s.tear(p, path, r.uniform(130, 300)); made = []
        if dead is not None and not deep: s.tear(p, dead, r.uniform(70, 130), r.uniform(.5, .72))
        for k in order[1:]:
            if size[k] * s.g.area / 1e6 > .6: made.append(s.split(p, lab == k))
        s.note('torn' if not deep else 'sea floor torn', p, '->', made, f'{100 * best[0]:.0f}', 'three arms' if three else ''); return True

    def tear(s, p, path, wide, thin=.3):
        """Ground stretched along a path; how wide it is changes along the way, and one side more than the other."""
        d, k = _spread(s.x, s.near, path.astype('i8'), wide * 3.2, s.owner, False); w = wide * np.exp(.55 * s.rough(2, 1500, 3, .6)); u = np.clip(d / w, 0, 1); f = np.where(k >= 0, thin + (1 - thin) * u ** .75 * (1.75 - .75 * u), 1.)
        _change(s.at, s.kind, s.F, p, f.astype('f4'), ((k >= 0) & (d < w * 1.2)).astype('u1'), np.where((k >= 0) & (d < w), .6, 1.).astype('f4'), s.t)

    def sliver(s, p, q, kind):
        """A strip of plate p along its edge with q. 'arc': torn off behind a trench, it moves out over the diving plate and a sea opens behind it (Japan). 'lost': it goes with plate q (Madagascar, Socotra)."""
        r = s.rng; e = (s.E[:, 1] == p) & (s.E[:, 2] == q); 
        if kind == 'arc': e &= (s.role == 2)
        cells = s.E[e, 0]
        if len(cells) * s.cell < 1100: return False
        if kind == 'arc': c0 = r.choice(cells); long, wide = r.uniform(1300, 3800), r.uniform(190, 360)
        else:
            shore = np.flatnonzero((s.owner == p) & (s.ground == 2) & ((s.ground[s.near] == 1) & (s.owner[s.near] == p)).any(1) & (s.t - s.map(RIFT) < 80)); near = s.g.distance(np.isin(np.arange(s.N), cells), 1800)
            shore = shore[near[shore] < 1700]
            if len(shore) < 10: return False
            c0 = r.choice(shore); long, wide = r.uniform(500, 1900), r.uniform(150, 480); cells = shore
        x = s.x; c = x[c0]; l = cells[np.arccos(np.clip(x[cells] @ c, -1, 1)) * KM < long / 2]; 
        if len(l) < 5: return False
        m = s.owner == p; d, k = _spread(x, s.near, l.astype('i8'), 1900. if kind == 'lost' else 900., s.owner, True); along = np.arccos(np.clip(x[l] @ c, -1, 1)) * KM; bow = wide * np.sqrt(np.clip(1 - (along / (long / 2)) ** 2, .02, 1)); w = np.where(k >= 0, bow[k], 0) * np.exp(.35 * s.rough(3, 700, 6, .4)); inland = (k >= 0) & m & (d < w)
        if kind == 'lost':
            inland &= s.ground == 2; side = (k >= 0) & m & (s.ground != 2) & (d < np.maximum(near[l[k]], 0) + 200) & (along[k] < long * .5); piece = inland | side
            if inland.sum() * s.g.area < 6e4: return False
        else:
            tr = np.zeros(s.N, bool); tr[l] = True; piece = inland
        lab, size = _label(np.where(piece, 0, -1).astype('i4'), s.near)
        if not len(size) or size.max() * s.g.area < 1.2e5: return False
        piece = lab == np.argmax(size); ring = np.flatnonzero(piece & (~piece[s.near] & (s.owner[s.near] == p)).any(1)); 
        if len(ring) < 4: return False
        s.tear(p, ring, r.uniform(50, 110), .35)
        if kind == 'lost': s.give(p, q, piece); s.torn[p, q] = s.torn[q, p] = s.t; s.note('a strip of', p, 'goes with', q, f'{inland.sum() * s.g.area / 1e6:.2f} million km2'); return True
        a = s.split(p, piece); n = s.D[e][np.argmin(np.linalg.norm(x[s.E[e, 0]] - c, axis=1))]; v = r.uniform(28, 62); axis = np.cross(c, n); t = np.cross(n, c); pole = np.cos(.0) * axis + r.choice([-1, 1]) * r.uniform(0, 1.6) * c; rel = pole / max(np.linalg.norm(np.cross(pole, c)), .2) * v / KM
        s.over[a] = s.over[p]; s.over[:, a] = s.over[:, p]; s.over[a, p] = s.over[p, a] = 0; s.guided[a] = (p, s.R[p].T @ rel, s.t + r.uniform(9, 26)); s.note('a sea opens behind the arc of', p, f'over {q}, {long:.0f} km long'); return True

    def dive(s, p):
        """Old sea floor beside a continent gives way and begins to dive under it: a quiet coast becomes one with a trench."""
        r = s.rng; mine = s.owner == p; sea = mine & (s.ground == 1); old = s.t - s.map(BORN); coast = sea & (s.ground[s.near] == 2).any(1); pool = np.flatnonzero(coast & (old > 90)); rim = np.zeros(s.N, bool); rim[s.E[s.E[:, 1] == p, 0]] = True; targets = np.flatnonzero(rim & mine)
        if len(pool) * s.cell < 1500: return False
        cost = np.where(s.ground == 2, 60., np.where(coast, .12, .6 + np.sqrt(np.clip(old, 0, 150) / 80))) * np.exp(.3 * s.rough(4)); j = pool[np.argmax(old[pool] + 25 * r.gumbel(size=len(pool)))]; d, prev = _dijkstra(s.x, s.near, cost, j, mine); c = s.x[j]; best = None; q = targets[d[targets] < 1e17]
        pieces = []
        if len(q) > 10:
            v = s.x[q] - (s.x[q] @ c)[:, None] * c; v /= np.linalg.norm(v, axis=1, keepdims=True) + 1e-9; a = np.argmin(d[q]); b = np.where(v @ v[a] < -.2)[0]
            if len(b): lab, m = s.cut(p, np.concatenate([s.way(prev, q[a]), s.way(prev, q[b[np.argmin(d[q][b])]])])); pieces = [lab == k for k in range(m)]
        want = r.uniform(12, 40) * 1e6 / s.g.area; f = np.sort(d[sea]); pieces.append(sea & (d < f[min(int(want), int(len(f) * .6))]))              # no edge near enough: a piece of floor breaks off on its own
        for z in pieces:
            f = (s.ground[z] == 2).mean(); size = z.sum() * s.g.area / 1e6
            if f < .04 and 6 < size and size < .85 * s.area_of(p):
                a = s.split(p, z); s.over[p, a] = 1; s.over[a, p] = -1; s.torn[p, a] = s.torn[a, p] = NEVER; E = _edges(s.x, s.owner, s.near, s.w)[0]; e = E[(E[:, 1] == p) & (E[:, 2] == a), 0]; np.add.at(s.slab_up, s.mid[e[s.ground[e] == 2]], 250 * s.cell * .72); s.note('sea floor begins to dive under', p, f': plate {a}, {size:.0f} million km2'); return True
        return False

    def events(s):
        r, every = s.rng, 4.; s.forces(); E, V, role = s.E, s.V, s.role
        # plates that have fallen apart, and crumbs
        for p in list(s.live):
            m = s.owner == p
            if not m.any(): s.kind[p] = 0; s.live.remove(p); s.guided.pop(p, None); s.guided = {k: v for k, v in s.guided.items() if v[0] != p and k != p}; continue
            lab, size = _label(np.where(m, 0, -1).astype('i4'), s.near); size = size * s.g.area / 1e6
            for k in np.argsort(-size)[1:]:
                z = lab == k
                if size[k] > 1.5: a = s.split(p, z); s.note('fell apart', p, a, f'{size[k]:.1f}')
                elif size[k] > .012:
                    o = s.owner[s.near[z]].ravel(); o = o[(o != p) & (o >= 0)]
                    if len(o): s.give(p, np.bincount(o).argmax(), z)
        s.forces(); E, V, role = s.E, s.V, s.role
        for p in list(s.live):
            if len(s.live) > 4 and s.area_of(p) < .5 and p not in s.guided and s.t - s.born[p] > 8:
                e = E[E[:, 1] == p]
                if len(e): b = np.bincount(e[:, 2], minlength=P); b[[k for k in range(P) if k not in s.live]] = 0; b = b.argmax(); s.note('crumb', p, '->', b); s.give(p, b) if b in s.live and b != p else None; s.forces(); E, V, role = s.E, s.V, s.role
        for a, (parent, _, until) in list(s.guided.items()):
            if s.t > until and parent in s.live and a in s.live: s.note('arc', a, 'stays with', parent); s.give(a, parent)
            elif parent not in s.live: s.guided.pop(a, None)
        # continents that meet
        s.forces(); E, V, role = s.E, s.V, s.role; lab, size = _label(np.where(s.ground == 2, s.owner, -1).astype('i4'), s.near); size = size * s.g.area / 1e6; done = set()
        for p in list(s.live):
            for q in list(s.live):
                if p == q or p in done or q in done: continue
                e = (E[:, 1] == p) & (E[:, 2] == q); hit = e & (s.kp == 2) & (s.kq == 2)
                if hit.sum() * s.cell < 200 or p in s.guided or q in s.guided: continue
                own = np.bincount(lab[E[hit, 0]], minlength=len(size)); k = own.argmax(); others = lab[s.near[E[hit, 0]]][s.owner[s.near[E[hit, 0]]] == q]; others = others[others >= 0]; a = size[k]; b = size[np.bincount(others, minlength=len(size)).argmax()] if len(others) else 0
                if V[hit, 0].mean() < -4 or s.t - s.torn[p, q] < 45: continue
                if a < min(3.2, .5 * b) and a < .3 * s.area_of(p): s.note('land joins', q, 'from', p, f'{a:.2f}'); s.give(p, q, lab == k); done |= {p, q}; s.forces(); E, V, role = s.E, s.V, s.role; lab, size = _label(np.where(s.ground == 2, s.owner, -1).astype('i4'), s.near); size = size * s.g.area / 1e6; break
                used = (s.touch[p, q] + s.touch[q, p]) / (hit.sum() * s.cell * .72); slow = V[hit, 0].mean() < 9
                if a >= b and (used > 750 or (slow and used > 120)): s.note('continents grow together', p, q, f'{used:.0f} km folded'); s.touch[p, q] = s.touch[q, p] = 0; s.give(q, p); done |= {p, q}; s.forces(); E, V, role = s.E, s.V, s.role; lab, size = _label(np.where(s.ground == 2, s.owner, -1).astype('i4'), s.near); size = size * s.g.area / 1e6; break
        # tearing: the larger a continent, the more heat gathers below it
        for p in list(s.live):
            if len(s.live) > P - 12 or p in s.guided: continue
            a = ((s.owner == p) & (s.ground == 2)).sum() * s.g.area / 1e6; whole = s.area_of(p)
            if s.t > 12 and s.t - s.born[p] > 16 and r.random() < every / 60 * min((a / 85) ** 2.2, 3): s.rift(p)
            elif whole - a > 45 and r.random() < every / 110 * ((whole - a) / 80) ** 1.5: s.rift(p, True)
        s.forces(); E, V, role = s.E, s.V, s.role
        need = np.clip(2 - 2 * np.isin(role, (1, 2)).sum() * s.cell * .77 / 2 / TRENCH, 0, 2)                                  # the Earth has to lose its heat: with few trenches new ones come easily, with many hardly
        # strips behind trenches, strips lost to the other side, coasts that give way
        for p in list(s.live):
            for q in list(s.live):
                if p == q or p in s.guided or q in s.guided or p not in s.live or q not in s.live: continue
                e = (E[:, 1] == p) & (E[:, 2] == q); l = e.sum() * s.cell * .72
                if l < 1000: continue
                up = e & (role == 2) & (V[:, 0] > 18); old = (s.t - s.map(BORN))[s.near[E[up, 0]]]; 
                if up.sum() * s.cell > 1200 and len(s.guided) < 6 and r.random() < every / 150 * up.sum() * s.cell * .72 / 5000 * (1.3 if len(old) and np.median(old) > 50 else .6): s.sliver(p, q, 'arc'); s.forces(); E, V, role = s.E, s.V, s.role; continue
                if 8 < s.t - s.torn[p, q] < 75 and (role[e] == 4).mean() > .4 and r.random() < every / 90 * l / 6000: s.sliver(p, q, 'lost'); s.forces(); E, V, role = s.E, s.V, s.role
            if p in s.live and p not in s.guided:
                # old floor beside young along a quiet edge: the old one sinks (Stern 2004)
                for q in list(s.live):
                    e = (E[:, 1] == p) & (E[:, 2] == q) & (s.kp == 1) & (s.kq == 1)
                    if q in s.guided or e.sum() * s.cell * .72 < 1500 or np.abs(V[e, 0]).mean() > 12 or np.isin(role[e], (1, 2)).mean() > .3: continue
                    a = s.t - s.map(BORN); mine = np.median(a[E[e, 0]]); z = s.near[E[e, 0]]; other = np.median(a[z[s.owner[z] == q]]) if (s.owner[z] == q).any() else 0
                    if mine - other > 30 and mine > 55 and r.random() < every / 40 * need: s.over[p, q] = -1; s.over[q, p] = 1; s.torn[p, q] = s.torn[q, p] = NEVER; np.add.at(s.slab_up, s.mid[E[e, 0]], 250 * s.cell * .72); s.note('old floor of', p, 'begins to sink under', q)
                old = (s.owner == p) & (s.ground == 1) & (s.ground[s.near] == 2).any(1); l = np.exp((np.minimum(s.t - s.map(BORN)[old], 190) - 115) / 22).sum() * s.cell
                if r.random() < every / 90 * l / 6000 * need and s.dive(p): s.forces(); E, V, role = s.E, s.V, s.role

    def run(s, until):
        while s.t < until - 1e-6: s.step()
        return s
