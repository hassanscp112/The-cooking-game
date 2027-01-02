"""Helper of s6_rivers: where water runs on a given ground. Everything here is plain arrays and numba.

ways()     every land cell gets the neighbour it drains to. Water leaves a hollow over the lowest pass, straight from its deepest point
           (least cost paths, Metz and others 2011: they follow real rivers better than filling the hollow up).
gather()   adds up what comes from above, in the order of ways().
"""
import heapq
import numpy as np
from numba import njit, prange

DY = np.array([-1, -1, -1, 0, 0, 1, 1, 1]); DX = np.array([-1, 0, 1, -1, 1, -1, 0, 1])


@njit(cache=True, nogil=True)
def steps_of(ns, ew):
    """Distance in m to the 8 neighbours for every row. ns in m, ew in m by row."""
    d = np.empty((len(ew), 8))
    for r in range(len(ew)):
        for k in range(8): d[r, k] = np.hypot(DY[k] * ns, DX[k] * ew[r])
    return d


SPOT = np.zeros(64, np.int64)                                            # which bit of 64 is set: a table for the lowest one (de Bruijn)
for _i in range(64): SPOT[((0x03f79d71b4cb0a89 << _i) & 0xffffffffffffffff) >> 58] = _i
LEAST = 2e4                                                              # km2: closed basins smaller than this don't count
BINS = 64 ** 3; FINE = 25.                                               # the queue of ways() sorts heights in bins of 4 cm, from -1000 m to 9485 m


@njit(cache=True, nogil=True)
def _first(x):
    return SPOT[((x & (~x + np.uint64(1))) * np.uint64(0x03f79d71b4cb0a89)) >> np.uint64(58)]


@njit(cache=True, nogil=True)
def _push(c, z, head, tail, after, b0, b1, b2):
    b = min(max(int((z + 1000.) * FINE), 0), BINS - 1); after[c] = -1; one = np.uint64(1)
    if head[b] < 0:
        head[b] = c; b0[b >> 6] |= one << np.uint64(b & 63); b1[b >> 12] |= one << np.uint64(b >> 6 & 63); b2[0] |= one << np.uint64(b >> 12)
    else: after[tail[b]] = c
    tail[b] = c


@njit(cache=True, nogil=True)
def _pop(head, after, b0, b1, b2):
    i = _first(b2[0]); j = i << 6 | _first(b1[i]); b = j << 6 | _first(b0[j]); c = head[b]; head[b] = after[c]; one = np.uint64(1)
    if head[b] < 0:
        b0[j] &= ~(one << np.uint64(b & 63))
        if b0[j] == 0:
            b1[i] &= ~(one << np.uint64(j & 63))
            if b1[i] == 0: b2[0] &= ~(one << np.uint64(i))
    return c


