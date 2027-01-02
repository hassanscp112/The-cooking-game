"""The world's rivers inside one spot: lines from cell to cell as real paths, how wide, how high, and the flat ground beside them."""
import numpy as np
from numba import njit
from scipy import ndimage
import ground_flow as gf

CELL_ = 146.
MOST = 120.                     # m: no more relief than this within one cell of the world
LOW = .6                        # how far a river lies under the mean of its land, in parts of the relief there
BEND = 11.                      # a bend is so many widths of its river long (Leopold: 10 to 14). Each has two deep places where it turns, and two shallow ones between
STEEP = .012                    # fall at which a river in flat land stops winding
WIND = 1.8                      # a river in flat land swings out so many of its widths to each side (real ones: 1.5 to 3)
ROUNDED = .5                       # how round the corners of the slopes beside it are, in half widths of the valley floor
FLOOR = 1.3                     # and has made flat ground so many widths beyond its bends
APART = 34.                     # m, and half the river's width more: no two side streams run in nearer to each other than this. Rivers almost never meet like an X
PLUS = 2.25                     # river widths: two mouths nearer to each other than this can read like a plus
D8 = [(-1, -1), (-1, 0), (-1, 1), (0, -1), (0, 1), (1, -1), (1, 0), (1, 1)]


@njit(cache=True)
def _leave(to, acc, cell, ncell, n, m, stay):
    """for every cell the point where most water leaves it, followed until it has gone on for a while in another cell: where the cell's river goes"""
    best = np.full(ncell, -1, np.int64); most = np.zeros(ncell)
    for p in range(n * m):
        q = to[p]
        if q == p or cell[q] != cell[p]:
            if acc[p] > most[cell[p]]: most[cell[p]] = acc[p]; best[cell[p]] = p
    down = np.full(ncell, -1, np.int64)
    for c in range(ncell):
        p = best[c]
        if p < 0: continue
        for _ in range(4000):
            q = to[p]
            if q == p: break
            p = q
            if cell[p] != c:                                   # a corner only touched doesn't count
                e = cell[p]; k = 0; r = p
                while k < stay and to[r] != r and cell[r] == e: r = to[r]; k += 1
                if k >= stay or best[e] == r or to[r] == r: down[c] = e; break
    return down, most


def network(h, dx, cell, ncell):
    """from a fine table of true heights to what a world would know: for every cell where its water goes and how much ground drains through it"""
    n, m = h.shape; fix = np.zeros((n, m), bool); f, order = gf.flood(h, fix); z0 = np.zeros((n, m), 'f4')
    to, far = gf.down(f, fix, z0, z0, dx); acc = gf.gather(order, to, np.full((n, m), dx * dx))
    d, a = _leave(to, acc.ravel(), cell.ravel(), ncell, n, m, int(.4 * np.sqrt(h.size / ncell)))
    return d, a, acc


def width(q): return 2.2 * np.maximum(q, 0) ** (1 / 3)          # m in the game for m3/s of the Earth: a brook of 6 m3/s is 4 m wide, the Rhine 29, the Amazon 130
def steepest(a): return 12. * np.maximum(a, 1e3) ** -.3        # no stream falls more than this over a longer way, out of its ground in m2; falls and steps come later
def depth(w): return .13 * w ** .8 + .12


@njit(cache=True)
def _order(to, heads):
    """all points, mouths first"""
    n = len(to); deg = heads.copy(); out = np.empty(n, np.int64); a = 0
    for p in range(n):
        if deg[p] == 0: out[a] = p; a += 1
    b = 0
    while b < a:
        q = to[out[b]]; b += 1
        if q >= 0:
            deg[q] -= 1
            if deg[q] == 0: out[a] = q; a += 1
    return out[:a][::-1]


@njit(cache=True)
def _walk(order, to, up, x, y, w, S, flat, amp, bank, seed):
    """from the mouths up: bends, and how every point is moved. Side streams follow the river they run into"""
    n = len(to); L = np.zeros(n); ph = np.zeros(n); ps = np.zeros(n); pp = np.zeros(n); join = np.full(n, 1e9); jb = bank.copy(); jx, jy = np.zeros(n), np.zeros(n); mx, my = np.zeros(n), np.zeros(n); turn = np.zeros(n); B = bank.copy()
    for p in order:
        q = to[p]; u = up[p]
        if q < 0: ph[p] = 6.283 * gf._hash(int(x[p]), int(y[p]), seed); continue
        ds = np.hypot(x[q] - x[p], y[q] - y[p]); L[p] = L[q] + ds; ph[p] = ph[q] + 6.2832 * ds / (BEND * w[p]); ps[p] = ps[q] + ds / (w[p] * min(2.5, .25 / max(S[p], .02)))
        if up[q] != p: join[p] = ds; jx[p], jy[p], jb[p] = mx[q], my[q], B[q]; ph[p] += 6.283 * gf._hash(int(x[p]), int(y[p]), seed + 1)
        else: join[p] = join[q] + ds; jx[p], jy[p], jb[p] = jx[q], jy[q], jb[q]
        v = u if u >= 0 else p; tx, ty = x[q] - x[v], y[q] - y[v]; l = max(np.hypot(tx, ty), 1e-6); tx, ty = tx / l, ty / l; g = min(join[p] / (4 * w[p]), 1.); g = g * g * (3 - 2 * g); f = np.exp(-join[p] / (5 * w[p])) if join[p] < 1e8 else 0.
        k = amp[p] * (.75 + .5 * gf.noise_one(L[p], float(seed), 2.7 * BEND * w[p], seed + 2, 1, .5)); k = max(k, 0.) * g; s = np.sin(ph[p]); c = np.sin(2 * ph[p]); pp[p] = -np.cos(2 * ph[p]); turn[p] = s * min(k / (1.2 * w[p]), 1.)
        mx[p] = -ty * k * s + tx * .3 * k * c + jx[p] * f; my[p] = tx * k * s + ty * .3 * k * c + jy[p] * f; B[p] = bank[p] * (1 - f) + jb[p] * f
    return L, mx, my, turn, pp, ps, B


