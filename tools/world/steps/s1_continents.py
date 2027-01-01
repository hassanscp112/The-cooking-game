"""Step 1: continents and oceans. Makes plate, crust, crust_age, edge, push, base, thick, torn, hot, place (and plates.json: hot spots, plates, continents, islands, collisions).

How it works. s1_plates.py moves plates over a globe for 120 to 200 million years: one great continent, welded from old blocks with the worn ranges of older collisions between them (Urals, Appalachians), is
torn apart by the pull of sinking sea floor (Forsyth and Uyeda 1975). Nobody draws a coast: a coast is where a plate tore (both sides still fit), where sea floor dives (straight, with a trench), where an arc
of islands or a lost strip ran into the land. Here we take the best moment of that history and give it heights:
  sea floor    sinks as it cools: depth by age (plate model, fitted to the real floor west of 30 W, checked on the rest); ridges run in steps
  continents   float by the thickness of their crust; edges that were stretched cool, sink and are filled up to shelves, lone strips far from any river drown; the land wears down to the sea and the sea's
               water (1.335 billion km3) finds its level; hollows no water reaches are filled up
  plains       are rough like the real ones: heights 25, 100, 400 km apart differ by 53, 105, 185 m on average, the same in the Americas and in the rest of the world
Then the globe is turned (it is ours, its poles are free) until the land lies well for a game: open sea from pole to pole at the map's edge, land in every climate. Nothing is cut or moved for that.
Proof: the real Earth's crust (thickness, age of the sea floor) put through the same law gives land and sea right on 95 % of the western and 93 % of the eastern half. Shapes are measured beside the Earth by
s1_measure.py. The map is flat: everything as wide as a shelf, a trench or a bay edge is measured on the map, not on the globe. A world's seed is the number in its name; 4 to 6 minutes on one core."""
import sys, time
import numpy as np
from scipy.ndimage import distance_transform_edt, label, gaussian_filter, minimum_filter
from scipy.spatial import cKDTree
from numba import njit
from .s1_globe import Globe, pixels, KM, directions
from .s1_plates import Plates, noise, _label, _grow, THICK, BORN, RIFT, FIRM, HOT, SEED, NEVER

# --- laws ---------------------------------------------------------------------------------------------------------------------------------------
WATER = 1.335e9                            # km3 in all seas together: sets how high the sea stands
RIDGE, FALL, PLATE = 2560., 2589., 90.     # m, m, km: depth of a ridge, how much deeper the oldest floor lies, thickness of a cold plate
FLOAT = 125.                               # m: one km more crust lifts a continent by so much
PLAIN = 38.5                               # km: crust of an old quiet plain
FREE = 270.                                # m: its height above the sea
HILLS = 150.                               # m: how rough plains are
ROUGH = .7                                 # how different smooth and rough regions are (0: all alike)
BAYS = 50.                                 # km: how far small bays and heads reach in and out, usual
ALONE = 400.                               # m: lone strips and arcs lie so much lower; most of a chain of islands is under water
DEEP = 135.                                # m: how far the mantle below bends the land (up over hot, down over sunken floor)
SHELF = -60.                               # m: shelves are filled up to about here
REACH = 260.                               # km: how far from an edge its push is felt
# --- what a good world is, for choosing the moment and turning the globe -------------------------------------------------------------------------
OPEN, LATER = 5, 2                         # continents to play in, continents kept for later
AGES = range(120, 201, 10)                 # million years after the first day at which we look
# -------------------------------------------------------------------------------------------------------------------------------------------------


def floor_depth(age):
    """Sea floor sinks while it cools (plate model)."""
    k = 31.56 * .8; n = (2 * np.arange(1, 26) - 1.)[:, None]; t = np.linspace(0, 400, 801); d = 1 - 8 / np.pi ** 2 * (np.exp(-k * n ** 2 * np.pi ** 2 * t / PLATE ** 2) / n ** 2).sum(0)
    return -(RIDGE + FALL * np.interp(age, t, d))


def smooth(x): x = np.clip(x, 0, 1); return x * x * (3 - 2 * x)


class Seen:
    """The state of the plates at one moment, as far as the ground needs it."""
    def __init__(s, p):
        p.see(); p.forces(); s.n, s.seed, s.t = p.n, p.seed, p.t; s.owner, s.ground = p.owner, p.ground; s.f = np.stack([p.map(k) for k in range(6)]); s.E, s.V, s.D, s.role, s.kp, s.kq = p.E, p.V, p.D, p.role, p.kp, p.kq
        s.w, s.live, s.over = p.w.copy(), list(p.live), p.over.copy(); s.low = p.slab_low.copy(); s.hot, s.hotpower = p.hot, p.hotpower; s.reach = p.reach; s.log = list(p.log)


