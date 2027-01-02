"""Twenty metres of the first forest: the real ground of world 8 by the brook, and everything that lies and grows on it, by rule.

    python3 land.py             # about a minute, writes game/assets/great/floor/floor.bin and floor.json

x goes east, z goes south, metres from MIDDLE, which is a spot of the land (metres from its north-west corner). The sun stands in the south.
The final piece is 20 x 20 m round the middle; the same rules, sown thinner, go on to WIDE, and bare ground with trunks to FAR.
"""
import json, os, sys
import numpy as np
from scipy import ndimage as nd
import forms as F

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "../../../../game/assets/great/floor")
LAND = os.environ.get("GROUND", "/mnt/project-files/world-system/ground/land-world8-246_1209")
MIDDLE = (2494, 4950)
WIDE, FAR, CELL = 32., 112., 1 / 16
N = int(2 * WIDE / CELL)
STORM = np.array([.80, -.60])                                # the way all trees fell: to the north-east
rnd = np.random.default_rng(246)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(long, seed, shape=(N, N), cell=CELL):
    n = nd.gaussian_filter(np.random.default_rng(seed).standard_normal(shape), long / cell / 3, mode="reflect")
    return n / n.std()


# ---------------------------------------------------------------- the ground

def read():
    box = json.load(open(LAND + "/land.json"))["box"]
    p = json.load(open(LAND + "/3_6/ground.json"))
    z = np.load(LAND + "/3_6/ground.npz")
    x0 = int(MIDDLE[0] + box[0] - p["box"][0] + p["margin"])
    z0 = int(MIDDLE[1] + box[1] - p["box"][1] + p["margin"])
    R = int(FAR) + 12
    s = np.s_[z0 - R:z0 + R + 1, x0 - R:x0 + R + 1]
    h, w = z["z"][s].astype(float), z["water"][s].astype(float)
    wet = np.isfinite(w) & (w > h - .02)
    i = nd.distance_transform_edt(~wet, return_distances=False, return_indices=True)
    w = nd.gaussian_filter(w[tuple(i)], 4)
    return R, nd.gaussian_filter(h, .9), w, z["damp"][s] / 250., wet


R, RH, RW, RD, RWET = read()
LEVEL = RW[R, R]


def bilinear(T, i, j):
    i, j = np.clip(i, 0, T.shape[0] - 1.001), np.clip(j, 0, T.shape[1] - 1.001)
    a, b = np.floor(i).astype(int), np.floor(j).astype(int)
    u, v = i - a, j - b
    return (T[a, b] * (1 - v) + T[a, b + 1] * v) * (1 - u) + (T[a + 1, b] * (1 - v) + T[a + 1, b + 1] * v) * u


BENT = nd.spline_filter(RH, 3)


def ask(table, x, z, order=3):
    x, z = np.asarray(x, float), np.asarray(z, float)
    if order == 1 or x.size < 50:                            # single spots need not be that smooth
        return bilinear(table, z + R, x + R)
    return nd.map_coordinates(BENT if table is RH else table, [z + R, x + R], order=order, mode="nearest", prefilter=table is not RH)


g = (np.arange(N) + .5) * CELL - WIDE
GX, GZ = np.meshgrid(g, g)
H = ask(RH, GX, GZ) - LEVEL
W = ask(RW, GX, GZ, 1) - LEVEL
side = H - W
under = side < 0
shore = nd.distance_transform_edt(~under) * CELL - nd.distance_transform_edt(under) * CELL      # metres from the water's edge, under water below 0
damp = np.clip(ask(RD, GX, GZ, 1) + .35 * np.exp(-np.clip(shore, 0, None) / 2.2), 0, 1)

TREES = [  # x, z, thick at the height of a chest (m), kind, seed
    (4.6, -3.6, .94, "beech", 3), (-2.3, -2.2, .40, "oak", 8), (7.7, 5.6, .15, "beech", 5), (1.9, 9.1, .19, "beech", 6), (9.3, -9.0, .22, "oak", 9), (.3, -9.4, .13, "beech", 12)]
LOG = dict(a=np.array([-.3, 5.3]), long=8.6, r=.34)
LOG["b"] = LOG["a"] + STORM * LOG["long"]
WAY = np.array([[14, -13.], [10.2, -6.0], [8.0, -.9], [5.2, -.9], [2.4, .8], [-.6, 1.5], [-3.2, 1.0], [-6.0, 1.2]])      # where deer go down to drink


def line_far(P, x, z):
    """metres to a bent line, and how far along it one is"""
    best = np.full(np.shape(x), 1e9); along = np.zeros(np.shape(x)); s = 0
    for a, b in zip(P[:-1], P[1:]):
        d = b - a; L = np.hypot(*d)
        t = np.clip(((x - a[0]) * d[0] + (z - a[1]) * d[1]) / L ** 2, 0, 1)
        q = np.hypot(x - a[0] - d[0] * t, z - a[1] - d[1] * t)
        along = np.where(q < best, s + t * L, along); best = np.minimum(best, q); s += L
    return best, along


def curve(P, n=12):
    from scipy.interpolate import CubicSpline
    t = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]
    return CubicSpline(t, P)(np.linspace(0, t[-1], n * len(P)))


WAY = curve(WAY)
dry = smooth(.0, .5, shore)
H = H + dry * (.050 * noise(2.6, 1) + .022 * noise(.9, 2) + .008 * noise(.35, 3))
# the outside of the bend is cut, the inside is a slope of gravel
cut = smooth(4.5, 1.0, GZ) * (GX > -7) * smooth(1.6, .0, np.abs(shore - .1))
H = np.where(cut > 0, H + cut * (.34 * smooth(.0, .32, shore) * np.exp(-np.clip(shore - .35, 0, None) / 1.1) - .16 * smooth(.0, -.5, shore)), H)
# pool and rush: shallow over stones in the middle of the picture, deep above and below
rush = np.exp(-((GZ - .5 - .25 * GX) / 3.0) ** 2)
deep = np.clip(W - H, 0, None)
H = np.where(shore < 0, W - np.minimum(deep, .55 * deep + .12) * (1 - rush) - rush * (.05 + .10 * smooth(0, -2.5, shore)) + .035 * noise(.5, 4) * smooth(0, -.6, shore), H)
# the water's edge is no drawn line: small bays, humps and steps
H += np.exp(-(shore / .55) ** 2) * (.055 * noise(.7, 41) + .040 * noise(.28, 42)) * (1 - .4 * cut)
# an old pit and its mound, where the fallen trunk once stood
pit, hump = LOG["a"] - STORM * 1.55, LOG["a"] - STORM * .25
q = np.array([-STORM[1], STORM[0]])
for c, much, along_, across in ((pit, -.42, .75, 1.2), (hump, .46, .62, 1.45)):
    u = (GX - c[0]) * STORM[0] + (GZ - c[1]) * STORM[1]; v = (GX - c[0]) * q[0] + (GZ - c[1]) * q[1]
    H += much * np.exp(-(u / along_) ** 2 - (v / across) ** 2) * smooth(-.1, .6, shore)