@njit(cache=True)
def _floor(a, b, za, zb, wa, wb, x0, y0, dx, n, m, reach):
    """height of the valley floor around every river, as a mean over the nearest pieces, and how far away it is in parts of the floor's own half width"""
    s1 = np.zeros((n, m)); s2 = np.zeros((n, m)); s3 = np.zeros((n, m)); e = np.full((n, m), 1e9); o = np.zeros((n, m))
    for k in range(len(a)):
        W = max(wa[k], wb[k]); R = max(W * reach, W + 15.); dxs, dys = b[k, 0] - a[k, 0], b[k, 1] - a[k, 1]; l2 = max(dxs * dxs + dys * dys, 1e-9); l = np.sqrt(l2)
        j0, j1 = int((min(a[k, 0], b[k, 0]) - R - x0) / dx), int((max(a[k, 0], b[k, 0]) + R - x0) / dx) + 2; i0, i1 = int((min(a[k, 1], b[k, 1]) - R - y0) / dx), int((max(a[k, 1], b[k, 1]) + R - y0) / dx) + 2
        for i in range(max(i0, 0), min(i1, n)):
            for j in range(max(j0, 0), min(j1, m)):
                x, y = x0 + j * dx - a[k, 0], y0 + i * dx - a[k, 1]; t = min(max((x * dxs + y * dys) / l2, 0.), 1.); d = np.hypot(x - t * dxs, y - t * dys); w = wa[k] + t * (wb[k] - wa[k]); r = d / w
                if d > R: continue
                c = r if r < 1 else 1 + (d - w) / 5.           # beyond their floors metres count, or a big river would speak for the ground beside small ones far away
                v = l / (c * c + .03) ** 4 * (1 - (d / R) ** 2) ** 2 + 1e-12; s1[i, j] += v; s2[i, j] += v * (za[k] + t * (zb[k] - za[k])); s3[i, j] += v * w
                if r < e[i, j]: e[i, j] = r
                o[i, j] += v * max(d - w, 0.)
    return s1, s2, s3, e, o


def soft_step(x): x = np.clip(x, 0, 1); return x * x * (3 - 2 * x)


def wander(s, big, seed):
    """Of rivers as points (p places, z heights, q, to, up): how wide they are, how steep, how far they wind and how wide the flat floor is that they have made; then moves the points onto their bends. big: points of the world's rivers, which are only moved once"""
    n = len(s.p); k = (s.to >= 0) & (s.up >= 0); s.order = _order(s.to, np.bincount(s.to[s.to >= 0], minlength=n)); s.w = width(s.q); d = np.hypot(*(s.p[s.to] - s.p).T); S = np.where(s.to >= 0, (s.z - s.z[s.to]) / np.maximum(d, .5), 0.)
    for _ in range(60): y = S.copy(); y[k] = .5 * S[k] + .25 * S[s.to[k]] + .25 * S[s.up[k]]; S = y
    s.S = np.clip(S, 0, 1.5); s.flat = 1 / (1 + (s.S / STEEP) ** 2); s.amp = np.where(big, 0, s.w * (.25 + WIND * s.flat)); s.bank = .22 * s.w ** .5 + .12
    s.L, mx, my, s.turn, s.pools, s.steps, s.bank = _walk(s.order, s.to, s.up, s.p[:, 0], s.p[:, 1], s.w, s.S, s.flat, s.amp, s.bank, seed); s.axis = s.p + .35 * np.stack([mx, my], 1); s.before = s.p.copy(); s.p = s.p + np.stack([mx, my], 1)
    if not np.all(big):                                         # where it ran some hundred years ago
        _, ox, oy, _, _, _, _ = _walk(s.order, s.to, s.up, s.before[:, 0], s.before[:, 1], s.w, s.S, s.flat, s.amp * 1.15, s.bank.copy(), seed + 400); s.past = s.before + np.stack([ox, oy], 1)
    s.wide = .5 * s.w + 1.1 * s.w * (.25 + WIND * s.flat) + s.w * (.2 + FLOOR * s.flat) * (.8 + .7 * np.array([gf.noise_one(l, 7. * r, 90., seed + 9, 2, .5) for l, r in zip(s.L, s.w)]))


def apart(p, z, to, up, w, size, stay=None):
    """Side streams that run into a river at one place, or nearly, move away from each other: the biggest keeps its mouth, the others bend and run in a little further down (or up). Changes p, z and to, and gives how far every point has gone (None: nothing to do). stay: streams that can't be moved any more"""
    me = np.arange(len(p)); side = np.flatnonzero((to >= 0) & (up[np.maximum(to, 0)] != me)); taken = set(); moved = {}; stay = np.zeros(len(p), bool) if stay is None else stay; step = np.where(to >= 0, np.hypot(*(p[to] - p).T), 0.)
    down = lambda x: to[x] if to[x] >= 0 and up[to[x]] == x else -1

    def walk(x, far, way):
        l = 0.
        while True:
            y = way(x)
            if y < 0: return
            l += step[x] if way is down else step[y]; x = y
            if l > far: return
            yield x, l

    free = lambda x: x not in taken and not any(y in taken for way in (down, lambda v: up[v]) for y, _ in walk(x, APART + .5 * w[x], way))
    for i in side[np.lexsort((side, -size[side], ~stay[side]))]:
        q = to[i]
        if not stay[i] and not free(q):
            best = min(((l * k, x) for way, k in ((down, 1.), (lambda v: up[v], 1.3)) for x, l in walk(q, 3.5 * (APART + .5 * w[q]), way) if up[x] >= 0 and to[x] >= 0 and free(x)), default=None)
            if best: moved[i] = q = int(best[1])
        taken.add(q)
    return _shift(p, z, to, up, moved, stay)