def calm(s, wide=160.):
    """Edges on a grid go in steps; their direction, how fast they close and what they do are taken from a stretch of the edge `wide` km to both sides. New arrays, the plates stay as they are."""
    x = Globe(s.n).x; V, role = s.V.copy(), s.role.copy(); pair = s.E[:, 1].astype(int) * 1000 + s.E[:, 2]
    for c in np.unique(pair):
        e = np.flatnonzero(pair == c); y = x[s.E[e, 0]]; p, q = divmod(int(c), 1000); k = min(40, len(e)); d, i = cKDTree(y).query(y, k, distance_upper_bound=2 * wide / KM, workers=-1); d, i = d.reshape(len(e), k), i.reshape(len(e), k); w = np.where(i < len(e), np.exp(-(np.minimum(d, 9) * KM / wide) ** 2), 0); i = np.minimum(i, len(e) - 1)
        n = (w[:, :, None] * s.D[e][i]).sum(1); n -= (n * y).sum(1, keepdims=True) * y; n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9; v = np.cross(s.w[p] - s.w[q], y) * KM; V[e, 0] = (v * n).sum(1); V[e, 1] = np.sqrt(np.maximum((v ** 2).sum(1) - V[e, 0] ** 2, 0))
        role[e] = 1 + np.stack([(w * (s.role[e][i] == r)).sum(1) for r in range(1, 6)]).argmax(0)
    return V, role


class OnGlobe:
    """Where heights are asked for: the cells of a globe (to measure)."""
    def __init__(s, n): s.g = Globe(n); s.x = s.g.x; s.at = s.x; s.area = s.g.area; s.shape = (s.g.N,)
    def moved(s, d, km): y = s.x + d * km / KM; return y / np.linalg.norm(y, axis=1, keepdims=True)
    def distance(s, mask): return s.g.distance(mask)


class OnMap:
    """Or the cells of our flat map, over a globe turned by Q. Lengths are the map's."""
    def __init__(s, Q, h=1024):
        s.h, s.Q = h, Q; d = directions(h).reshape(-1, 3); s.x = d @ Q; s.la, s.lo = np.arcsin(d[:, 2]), np.arctan2(d[:, 1], d[:, 0]); s.at = np.stack([np.cos(s.lo), np.sin(s.lo), s.la], 1); s.area = (np.pi * KM / h) ** 2; s.ball = np.cos(s.la) * s.area; s.shape = (h, 2 * h)
        s.east = np.stack([-np.sin(s.lo), np.cos(s.lo), 0 * s.la], 1); s.north = np.stack([-np.sin(s.la) * np.cos(s.lo), -np.sin(s.la) * np.sin(s.lo), np.cos(s.la)], 1); s.d = d
    def moved(s, d, km): y = s.d + (d[:, :1] * np.cos(s.la)[:, None] * s.east + d[:, 1:2] * s.north) * km / KM; y /= np.linalg.norm(y, axis=1, keepdims=True); return y @ s.Q
    def distance(s, mask): p = s.h // 2; m = np.pad(mask.reshape(s.shape), ((0, 0), (p, p)), mode='wrap'); return (distance_transform_edt(~m)[:, p:-p] * np.pi * KM / s.h).ravel()


def _far(to, m, p):
    if isinstance(to, OnGlobe): return np.linalg.norm(to.x[m] - p, axis=1) * KM
    p = p @ to.Q.T; la, lo = np.arcsin(np.clip(p[:, 2], -1, 1)), np.arctan2(p[:, 1], p[:, 0]); dx = (lo - to.lo[m] + np.pi) % (2 * np.pi) - np.pi; return np.hypot(dx, la - to.la[m]) * KM