@njit(cache=True, nogil=True)
def ways(z, sink, far, uneven=0.):
    """z ground (flat array h*w), sink 1 where water ends (sea, lakes without a way out), far from steps_of.
    down: cell it drains to (-1 at sinks), level: how high water has to stand here to get away, order: from the sinks upward."""
    h, n = len(far), len(z); w = n // h
    down = np.full(n, -1, np.int32); level = np.full(n, np.inf, np.float32); order = np.empty(n, np.int32); rank = np.full(n, 2 ** 31 - 1, np.int32); seen = np.zeros(n, np.uint8); m = 0; left = 0
    head = np.full(BINS, -1, np.int32); tail = np.empty(BINS, np.int32); after = np.empty(n, np.int32); b0 = np.zeros(4096, np.uint64); b1 = np.zeros(64, np.uint64); b2 = np.zeros(1, np.uint64)
    for c in range(n):
        if sink[c]:
            seen[c] = 1; level[c] = z[c]; r, x = c // w, c % w; edge = False
            for k in range(8):
                rr = r + DY[k]
                if 0 <= rr < h and not sink[rr * w + (x + DX[k]) % w]: edge = True; break
            if edge: _push(c, z[c], head, tail, after, b0, b1, b2); left += 1
    while left > 0:
        c = _pop(head, after, b0, b1, b2); left -= 1; order[m] = c; rank[c] = m; m += 1; r, x = c // w, c % w
        for k in range(8):
            rr = r + DY[k]
            if rr < 0 or rr >= h: continue
            q = rr * w + (x + DX[k]) % w
            if seen[q]: continue
            seen[q] = 1; down[q] = c; level[q] = max(z[q], level[c]); _push(q, z[q], head, tail, after, b0, b1, b2); left += 1
    # outside of hollows water takes the steepest way, not the first one found
    for i in range(m):
        c = order[i]
        if sink[c] or level[c] > z[c]: continue
        r, x = c // w, c % w; best, to = 0., down[c]
        for k in range(8):
            rr = r + DY[k]
            if rr < 0 or rr >= h: continue
            q = rr * w + (x + DX[k]) % w
            if rank[q] < i:
                u = (c * 8 + k) * 2654435761 & 0xffffffff; u = (u ^ u >> 15) * 2246822519 & 0xffffffff; u = (u ^ u >> 13) & 0xffff      # ground is never even: without a little chance all valleys run straight and in parallel
                s = (z[c] - level[q]) / far[r, k] * (1 + uneven * (u / 32768. - 1))
                if s > best: best, to = s, q
        down[c] = to
    return down, level, order[:m]


@njit(cache=True, nogil=True)
def gather(own, down, order):
    """What passes every cell when every cell adds its own."""
    a = own.astype(np.float64).copy()
    for i in range(len(order) - 1, -1, -1):
        c = order[i]
        if down[c] >= 0: a[down[c]] += a[c]
    return a


@njit(cache=True, nogil=True)
def gather_dry(own, loss, down, order):
    """The same for water that gets lost on its way: loss is what the sun can take from every cell (m3/s)."""
    a = own.astype(np.float64).copy()
    for i in range(len(order) - 1, -1, -1):
        c = order[i]; a[c] = max(a[c] - loss[c], 0.)
        if down[c] >= 0: a[down[c]] += a[c]
    return a


@njit(cache=True, nogil=True)
def marshes(z, level, sink, hh, high=6., deep=3.):
    """Share of every cell that stands under water: all of it in lakes, and where a river runs through land as flat as itself (the Sudd, the Pantanal) as much as lies no more than `high` m over it."""
    n = len(z); w = n // hh; out = np.zeros(n, np.float32)
    for c in range(n):
        if sink[c]: continue
        if level[c] > z[c] + deep: out[c] = 1.; continue
        r, x = c // w, c % w; k = 0
        for j in range(8):
            rr = r + DY[j]
            if 0 <= rr < hh: k += z[rr * w + (x + DX[j]) % w] < z[c] + high
        out[c] = max(k - 3, 0) / 5.
    return out


@njit(cache=True, nogil=True)
def roots(down, order):
    """The cell where the water of every cell ends."""
    e = np.full(len(down), -1, np.int32)
    for c in order: e[c] = c if down[c] < 0 else e[down[c]]
    return e