def _shift(p, z, to, up, moved, stay, far=None):
    """gives streams new mouths (moved: the last point of a stream -> the point where it now runs in). Changes p, z and to, and gives how far every point has gone (None: nothing to do). far: m up the stream that go with the mouth"""
    if not moved: return None
    step = np.where(to >= 0, np.hypot(*(p[to] - p).T), 0.); V = np.zeros((len(p), 2)); D = np.zeros(len(p)); W = np.ones(len(p)); go = np.zeros((len(p), 2)); old = p.copy()
    for i in _order(to.astype(np.int64), np.bincount(to[to >= 0], minlength=len(p))):                  # from the mouths up: the nearer to its new mouth, the more a stream goes with it
        q = to[i]
        if q < 0: continue
        if i in moved: V[i] = old[moved[i]] + go[moved[i]] - old[q]; D[i] = step[i]; W[i] = far or 40. + 2. * np.hypot(*V[i])
        elif V[q].any(): V[i] = V[q]; D[i] = D[q] + step[i]; W[i] = W[q]
        else: continue
        if D[i] < W[i]: go[i] = V[i] * (1 - soft_step(D[i] / W[i]))
        else: V[i] = 0
    p += go
    for i, q in moved.items(): to[i] = q
    for i in _order(to.astype(np.int64), np.bincount(to[to >= 0], minlength=len(p))):
        if to[i] >= 0 and not stay[i]: z[i] = max(z[i], z[to[i]] + .002)
    return go


def _arm(p, way, x, c, R):
    """which way a river goes from a place c, seen as far as R metres away, in degrees, and how far it really goes"""
    for _ in range(4000):
        if np.hypot(*(p[x] - c)) >= R or way[x] < 0: break
        x = way[x]
    v = p[x] - c; return np.degrees(np.arctan2(v[1], v[0])) % 360, np.hypot(*v)


def _mouth(p, to, up, w, step, side, mover, fixed, least, ground):
    """the nearest good place along its river for a stream to run in, at least so many metres away from the point `fixed`: no other mouth near, ground of the same height on the way there, and a bank as wide as half the river between the two
    until they meet. Gives the stream, the place, and how many metres of the stream go with it (None: there is no such place)"""
    from scipy.spatial import cKDTree
    home = int(to[mover]); new = []; river = [home]; others = p[side[side != mover]]
    for way in (to, up):                                        # along its own river, up and down
        x, l, own = home, 0., True                              # own: still the river it runs into, not the bigger one below
        while way[x] >= 0 and l < 4 * least:
            l += step[x] if way is to else step[way[x]]; y = int(way[x]); own &= way is up or up[y] == x; x = y; river.append(x)
            if own and up[x] >= 0 and to[x] >= 0 and up[to[x]] == x and np.hypot(*(p[x] - p[fixed])) >= least and not (np.hypot(*(others - p[x]).T) < APART + .5 * w[x]).any(): new.append((np.hypot(*(p[x] - p[home])), x))
    line, l = [mover], step[mover]; D = [l]
    while up[line[-1]] >= 0 and l < 500: line.append(int(up[line[-1]])); l += step[line[-1]]; D.append(l)
    line, D = np.array(line), np.array(D); was = ground(p[line]); tree = cKDTree(p[river]); wide = w[river]
    for v, x in sorted(new):
        for part in (2., 1., .5, .2):
            q = p[line] + (p[x] - p[home]) * (1 - soft_step(D / (40. + part * v)))[:, None]; away = np.hypot(*(q - p[x]).T) > 1.5 * (w[x] + w[mover]); d, k = tree.query(q); bank = d - .5 * (w[line] + wide[k]); moved = D < 40. + part * v
            if np.abs(ground(q) - was).max() < 1.5 and np.all(bank[away & moved] > np.maximum(.5 * wide[k], 4.)[away & moved]): return mover, x, 40. + part * v


def uncross(p, z, to, up, w, ground, rounds=6):
    """Where two streams run in near each other, and four arms of nearly like width go off in four directions, water reads like a plus from above, whatever banks they come from. That is so too where a stream runs into a river just before
    this river itself ends in a bigger one. The thinner of the two gets a mouth of its own three river widths and APART metres away, and only as much of its way goes with it as finds ground of the same height there. Near means PLUS river widths. ground: gives heights for places. Changes p, z and to, and gives how far every point has gone (None: no such place)"""
    me = np.arange(len(p)); whole = None; stay = np.zeros(len(p), bool); given_up = set()
    for _ in range(rounds):
        step = np.where(to >= 0, np.hypot(*(p[to] - p).T), 0.); side = np.flatnonzero((to >= 0) & (up[np.maximum(to, 0)] != me)); at = {}; todo = []
        for i in side: at.setdefault(int(to[i]), []).append(int(i))
        for i in side:
            x = q = int(to[i]); l = 0.; other = [j for j in at[q] if j < i]
            while True:                                         # down the river, and on past its end
                for j in other:
                    r, d = x, np.hypot(*(p[x] - p[q])); W = max(w[q], w[r])
                    if d > PLUS * W or min(w[i], w[j], w[q]) < .25 * W or (i, j) in given_up: continue
                    c = .5 * (p[q] + p[r]); R = max(45., 3 * W) + d / 2; arms = [_arm(p, up, i, c, R), _arm(p, up, j, c, R), _arm(p, up, up[q], c, R), _arm(p, to, r, c, R)]; t = np.sort([a for a, _ in arms]); g = np.diff(np.append(t, t[0] + 360))
                    if min(b for _, b in arms) > .6 * R and g.min() > 50 and g.max() < 130: todo.append((d / W, int(i), j, q, r))
                y = int(to[x])
                if y < 0 or l + step[x] > 2 * PLUS * w[q]: break
                l += step[x]; on = up[y] == x; other = at.get(y, []) if on else [int(up[y])] if up[y] >= 0 else []; x = y
        if not todo: break
        _, i, j, q, r = min(todo); far = 3 * max(w[q], w[r]) + APART; best = None
        for mover, fixed in [(i, r)] if up[r] == j else sorted([(i, r), (j, q)], key=lambda m: (w[m[0]], m[0])):      # the thinner one, and if there is no place for it the other
            best = best or _mouth(p, to, up, w, step, side, mover, fixed, far, ground)
        if best is None: given_up |= {(i, j), (j, i)}; continue
        go = _shift(p, z, to, up, {best[0]: best[1]}, stay, best[2]); whole = go if whole is None else whole + go
    return whole


