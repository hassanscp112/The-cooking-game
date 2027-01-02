"""Rivers that meet crosswise: two side rivers that come in from left and right at the same spot draw a plus or an X on the map, and nothing on our maps may look like that.
    from no_river_cross import part
    part(down, q, shut, z, h)        the smaller side river leaves its bed a few cells before the meeting and runs slantwise to a spot further down, as side rivers do in nature. Changes down and q, gives (mended, left)
    wide(m, worth, switch)           the same for islands, bays and lakes that look like a plus with arms two or three cells wide; flow.no_plus knows arms of one cell only
flow.no_crossing moves such a river by one cell only and knows no slanting ones, so the cross stays to be seen; this one looks at arms of `s` cells. Call it on the fine ground after no_crossing and before the water is gathered
again and the ground is cut down along the rivers (flow.run_down).
    python3 no_river_cross.py NAME   counts them in a finished world, before and after"""
import sys
import numpy as np
from numba import njit
import no_cross


@njit(cache=True, nogil=True)
def _in(down, q, c, w, n, least, but):
    """the biggest river that runs into c, besides `but`"""
    best = -1
    for a in range(-1, 2):
        for b in range(-1, 2):
            if a == 0 and b == 0: continue
            r = c // w + a
            if r < 0 or r >= n // w: continue
            o = r * w + (c % w + b) % w
            if o != but and down[o] == c and q[o] >= least and (best < 0 or q[o] > q[best]): best = o
    return best


@njit(cache=True, nogil=True)
def _up(down, q, c, w, n, least, s):
    """s cells up the biggest river from c; how far it came"""
    for i in range(s):
        o = _in(down, q, c, w, n, least, -1)
        if o < 0: return c, i
        c = o
    return c, s


@njit(cache=True, nogil=True)
def _cross(ys, xs, slack):
    """do four arms stand about square to each other?"""
    a = np.sort(np.arctan2(ys, xs)); worst = 0.
    for i in range(4):
        g = a[i + 1] - a[i] if i < 3 else a[0] + 2 * np.pi - a[3]; worst = max(worst, abs(g - np.pi / 2))
    return worst < slack