def ridge_steps(s, to, y, own, free):
    """A ridge does not run on in one line: it is cut across into pieces that are shifted against each other, along lines in the direction of motion (transform faults; the scars they leave run across whole
    oceans). Too fine for the cells of the plates, so it is added here: stripes around the pole of the two plates' motion, each shifted by its own distance. free: 0 near land and trenches, where nothing
    shifts. Gives shifted places and which they are."""
    d, e = edge_near(s, to, y, own, (4,), 5000); m = np.flatnonzero((e >= 0) & (free > .02)); p, q = s.E[e[m], 1], s.E[e[m], 2]; a, b = np.minimum(p, q), np.maximum(p, q); axis = s.w[a] - s.w[b]; axis /= np.linalg.norm(axis, axis=1, keepdims=True) + 1e-12
    x = y[m]; c = np.clip((x * axis).sum(1), -.9999, .9999); u = np.arccos(c) * KM; pair = (a * 61 + b * 7 + s.seed * 13) % 9973; shift = np.zeros(len(m))
    for wide, far in ((620., 170.), (190., 60.)):                                                                                   # km: width of the stripes, usual shift
        k = np.floor(u / wide + .9 * np.sin(u / wide * 1.3 + pair) + pair * .37).astype(int); r = np.random.default_rng(s.seed + int(wide)).normal(size=4096); shift += far * r[(k * 131 + pair * 17) % 4096]
    t = shift * free[m] / (KM * np.maximum(np.sin(np.arccos(c)), .15)); z = x * np.cos(t)[:, None] + np.cross(axis, x) * np.sin(t)[:, None] + axis * (c * (1 - np.cos(t)))[:, None]; return z, m


def gaussian_share(g, m, km):
    """Share of `m` in the surroundings of every cell, about km wide."""
    a = m.astype('f8')
    for _ in range(max(1, int((km / g.cell) ** 2 / .68))): a = (a + a[g.near].sum(1)) / 9
    return a


def edge_near(s, to, y, own, roles, limit, many=3):
    """For every place: how far to the nearest edge of its own plate with one of these roles, and which one (number in s.E, -1 none). many > 3: also the numbers of so many near ones."""
    x = Globe(s.n).x; d = np.full(len(y), 1e4); k = np.full(len(y), -1); more = np.zeros((len(y), many), 'i4') if many > 3 else None
    for p in s.live:
        e = np.flatnonzero((s.E[:, 1] == p) & np.isin(s.role, roles)); m = np.flatnonzero(own == p)
        if not len(e) or not len(m): continue
        q = x[s.E[e, 0]]; r, i = cKDTree(q).query(y[m], min(many, len(e)), distance_upper_bound=limit / KM, workers=-1); i = i.reshape(len(m), -1); ok = i[:, 0] < len(e); m, i = m[ok], i[ok]; i = np.where(i < len(e), i, i[:, :1])
        z = np.stack([_far(to, m, q[i[:, c]]) for c in range(min(3, i.shape[1]))], 1); d[m] = z.mean(1); k[m] = e[i[:, 0]]
        if many > 3: more[m] = e[np.pad(i, ((0, 0), (0, many - i.shape[1])), mode='edge')]
    return (d, k, more) if many > 3 else (d, k)