@njit(cache=True, nogil=True)
def hollows(z, level, down, order, far, area, dry, q, cut, wide, least, deep=1.):
    """Looks at every hollow (ground that would stand under water before it can run out) and decides whether water gets out of it.
    dry: m3/s a cell loses when it is open water instead of land. q: water passing. cut: km of dam a river has cut through, for the root of 1 m3/s.
    wide: km2 that drain through a cell, least: smaller hollows than this (km2) don't count, sand and floods level them or run through them.
    Gives the deepest cell of every hollow that has no way out, and how much water it can take (m3/s) before it runs over."""
    h, n = len(far), len(z); w = n // h; mark = np.full(n, -1, np.int32); pits = [np.int64(0)]; room = [0.]; pits.pop(); room.pop(); stack = np.empty(n, np.int32)
    for i in range(len(order)):
        c0 = order[i]
        if mark[c0] >= 0 or level[c0] <= z[c0] + deep: continue
        # all cells of this lake at its brim
        top = level[c0]; m = 1; stack[0] = c0; mark[c0] = c0; loss = 0.; low = c0; run = 0.
        while m > 0:
            m -= 1; c = stack[m]; loss += dry[c]
            if z[c] < z[low]: low = c
            r, x = c // w, c % w
            for k in range(8):
                rr = r + DY[k]
                if rr < 0 or rr >= h: continue
                p = rr * w + (x + DX[k]) % w
                if mark[p] < 0 and level[p] == top and level[p] > z[p]: mark[p] = c0; stack[m] = p; m += 1
        # its way out: along `down` from the deepest point to the first ground lower than that
        c = low; far_out = 0.; run = q[low]; size = wide[low]
        while down[c] >= 0 and (z[c] >= z[low] or c == low):
            p = down[c]; r = c // w; dr, dx = p // w - r, (p % w - c % w + 1) % w - 1
            for k in range(8):
                if DY[k] == dr and DX[k] == dx: far_out += far[r, k]; break
            if mark[c] == c0: run = max(run, q[c]); size = max(size, wide[c])
            c = p
        if size >= least and run - loss <= 0 and far_out / 1000 > cut * np.sqrt(max(run, 0)): pits.append(np.int64(low)); room.append(loss)
    return pits, room


@njit(cache=True, nogil=True)
def runs_over(pits, q, room, free, root):
    """Which closed hollows get more than they can take, counting what runs over into them from others. free: where water would go if nothing were closed, root: the end of every cell's water now."""
    n = len(pits); to = np.full(n, -1, np.int64); num = {np.int64(-1): np.int64(-1)}
    for i in range(n): num[pits[i]] = i
    for i in range(n):
        c = pits[i]; k = 0
        while c >= 0 and root[c] == pits[i] and k < 100000: c = free[c]; k += 1
        if c >= 0 and root[c] >= 0: to[i] = num.get(np.int64(root[c]), np.int64(-1))
    gets = np.array([q[p] for p in pits]); over = np.zeros(n, np.bool_); first = gets.copy()
    for t in range(200):
        more = first.copy(); change = False
        for i in range(n):
            if over[i] and to[i] >= 0: more[to[i]] += gets[i]
        for i in range(n):
            if not over[i] and more[i] > room[pits[i]]: over[i] = True; change = True
        gets = np.minimum(more, 1e7)
        if not change and t > 2: break
    return over


def settle(z, sea, own, dry, area, far, cut, rounds=14, known=None, uneven=0., quick=False, least=LEAST):
    """ways() again and again, with an end for water in every hollow that the sun can empty faster than rivers fill it.
    A hollow that gets more than it can take after all runs over and is opened again, for good.
    quick: looks once, and only tells in `room` which hollows to close and open the next time."""
    sink, room, open_ = sea.copy(), np.zeros(len(z)), np.zeros(len(z), bool); free = None if quick else ways(z, sea, far, uneven)[0]
    if known is not None: sink[known > 0] = 1; room[:] = known
    i = 0
    while True:
        down, level, order = ways(z, sink, far, uneven); q = gather(own, down, order); ends = np.nonzero(sink > sea)[0]; wide = gather(area, down, order)
        if quick: over = ends[q[ends] > room[ends]]
        elif len(ends): over = ends[runs_over(ends, q, room, free, roots(down, order))]
        else: over = ends
        if i >= rounds + 3: break                                    # those that still run over stay closed this time
        open_[over] = True; room[over] = 0
        if quick:
            pits, most = hollows(z, level, down, order, far, area, dry, q, cut, wide, least)
            if len(pits): room[np.array(pits, np.int64)] = np.maximum(most, 1e-9)
            break
        sink[over] = 0
        if i >= rounds:                                              # from now on hollows are only opened, so that it ends
            if len(over): i += 1; continue
            break
        pits, most = hollows(z, level, down, order, far, area, dry, q, cut, wide, least); pits = np.array(pits, np.int64); most = np.array(most); k = ~open_[pits] if len(pits) else np.zeros(0, bool); new = pits[k]; i += 1
        if not len(over) and not len(new): break
        sink[new] = 1; room[new] = most[k]
    return down, level, order, q, sink, room