for (x, z, t, kind, s) in TREES:                             # a tree lifts the ground round it
    d = np.hypot(GX - x, GZ - z)
    H += t * .30 * np.exp(-(d / (t * 2.6 + .2)) ** 2) * smooth(-.3, .3, shore)
way_far, way_s = line_far(WAY, GX, GZ)
trod = smooth(.48, .18, way_far + .06 * noise(.5, 9)) * smooth(-.4, .1, shore)
H -= trod * (.045 + .07 * smooth(1.5, .2, shore))


def sample(T, x, z):
    return bilinear(T, (np.asarray(z, float) + WIDE) / CELL - .5, (np.asarray(x, float) + WIDE) / CELL - .5)


def ground(x, z):
    x, z = np.asarray(x, float), np.asarray(z, float)
    i = np.maximum(np.abs(x), np.abs(z)) < WIDE - .3
    return np.where(i, sample(H, x, z), ask(RH, x, z) - LEVEL)


def water(x, z):
    return ask(RW, x, z, 1) - LEVEL


def way_up(x, z, e=.12):
    return F.unit(np.stack([ground(x - e, z) - ground(x + e, z), np.full(np.shape(x), 2 * e), ground(x, z - e) - ground(x, z + e)], -1))


# ---------------------------------------------------------------- what is solid: trunks, roots, the log, stones
solid = []                                                   # (paint, shape): baked where they stand
full = np.zeros((N, N), np.float32)                          # what stands on the ground, 0 to 1, for shade and so that nothing grows through it
mossy = np.zeros((N, N), np.float32)


def stamp(T, x, z, r, much=1.):
    for a, b, c in zip(np.atleast_1d(x), np.atleast_1d(z), np.broadcast_to(r, np.shape(np.atleast_1d(x)))):
        i, j, k = int((b + WIDE) / CELL), int((a + WIDE) / CELL), int(c / CELL) + 1
        s = np.s_[max(0, i - k):i + k + 1, max(0, j - k):j + k + 1]
        if T[s].size:
            T[s] = np.maximum(T[s], much * (np.hypot(GX[s] - a, GZ[s] - b) < c))


def coat(m, y0=None, high=.5, base=0., seed=1, lie=False):
    """moss: on what looks up, on the north side, near the ground, in cushions with gaps. lie: old wood, mostly covered"""
    v, n = m["v"], m["n"]
    north = -n[:, 2]
    k = base + .75 * smooth(.15, .85, n[:, 1]) + .25 * smooth(-.2, .8, north) * (n[:, 1] > -.3)
    if y0 is not None:
        k = k + 1.15 * smooth(high * (1.0 + .6 * np.clip(north, -1, 1)), .0, v[:, 1] - y0) * (.45 + .55 * smooth(-.6, .5, north)) - .45
    k = k + .30 * F.lump(v, seed + 40, .55) + .16 * F.lump(v, seed + 41, .17)
    m["c"][:, 1] = np.clip((k - .42) * 2.2, 0, 1)
    m["c"][:, 0] *= np.clip(.50 + 1.7 * np.clip(v[:, 1] - ground(v[:, 0], v[:, 2]), 0, .3), 0, 1)      # dark where it goes into the ground
    wet = water(v[:, 0], v[:, 2]) + .05
    m["c"][:, 1] *= smooth(.0, .08, v[:, 1] - wet)
    return m


LINES = {}                                                   # where the middle of a trunk is at a part of its height


def tree_foot(x, z, t, kind, s, real=True):
    r = np.random.default_rng(s)
    n = {True: 7, False: 4}[t > .3]
    a0 = r.uniform(0, 6.28)
    arms = [(a0 + k * 2 * np.pi / n + r.normal() * .22, t * r.uniform(1.1, 2.1), r.uniform(.17, .27), t * r.uniform(1.3, 2.4)) for k in range(n)]
    y = float(ground(x, z))
    lean = (-.07, .02) if (x, z) == (-2.3, -2.2) else tuple(r.normal(size=2) * .015)
    m = F.trunk(t / 2 * 1.02, 21. if t > .3 else 13., arms, s, lean=lean, tip=.9, ridges=.07 if kind == "oak" else .0, sides=96 if t > .3 else 48)
    tall = 21. if t > .3 else 13.
    LINES[(x, z)] = lambda k: F.bowed(k * tall, tall, lean, .10, s)
    m = F.moved(m, (x, y, z))
    # the foot follows the ground it stands on, or roots hang over a bank
    near = smooth(.5, .0, m["v"][:, 1] - y)
    m["v"][:, 1] += near * (np.clip(ground(m["v"][:, 0], m["v"][:, 2]) - y, -.5, .5))
    solid.append((kind, coat(m, y, .45 + .5 * t, -.05 if kind == "beech" else .06, s)))
    stamp(full, x, z, t * .75)
    for (d, reach, wide, high) in arms:
        for fork in range(2 if t > .3 and r.random() < .55 else 1):
            st = np.array([x, z]) + np.array([np.cos(d), np.sin(d)]) * (t * .5 + reach * .30)
            rad = t * r.uniform(.15, .22) * (1 - .3 * fork)
            p, q_, _ = F.root_line(st, d + fork * r.choice([-1, 1]) * .5, t * r.uniform(4.0, 7.5), ground, r, rad)
            p[0, 1] += .03
            keep = p[:, 1] + q_ > ground(p[:, 0], p[:, 2]) - .10
            last = len(keep) - np.argmax(keep[::-1])
            if last < 5:
                continue
            m = F.tube(p[:last], q_[:last], 10, .85, seed=s + fork, rough=.16)
            solid.append((kind, coat(m, base=.05 if kind == "beech" else .12, seed=s + 3)))
            show = (p[:, 1] + q_ * .8 > ground(p[:, 0], p[:, 2]))
            stamp(full, p[show, 0], p[show, 2], q_[show] * .9)


for t in TREES:
    if t is not TREES[0]:
        tree_foot(*t)