def ground(s, to):
    """Heights and everything else at the places `to`, from the state s of the plates. 0 is the sea's surface."""
    g = Globe(s.n); cont = s.ground == 2; t = s.t; A = to.at; area = getattr(to, 'ball', to.area); nz = lambda k, km, o, h: noise(A, s.seed * 77 + k, km, o, h).astype('f8')
    low = s.reach @ s.low / s.reach.sum(1); low = (low - low.mean()) / low.std(); q = Globe(16); d, i = cKDTree(q.x).query(to.x, 12, workers=-1); w = np.exp(-(d / .09) ** 2); dyn = -DEEP * np.tanh((w * low[i]).sum(1) / w.sum(1) * .8)
    # from the cells of the plates to the places asked for; a little bending of the ground gives coasts their finest turns
    wild = np.clip(np.exp(ROUGH * nz(13, 2200, 3, .6) - ROUGH ** 2), .15, 2.2)                         # some coasts are smooth for a thousand kilometres, others are torn to pieces
    y = to.moved(np.stack([nz(k, 230, 6, .8) for k in range(3)], 1) * wild[:, None], BAYS); d, i = cKDTree(g.x).query(y, 6, workers=-1); w = np.exp(-(d * KM / (.62 * g.cell)) ** 2); w /= w.sum(1, keepdims=True); own = s.owner[i[:, 0]]
    land = (w * cont[i]).sum(1) > .5; wc = w * cont[i]; wo = w * ~cont[i]; wc /= np.maximum(wc.sum(1, keepdims=True), 1e-9); wo /= np.maximum(wo.sum(1, keepdims=True), 1e-9); mean = lambda a, q: (q * a[i]).sum(1)
    T = np.where(land, mean(s.f[THICK], wc), mean(s.f[THICK], wo)); first = i[np.arange(len(i)), np.argmax(cont[i], axis=1)]; age = np.clip(t - np.where(land, s.f[BORN][first], mean(s.f[BORN], wo)), 0, 3500); torn = t - s.f[RIFT][first]; torn = np.where(land & (torn < 3000), torn, 9999); hot = t - s.f[HOT][i[:, 0]]; hot = np.where(hot < 3000, hot, 9999); fresh = mean(np.exp(-np.clip(t - s.f[RIFT], 0, 3000) / 45), wc)          # fresh: 1 just torn, 0 long ago
    near_land = gaussian_share(g, cont, 190.); supply = smooth((mean(near_land, w) - .2) / .3)                       # how much mud rivers can bring: much beside a continent, little on a lone strip or an old arc, so those sink (Zealandia, the ridge between Kyushu and Palau)
    fc = to.distance(land); dt, kt = edge_near(s, to, y, own, (1,), 420); du, ku = edge_near(s, to, y, own, (2,), 420); vt, vu = (np.where(k >= 0, s.V[k, 0], 0) for k in (kt, ku))
    if isinstance(to, OnMap):                                                                                       # ridges run in steps
        z, m = ridge_steps(s, to, y, own, smooth(fc / 700) * smooth(np.minimum(dt, du) / 420) * ~land); d, j = cKDTree(g.x).query(z, 4, workers=-1); v = np.exp(-(d * KM / (.62 * g.cell)) ** 2) * (s.ground[j] == 1); good = v.sum(1) > .3 * np.exp(-(d[:, 0] * KM / (.62 * g.cell)) ** 2)
        m, j, v = m[good], j[good], v[good]; age[m] = np.clip(t - (v * s.f[BORN][j]).sum(1) / v.sum(1), 0, 400); own = own.copy(); own[m] = s.owner[j[np.arange(len(j)), v.argmax(1)]]
    of = lambda o: nz(11, 2600, o, .5) * np.sqrt(2 - 2. ** (1 - o)); wide = of(4); hills = (wide + (of(8) - wide) * wild) / np.sqrt(2 - 2. ** -7); small = nz(12, 300, 5, .6)
    # continents: thick crust floats high; thin edges cool, sink and are filled up to shelves; rivers fill what lies below the sea and wear down to it, so the land keeps its height above it
    def high(T, lift):
        h = FLOAT * (T - PLAIN) + FREE - ALONE * (1 - supply) + dyn + HILLS * hills + 450 * fresh * np.clip((33 - T) / 15, 0, 1); fill = (1 - .95 * fresh) * supply * smooth((T - 16.5) / 8); h = np.where(h < SHELF, h + fill * (SHELF + 27 * hills - h) * .93, h)
        return np.where(h < 60, 60 - (60 - h) * np.interp(T, (22, 30), (1, .42)) ** supply, h) + lift
    act = smooth((vu - 5) / 20) * (ku >= 0); dip = act * (1 - smooth((du + 25 * small) / 125))
    # sea floor: by age, thicker where hot spots and arcs built on it, sediment near land, trenches
    sea = floor_depth(age) + 190 * (np.where(T > 26, 26 + 6 * np.tanh((T - 26) / 10), T) - 7) + .5 * dyn + 130 * small + (1500 * np.exp(-fc / 110) + 800 * np.exp(-fc / 380)) * (1 - act) * (1 - smooth(1 - dt / 250) * .9)
    sea -= smooth((vt - 5) / 25) * (2600 * np.exp(-(dt / 55) ** 2) + 900 * np.exp(-(dt / 130) ** 2)); sea = np.where(sea > -400, -400 + (sea + 400) * .7, sea); lift = 0.
    for _ in range(4):
        full = high(T, lift); full = np.where(land, full * (1 - dip) + dip * np.minimum(full, -3800), sea); z0 = sea_level(full, area); lift = .8 * z0
    base = high(np.where(T > 40, 40 + 2.5 * np.tanh((T - 40) / 8), T), lift); base = np.where(land, base * (1 - dip) + dip * np.minimum(base, -3800), sea)
    return dict(full=full - z0, base=base - z0, crust=land, thick=T, age=age, plate=own, torn=torn, hot=hot, far=fc, level=float(z0), y=y)


def sea_level(h, a):
    """Height at which all the water finds room. h in m, a in km2."""
    lo, hi = -3000., 3000.
    for _ in range(40):
        m = (lo + hi) / 2; lo, hi = (m, hi) if (np.maximum(m - h, 0) * a).sum() / 1000 < WATER else (lo, m)
    return lo