@njit(cache=True, nogil=True)
def dry_up(z, level, sink, q, loss, hh, fill=30., deep=3., few=40):
    """Small hollows in dry lands that count as open (see `least` in settle) but get less water than the sun takes: no lake stands in them. Floods and sand fill them: small ones (fewer than `few` cells) to the brim, others by `fill` m at most.
    loss: m3/s a cell of open water loses. Writes into z and level."""
    n = len(z); w = n // hh; seen = np.zeros(n, np.uint8); cells = np.empty(n, np.int32)
    for s in range(n):
        if seen[s] or sink[s] or level[s] <= z[s] + deep: continue
        m = 1; i = 0; cells[0] = s; seen[s] = 1; top = level[s]; gone = 0.; gets = 0.
        while i < m:
            c = cells[i]; i += 1; gone += loss[c]; gets = max(gets, q[c]); r, x = c // w, c % w
            for k in range(8):
                rr = r + DY[k]
                if rr < 0 or rr >= hh: continue
                o = rr * w + (x + DX[k]) % w
                if not seen[o] and not sink[o] and level[o] == top and level[o] > z[o]: seen[o] = 1; cells[m] = o; m += 1
        if gets >= gone: continue
        for i in range(m): c = cells[i]; z[c] = top if m < few else min(top, z[c] + fill); level[c] = z[c]