def grown_beech(x, z, t, kind, s):
    """the tree from tools/art/great/trees: it brings its trunk and eight root arms. What its roots do farther out is ours, and where nothing may grow."""
    import trimesh
    g = trimesh.load(OUT + "/../trees/beech_0.glb").geometry["wood_fine"]
    v, _ = trimesh.sample.sample_surface(g.submesh([np.where(g.triangles_center[:, 1] < 1.0)[0]], append=True), 60000, seed=4)
    y = float(ground(x, z)) - .05
    v = v + [x, y, z]
    v = v[v[:, 1] > ground(v[:, 0], v[:, 2]) - .01]
    stamp(full, v[:, 0], v[:, 2], .035)
    stamp(full, x, z, t * .5)
    a = np.degrees(np.arctan2(v[:, 2] - z, v[:, 0] - x)); far = np.hypot(v[:, 0] - x, v[:, 2] - z)
    r = np.random.default_rng(s)
    found = []
    for d in range(-180, 180, 6):                            # where its arms go under
        k = np.abs((a - d + 180) % 360 - 180) < 4
        if k.any():
            found.append((float(np.percentile(far[k], 99)), d))
    found.sort(reverse=True)
    used = []
    for reach, d in found:
        if len(used) >= 5 or any(abs((d - o + 180) % 360 - 180) < 52 for o in used):
            continue
        used.append(d)
        w = np.radians(d)
        st = np.array([x, z]) + np.array([np.cos(w), np.sin(w)]) * (reach - .12)
        p, q_, _ = F.root_line(st, w, r.uniform(1.8, 4.2), ground, r, r.uniform(.055, .085))
        p[:3, 1] -= [.07, .035, .01]                         # it comes up again out of the ground
        keep = p[:, 1] + q_ > ground(p[:, 0], p[:, 2]) - .10
        last = len(keep) - np.argmax(keep[::-1])
        if last > 5:
            solid.append(("beech", coat(F.tube(p[:last], q_[:last], 10, .85, seed=s + len(used), rough=.16), base=.22, seed=s + 3 + len(used))))
            show = p[:, 1] + q_ * .8 > ground(p[:, 0], p[:, 2])
            stamp(full, p[show, 0], p[show, 2], q_[show] * .9)
    return [x, y, z]


BEECH = grown_beech(*TREES[0])


def log():
    r = np.random.default_rng(77)
    L, n = LOG["long"], 44
    s = np.linspace(.35, L, n)
    c = LOG["a"] + STORM * s[:, None] + np.array([-STORM[1], STORM[0]]) * (.16 * np.sin(s * .55))[:, None]
    rad = LOG["r"] * np.interp(s, [0, L], [1.0, .62])
    y = nd.gaussian_filter1d(ground(c[:, 0], c[:, 1]), 5) + rad * .52
    y -= .30 * smooth(1.3, .2, s) + .10 * smooth(L - 1.6, L, s)                    # its foot has sunk into the mound, its broken end into the leaves
    p = np.stack([c[:, 0], y, c[:, 1]], 1)
    m = F.tube(p, rad, 26, .92, seed=5, rough=.10, cap=False)
    m = F.splintered(m, p, rad, .92, 9)
    m = coat(m, base=.20, seed=7)
    m["c"][:, 1] *= smooth(L - .1, L - .9, (m["v"][:, [0, 2]] - LOG["a"]) @ STORM)      # torn wood is the last thing moss takes
    solid.append(("dead", m))
    for k, (u, e, l) in enumerate(((3.1, 1, .7), (5.6, -1, .55), (7.2, 1, .4))):      # stubs, each on its own side and place
        i = int(np.argmin(np.abs(s - u)))
        d = F.unit(np.array([STORM[0] * .7 - STORM[1] * e * .6, .55, STORM[1] * .7 + STORM[0] * e * .6]))
        solid.append(("dead", coat(F.tube(p[i] + d * np.linspace(rad[i] * .6, rad[i] + l, 6)[:, None], np.linspace(.07, .045, 6), 9, seed=k, rough=.2), base=.1, seed=k)))
    stamp(full, c[:, 0], c[:, 1], rad * .9)
    return p, rad, s


LP, LR, LS = log()


def stones():
    put = [(-3.5, 3.3, .85, 1), (-2.6, 3.95, .50, 2), (-3.9, 4.3, .42, 3), (6.9, -.9 - 1.6, .62, 4), (7.5, -2.0, .36, 5), (-1.1, -5.2, .70, 6), (-.45, -5.7, .34, 7), (3.1, 6.9, .48, 8)]
    for _ in range(4000):                                    # in the brook: most in the rush
        if len(put) > 130:
            break
        x, z = rnd.uniform(-14, 2), rnd.uniform(-13, 13)
        s = float(sample(shore, x, z)); k = float(sample(rush, x, z))
        big = rnd.choice([.16, .26, .42, .62], p=[.5, .3, .15, .05])
        if -6 < s < .25 and rnd.random() < .12 + k and all(np.hypot(x - a, z - b) > (big + c) * .46 for a, b, c, _ in put):
            put.append((x, z, big, len(put)))
    for _ in range(26):
        x, z = rnd.uniform(-26, 26, 2)
        if max(abs(x), abs(z)) > 11 and sample(shore, x, z) > .5:
            put.append((x, z, rnd.choice([.3, .5, .9]), len(put)))
    kinds = {f: [F.stone(50 + k, f) for k in range(7)] for f in (3, 4)}
    for (x, z, size, s) in put:
        m = F.plainer(kinds[4 if size > .45 else 3][s % 7], 760 if size > .55 else 400 if size > .3 else 190)
        m = F.moved(dict(m, c=m["c"].copy()), (0, 0, 0), s * 2.1, size)
        low = m["v"][:, 1].min()
        y = float(ground(x, z)) - low - size * .17
        m["v"] = m["v"] + [x, y, z]
        sunk = sample(shore, x, z) < .2
        solid.append(("rock", coat(m, base=-.22 if sunk else .02 if size > .4 else -.1, seed=s)))
        stamp(full, x, z, size * .42)
    return put


STONES = stones()

# ---------------------------------------------------------------- what lies where
thick = lambda m: nd.gaussian_filter(full, m / CELL)
hollow = np.clip((nd.gaussian_filter(H, .9 / CELL) - H) / .07, -1, 2)
slope = np.hypot(*np.gradient(nd.gaussian_filter(H, 1.5), CELL))
beside = np.clip(nd.gaussian_filter(full, .16 / CELL) * 2.2 - full, 0, 1)      # leaves gather against whatever stops them
patchy = noise(1.7, 20) * .6 + noise(.6, 21) * .4
litter = .74 + .34 * hollow + .5 * beside + .17 * patchy - .55 * smooth(.55, 1.1, slope) - .55 * trod
litter *= smooth(.02, .45, shore + .10 * noise(.4, 22))
humps = -hollow * .55 + .5 * noise(1.2, 30) + .25 * noise(.35, 31)
foot = np.zeros((N, N))
for (x, z, t, kind, s) in TREES:                             # the damp side of a trunk is the north, away from the noon sun
    foot = np.maximum(foot, smooth(t * 3.2 + .5, t, np.hypot(GX - x, (GZ - z + t * .7))))