@njit(cache=True)
def _way(a, b, p, to, far):
    """how long the way along the water is between two places, looked for no further than far metres down from each"""
    x = a; l = 0.
    while l <= far:
        y = b; m = 0.
        while m <= far:
            if x == y: return l + m
            q = to[y]
            if q < 0: break
            m += np.hypot(p[q, 0] - p[y, 0], p[q, 1] - p[y, 1]); y = q
        q = to[x]
        if q < 0: break
        l += np.hypot(p[q, 0] - p[x, 0], p[q, 1] - p[x, 1]); x = q
    return 1e9


@njit(cache=True)
def _untie(I, J, p, to, w, size, place, more):
    """one round of untie. I, J: points that may touch"""
    n = len(to); kids = np.zeros(n, np.int64); gone = np.zeros(n, np.bool_); A = np.empty(len(I), np.int64); B = np.empty(len(I), np.int64); k = 0
    for i in range(n):
        if to[i] >= 0: kids[to[i]] += 1
    lim = lambda a, b: 14 + 2.5 * (w[a] + w[b])
    for e in range(len(I)):
        a, b = I[e], J[e]
        if a == b or np.hypot(p[a, 0] - p[b, 0], p[a, 1] - p[b, 1]) > .5 * (w[a] + w[b]) + more or (to[a] < 0 and kids[a] == 0) or (to[b] < 0 and kids[b] == 0): continue
        if _way(a, b, p, to, lim(a, b)) > lim(a, b):
            if size[a] > size[b] or (size[a] == size[b] and place[a] > place[b]): a, b = b, a
            A[k] = a; B[k] = b; k += 1
    o = np.argsort(place[A[:k]]); cuts = 0
    for e in o:                                                # from the sources down: a stream ends where it first touches a bigger one
        a, b = A[e], B[e]
        if gone[a] or gone[b] or _way(a, b, p, to, lim(a, b)) <= lim(a, b): continue
        q = b
        while q >= 0 and q != a: q = to[q]
        if q == a: a, b = b, a                                 # b runs into a further on
        q = a
        if to[a] < 0: continue
        old = to[a]; to[a] = b; kids[b] += 1; kids[old] -= 1; q = old; cuts += 1
        while q >= 0 and kids[q] == 0 and q != b: gone[q] = True; r = to[q]; to[q] = -1; q = r; kids[max(r, 0)] -= r >= 0          # what is left below has no water any more
    return gone, cuts


def untie(p, z, to, w, size, more=4.):
    """Every stream has one way down, and none runs over another: where two touch that don't meet there, the smaller one ends in the bigger one, and the rest of its old way falls dry. more: m of bank between two waters that are too little to hold. Changes to and z; gives which points are left over"""
    from scipy.spatial import cKDTree
    gone = np.zeros(len(p), bool)
    for _ in range(20):
        use = np.flatnonzero(~gone); near = cKDTree(p[use]).query_ball_point(p[use], w[use] + more); n = np.fromiter(map(len, near), int, len(use)); I = np.repeat(use, n); J = use[np.concatenate([np.asarray(v, int) for v in near])] if n.sum() else I; k = (w[I] > w[J]) | ((w[I] == w[J]) & (I < J)); row = _order(to.astype(np.int64), np.bincount(to[to >= 0], minlength=len(p)))[::-1]; place = np.zeros(len(p), np.int64); place[row] = np.arange(len(row)); t = to.astype(np.int64); g, cuts = _untie(I[k], J[k], p, t, w, np.asarray(size, 'f8'), place, more); to[:] = t; gone |= g
        if not cuts: break
    for i in _order(to.astype(np.int64), np.bincount(to[to >= 0], minlength=len(p))):
        if to[i] >= 0: z[i] = max(z[i], z[to[i]] + .002)
    return gone


def ends(s, v):
    """what a river is like at the end of each of its links: a side stream doesn't widen into a funnel where it meets a big river"""
    return np.where((s.to >= 0) & (s.up[s.to] != np.arange(len(s.p))), np.minimum(v[s.to], 1.2 * v), v[s.to])


def pieces(s, most=3.):
    """the line between two points in short pieces: number of the upper point, of the lower point, where it begins and ends"""
    e = np.flatnonzero(s.to >= 0); d = np.hypot(*(s.p[s.to[e]] - s.p[e]).T); k = np.maximum(1, np.ceil(d / most)).astype(int); i = np.repeat(e, k); c = np.arange(len(i)) - np.repeat(np.cumsum(k) - k, k); k = np.repeat(k, k); return i, s.to[i], c / k, (c + 1) / k