@njit(cache=True, nogil=True)
def closed_lakes(z, pits, q, loss, flat, hh, area, catch, root, least=LEAST / 2, wide=.012, high=15.):
    """Fills every closed basin from its bottom until the sun takes as much as the rivers bring. q: m3/s that arrive at the pit, loss: m3/s a cell of open water loses, area: km2 of a cell,
    catch: km2 that drain to it, root: the pit every cell drains to; hollows with less than `least` are nothing special. Gives the height of the water (-1e9 where there is none) and marks the dry flats around it: ground no more than
    `high` m above the bottom that is under water in wetter times, with `flat` times as much water, or that old lakes have left (`wide`: share of the catchment)."""
    n = len(z); w = n // hh; stand = np.full(n, -1e9, np.float32); pan = np.zeros(n, np.uint8); seen = np.zeros(n, np.int32); cells = np.empty(n, np.int32)
    for t in range(len(pits)):
        p = pits[t]
        if catch[p] < least: continue
        pr, px = p // w, p % w; ew = max(np.cos(np.pi / 2 - (pr + .5) / hh * np.pi), .1) if w == 2 * hh else 1.; s1, s2, s3 = p * .7 % 6.283, p * 1.3 % 6.283, p * 2.1 % 6.283      # on a dead flat floor the lake grows round its deepest spot with a wavy shore, not row by row
        heap = [(z[p], 0., np.int32(p))]; seen[p] = t + 1; m = 0; a = 0.; size = 0.; lev = z[p]; brim = lev; lake = -1
        while heap:
            h, _, c = heapq.heappop(heap)
            if h < lev - .01 and root[c] != p: break                 # over the pass
            if lake < 0: brim = lev
            lev = max(lev, h)
            if lake < 0 and a + loss[c] > q[p]: lake = m             # the lake of today holds the cells before this one
            a += loss[c]; size += area[c]
            if lake >= 0 and m > 0 and ((a > q[p] * flat and size > wide * catch[p]) or h > z[p] + high): break
            cells[m] = c; m += 1; r, x = c // w, c % w
            for k in range(8):
                rr = r + DY[k]
                if rr < 0 or rr >= hh: continue
                o = np.int32(rr * w + (x + DX[k]) % w)
                if seen[o] != t + 1:
                    seen[o] = t + 1; dy = float(rr - pr); dx = (((x + DX[k]) % w - px + w // 2) % w - w // 2) * ew; turn = np.arctan2(dy, dx)
                    heapq.heappush(heap, (z[o], np.sqrt(dy * dy + dx * dx) * (1 + .28 * np.sin(2 * turn + s1) + .18 * np.sin(3 * turn + s2) + .1 * np.sin(5 * turn + s3)), o))
        if lake < 0: lake = m; brim = lev
        top = brim + .5 if lake > 0 else -1e9
        for i in range(m):
            c = cells[i]; pan[c] = 1
            if i < lake: stand[c] = top
    return stand, pan


def no_plus(m, worth, switch, rounds=6):
    """Nothing on our maps may look like a plus: wherever a cell and its four sides are on in `m` and all four corners are off, the corner with the greatest `worth` is switched on too.
    switch(corner, middle) writes that into whatever else belongs to it. Changes m."""
    h, w = m.shape; side = lambda a, x: np.roll(a, x, 1); n = 0
    for _ in range(rounds):
        p = np.zeros((h + 2, w), bool); p[1:-1] = m; on = p[1:-1] & p[:-2] & p[2:] & side(m, 1) & side(m, -1); off = ~(side(p, 1)[:-2] | side(p, -1)[:-2] | side(p, 1)[2:] | side(p, -1)[2:]); y, x = np.nonzero(on & off)
        if not len(y): break
        for r, c in zip(y, x):
            if r in (0, h - 1): continue
            k = max(((r + a, (c + b) % w) for a in (-1, 1) for b in (-1, 1)), key=lambda q: worth[q]); m[k] = True; switch(k, (r, c)); n += 1
    return n


@njit(cache=True, nogil=True)
def no_crossing(down, q, h, least):
    """Three rivers that meet in one cell, straight from three sides, and leave by the fourth, would draw a plus, and so would four. The smallest of the side ones joins one cell further down instead.
    Changes down and takes its water out of q of the cell it no longer touches. least: m3/s from which a river is drawn at all."""
    n = len(down); w = n // h; much = np.zeros((n, 4), np.float32); who = np.full((n, 4), -1, np.int32); mended = 0
    def side(a, b):                                                       # 0 north, 1 east, 2 south, 3 west of a lies b, -1 on a slant
        dr = b // w - a // w; dc = (b % w - a % w + w // 2) % w - w // 2
        if dr == 0 and abs(dc) == 1: return 1 if dc == 1 else 3
        return (0 if dr == -1 else 2) if dc == 0 and abs(dr) == 1 else -1
    for c in range(n):
        if down[c] >= 0 and q[c] >= least:
            k = side(down[c], c)
            if k >= 0: much[down[c], k] = q[c]; who[down[c], k] = c
    for c in range(n):
        if who[c, 0] >= 0 and who[c, 1] >= 0 and who[c, 2] >= 0 and who[c, 3] >= 0:      # from all four sides: the smallest joins its bigger neighbour before
            k = 0
            for i in range(1, 4): k = i if much[c, i] < much[c, k] else k
            j = (k + 1) % 4 if much[c, (k + 1) % 4] > much[c, (k + 3) % 4] else (k + 3) % 4; down[who[c, k]] = who[c, j]; q[who[c, j]] += much[c, k]; mended += 1; continue
        d = down[c]
        if d < 0: continue
        o = side(c, d)
        if o < 0 or who[c, (o + 1) % 4] < 0 or who[c, (o + 2) % 4] < 0 or who[c, (o + 3) % 4] < 0: continue
        k = (o + 1) % 4 if much[c, (o + 1) % 4] < much[c, (o + 3) % 4] else (o + 3) % 4; down[who[c, k]] = d; q[c] -= much[c, k]; mended += 1
    return mended


@njit(cache=True, nogil=True)
def run_down(z, level, lake, wet, down, order):
    """The last word about the ground: no river climbs. Where ice, mud or the edge of a lake left a bar across a river, it has cut a gorge through it. level: the water's height in lakes (lake 1 or 2).
    order from from_ends(). Changes z, gives how many cells were lowered."""
    n = 0
    for i in range(len(order) - 1, -1, -1):
        c = order[i]; d = down[c]
        if d < 0 or wet[c] or wet[d] or lake[d] == 1 or lake[d] == 2: continue
        top = max(z[c], level[c]) if lake[c] == 1 or lake[c] == 2 else z[c]
        if z[d] > top: z[d] = max(top, min(z[d], .1)); n += 1
    return n


@njit(cache=True, nogil=True)
def open_rings(down, z):
    """Where two boxes of land were pasted together, a few cells at the seam can drain into each other. Every such ring ends in its lowest cell instead. Writes into down."""
    n = len(down); state = np.zeros(n, np.int32); rings = 0
    for s in range(n):
        if state[s]: continue
        c = s; t = s + 1
        while c >= 0 and state[c] == 0: state[c] = t; c = down[c]
        if c >= 0 and state[c] == t:
            low = c; x = down[c]
            while x != c:
                if z[x] < z[low]: low = x
                x = down[x]
            down[low] = -1; rings += 1
    return rings


@njit(cache=True, nogil=True)
def through_bays(down, wet, open_, hh):
    """Long narrow bays (drowned valleys) are the end of a river to the sea, but on bigger cells they count as land. This lets the water in them go on to the open sea, the shortest way through the bay.
    wet: fine cells of the sea, open_: those that lie in big cells of the sea. Writes into down."""
    n = len(down); w = n // hh; line = np.empty(n, np.int32); m = 0; seen = np.zeros(n, np.uint8)
    for c in range(n):
        if wet[c] and open_[c]: line[m] = c; m += 1; seen[c] = 1
    i = 0
    while i < m:
        c = line[i]; i += 1; r, x = c // w, c % w
        for k in range(8):
            rr = r + DY[k]
            if rr < 0 or rr >= hh: continue
            o = rr * w + (x + DX[k]) % w
            if wet[o] and not seen[o]: seen[o] = 1; down[o] = c; line[m] = o; m += 1


@njit(cache=True, nogil=True)
def coarser(down, q, sea, hh, k):
    """The same net on cells k times bigger. Every big cell speaks for the biggest river in it, and drains to the big cell whose biggest river that one joins first (Eilander and others 2021).
    Gives down and the flow. sea: 1 for big cells that are sea; rivers end there."""
    n = len(down); w = n // hh; H, W = hh // k, w // k; mouth = np.full(H * W, -1, np.int64); best = np.full(H * W, -1., np.float32); to = np.full(H * W, -1, np.int32); flow = np.zeros(H * W, np.float32)
    for c in range(n):
        b = (c // w) // k * W + (c % w) // k
        if q[c] > best[b]: best[b] = q[c]; mouth[b] = c
    for b in range(H * W):
        if sea[b] or mouth[b] < 0: continue
        c = mouth[b]; flow[b] = q[c]
        while True:
            c = down[c]
            if c < 0: break
            o = (c // w) // k * W + (c % w) // k
            if o != b and (mouth[o] == c or sea[o]): to[b] = o; break
    return to, flow


@njit(cache=True, nogil=True)
def from_ends(down):
    """All cells of a net, every one after the cell it drains to."""
    n = len(down); many = np.zeros(n, np.int32); order = np.empty(n, np.int32); m = 0
    for c in range(n):
        if down[c] >= 0: many[down[c]] += 1
    for c in range(n):
        if many[c] == 0: order[m] = c; m += 1
    i = 0
    while i < m:
        p = down[order[i]]; i += 1
        if p >= 0:
            many[p] -= 1
            if many[p] == 0: order[m] = p; m += 1
    assert m == n                                                        # else water runs in a ring
    return order[::-1]