moss = smooth(.55, 1.15, humps * .8 + .95 * foot + .55 * np.clip(nd.gaussian_filter(full, .3 / CELL) * 1.5, 0, 1) + .45 * (damp - .6) + .30 * smooth(1.6, .3, shore) * (GZ < 4))
moss *= smooth(.02, .2, shore) * (1 - trod) * (1 - .8 * smooth(.5, 1.2, hollow))
bare = np.clip(.9 * trod + smooth(.45, .9, slope) * smooth(.0, .1, shore) + .25 * smooth(.9, 1.6, noise(1.1, 33)), 0, 1)
bar = smooth(2.0, 5.5, GZ) * smooth(1.5, .2, shore + .25 * noise(.8, 34)) * (GX > -9)
gravel = np.clip(smooth(.14, -.05, shore) + bar, 0, 1)
old = smooth(.5, .95, damp + .18 * noise(1.4, 35) + .22 * hollow)
litter = np.clip(litter, 0, 1.3) * (1 - .9 * np.clip(gravel, 0, 1)) * (1 - .55 * moss)
LAYERS = np.stack([litter * (1 - old), litter * old, moss, gravel], -1).clip(0, 1)
H += .035 * beside * dry + .018 * moss * dry                  # and that lifts the ground a little
occ = np.clip(1 - .75 * nd.gaussian_filter(full, .10 / CELL) - .55 * nd.gaussian_filter(full, .38 / CELL) - .10 * np.clip(hollow, 0, 2), .25, 1)
# how much sky the place sees: gaps between the crowns, and the open strip over the brook
gaps = smooth(.4, 1.5, noise(7., 50))
GAP = np.array([-21., 17.]); GAP_R = 11.                     # an old giant fell there, and light comes in
in_gap = smooth(GAP_R + 3, GAP_R - 4, np.hypot(GX - GAP[0], GZ - GAP[1]))
sky = np.clip(.30 + .5 * in_gap + .55 * np.exp(-(np.clip(shore + 3.2, 0, None) / 4.5) ** 2) + .42 * gaps, 0, 1)
busy = nd.maximum_filter(full, 3) > .5


def put_ground():
    def axis():
        a = [0.]
        while a[-1] < FAR:
            d = a[-1]
            a.append(d + (.11 if d < 11 else min(.11 + (d - 11) * .07, 5.)))
        a = np.array(a)
        return np.r_[-a[:0:-1], a]
    x = axis(); z = axis()
    X, Z = np.meshgrid(x, z)
    Y = ground(X, Z)
    blend = smooth(WIDE - 4, WIDE - .5, np.maximum(abs(X), abs(Z)))
    Y = Y * (1 - blend) + (ask(RH, X, Z) - LEVEL) * blend
    P = np.stack([X, Y, Z], -1)
    m = F.sheet(P, np.zeros(X.shape + (2,)))
    if m["n"][:, 1].mean() < 0:
        m["n"] = -m["n"]
    m = F.facing(m)
    near = np.maximum(abs(X), abs(Z)) < WIDE - .5
    far_shore = water(X, Z) - Y
    c = np.stack([np.where(near, sample(LAYERS[..., k], X, Z), np.where(far_shore > 0, [0, 0, 0, 1][k], [.72, .22, .05, 0][k])) for k in range(4)], -1)
    b = np.where(near, sample(bare, X, Z), .05)
    dm = np.where(near, sample(damp, X, Z), .5)
    m["c"] = c.reshape(-1, 4)
    m["uv"] = np.stack([b, dm], -1).reshape(-1, 2)
    m["uv2"] = np.stack([np.where(near, sample(occ, X, Z), .95), np.where(near, sample(sky, X, Z), np.where(far_shore > -2, .75, .36))], -1).reshape(-1, 2)
    return m


# ---------------------------------------------------------------- what grows and lies about
crowds = {}                                                  # name: list of (x, y, z, turn 3x3, extra 4)


def add(name, x, z, yaw, big, up=None, y=None, extra=(1, 0, 0, 0), sink=0.):
    u = np.array([0., 1, 0]) if up is None else up
    t = np.array([np.cos(yaw), 0, -np.sin(yaw)])
    t = F.unit(t - u * (t @ u))
    b = np.cross(t, u)
    M = np.stack([t, u, b], 1) * big
    crowds.setdefault(name, []).append(np.r_[M[0], x, M[1], (float(ground(x, z)) if y is None else y) - sink, M[2], z, extra])


def sow(name, many, much, room, wide=WIDE - 2, thin=10., kinds=4, big=(.8, 1.2), lie=0., bunch=None, sink=0., after=None, tint=(.85, 1.12)):
    """much(x, z): how well it grows there, 0 to 1. In the final piece as dense as it is, farther out thinner. bunch: (how many together, how near)"""
    n = 0
    X = rnd.uniform(-wide, wide, (many * 14, 2))
    k = much(X[:, 0], X[:, 1]) * np.where(np.abs(X).max(1) < thin + 1.5, 1, .45)
    X = X[rnd.random(len(X)) < k]
    for p in X:
        if n >= many:
            break
        c = 1 if bunch is None else rnd.integers(1, bunch[0] + 1)
        for j in range(c):
            x, z = p + (rnd.normal(size=2) * bunch[1] if j else 0)
            i, l = int((z + WIDE) / CELL), int((x + WIDE) / CELL)
            w = max(1, int(room / CELL))
            if not (w < i < N - w and w < l < N - w) or busy[i - w:i + w + 1, l - w:l + w + 1].any() or sample(shore, x, z) < .06:
                continue
            busy[i - w:i + w + 1, l - w:l + w + 1] = True
            s = rnd.uniform(*big)
            up = F.unit(np.array([0, 1., 0]) * (1 - lie) + way_up(x, z) * lie)
            f = rnd.integers(kinds)
            add(f"{name}_{f}", x, z, rnd.uniform(0, 6.28), s, up, extra=(rnd.uniform(*tint), rnd.random(), 0, 0), sink=sink)
            if after:
                after(x, z, s)
            n += 1
    return n


