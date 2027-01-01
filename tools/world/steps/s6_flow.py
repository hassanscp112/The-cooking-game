"""Helper of s6_rivers: where water runs on a given ground. Everything here is plain arrays and numba.

ways()     every land cell gets the neighbour it drains to. Water leaves a hollow over the lowest pass, straight from its deepest point
           (least cost paths, Metz and others 2011: they follow real rivers better than filling the hollow up).
gather()   adds up what comes from above, in the order of ways().
"""
import heapq
import numpy as np
from numba import njit, prange

DY = np.array([-1, -1, -1, 0, 0, 1, 1, 1]); DX = np.array([-1, 0, 1, -1, 1, -1, 0, 1])


@njit(cache=True)
def steps_of(ns, ew):
    """Distance in m to the 8 neighbours for every row. ns in m, ew in m by row."""
    d = np.empty((len(ew), 8))
    for r in range(len(ew)):
        for k in range(8): d[r, k] = np.hypot(DY[k] * ns, DX[k] * ew[r])
    return d


@njit(cache=True)
def ways(z, sink, far, uneven=0.):
    """z ground (flat array h*w), sink 1 where water ends (sea, lakes without a way out), far from steps_of.
    down: cell it drains to (-1 at sinks), level: how high water has to stand here to get away, order: from the sinks upward."""
    h, n = len(far), len(z); w = n // h
    down = np.full(n, -1, np.int32); level = np.full(n, np.inf, np.float32); order = np.empty(n, np.int32); rank = np.full(n, 2 ** 31 - 1, np.int32); seen = np.zeros(n, np.uint8); m = 0
    heap = [(np.float32(0), np.int32(0), np.int32(0))]; heap.pop(); tick = 0
    for c in range(n):
        if sink[c]:
            seen[c] = 1; level[c] = z[c]; r, x = c // w, c % w; edge = False
            for k in range(8):
                rr = r + DY[k]
                if 0 <= rr < h and not sink[rr * w + (x + DX[k]) % w]: edge = True; break
            if edge: heap.append((z[c], np.int32(tick), np.int32(c))); tick += 1
    heapq.heapify(heap)
    while heap:
        _, _, c = heapq.heappop(heap); order[m] = c; rank[c] = m; m += 1; r, x = c // w, c % w
        for k in range(8):
            rr = r + DY[k]
            if rr < 0 or rr >= h: continue
            q = rr * w + (x + DX[k]) % w
            if seen[q]: continue
            seen[q] = 1; down[q] = c; level[q] = max(z[q], level[c]); heapq.heappush(heap, (z[q], np.int32(tick), np.int32(q))); tick += 1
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


@njit(cache=True)
def gather(own, down, order):
    """What passes every cell when every cell adds its own."""
    a = own.astype(np.float64).copy()
    for i in range(len(order) - 1, -1, -1):
        c = order[i]
        if down[c] >= 0: a[down[c]] += a[c]
    return a


@njit(cache=True)
def gather_dry(own, loss, down, order):
    """The same for water that gets lost on its way: loss is what the sun can take from every cell (m3/s)."""
    a = own.astype(np.float64).copy()
    for i in range(len(order) - 1, -1, -1):
        c = order[i]; a[c] = max(a[c] - loss[c], 0.)
        if down[c] >= 0: a[down[c]] += a[c]
    return a


@njit(cache=True)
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


@njit(cache=True)
def roots(down, order):
    """The cell where the water of every cell ends."""
    e = np.full(len(down), -1, np.int32)
    for c in order: e[c] = c if down[c] < 0 else e[down[c]]
    return e


@njit(cache=True)
def hollows(z, level, down, order, far, area, dry, q, cut, deep=1.):
    """Looks at every hollow (ground that would stand under water before it can run out) and decides whether water gets out of it.
    dry: m3/s a cell loses when it is open water instead of land. q: water passing. cut: km of dam a river has cut through, for the root of 1 m3/s.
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
        c = low; far_out = 0.; run = q[low]
        while down[c] >= 0 and (z[c] >= z[low] or c == low):
            p = down[c]; r = c // w; dr, dx = p // w - r, (p % w - c % w + 1) % w - 1
            for k in range(8):
                if DY[k] == dr and DX[k] == dx: far_out += far[r, k]; break
            if mark[c] == c0: run = max(run, q[c])
            c = p
        if run - loss <= 0 and far_out / 1000 > cut * np.sqrt(max(run, 0)): pits.append(np.int64(low)); room.append(loss)
    return pits, room


def settle(z, sea, own, dry, area, far, cut, rounds=14, known=None, uneven=0.):
    """ways() again and again, with an end for water in every hollow that the sun can empty faster than rivers fill it.
    A hollow that gets more than it can take after all runs over and is opened again, for good."""
    sink, room, open_ = sea.copy(), np.zeros(len(z)), np.zeros(len(z), bool)
    if known is not None: sink[known > 0] = 1; room[:] = known
    for i in range(rounds):
        down, level, order = ways(z, sink, far, uneven); q = gather(own, down, order)
        over = (sink > sea) & (q > room); open_ |= over; sink[over] = 0; room[over] = 0
        pits, most = hollows(z, level, down, order, far, area, dry, q, cut); pits = np.array(pits, np.int64); most = np.array(most); k = ~open_[pits] if len(pits) else np.zeros(0, bool); new = pits[k]
        if not over.any() and not len(new): break
        sink[new] = 1; room[new] = most[k]
    return down, level, order, q, sink, room