# ------------------------------------------------------------------------------------------------------------- continents, and turning the globe
def continents(g, land, neck=150.):
    """Which cells belong together as one continent: joined land, parted where a neck is less than twice `neck` km wide. Number for every land cell (0 the greatest), sizes in million km2."""
    core = land & (g.distance(~land) > neck); lab, size = _label(np.where(core, 0, -1).astype('i4'), g.near); a = size * g.area / 1e6; lab = np.where((lab >= 0) & (a[lab] > .35), lab, -1).astype('i4')
    lab = _grow(lab, g.near, land, 400); rest, n2 = _label(np.where(land & (lab < 0), 0, -1).astype('i4'), g.near); lab = np.where(rest >= 0, rest + len(size), lab); u, c = np.unique(lab[land], return_counts=True); o = np.argsort(-c, kind='stable'); new = np.zeros(lab.max() + 2, int); new[u[o]] = np.arange(len(u))
    return np.where(land, new[lab], -1), c[o] * g.area / 1e6


@njit(cache=True)
def _gap(h, little=.2):
    """The widest stretch of the 72 stripes from pole to pole with hardly any land (million km2, continents counted seven times): how many, where its middle is, land in the two stripes there."""
    best = 0; mid = 0.; run = 0
    for k in range(144):
        run = run + 1 if h[k % 72] < little else 0
        if run > best: best = min(run, 72); mid = k + 1 - best / 2
    if best < 2: k = int(np.argmin(h + np.append(h[1:], h[:1]))); mid = k + 1.
    k = int(round(mid)); return best, mid, h[(k - 1) % 72] + h[k % 72]


def judge(g, land, lab, size, rng, tries=1500):
    """The best way to turn the globe: (points, the turn Q, why). Q @ x is where x comes to lie. Wanted: mild, dry, hot and cold land, open sea at the map's edge (shut: land there), a lonely dry island;
    not wanted: land near the poles, where a flat map draws it out."""
    n = min(len(size), OPEN + LATER); sea_gap = g.distance(land & (size[np.maximum(lab, 0)] > .25)); best = (-1e9, None, None); x = g.x[land]; l = lab[land]; a = g.area / 1e6; isl = np.array([k for k in range(n, min(len(size), 120)) if .002 < size[k] < .35]); ix = np.array([g.x[lab == k].mean(0) for k in isl]) if len(isl) else np.zeros((0, 3))
    if len(isl): ix /= np.linalg.norm(ix, axis=1, keepdims=True); gap = np.array([np.median(sea_gap[lab == k]) for k in isl])
    for _ in range(tries):
        q = np.linalg.qr(rng.normal(size=(3, 3)))[0]; q *= np.sign(np.linalg.det(q)); v = x @ q.T; la = np.degrees(np.arcsin(v[:, 2])); lo = np.arctan2(v[:, 1], v[:, 0]); big = l < n
        h = np.bincount(((lo + np.pi) / (2 * np.pi) * 72).astype(int) % 72, (np.abs(la) < 72) * (1. + 6 * big), 72) * a; wide, mid, shut = _gap(h)
        end = (np.abs(la) > 74).sum() * a
        where = lambda lo_, hi_: np.bincount(l[big & (np.abs(la) > lo_) & (np.abs(la) < hi_)], minlength=n) * a if lo_ >= 0 else np.bincount(l[big & (np.abs(la) < hi_)], minlength=n) * a
        mild, dry, hot, cold = where(36, 58), where(16, 31), where(-1, 10), where(56, 70)
        side = max(np.bincount(l[big & (la * u > 36) & (la * u < 58)], minlength=n).max() * a for u in (1, -1)); o = np.argsort(-mild)[:2]; far = 0
        if len(isl): il = np.degrees(np.arcsin(np.clip(ix @ q[2], -1, 1))); far = ((np.abs(il) > 10) & (np.abs(il) < 27) & (gap > 450)).any()
        p = min(side / 9, 1) * 3 + min(dry.max() / 7, 1) * 2 + min(np.sort(dry)[-2] / 3, 1) + min(hot.max() / 5, 1) * 2 + min(cold.max() / 4, 1) * 1.5 + far * 1.5 + 2.5 * min(wide * 5 / 45, 1) - 1.2 * min(shut / .6, 6) - 1.5 * min(end / 1.2, 4) - 4 * (np.minimum(1 / np.maximum(np.cos(np.radians(la)), .1), 5).mean() - 1.25) - 2 * abs((la[big] > 0).mean() - .58)
        if p > best[0]: turn_ = 2 * np.pi - mid * 2 * np.pi / 72; c, s_ = np.cos(turn_), np.sin(turn_); best = (p, np.array([[c, -s_, 0], [s_, c, 0], [0, 0, 1.]]) @ q, dict({k: round(float(v), 2) for k, v in dict(mild=side, dry=dry.max(), hot=hot.max(), cold=cold.max(), pole=end, shut=shut).items()}, open_sea=5 * wide, lonely=bool(far)))
    return best