S_ = lambda T: (lambda x, z: sample(T, x, z))
fernish = np.clip(smooth(.35, 1.1, noise(3.2, 60) + 1.3 * (damp - .55) + 1.5 * np.exp(-((GX - 2.6) ** 2 + (GZ - 4.9) ** 2) / 3) + 1.1 * np.exp(-((GX + 1.2) ** 2 + (GZ + 5.6) ** 2) / 4) + .9 * np.exp(-((GX - 6.6) ** 2 + (GZ + 4.4) ** 2) / 3)) * (1 - trod * 1.5) * smooth(.25, .7, shore) * (1 - bar), 0, 1)
sorrelish = np.clip(smooth(.0, .8, 1.1 * moss + .6 * foot + .35 * noise(1.5, 61) + .5 * (damp - .5) - .35 * sky) * (1 - trod * 2) * smooth(.15, .5, shore) * (1 - bar), 0, 1)
grassish = np.clip(smooth(.42, .8, sky + .22 * noise(1.3, 62)) * smooth(.08, .3, shore) * (1 - trod * 1.2) * (1 - .8 * bar), 0, 1)
young = np.clip(smooth(.1, 1.0, noise(4, 63) + .5 * sky) * smooth(.5, 1, shore) * (1 - trod * 2), 0, 1)
counts = {}
counts["fern"] = sow("fern", 270, S_(fernish), .22, bunch=(4, .55), big=(.7, 1.4), lie=.35)
counts["sapling"] = sow("sapling", 120, S_(young), .10, bunch=(4, .6), big=(.6, 1.5), kinds=7)
counts["sedge"] = sow("sedge", 170, lambda x, z: 3 * sample(smooth(1.3, .3, shore) * smooth(.10, .2, shore) * (1 - bar * .6), x, z), .10, big=(.8, 1.25), kinds=3, lie=.3, bunch=(4, .22))
counts["sorrel"] = sow("sorrel", 1600, S_(sorrelish), .07, bunch=(11, .26), big=(.8, 1.25), lie=.9, sink=.004)
counts["grass"] = sow("grass", 950, S_(grassish), .05, bunch=(9, .25), big=(.7, 1.25), lie=.5)
counts["toad"] = sow("toad", 22, lambda x, z: sample(np.clip(2.5 * beside + .5 * foot, 0, 1) * (1 - trod) * smooth(.3, .6, shore), x, z), .05, bunch=(3, .22), big=(.7, 1.1), kinds=3)
for _ in range(9000):                                        # pebbles where the water has sorted them, leaves that have drifted to the edge
    x, z = rnd.uniform(-15, 6), rnd.uniform(-15, 15)
    d = float(sample(shore, x, z))
    if not -.9 < d < .5:
        continue
    b = .5 + .5 * np.sin(z * 1.7 + 2.2 * np.sin(z * .61 + x)); q_ = float(sample(rush, x, z))
    if rnd.random() < .45 * b + .35 * q_ + .30 * float(sample(bar, x, z)):
        size = float(np.clip(rnd.lognormal(-2.45, .45), .035, .24))
        add(f"pebble_{rnd.integers(4)}", x, z, rnd.uniform(0, 6.28), size, y=float(ground(x, z)) + size * .10, extra=(rnd.uniform(.75, 1.2), 0, 0, 0))
    elif -.45 < d < .03 and rnd.random() < .42 * (1 - b) * (1 - q_) + .02:
        y = float(water(x, z)) + .006
        if y > float(ground(x, z)) - .01:
            cell = rnd.integers(8) if rnd.random() < .7 else rnd.integers(8, 16)
            add(f"leaf_{rnd.integers(0, 2)}", x, z, rnd.uniform(0, 6.28), .072 * rnd.uniform(.75, 1.2), np.array([0, 1., 0]), y=y, extra=(rnd.uniform(.6, 1.0), cell, rnd.random(), 0))
# twigs: along the storm's way, none over another
for _ in range(1300):
    x, z = rnd.uniform(-16, 16, 2)
    l = rnd.choice([.25, .5, .95], p=[.45, .35, .20])
    if sample(shore, x, z) < .2 or sample(trod, x, z) > .5:
        continue
    yaw = np.arctan2(-STORM[1], STORM[0]) + rnd.normal() * .38
    px = x + np.linspace(-.5, .5, 9) * l * np.cos(yaw); pz = z - np.linspace(-.5, .5, 9) * l * np.sin(yaw)
    i, j = ((pz + WIDE) / CELL).astype(int), ((px + WIDE) / CELL).astype(int)
    if busy[i, j].any():
        continue
    busy[i, j] = True
    y = ground(px, pz)
    along_ = F.unit(np.array([px[-1] - px[0], y[-1] - y[0], pz[-1] - pz[0]]))
    up = F.unit(np.cross(along_, np.cross([0, 1, 0], along_)))
    kind = {.25: 0, .5: 1, .95: 2}[float(l)]
    add(f"twig_{kind}", x, z, yaw, 1., up, y=float(y.mean()) + .009)


def leaves():
    """single dry leaves on top of the painted ones: many where leaves gather, some on moss, stones' shoulders and the path, and in the brook against stones"""
    for wide, many in ((11.5, 26000), (20., 16000)):
        x, z = rnd.uniform(-wide, wide, (2, many))
        k = sample(litter, x, z) * .85 + .10 + .25 * sample(beside, x, z)
        k *= (sample(shore, x, z) > .08) * (sample(full, x, z) < .5)
        if wide > 12:
            k *= np.maximum(abs(x), abs(z)) > 11.5
        s = rnd.random(many) < k
        x, z = x[s], z[s]
        up = F.unit(way_up(x, z) + rnd.normal(size=(len(x), 3)) * [.16, 0, .16])
        y = ground(x, z)
        wet = sample(old, x, z)
        kind = np.where(rnd.random(len(x)) < .22 + .5 * wet, 0, rnd.integers(1, 4, len(x)))
        for a, b, c, u, w, f in zip(x, z, y, up, wet, kind):
            cell = rnd.integers(8) if rnd.random() < .72 else rnd.integers(8, 16)
            big = (.070 if cell < 8 else .092 if cell < 14 else .07) * rnd.uniform(.75, 1.2)
            add(f"leaf_{f}", a, b, rnd.uniform(0, 6.28), big, u, y=c + .002, extra=(rnd.uniform(.62, 1.12) * (1 - .30 * w), cell, rnd.random(), 0))


leaves()
solid_at = lambda i, e: LP[i] + np.array([STORM[1] * -e, 0, STORM[0] * e]) * LR[i]
r = np.random.default_rng(3)
for k, u in enumerate(np.arange(1.3, 8.0, .78)):             # young trees in a row on the dead one
    i = int(np.argmin(np.abs(LS - u - r.normal() * .1)))
    add(f"sapling_{k % 5}", LP[i, 0] + r.normal() * .04, LP[i, 2] + r.normal() * .04, r.uniform(0, 6.28), r.uniform(.45, 1.25), y=LP[i, 1] + LR[i] * .85, extra=(r.uniform(.9, 1.1), r.random(), 0, 0))
for k in range(26):                                          # sorrel in its moss
    i = r.integers(3, len(LP) - 2); e = r.normal() * .35
    n = F.unit(np.array([-STORM[1] * e, np.sqrt(max(.1, 1 - e * e)), STORM[0] * e]))
    p = LP[i] + n * LR[i] * .93
    add(f"sorrel_{k % 4}", p[0], p[2], r.uniform(0, 6.28), r.uniform(.6, .95), n, y=p[1], extra=(1.05, r.random(), 0, 0))
yaw0 = np.arctan2(STORM[0], STORM[1])
for k, u in enumerate((2.0, 2.22, 2.47, 4.3, 4.52)):         # shelves that grew while it stood: now upright like plates in a rack, across the trunk
    i = int(np.argmin(np.abs(LS - u)))
    out = np.array([-STORM[1], .25, STORM[0]]); out = F.unit(out)
    up = np.array([STORM[0], 0, STORM[1]])
    M = np.stack([np.cross(up, out), up, out], 1) * r.uniform(.8, 1.35)
    p = LP[i] + out * LR[i] * .90
    crowds.setdefault("shelf_0", []).append(np.r_[M[0], p[0], M[1], p[1], M[2], p[2], 1, 0, 0, 0])