class Rivers:
    def __init__(s, spot, seed=7, least=20000., water=None, piece=4.5, drop=1., turns=48):
        """least: m2 of ground a stream needs to be known to the world. spot: ground.Spot with h, area (m2 of the game), down (number of a cell in the spot, -1: leaves it). water: m3/s of the Earth for every cell"""
        cell = spot.cell; ny, nx = spot.h.shape; H = np.where(spot.sea | spot.lake, spot.level, spot.h); d = spot.down.ravel().astype(int); a = spot.area.ravel(); q = (a / CELL_ ** 2 * 6. if water is None else np.asarray(water, 'f8').ravel())
        i, j = np.mgrid[0:ny, 0:nx]; gi, gj = i + int(round(spot.z0 / cell)), j + int(round(spot.x0 / cell))
        o = [np.array([gf._hash(int(u), int(v), seed + k) for u, v in zip(gi.ravel(), gj.ravel())]) - .5 for k in range(4)]
        at = np.stack([spot.x0 + (j.ravel() + .5 + .55 * o[0]) * cell, spot.z0 + (i.ravel() + .5 + .55 * o[1]) * cell], 1)
        sd = ndimage.generic_filter(H, np.std, 3, mode='nearest').ravel(); flat = H.ravel(); fall = np.where(d >= 0, flat - flat[d], 0)
        z = flat - np.maximum(sd * np.clip(.2 + .03 * sd, .2, .5), .25) * drop * np.clip(np.log2(np.maximum(a, 1) / least), 0, 1)        # measured on the real ground of Oregon, Virginia, Pennsylvania and Vermont, where the river lies below its cell's mean
        s.least = least; is_ = (a >= least) & ~spot.sea.ravel(); s.cells = is_; still = (spot.sea | spot.lake).ravel(); level = spot.level.ravel()
        if hasattr(spot, 'relief'):                             # a world knows how deep its valleys are; in so little room they can't all be
            r = np.asarray(spot.relief, 'f8').ravel(); z = ndimage.gaussian_filter(H, 1.2).ravel() - drop * LOW * r / (1 + r / MOST) * np.clip(np.log2(np.maximum(a, 1) / least) / 4, .1, 1) - .25
        z = np.where(still, level, z); is_[d[is_ & (d >= 0)]] = True; q = np.maximum(q, .05); e = np.flatnonzero(is_ & (d >= 0)); np.maximum.at(q, d[e], q[e] * still[d[e]]); order = np.argsort(-a)      # from the mouth up; where a river ends in the sea that cell is its end
        for c in order:
            e = d[c]
            if e >= 0 and not still[c]: z[c] = max(z[c], z[e] + .0008 * cell)
        up = np.full(len(a), -1)
        for c in order[::-1]:                                   # the biggest one that comes in
            if is_[c] and d[c] >= 0: up[d[c]] = c
        for _ in range(3):                                      # no steps along the way
            m = is_ & (d >= 0) & (up >= 0); y = z.copy(); y[m] = .5 * z[m] + .25 * z[d[m]] + .25 * z[up[m]]; z = np.where(still, z, y)
        for c in order:
            e = d[c]
            if e >= 0 and not still[c]: z[c] = max(z[c], z[e] + .0008 * cell)
        # a chain of points for every link, all links together one tree
        P, Z, Q, A, to = [], [], [], [], []; first = {}; k = 0
        for c in np.flatnonzero(is_): first[c] = k; P.append(at[c]); Z.append(z[c]); Q.append(q[c]); A.append(a[c]); to.append(-1); k += 1
        for c in np.flatnonzero(is_):
            e = d[c]
            if e < 0 or e not in first: continue
            n = max(1, int(np.hypot(*(at[e] - at[c])) / piece)); last = first[c]; side = np.array([-(at[e] - at[c])[1], (at[e] - at[c])[0]])
            for t in np.arange(1, n) / n:
                P.append(at[c] + t * (at[e] - at[c]) + side * (o[2][c] * .3 * np.sin(np.pi * t) + o[3][c] * .3 * np.sin(2 * np.pi * t))); Z.append(z[c] + t * (z[e] - z[c])); Q.append(q[c] + t * (max(q[c], 0) * 0)); A.append(a[c]); to.append(-1); to[last] = k; last = k; k += 1
            to[last] = first[e]
        s.p, s.z, s.q, s.a, s.to = np.array(P).reshape(-1, 2), np.array(Z), np.array(Q), np.array(A), np.array(to, int)
        if not len(s.p): return
        s.up = np.full(k, -1)
        for p in np.argsort(s.a): 
            if s.to[p] >= 0: s.up[s.to[p]] = p
        m = (s.to >= 0) & (s.up >= 0)
        for _ in range(turns): y = s.p.copy(); y[m] = .5 * s.p[m] + .25 * s.p[s.to[m]] + .25 * s.p[s.up[m]]; s.p = y
        x, y = s.p.T.copy(); s.p = s.p + np.stack([gf.noise_at(x, y, 150., seed + 21, 3) * 16, gf.noise_at(x, y, 150., seed + 22, 3) * 16], 1); s.p = spot.place(s.p)          # no valley is straight
        s._join(32.); apart(s.p, s.z, s.to, s.up, width(s.q), s.a); s.q = np.maximum(s.q * np.where(s.up < 0, .25, 1), .05); k = (s.to >= 0) & (s.up >= 0); k[k] &= s.up[s.to[k]] == np.flatnonzero(k)     # a side stream learns nothing from the big one
        for _ in range(60): y = s.q.copy(); y[k] = .5 * s.q[k] + .25 * s.q[s.to[k]] + .25 * s.q[s.up[k]]; s.q = y           # a river doesn't grow wide in one step
        s.to = s.to.astype(np.int64); s.up = s.up.astype(np.int64); s.born = np.zeros(len(s.p), bool); lean = (ndimage.maximum_filter(H, 5) - ndimage.minimum_filter(H, 5)) / (4 * cell); s.lean = .06 + 1.3 * ndimage.map_coordinates(lean, spot.cells(s.p), order=1, mode='nearest')
        wander(s, np.zeros(len(s.p), bool), seed + 50); s._drop(untie(s.p, s.z, s.to, s.w, s.a, 1.5))
        for _ in range(3):                                      # what has ended in another one may have brought two mouths together again
            go = apart(s.p, s.z, s.to, s.up, s.w, s.a)
            if go is None: break
            for v in (s.axis, s.before, s.past): v += go
            s._drop(untie(s.p, s.z, s.to, s.w, s.a, 1.5))

    def settle(s, ground, big=130000., step=12., still=None):
        """The world's net comes from cells of 36 m, so a stream may lie across a slope or on a ridge. Where the ground beside it is lower, a small stream is given up from there on upwards (the ground finds its own), a big one digs itself in.
        ground: gives heights at places. still: heights of standing water, nan on land; a river that comes this near to it runs in. Returns how many points were wrong"""
        if not len(s.p): return 0
        k = s.to >= 0; u = np.where(s.up >= 0, s.up, np.arange(len(s.p))); t = np.where(k[:, None], s.p[s.to], s.p) - s.p[u]; t /= np.maximum(np.hypot(*t.T), 1e-6)[:, None]; side = np.stack([-t[:, 1], t[:, 0]], 1); low = np.full(len(s.p), np.inf); high = np.full(len(s.p), np.inf)
        for d in (-1, 1):
            top = s.z + .7; go = np.ones(len(s.p), bool)
            for i in (1, 2, 3): h = np.nan_to_num(ground(s.p + side * d * i * step), nan=1e9); high = np.where(i == 2, np.minimum(high, h), high); go &= h < top; low = np.where(go, np.minimum(low, h + .6 * s.S * i * step), low)
        if still is not None:
            n = len(s.p); near = np.full(n, 9); shore = s.p.copy(); lake = np.zeros(n)
            for i in (3, 2, 1, 0):                             # the nearest water, looked for all round; the river's end lies a little way out in it
                for d in (np.stack([np.cos(w), np.sin(w)]) for w in np.arange(8) * np.pi / 4) if i else (t,):
                    q = s.p + d * i * step; h = still(q); m = np.isfinite(h); near[m] = i; lake[m] = h[m]; o = np.where(np.isfinite(still(q + d * 9))[:, None], q + d * 9, q); shore[m] = o[m]
            runs = {}; of = np.full(n, -1); up = np.full(n, -1); e = np.flatnonzero(k); up[s.to[e][s.up[s.to[e]] == e]] = e[s.up[s.to[e]] == e]
            for p in s.order[::-1]:                            # a stretch of river that runs along or through standing water
                if near[p] < 9: q = up[p]; of[p] = of[q] if q >= 0 and near[q] < 9 else p; runs.setdefault(of[p], []).append(p)
            for L in map(np.array, runs.values()):
                c = np.flatnonzero(near[L] * step <= np.maximum(near[L].min() * step, .5 * s.w[L] + 4)); parts = np.split(c, np.flatnonzero(np.abs(np.diff(lake[L[c]])) > .05) + 1); e = s.to[L[-1]]; on = e >= 0 and near[e] == 9 and up[e] == L[-1]      # parts: one for every lake, from where the river first touches it to where it last does
                for c, more in zip(parts, [True] * (len(parts) - 1) + [on]):
                    goes = more and lake[L[c[-1]]] > .05       # out of a lake it goes on, out of the sea it doesn't
                    end = L[c[0]:c[-1]] if goes else L[c[0]:]; s.p[end] = shore[end]; s.z[end] = lake[end]; s.to[end] = -1; k[end] = False
                    if not goes: break
                    q = L[c[-1]]; s.p[q] = shore[q]; s.z[q] = lake[q]; s.born[q] = True; k[q] = False; rest = L[c[-1] + 1:]; s.z[rest] = np.minimum(s.z[rest], lake[q] - .002 * np.arange(1, len(rest) + 1))
            for p in np.flatnonzero(s.born & (near < 2)):      # a river that comes out of a lake only to run back into it a few steps on has never left it
                way, q = [], p; long = 0.
                while s.to[q] >= 0 and long < 160: e = s.to[q]; long += np.hypot(*(s.p[e] - s.p[q])); way.append(e); q = e
                if way and s.to[q] < 0 and near[q] < 2 and abs(s.z[q] - s.z[p]) < .05: s.p[way] = s.p[p]; s.z[way] = s.z[p]; s.to[[p] + way] = -1; s.born[[p] + way] = False; k[[p] + way] = False
            s.up[(s.up >= 0) & (s.to[s.up] < 0)] = -1; s.order = _order(s.to, np.bincount(s.to[s.to >= 0], minlength=len(s.p)))
            way = np.where((s.to < 0) & np.isfinite(still(s.p)), 0., np.inf); calm = s.z.copy()          # standing water reaches a little way up the rivers that run into it; they don't fall into it over a step
            for p in s.order:
                e = s.to[p]
                if e >= 0 and way[e] < 400: way[p] = way[e] + np.hypot(*(s.p[p] - s.p[e])); calm[p] = calm[e]
            s.z = np.where(way < 400, np.minimum(s.z, calm + .03 + .35 * steepest(s.a) * np.maximum(way - 30, 0)), s.z)
        part = np.clip(np.log2(np.maximum(s.a, 1) / 20000.) / np.log2(big / 20000.), 0, 1); rise = np.where((high < 1e8) & (s.a < 4 * big) & ~s.born, high - 2 * step * np.minimum(.1 + .45 * part, s.lean), -np.inf)        # the source of a stream lies in open ground, not in a ditch
        for p in s.order:
            if rise[p] > s.z[p]: s.z[p] = s.z[p] + .8 * (rise[p] - s.z[p])
            e = s.to[p]
            if e >= 0: s.z[p] = min(max(s.z[p], s.z[e] + .002), max(s.z[e] + steepest(s.a[p]) * np.hypot(*(s.p[p] - s.p[e])), s.z[p] if rise[p] < s.z[p] else -np.inf))
        bad = (low < s.z - .8) & k; near = bad.astype(float); m = k & (s.up >= 0)
        for _ in range(3): y = near.copy(); y[m] = (near[m] + near[s.to[m]] + near[s.up[m]]) / 3; near = y
        bad = near > .5; n = bad.sum()
        if not n: return 0
        for p in s.order[::-1]:                                # down the rivers: the big ones cut deeper, and all below them too
            if bad[p] and s.a[p] >= big: s.z[p] = min(s.z[p], max(low[p] - .4, s.z[p] - 6))
            e = s.to[p]
            if e >= 0 and s.to[e] >= 0: s.z[e] = min(s.z[e], s.z[p] - .002)
        gone = bad & (s.a < big)
        for p in s.order:                                      # from the mouths up
            e = s.to[p]
            if e >= 0: s.z[p] = max(s.z[p], s.z[e] + .002); gone[p] |= gone[e]
        L = np.zeros(len(s.p)); best = np.zeros(len(s.p)); own = np.arange(len(s.p))         # a side stream of which only a stump is left goes too
        for p in s.order:
            if not gone[p] and s.to[p] >= 0: e = s.to[p]; L[p] = (0 if s.a[e] > 1.0001 * s.a[p] and s.up[e] != p else L[e]) + np.hypot(*(s.p[p] - s.p[e]))
        for p in s.order[::-1]:
            if not gone[p]:
                best[p] = max(best[p], L[p]); e = s.to[p]
                if e >= 0 and s.up[e] == p: best[e] = max(best[e], best[p])
        gone |= (best < 45) & (s.to >= 0) & (s.a < big)
        for p in s.order:
            if s.to[p] >= 0: gone[p] |= gone[s.to[p]]
        s._drop(gone); return n

    def _drop(s, gone):
        keep = np.flatnonzero(~gone); new = np.full(len(s.p), -1); new[keep] = np.arange(len(keep)); up = np.full(len(s.p), -1); o = np.argsort(s.q, kind='stable'); o = o[(s.to[o] >= 0) & ~gone[o]]; up[s.to[o]] = o; s.up = up
        for name, v in list(vars(s).items()):
            if isinstance(v, np.ndarray) and len(v) == len(gone) and name not in ('to', 'up', 'order', 'cells'): setattr(s, name, v[keep])
        s.to = np.where(s.to[keep] >= 0, new[s.to[keep]], -1); s.up = np.where(s.up[keep] >= 0, new[s.up[keep]], -1); s.order = _order(s.to, np.bincount(s.to[s.to >= 0], minlength=len(keep)))

    def fed(s, where, came, box, near, least=2500.):
        """a river begins where enough ground has really drained into it: above that its line was only the world's guess. where, came: places on the rivers and how much ground drains in there; box: what is known of the ground"""
        from scipy.spatial import cKDTree
        if not len(s.p): return
        d, i = cKDTree(s.p).query(where); ok = d < near; a = np.bincount(i[ok], came[ok], len(s.p)); out = (s.p[:, 0] < box[0]) | (s.p[:, 1] < box[1]) | (s.p[:, 0] > box[2]) | (s.p[:, 1] > box[3])
        for p in s.order[::-1]:
            if out[p] or s.born[p]: a[p] = max(s.a[p], least)
            if s.to[p] >= 0: a[s.to[p]] += a[p]
        gone = a < least
        for p in s.order:
            if s.to[p] >= 0: gone[p] |= gone[s.to[p]]
        s._drop(gone)

    def floor(s, X, Z, dx):
        """the flat ground the rivers have made, on a table: its height, its half width, and how far away it is in half widths"""
        n, m = len(Z), len(X)
        if not len(s.p): return np.zeros((n, m)), np.ones((n, m)), np.full((n, m), 1e9)
        i, j, t, u = pieces(s, 6.); W = ends(s, s.wide); mix = lambda v, t: v[i] + (v[j] - v[i]) * (t if v.ndim == 1 else t[:, None])
        a, b, c, e, o = _floor(mix(s.axis, t), mix(s.axis, u), mix(s.z, t), mix(s.z, u), s.wide[i] + (W[i] - s.wide[i]) * t, s.wide[i] + (W[i] - s.wide[i]) * u, X[0], Z[0], dx, n, m, 2.6); k = np.maximum(a, 1e-30); flat = e < 1
        if not flat.any(): return b / k, np.maximum(c / k, .1), np.where(a == 0, 1e9, e)
        y = tuple(ndimage.distance_transform_edt(~flat, return_distances=False, return_indices=True)); h, w = (b / k)[y], np.maximum((c / k)[y], .1)      # the slope beside a floor belongs to the nearest one
        d = ndimage.distance_transform_edt(~flat, sampling=dx) - ndimage.distance_transform_edt(flat, sampling=dx); far = np.maximum(3 * w, 40.) < d; d = np.minimum(d, 150.)      # the line between floor and slopes is drawn soft, or spurs would run out into the plain as thin as knives
        size = ndimage.gaussian_filter(np.clip(np.log2(np.maximum(ROUNDED * w, .01) / 3.), 0, 3.), 9. / dx); q = [d] + [ndimage.gaussian_filter(d, r / dx) for r in (3., 6., 12., 24.)][0:4]; o = q[1] * np.clip(1 - size, 0, 1)
        for l in (1, 2, 3): o = o + q[l + 1] * np.clip(1 - np.abs(size - l), 0, 1)
        t = np.clip(d / 8., 0, 1); h, w = (v * (1 - t) + t * ndimage.gaussian_filter(v, 9. / dx) for v in (h, w))      # and where two of them meet the one goes over into the other
        g = ndimage.gaussian_filter(h, 5. / dx); c = ndimage.gaussian_filter(soft_step(ndimage.maximum_filter(np.abs(h - g), int(7 / dx)) * 7 - .5), 2.5 / dx); h, w = h + (g - h) * c, w + (ndimage.gaussian_filter(w, 5. / dx) - w) * c
        return h, w, np.where(far, 1e9, np.where(o > 0, np.where(e < .5, .98, 1 + o / w), np.minimum(e, .99)))

    def _join(s, near):
        """a side stream that comes this near to a bigger one runs into it, and not beside it"""
        from scipy.spatial import cKDTree
        t = cKDTree(s.p); gone = np.zeros(len(s.p), bool); more = []
        for p in np.argsort(-s.a):
            e = s.to[p]
            if e < 0 or s.a[e] <= s.a[p] * 1.0001: continue    # e: the first point of the bigger one; from there up the side stream
            line = [p]
            while s.up[line[-1]] >= 0 and s.a[s.up[line[-1]]] >= .999 * s.a[p]: line.append(s.up[line[-1]])
            for k in range(len(line) - 1, 0, -1):              # from far off
                c = [q for q in t.query_ball_point(s.p[line[k]], near) if s.a[q] > s.a[p] * 1.0001 and not gone[q]]
                if c: q = min(c, key=lambda q: np.hypot(*(s.p[q] - s.p[line[k]]))); s.to[line[k]] = q; s.z[line[k]] = max(s.z[line[k]], s.z[q] + .01); gone[line[:k]] = True; more.append((line[k], q)); break
        for p, q in more:                                      # the new way in, with points of its own
            if gone[p]: continue
            k = max(1, int(np.hypot(*(s.p[q] - s.p[p])) / 4.5)); f = np.arange(1, k)[:, None] / k; n0 = len(s.p)
            if k > 1: s.p = np.concatenate([s.p, s.p[p] * (1 - f) + s.p[q] * f]); s.z = np.concatenate([s.z, s.z[p] * (1 - f[:, 0]) + s.z[q] * f[:, 0]]); s.q = np.concatenate([s.q, np.full(k - 1, s.q[p])]); s.a = np.concatenate([s.a, np.full(k - 1, s.a[p])]); gone = np.concatenate([gone, np.zeros(k - 1, bool)]); s.to = np.concatenate([s.to, np.r_[np.arange(n0 + 1, n0 + k - 1), q]]); s.to[p] = n0
        keep = np.flatnonzero(~gone); new = np.full(len(s.p), -1); new[keep] = np.arange(len(keep)); s.to = np.where(s.to[keep] >= 0, new[s.to[keep]], -1)
        for k in ('p', 'z', 'q', 'a'): setattr(s, k, getattr(s, k)[keep])
        o = np.argsort(s.a); s.up = np.full(len(keep), -1)
        for p in o:
            if s.to[p] >= 0: s.up[s.to[p]] = p
        m = (s.to >= 0) & (s.up >= 0); m[m] &= s.up[s.to[m]] == np.flatnonzero(m)
        for _ in range(10 if more else 0): y = s.p.copy(); y[m] = .5 * s.p[m] + .25 * s.p[s.to[m]] + .25 * s.p[s.up[m]]; s.p = y
        o = _order(s.to.astype(np.int64), np.bincount(s.to[s.to >= 0], minlength=len(s.p)))[::-1] if len(s.p) else o
        for _ in range(3):
            for p in o[::-1]:
                if s.to[p] >= 0: s.z[p] = max(min(s.z[p], s.z[s.to[p]] + steepest(s.a[p]) * np.hypot(*(s.p[p] - s.p[s.to[p]]))), s.z[s.to[p]] + .002)

    def points(s, gap):
        """points along all rivers about gap metres apart: places, heights, areas"""
        e = np.flatnonzero(s.to >= 0); P, Z, A = [s.p], [s.z], [s.a]; L = np.hypot(*(s.p[s.to[e]] - s.p[e]).T)
        for k in range(1, 200):
            m = L / gap > k
            if not m.any(): break
            t = (k / np.ceil(L[m] / gap))[:, None]; i = e[m]; P.append(s.p[i] * (1 - t) + s.p[s.to[i]] * t); Z.append(s.z[i] * (1 - t[:, 0]) + s.z[s.to[i]] * t[:, 0]); A.append(s.a[i])
        P, Z, A = map(np.concatenate, (P, Z, A)); o = np.argsort(-A, kind='stable'); P, Z, A = P[o], Z[o], A[o]
        from scipy.spatial import cKDTree
        t = cKDTree(P); drop = np.zeros(len(P), bool)          # the bigger river's point stays
        for i, j in t.query_pairs(gap * .55, output_type='ndarray') if len(P) > 1 else []:
            if not drop[min(i, j)]: drop[max(i, j)] = True
        return P[~drop], Z[~drop], A[~drop]

    def lay(s, X, Z, dx, z, fixed, own=None, plain=None):
        """marks the rivers on a table and sets their height"""
        if not len(s.p): return
        n, m = z.shape; e = np.flatnonzero(s.to >= 0); L = np.hypot(*(s.p[s.to[e]] - s.p[e]).T); k = int(np.ceil(L.max() / dx * 2)) + 1
        t = (np.arange(k) / k)[:, None]; x = (s.p[e, 0] * (1 - t) + s.p[s.to[e], 0] * t).ravel(); y = (s.p[e, 1] * (1 - t) + s.p[s.to[e], 1] * t).ravel(); h = (s.z[e] * (1 - t) + s.z[s.to[e]] * t).ravel()
        j, i = np.round((x - X[0]) / dx).astype(int), np.round((y - Z[0]) / dx).astype(int); ok = (i >= 0) & (j >= 0) & (i < n) & (j < m); i, j, h = i[ok], j[ok], h[ok]
        o = np.argsort(-h); z[i[o], j[o]] = h[o]; fixed[i, j] = True


def drain(h, own, low=None):
    """Where the water of every cell goes, on the cells themselves. own: m2 (or m3/s) every cell brings, at the rim also what comes in from outside. low: cells that swallow water (sea, salt lakes).
    Gives down (number of a cell, -1: leaves the spot or ends) and what passes."""
    n, m = h.shape; fix = np.zeros((n, m), bool) if low is None else low.astype(bool); f, order = gf.flood(np.asarray(h, 'f8'), fix); o = np.zeros((n, m), 'f4')
    to, _ = gf.down(f, fix, o, o, 1.); a = gf.gather(order, to, np.asarray(own, 'f8')); to = to.astype(int); to[to == np.arange(n * m)] = -1
    return to.reshape(n, m), a