def worth(s, rng, tries=800):
    """How good one moment is: five continents with at least 8 % of the land each, the two for later with 4 %, little between; no giant over 40 %; land in all climates; and the best turn of the globe."""
    to = OnGlobe(64); o = ground(s, to); land = o['full'] > 0; lab, size = continents(to.g, land); total = 100 * land.mean(); b, Q, why = judge(to.g, land, lab, size, rng, tries)
    to = OnMap(Q, 256); o = ground(s, to)['full'].reshape(to.shape) > 0; _, info = places(o, to.area, to, s, Q); big = {k: sorted((c['size'] for c in info['continents'] if (c['place'] < 10) == k), reverse=True) for k in (True, False)}
    z = np.array(big[True] + [0] * (OPEN - len(big[True]))); later = np.array(big[False] + [0] * (LATER - len(big[False]))); rest = np.array([i['size_km2'] / 1e6 for i in info['islands']] + [0]); all_ = max((o.reshape(-1) * to.ball).sum() / 1e6, 1e-9)
    p = -60 * (np.maximum(.08 - z / all_, 0).sum() + np.maximum(.04 - later / all_, 0).sum() + max(rest.max() / all_ - .025, 0)) - 30 * max(z.max() / all_ - .4, 0) - .3 * max((rest > .5).sum() - 3, 0) - .5 * abs(total - 29)
    return p + b, Q, dict(why, sizes=[round(float(v), 1) for v in z], later=[round(float(v), 1) for v in later], next=round(float(rest.max()), 1), land=round(float(total), 1), points=[round(float(p), 1), round(float(b), 1)])


# ------------------------------------------------------------------------------------------------------------------------------------- the step
def number(name):
    """The seed of a world: the digits at the end of its name, else something out of its letters."""
    d = ''.join(c for c in name if c.isdigit()); return int(d) if d else sum((i + 1) * ord(c) for i, c in enumerate(name)) % 9973


def history(seed, n=256, ages=AGES, say=True):
    """Lets the plates run and keeps the best moment."""
    p = Plates(seed, n); best = None; rng = np.random.default_rng(seed + 5)
    for a in ages:
        p.run(a); s = Seen(p); v, Q, why = worth(s, rng, 300)
        if say: print(f'   {a} million years: {v:6.1f}', why, flush=True)
        if best is None or v > best[0]: best = (v, s)
    s = best[1]; v, Q, why = worth(s, rng, 3000); return s, Q, dict(why, worth=round(float(v), 2), age=s.t)


def on_map(s, Q, name='', why=None):
    """All layers of this step on our flat map."""
    h = 1024; to = OnMap(Q, h); o = ground(s, to); sh = to.shape; m = {k: v.reshape(sh) for k, v in o.items() if isinstance(v, np.ndarray) and v.shape == (h * 2 * h,)}; km2 = to.area
    hollows(m, km2, nz=noise(to.at, s.seed * 77 + 21, 400, 5, .6).reshape(sh))
    land = m['base'] > 0
    # edges of plates
    V, R = calm(s); d, e, near = edge_near(s, to, o['y'], o['plate'], (1, 2, 3, 4, 5), 2200, 12); own = m['plate']; rim = np.zeros(sh, bool)
    for ax, r in ((0, 1), (0, -1), (1, 1), (1, -1)):
        n = np.roll(own, r, ax); q = n != own
        if ax == 0: q[0 if r == 1 else -1] = False
        rim |= q
    role = np.where(e >= 0, R[e], 0); wet = np.where(e >= 0, (s.kp[e] == 2) | (s.kq[e] == 2), False); edge = np.select([role == 3, ((role == 1) | (role == 2)) & wet, (role == 1) | (role == 2), role == 4, role == 5], [1, 2, 3, 4, 5], 0).reshape(sh); edge = np.where(rim, edge, 0)
    edge = np.where((edge == 4) & ~m['crust'] & (minimum_filter(m['age'], 3, mode='nearest') > 5), 5, edge)                                   # the steps between two pieces of a ridge slide
    push = (np.where(e >= 0, V[near, 0].mean(1), 0) * np.exp(-np.maximum(d - 20, 0) / REACH)).reshape(sh); push = gaussian_filter(push, 1.2, mode=('nearest', 'wrap'))
    place, info = places(m['full'] > 0, km2, to, s, Q, .15)
    la, lo = (lambda v: (np.degrees(np.arcsin(v[:, 2])), np.degrees(np.arctan2(v[:, 1], v[:, 0]))))(s.hot @ Q.T)
    tell = dict(world=name, million_years=s.t, how_good=why, sea_level_moved=o['level'], continents=info, hot_spots=[dict(lat=round(float(a), 1), lon=round(float(b), 1), power=round(float(c), 2)) for a, b, c in zip(la, lo, s.hotpower)],
                plates=[dict(plate=int(p), turn=[round(float(x), 6) for x in Q @ s.w[p]], speed_cm_a_year=round(float(np.linalg.norm(np.cross(Q @ s.w[p], to.d[own.ravel() == p]), axis=1).mean() * KM / 10), 1), share_of_map=round(float((own == p).mean()), 4)) for p in s.live if (own == p).any()],
                collisions=[dict(million_years_ago=s.t - when, km_folded=int(what.split()[5])) for when, what in s.log if what.startswith('continents grow together')], lands_joined=[dict(million_years_ago=s.t - when, million_km2=float(what.split()[5])) for when, what in s.log if what.startswith('land joins') and float(what.split()[5]) > .1], history=s.log)
    return dict(plate=own + 1, crust=m['crust'], crust_age=m['age'], edge=edge, push=push, base=m['base'], place=place, full=m['full'], thick=m['thick'], torn=m['torn'], hot=m['hot']), tell