@njit(cache=True, nogil=True)
def _look(down, q, shut, c, w, n, least, s, near, slack):
    """Does a cross stand at c? gives the two side rivers' last cells (a, b) and where b comes in, or -1"""
    m = _in(down, q, c, w, n, least, -1)
    if m < 0: return -1, -1, -1
    tops = np.zeros(3, np.int64); a = -1
    for k in range(8):                                                    # side rivers into c itself
        r = c // w + (-1, -1, -1, 0, 0, 1, 1, 1)[k]
        if r < 0 or r >= n // w: continue
        a = r * w + (c % w + (-1, 0, 1, -1, 1, -1, 0, 1)[k]) % w
        if a == m or down[a] != c or q[a] < least: continue
        d = c
        for j in range(near + 1):                                         # the other one comes in here or a little further down
            for l in range(8):
                r = d // w + (-1, -1, -1, 0, 0, 1, 1, 1)[l]
                if r < 0 or r >= n // w: continue
                b = r * w + (d % w + (-1, 0, 1, -1, 1, -1, 0, 1)[l]) % w
                if b == a or b == m or down[b] != d or q[b] < least: continue
                if j > 0 and b == c: continue
                on = False; t = c                                         # b must not be the main river itself
                for _ in range(j):
                    if t == b: on = True
                    t = down[t]
                if on: continue
                e = d; far = 0
                while far < s and down[e] >= 0 and not shut[e]: e = down[e]; far += 1
                tops[0], i0 = _up(down, q, m, w, n, least, s - 1); tops[1], i1 = _up(down, q, a, w, n, least, s - 1); tops[2], i2 = _up(down, q, b, w, n, least, s - 1)
                if min(i0, i1, i2, far - 1) < 3: continue
                my = (c // w + d // w) / 2; mx = c % w + ((d % w - c % w + w // 2) % w - w // 2) / 2; ys = np.zeros(4); xs = np.zeros(4)
                for i in range(4):
                    t = e if i == 3 else tops[i]; ys[i] = t // w - my; xs[i] = (t % w - mx + w / 2) % w - w / 2
                if _cross(ys, xs, slack) or _cross(ys, xs * np.cos((.5 - my / (n // w)) * np.pi), slack): return a, b, d
            d = down[d]
            if d < 0 or shut[d]: break
    return -1, -1, -1


@njit(cache=True, nogil=True)
def _looks(down, q, shut, c, w, n, least, near, slack):
    for s in (5, 8, 13):
        o = _look(down, q, shut, c, w, n, least, s, near, slack)
        if o[0] >= 0: return o
    return o


@njit(cache=True, nogil=True)
def _way(down, q, shut, z, side, at, w, n, least, high, new):
    """The easiest way over the ground from some cells up the side river to some cells down the main one. Writes the cells into new, gives how many, 0: there is none. side: last cell of the side river, at: where it comes in"""
    R = 16; N = 2 * R + 1; h = n // w; cost = np.full((N, N), 1e9); back = np.full((N, N), -1, np.int64); done = np.zeros((N, N), np.bool_); goal = np.zeros((N, N), np.bool_); r0 = at // w - R; c0 = at % w - R
    at_ = lambda y, x: (y + r0) * w + (x + c0) % w
    u = side; low = z[side]
    for i in range(2, 10):                                                # where it may leave its bed: best four or five cells up
        u = _in(down, q, u, w, n, least, -1)
        if u < 0: break
        y = u // w - r0; x = (u % w - c0) % w
        if y < 0 or y >= N or x >= N: break
        if i > 2: cost[y, x] = 12. * abs(i - 5); back[y, x] = -2; low = z[u]
    t = at; some = False
    for j in range(1, 13):
        t = down[t]
        if t < 0 or shut[t]: break
        y = t // w - r0; x = (t % w - c0) % w
        if j > 3 and 0 <= y < N and x < N and back[y, x] != -2: goal[y, x] = True; some = True
    if not some: return 0
    while True:
        b = 1e9; y = x = -1
        for i in range(N):
            for k in range(N):
                if not done[i, k] and cost[i, k] < b: b = cost[i, k]; y = i; x = k
        if y < 0: return 0
        done[y, x] = True
        if goal[y, x]: break
        for i in range(-1, 2):
            for k in range(-1, 2):
                a, b_ = y + i, x + k
                if (i == 0 and k == 0) or a < 0 or b_ < 0 or a >= N or b_ >= N or a + r0 < 1 or a + r0 >= h - 1 or done[a, b_] or back[a, b_] == -2: continue
                o = at_(a, b_)
                if shut[o] or (q[o] >= least and not goal[a, b_]) or max(abs(a - R), abs(b_ - R)) < 3: continue      # not near the old meeting
                if i and k:                                               # two slanting rivers must not run through each other
                    e = at_(y, b_); f = at_(a, x)
                    if (down[e] == f or down[f] == e) and min(q[e], q[f]) > 1: continue
                if z[o] > low + high: continue                            # it may cut through a low rise, not through a mountain
                by = 0.                                                   # not side by side with another river
                if not goal[a, b_]:
                    for l in range(-1, 2):
                        for m in range(-1, 2):
                            g = at_(a + l, b_ + m)
                            if q[g] >= least: by = 14.
                v = cost[y, x] + 10. * np.sqrt(i * i + k * k) + by + max(z[o] - low, 0.) * .7
                if v < cost[a, b_]: cost[a, b_] = v; back[a, b_] = y * N + x
    t = at_(y, x); m = 0; line = np.zeros(200, np.int64)
    while m < 190:
        line[m] = at_(y, x); m += 1; b = back[y, x]
        if b == -2: break
        y, x = b // N, b % N
    e = t
    while e >= 0:                                                         # the main river must not come back to the new bed
        for p in range(1, m):
            if line[p] == e: return 0
        e = down[e]
    for p in range(m): new[p] = line[m - 1 - p]
    return m


@njit(cache=True, nogil=True)
def part(down, q, shut, z, h, least=30., high=150., near=4, slack=.62, rounds=7):
    n = len(down); w = n // h; new = np.zeros(200, np.int64); mended = 0; left = 0
    for turn in range(rounds):
        done = 0; left = 0
        for c in range(n):
            if q[c] < least or shut[c] or down[c] < 0: continue
            a, b, d = _looks(down, q, shut, c, w, n, least, near, slack)
            if a < 0: continue
            if q[a] <= q[b]: one, at, two, at2 = a, c, b, d
            else: one, at, two, at2 = b, d, a, c
            up = high * (1 if turn < 3 else 2); m = _way(down, q, shut, z, one, at, w, n, least, up, new)      # where nothing else helps it may cut deeper
            if m == 0: m = _way(down, q, shut, z, two, at2, w, n, least, up, new)
            if m == 0: left += 1; continue
            u = new[0]; t = new[m - 1]; much = q[u]; e = down[u]
            while e >= 0 and e != t: q[e] -= much; e = down[e]
            for i in range(m - 1): down[new[i]] = new[i + 1]
            for i in range(1, m - 1): q[new[i]] += much
            done += 1
        mended += done
        if done == 0 and turn > 2: break
    return mended, left


@njit(cache=True, nogil=True)
def count(down, q, shut, h, least=10., near=4, slack=.62):
    n = len(down); m = 0
    for c in range(n):
        if q[c] >= least and not shut[c] and down[c] >= 0 and _looks(down, q, shut, c, n // h, n, least, near, slack)[0] >= 0: m += 1
    return m


def wide(m, worth, switch, rounds=3):
    """flow.no_plus for arms two and three cells wide. m: function that gives the map of yes and no as it stands now; worth and switch(corner, middle) as there"""
    done = 0
    for _ in range(rounds):
        f = no_cross.find(m())
        if not f: break
        h, w = worth.shape
        for r, c, k in f: switch(max(((r + a, (c + b) % w) for a in (-1, k) for b in (-1, k) if 0 <= r + a < h), key=lambda o: worth[o]), (r, c)); done += 1
    return done


if __name__ == '__main__':
    import time
    from world import *
    import crosses
    for name in sys.argv[1:]:
        w = World(name); more = dict(np.load(w._where('fine_more', '.npz'))); z = np.asarray(np.load(w._where('fine', '.npy'))).astype('f4').ravel(); h = more['q'].shape[0]
        down, q = more['down'].copy(), more['q'].astype('f4').ravel().copy(); shut = (more['sea'] | (more['lake'] % 3 > 0)).ravel()
        see = lambda: [sum(o[0] > v for o in crosses.rivers(more | {'q': q.reshape(more['q'].shape)})) for v in (.6, .8, .9)]
        print(name, 'crosswise', [count(down, q, shut, h, l) for l in (10., 60., 250.)], 'crosses.py finds (.6, .8, .9)', see(), flush=True); t = time.time(); r = part(down, q, shut, z, h)
        print('   mended, left', r, f'{time.time() - t:.0f} s; now', [count(down, q, shut, h, l) for l in (10., 60., 250.)], see(), flush=True); np.savez(f'/root/nr_{name}.npz', down=down, q=q.reshape(more['q'].shape))