for k, (u, hh) in enumerate(((3.3, .10), (3.48, -.06), (3.62, .14), (5.2, .05), (5.36, .18), (6.3, .0))):      # and young ones, level
    i = int(np.argmin(np.abs(LS - u)))
    o = np.array([-STORM[1], 0, STORM[0]])
    M = np.stack([np.cross([0, 1., 0], o), [0, 1., 0], o], 1) * r.uniform(.5, .9)
    a = np.arcsin(np.clip(hh / LR[i], -.8, .8))
    p = LP[i] + o * LR[i] * np.cos(a) * .92 + [0, hh, 0]
    crowds.setdefault("shelf_1", []).append(np.r_[M[0], p[0], M[1], p[1], M[2], p[2], 1.1, 0, 0, 0])
for k, (u, e) in enumerate(((1.1, -.5), (1.25, -.75), (4.9, -.6), (5.05, -.85), (6.8, .5), (2.8, -.8))):
    i = int(np.argmin(np.abs(LS - u)))
    n = F.unit(np.array([-STORM[1] * e, np.sqrt(1 - e * e), STORM[0] * e]))
    p = LP[i] + n * LR[i] * .93
    add(f"toad_{k % 3}", p[0], p[2], r.uniform(0, 6), r.uniform(.8, 1.2), F.unit(n + [0, 1.5, 0]), y=p[1])


def ivy():
    """up the oak by the brook and out over the ground round it"""
    x, z, t, _, s = TREES[1]
    wood, green = [], []
    m = [p for k, p in solid if k == "oak"][0]
    from scipy.spatial import cKDTree
    T = cKDTree(m["v"])
    for k in range(13):
        a = r.uniform(0, 6.28) if k > 8 else r.uniform(2.6, 5.6)
        y = np.linspace(.02, r.uniform(.8, 3.6), 16)
        a = a + np.cumsum(r.normal(size=16) * .10)
        y0 = float(ground(x, z))
        p = np.stack([x + np.cos(a) * t * .55 - .07 * y, y0 + y, z + np.sin(a) * t * .55 + .02 * y], 1)
        _, i = T.query(p)
        p = nd.gaussian_filter1d(m["v"][i] + m["n"][i] * .006, 1, axis=0)
        w, l = F.ivy_line(k, p, m["n"][i]); wood.append(w); green.append(l)
    for k in range(16):
        a = r.uniform(0, 6.28); d = a
        p = [np.array([x + np.cos(a) * t * 1.1, z + np.sin(a) * t * 1.1])]
        for _ in range(int(r.uniform(8, 20))):
            d += r.normal() * .22; p.append(p[-1] + .09 * np.array([np.cos(d), np.sin(d)]))
        p = np.array(p)
        ok = (sample(shore, p[:, 0], p[:, 1]) > .1) & (sample(full, p[:, 0], p[:, 1]) < .5)
        e = len(ok) if ok.all() else int(np.argmin(ok))
        if e < 5:
            continue
        p = p[:e]
        w, l = F.ivy_line(40 + k, np.stack([p[:, 0], ground(p[:, 0], p[:, 1]) + .008, p[:, 1]], 1), way_up(p[:, 0], p[:, 1])); wood.append(w); green.append(l)
    return F.join(wood), F.join(green)


STEMS = []                                                   # what one can walk into


def wood_round():
    """the trees farther out, until the haze has them: (x, z, thick, how it leans x, z). Old ones far apart, between them some of middle age, and the young in
    groups, where once a giant fell and let light in. Never in the water, the camp or the gap"""
    put = [(a, b, c) for a, b, c, _, _ in TREES]
    out = []

    def may(x, z, t, room):
        if max(abs(x), abs(z)) < 10.5 or np.hypot(x, z) > 100 or np.hypot(x - 24, z + 52) < 13 or np.hypot(x - GAP[0], z - GAP[1]) < GAP_R + (2 if t > .2 else -3):
            return False
        return ground(x, z) > water(x, z) + .25 and not any((x - a) ** 2 + (z - b) ** 2 < (room + .9 * (c + t)) ** 2 for a, b, c in put)

    def stand(x, z, t):
        much = .018 if t > .3 else .035 if rnd.random() < .78 else .13
        put.append((x, z, t)); out.append((x, z, t, *(rnd.normal(size=2) * much)))

    for many, lo, hi, room in ((150, .50, .98, 6.2), (210, .22, .48, 3.0)):
        n = 0
        for _ in range(9000):
            x, z = rnd.uniform(-100, 100, 2); t = rnd.uniform(lo, hi)
            if n < many and may(x, z, t, room):
                stand(x, z, t); n += 1
    for _ in range(95):                                      # the groups: all of one age, the thickest in the middle
        x, z = rnd.uniform(-100, 100, 2)
        age, wide = rnd.uniform(.055, .15), rnd.uniform(1.3, 3.6)
        for _ in range(int(rnd.integers(3, 15))):
            d = np.abs(rnd.normal()) * wide; w = rnd.uniform(0, 6.28)
            a, b, t = x + d * np.cos(w), z + d * np.sin(w), age * rnd.uniform(.65, 1.25) * (1.2 - .25 * min(d / wide, 2))
            if may(a, b, t, .42):
                stand(a, b, t)
    STEMS.extend([(a, b, c) for a, b, c in put if max(abs(a), abs(b)) < 18])
    return out


BOWS = [.15, .7, .3, 1.1, .5, 1.5]


def far_trees():
    shapes = {}
    for k in range(6):
        q_ = np.random.default_rng(k)
        arms = [(a * 2.1 + q_.normal() * .3, .5, .3, .7) for a in range(3)]
        for end, sides, rows in (("", 14, (5, 30, 12)), ("~1", 8, (2, 7, 5)), ("~2", 5, (2, 2, 3))):
            m = F.trunk(.25, 24., arms, 100 + k, sides=sides, ridges=.0, rows=rows, bow=BOWS[k], tip=.9)
            m["c"][:, 1] = np.clip(1.0 - m["v"][:, 1] / .7 - .5 * m["n"][:, 2], 0, 1) * .9
            m["c"][:, 0] = np.clip(.55 + .6 * m["v"][:, 1], 0, 1)
            shapes[f"trunk_{k}" + end] = m
    for (x, z, t, lx, lz) in wood_round():
        k = rnd.integers(6)
        w = t / .5
        h = float(np.clip(.45 + 1.1 * t, .4, 1.25))
        a = rnd.uniform(0, 6.28); c, s = np.cos(a) * w, np.sin(a) * w
        M = np.array([[c, lx, s], [0, h, 0], [-s, lz, c]])
        crowds.setdefault(f"trunk_{k}", []).append(np.r_[M[0], x, M[1], float(ground(x, z)) - .04, M[2], z, rnd.uniform(.8, 1.1), float(k % 3 == 0), 0, 0])
        def line(q, k=k, c=c, s=s, lx=lx, lz=lz):
            bx, bz = F.bowed(q * 24., 24., (0, 0), BOWS[k], 100 + k)
            return c * bx + s * bz + lx * 24 * q, -s * bx + c * bz + lz * 24 * q
        crown(x, z, t, 24 * h, rnd, line)
    for (x, z, t, _, _) in TREES[1:]:                        # the first one brings its own
        crown(x, z, t, 21. if t > .3 else 13., rnd, LINES[(x, z)])
    return shapes