def hollows(m, km2, nz):
    """Hollows below the sea's surface that no water reaches. The great ones near the ocean: it broke through (Gibraltar, the Bosporus, the gate of Hudson Bay), at most three of them. All others: rivers
    filled them up long ago (Congo, Amazon, West Siberia), or lakes stand in them, which is the work of step 6."""
    full = m['full']; h, w = full.shape; p = w // 4; wrap = lambda a: np.pad(a, ((0, 0), (p, p)), mode='wrap'); low = _wrap_join(label(full <= 0, np.ones((3, 3)))[0]); size = np.bincount(low.ravel()) * km2; size[0] = 0; open_ = size[low] > 1e7; far, at = distance_transform_edt(~wrap(open_), return_indices=True); opened = 0
    for k in np.argsort(-size)[1:]:
        if size[k] <= 0: break
        z = low == k; i = np.flatnonzero(z); d = far[:, p:-p][z] * np.sqrt(km2)
        if size[k] > 1.5e5 and d.min() < 260 and opened < 3 and full[z].mean() < -15:
            opened += 1; r, c = np.unravel_index(i[np.argmin(d)], full.shape); r2, c2 = at[0][r, c + p], at[1][r, c + p] - p; n = int(3 * max(abs(r2 - r), abs(c2 - c), 1)) + 1; t = np.linspace(0, 1, n); side = np.hypot(r2 - r, c2 - c); y, x = r + (r2 - r) * t, c + (c2 - c) * t
            b = nz[np.clip(y.astype(int), 0, h - 1), x.astype(int) % w]; b = (b - b[0] * (1 - t) - b[-1] * t) * np.sin(np.pi * t) * min(side * .3, 4) / max(side, 1e-6); y, x = y + b * (c2 - c), x - b * (r2 - r)
            for yy, xx in zip(y, x):
                for a in range(-2, 3):
                    for e in range(-2, 3):
                        q, u = int(round(yy)) + a, int(round(xx)) + e; v = np.hypot(q - yy, u - xx)
                        if 0 <= q < h and v < 1.6:
                            for f in ('full', 'base'): m[f][q, u % w] = min(m[f][q, u % w], -45 + 12 * v)
        else:
            for f in ('full', 'base'): q = m[f][z]; m[f][z] = np.where(q < 0, 3 + 15 * np.exp(q / 60), q)


def _wrap_join(lab):
    """Parts that meet across the map's edge are one."""
    to = np.arange(lab.max() + 1)
    def root(a):
        while to[a] != a: a = to[a]
        return a
    for a, b in zip(lab[:, 0], lab[:, -1]):
        if a and b: a, b = root(a), root(b); to[max(a, b)] = min(a, b)
    return np.array([root(a) for a in range(len(to))])[lab]


def places(land, km2, to, s, Q, small=.05):
    """Numbers for the lands: 1 to 5 the continents, 11 and 12 those kept for later, 20 and up the islands, greatest first."""
    g = Globe(128); h = land.shape[0]; L = land[np.clip(((90 - g.lat) / 180 * h).astype(int), 0, h - 1), ((g.lon + 180) / 360 * 2 * h).astype(int) % (2 * h)]; lab, size = continents(g, L); on = lab[pixels(to.d, 128)].reshape(land.shape); on = np.where(land, on, -1)
    i = distance_transform_edt(~((on >= 0) & land), return_distances=False, return_indices=True); parts, k = label(land, np.ones((3, 3))); parts = _wrap_join(parts)
    alone = np.ones(parts.max() + 1, bool); alone[np.unique(parts[on >= 0])] = False; on = np.where(land & ~alone[parts], on[tuple(i)], -1); new = np.unique(parts[land & alone[parts]]); extra = np.full(parts.max() + 1, -1); extra[new] = len(size) + np.arange(len(new)); on = np.where(land & alone[parts], extra[parts], on)
    lat = np.degrees(to.la).reshape(land.shape); lon = np.degrees(to.lo).reshape(land.shape); ball = np.cos(np.radians(lat)) * km2 / 1e6; area = np.bincount(on[land], ball[land]); order = np.argsort(-area, kind='stable'); n = min(OPEN + LATER, len(order)); info = []
    for _ in range(4):                                                                                                       # a smaller piece that hangs on a continent by a neck is a part of it
        top = np.isin(on, order[:n]) & land; done = True
        for q in order[n:n + 60]:
            z = (on == q)
            if area[q] < .05 or not z.any(): continue
            r = np.zeros_like(z); 
            for ax, k in ((0, 1), (0, -1), (1, 1), (1, -1)): r |= np.roll(z, k, ax)
            r &= top
            if r.sum() >= 2: on[z] = np.bincount(on[r]).argmax(); done = False
        if done: break
    area = np.bincount(on[land], ball[land], len(area)); order = np.argsort(-area, kind='stable'); order = order[area[order] > 0]
    for q in order[:n]:
        z = on == q; a = ball[z]; l = lat[z]; x = to.d.reshape(land.shape + (3,))[z]; c = (x * a[:, None]).sum(0); share = lambda f: round(float(a[f].sum()), 1)
        info.append(dict(q=int(q), size=round(float(area[q]), 1), on_the_map=round(float(z.sum() * km2 / 1e6), 1), lat=round(float(np.degrees(np.arcsin(c[2] / np.linalg.norm(c))))), lon=round(float(np.degrees(np.arctan2(c[1], c[0])))), mild=share((abs(l) > 36) & (abs(l) < 58)), dry=share((abs(l) > 16) & (abs(l) < 31)), hot=share(abs(l) < 10), cold=share(abs(l) > 58)))
    # kept for later: the two the others need least (small ones, the more so the larger `small`; never the only home of a climate)
    import itertools
    def loss(two):
        rest = [v for j, v in enumerate(info) if j not in two]; return sum(min(max(v[c] for v in rest) / f, 1) * w for c, f, w in (('mild', 9, 3), ('dry', 7, 2), ('hot', 5, 2), ('cold', 4, 1))) + .25 * sum(min(v['size'] / 15, 1) for v in rest) + small * sum(v['size'] for v in rest)
    two = max(itertools.combinations(range(n), min(LATER, max(n - 1, 0))), key=loss) if n > LATER else (); code = np.zeros(len(area), int); a = b = 0
    for j, v in enumerate(info):
        if j in two: b += 1; v['place'] = 10 + b
        else: a += 1; v['place'] = a
        code[v.pop('q')] = v['place']
    for j, q in enumerate(order[n:]): code[q] = min(20 + j, 255)
    place = np.where(land, code[on], 0); far = to.distance(np.isin(place, [v['place'] for v in info])).reshape(land.shape); isl = []
    for q in range(20, min(20 + len(order) - n, 255)):
        z = place == q
        if not z.any(): continue
        isl.append(dict(place=q, size_km2=round(float(ball[z].sum() * 1e6)), lat=round(float(lat[z].mean()), 1), lon=round(float(np.degrees(np.arctan2(np.sin(np.radians(lon[z])).mean(), np.cos(np.radians(lon[z])).mean()))), 1), km_to_a_continent=round(float(far[z].min()))))
    lone = [v for v in isl if 10 < abs(v['lat']) < 27 and 1500 < v['size_km2'] < 3e5 and v['km_to_a_continent'] > 350]; lone = max(lone, key=lambda v: v['km_to_a_continent'] - .002 * v['size_km2'], default=None)
    return place, dict(continents=info, islands=isl[:60], lonely_dry_island=lone)


def run(w, n=256):
    from world import LAYERS
    t = time.time(); s, Q, why = history(number(w.name), n); print(f'   {time.time() - t:.0f} s;', why); layers, tell = on_map(s, Q, w.name, why)
    for k, v in layers.items():
        if k in LAYERS: w.put(k, v)
    w.tell('plates', tell); return layers, tell