def crown(x, z, t, tall, r, line):
    """boughs in flat steps, as beeches hold them. Light falls through by a picture of its own (see light.gdshaderinc), so these throw no shade.
    line: where the trunk is. Its top must sit in leaves: a bare one with a single bough through it draws a cross on the sky"""
    n = int(np.clip(8 + 130 * t, 12, 78) * (1 if np.hypot(x, z) < 55 else .55))
    wide = 1.3 + 4.6 * t ** .7
    low = .42 if t > .22 else .30
    for k in range(n):
        s = low + (1 - low) * (k + r.random()) / n
        a = k * 2.4 + r.normal() * .4
        d = wide * np.sqrt(1 - ((s - low) / (1.06 - low)) ** 2) * r.uniform(.25, 1.0)
        up = F.unit(np.array([np.cos(a) * .28, 1, np.sin(a) * .28]) + r.normal(size=3) * .14)
        lx, lz = line(s)
        add("bough", x + lx + np.cos(a) * d, z + lz + np.sin(a) * d, -a + r.normal() * .5, r.uniform(1.7, 3.0), up, y=float(ground(x, z)) + s * tall, extra=(r.uniform(.8, 1.15), r.integers(4), 0, 0))

    for k in range(7):                                       # the top: boughs that start at the trunk and rise
        s, a = .84 + .15 * k / 6, k * 2.4 + r.normal() * .3
        lx, lz = line(s)
        steep = r.uniform(.5, 1.3) + .15 * k
        add("bough", x + lx, z + lz, -a, r.uniform(1.3, 1.9) * (.75 if t < .2 else 1.15), F.unit(np.array([-np.cos(a) * steep, 1, -np.sin(a) * steep])), y=float(ground(x, z)) + s * tall, extra=(r.uniform(.85, 1.15), r.integers(4), 0, 0))


def low_boughs():
    """a few real boughs that hang into the picture, from the trees that stand round the piece"""
    for k, (x, z, y, a) in enumerate(((7.7, 5.6, 2.9, 2.7), (7.7, 5.6, 3.5, 4.6), (1.9, 9.1, 3.1, 4.4), (.3, -9.4, 2.7, 1.2), (9.3, -9.0, 3.3, 2.5), (1.9, 9.1, 3.7, 5.6), (.3, -9.4, 3.3, 2.4))):
        for s in range(3):
            b = a + (s - 1) * .42
            add(f"spray_{(k + s) % 3}", x + np.cos(b) * (.12 + .5 * s), z + np.sin(b) * (.12 + .5 * s), -b, r.uniform(.9, 1.35), F.unit(np.array([np.cos(b) * .1, 1, np.sin(b) * .1])), y=float(ground(x, z)) + y + .12 * s, extra=(r.uniform(.9, 1.1), r.random(), 0, 0))


low_boughs()
IW, IL = ivy()
shapes = far_trees()
for k in range(4):
    shapes[f"fern_{k}"] = F.fern(k, [9, 12, 7, 11][k], [.62, .78, .5, .70][k])
    shapes[f"sorrel_{k}"] = F.sorrel(k, [20, 26, 15, 30][k], [.11, .14, .09, .15][k])
    shapes[f"grass_{k}"] = F.grass(k, [16, 22, 12, 26][k], [.20, .27, .16, .24][k], .0045)
    shapes[f"leaf_{k}"] = F.litter_leaf(k, k)
    shapes[f"fern_{k}~1"] = F.fern(k, [9, 12, 7, 11][k], [.62, .78, .5, .70][k], plain=True)
    shapes[f"sorrel_{k}~1"] = F.sorrel(k, [20, 26, 15, 30][k], [.11, .14, .09, .15][k], plain=True)
    shapes[f"grass_{k}~1"] = F.grass(k, [9, 12, 7, 14][k], [.20, .27, .16, .24][k], .0075, parts=2)
    l = shapes[f"leaf_{k}"]; P = l["v"].reshape(5, 5, 3)[::2, ::4]; U = l["uv"].reshape(5, 5, 2)[::2, ::4]
    shapes[f"leaf_{k}~1"] = F.sheet(P, U)
for k in range(3):
    shapes[f"sedge_{k}"] = F.grass(20 + k, 46, .46, .008, (1.5, 2.6), .06)
    shapes[f"sedge_{k}~1"] = F.grass(20 + k, 24, .46, .013, (1.5, 2.6), .06, parts=2)
    shapes[f"toad_{k}"] = F.toadstools(k, [5, 9, 3][k])
    shapes[f"twig_{k}"] = F.twig(k, [.25, .5, .95][k])
    w, l = F.spray(k)
    shapes[f"spray_{k}"], shapes[f"spray_{k}_wood"] = l, w
for k in range(7):
    w, l = F.sapling(k, [.32, .5, .24, .62, .42, 1.25, 1.7][k], [6, 9, 5, 11, 8, 20, 26][k], (4, 7) if k < 5 else (6, 10), .062 if k < 5 else .072)
    shapes[f"sapling_{k}"], shapes[f"sapling_{k}_wood"] = l, w
    shapes[f"sapling_{k}~1"] = F.sapling(k, [.32, .5, .24, .62, .42, 1.25, 1.7][k], [6, 9, 5, 11, 8, 20, 26][k], (4, 7) if k < 5 else (6, 10), .062 if k < 5 else .072, plain=True)[1]
for k in range(4):
    shapes[f"pebble_{k}"] = F.plainer(F.stone(70 + k, 3), 120)
shapes["shelf_0"], shapes["shelf_1"] = F.shelf(1), F.shelf(4, .12)
P = np.stack(np.meshgrid(np.linspace(0, 1, 4), np.linspace(-.5, .5, 3)), -1)
shapes["bough"] = F.sheet(np.stack([P[..., 0], -.22 * P[..., 0] ** 2 - .25 * P[..., 1] ** 2, P[..., 1]], -1), np.stack([P[..., 1] + .5, 1 - P[..., 0]], -1))
P = P[::2, [0, 3]]
shapes["bough~1"] = F.sheet(np.stack([P[..., 0], -.22 * P[..., 0] ** 2 - .25 * P[..., 1] ** 2, P[..., 1]], -1), np.stack([P[..., 1] + .5, 1 - P[..., 0]], -1))
for m in shapes.values():
    m.setdefault("uv2", None)


def shells(m, least=.12):
    """the part of a shape that moss covers, for the coat of tiny leaves (moss.gdshader)"""
    k = m["c"][:, 1][m["i"]].max(1) > least
    i = m["i"][k]
    if not len(i):
        return None
    u, j = np.unique(i, return_inverse=True)
    return dict(v=m["v"][u], n=m["n"][u], uv=m["uv"][u], c=m["c"][u], i=j.reshape(-1, 3))


def squares(m, wide):
    """a big shape cut into squares, so that what lies behind one's back costs nothing"""
    c = m["v"][m["i"]].mean(1)[:, [0, 2]]
    q = np.floor(c / wide).astype(int)
    far = np.abs(c).max(1) > 2 * wide if wide > 8 else np.zeros(len(c), bool)      # wide ground far out needs no small squares: each is one more draw
    q[far] = np.floor(c[far] / (4 * wide)).astype(int) + 1000
    out = []
    for s in np.unique(q, axis=0):
        u, j = np.unique(m["i"][(q == s).all(1)], return_inverse=True)
        out.append({k: (m[k][u] if k != "i" else j.reshape(-1, 3)) for k in m if m[k] is not None})
    return out


G = put_ground()
by = {}
for k, m in solid:
    by.setdefault(k, []).append(m)
parts = {}                                                   # name: how many squares


def lay(name, m, wide):
    q = squares(m, wide)
    parts[name] = len(q)
    shapes.update({f"{name}@{k}": p for k, p in enumerate(q)})


for k, v in by.items():
    lay("solid_" + k, F.join(v), 12. if k == "rock" else 200.)
coats = [shells(m) for _, m in solid if np.abs(m["v"][:, [0, 2]].mean(0)).max() < 16]
near = (np.abs(G["v"][:, [0, 2]]).max(1) < 12)
gm = dict(G, c=np.stack([G["uv2"][:, 0], G["c"][:, 2] * near * (1 - .6 * np.clip(G["c"][:, 0], 0, 1)), 0 * near, 1. * near], 1))
coats.append(shells(gm, .30))
lay("moss", F.join([c for c in coats if c is not None]), 4.)
lay("ground", G, 12.)
shapes["ivy"], shapes["ivy_wood"] = IL, IW


def put_water():
    a = np.arange(-FAR, FAR + .1, 1.0); a = a[(abs(a) <= 100)]
    X, Z = np.meshgrid(a, a)
    Y = water(X, Z)
    m = F.sheet(np.stack([X, Y, Z], -1), np.stack([X, Z], -1))
    if m["n"][:, 1].mean() < 0:
        m["n"] = -m["n"]
    m = F.facing(m)
    low = Y - (ask(RH, X, Z) - LEVEL) > -.45                 # only where there is water, and a little under the bank
    low = nd.binary_dilation(low & (nd.distance_transform_edt(~RWET[R - 100:R + 101, R - 100:R + 101]) < 5))
    m["i"] = m["i"][low.reshape(-1)[m["i"]].all(1)]
    return m


shapes["water"] = put_water()

# ---------------------------------------------------------------- out
from PIL import Image
blob, told, at = [], dict(shapes={}, crowds={}), 0


def give(a, t):
    global at
    b = np.ascontiguousarray(a, t).tobytes()
    blob.append(b); at += len(b)
    return [at - len(b), len(b)]


for name, m in shapes.items():
    d = dict(v=give(m["v"], "<f4"), n=give(m["n"], "<f4"), uv=give(m["uv"], "<f4"), c=give(m["c"], "<f4"), i=give(m["i"][:, ::1], "<i4"))
    if m.get("uv2") is not None:
        d["uv2"] = give(m["uv2"], "<f4")
    told["shapes"][name] = d
SQ = 8.
total = 0
for name, rows in crowds.items():
    a = np.array(rows, np.float32)
    wood_ = name.startswith(("trunk", "bough"))
    far_ = np.hypot(a[:, 3], a[:, 11]) > (44 if wood_ else 999)          # nobody walks out there, so big squares will do
    sq = np.floor(a[:, [3, 11]] / np.where(far_, 50., 12. if wood_ else SQ)[:, None]).astype(int)
    for s in np.unique(np.c_[sq, far_], axis=0):
        told["crowds"].setdefault(name, []).append(give(a[(sq == s[:2]).all(1) & (far_ == s[2])], "<f4"))
    total += len(a) * len(shapes[name]["i"])
M4 = lambda T: nd.zoom(T, .25, order=1)
flow = np.stack(np.gradient(-nd.gaussian_filter(np.where(under, W - H, 0), 8)), 0)
Image.fromarray((np.stack([M4(sky), M4(occ), M4(np.clip(-shore / 4, 0, 1)), M4(rush)], -1).clip(0, 1) * 255).astype("uint8")).save(OUT + "/spot.png")
h16 = ((H + 8) / 16 * 65535).clip(0, 65535)
told["parts"] = parts
told["tables"] = dict(layers=give((LAYERS * 255 + .5).astype("u1"), "u1"), more=give((np.stack([bare, damp, occ, sky], -1).clip(0, 1) * 255 + .5).astype("u1"), "u1"), high=give(np.stack([H, H - W], -1), "<f2"))
told.update(beech=BEECH, wide=WIDE, middle=MIDDLE, level=LEVEL, trees=[list(map(float, t[:3])) for t in TREES], log=[LP[0].tolist(), LP[-1].tolist()], stems=[[float(q[0]), float(q[1]), float(q[2])] for q in STEMS], stones=[list(map(float, s[:3])) for s in STONES[:8]], n=N, height=give(H.astype(np.float32), "<f4"))
open(OUT + "/floor.bin", "wb").write(b"".join(blob))
json.dump(told, open(OUT + "/floor.json", "w"))
print({k: len(v) for k, v in crowds.items()})
print("water level in the piece", W.min(), W.max())
print("counts", counts, "instanced triangles", total, {k: len(m["i"]) for k, m in shapes.items() if k.startswith(("ivy", "water"))}, at // 1000000, "MB")
import sys
if "map" in sys.argv:
    c = (LAYERS[..., :1] * [.6, .4, .2] + LAYERS[..., 1:2] * [.35, .22, .12] + LAYERS[..., 2:3] * [.2, .5, .1] + LAYERS[..., 3:] * [.5, .5, .5]) * occ[..., None] + full[..., None] * .5
    c[under] = c[under] * .6 + [0, .1, .25]
    for n_, col in (("fern", (0, 1, 0)), ("sorrel", (.6, 1, .5)), ("grass", (1, 1, 0)), ("sapling", (0, 1, 1)), ("sedge", (1, .5, 0))):
        for k, rows in crowds.items():
            if k.startswith(n_):
                for q_ in rows:
                    i, j = int((q_[11] + WIDE) / CELL), int((q_[3] + WIDE) / CELL); c[i - 1:i + 2, j - 1:j + 2] = col
    s = np.s_[N // 2 - 200:N // 2 + 200, N // 2 - 200:N // 2 + 200]
    gy, gx = np.gradient(H[s]); c = c[s] * (1 - 5 * gy - 4 * gx)[..., None].clip(.3, 1.6)
    Image.fromarray((c.clip(0, 1) * 255).astype("uint8")).resize((1200, 1200), 0).save(sys.argv[2])
