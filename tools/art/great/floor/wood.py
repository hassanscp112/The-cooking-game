"""The first forest on 200 x 200 m round its camp: nothing in it is placed by hand but the 20 m of land.py, which lie in its middle unchanged.

    python3 land.py && python3 wood.py        # two minutes, writes game/assets/great/floor/wood/ : one file a tile, the shapes, the overview
    python3 wood.py map OUT.png               # and a map to look at

Every number here is a law and its constants; what lies where comes out of the real ground (height, water, damp), the trees of the grey ride and noise that
belongs to the place on the planet, not to this cut of it. So any other 200 m can be made by changing the box.
x goes east, z south, metres from land.py's MIDDLE. Tiles are 32 m. SEEN is the wood round about that one only looks into.
"""
import json, os, sys, zlib, shutil, time
import numpy as np
from scipy import ndimage as nd
from scipy.spatial import cKDTree
import forms as F

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "../../../../game/assets/great/floor/wood")
LAND = os.environ.get("GROUND", "/mnt/project-files/world-system/ground/land-world8-246_1209")
MIDDLE = (2494, 4950)
CAMP = np.array([24., -52.])
TILE = 32
X0, Z0, NT = -96, -160, 7                                    # where one walks: 7 x 7 tiles
RING = 3                                                     # so many tiles of wood round about
C, EDGE = 1 / 8, 8                                           # the cells of the fields, metres of margin round the walked part
N = int((NT * TILE + 2 * EDGE) / C)
BX, BZ = X0 - EDGE, Z0 - EDGE
SX, SZ, SEEN = X0 - RING * TILE, Z0 - RING * TILE, (NT + 2 * RING) * TILE
STORM = np.array([.80, -.60])
t00 = time.time()


def say(*a):
    print("%5.1f s" % (time.time() - t00), *a, flush=True)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------- the land

def read():
    box = json.load(open(LAND + "/land.json"))["box"]
    p = json.load(open(LAND + "/3_6/ground.json"))
    z = np.load(LAND + "/3_6/ground.npz")
    i = int(MIDDLE[1] + box[1] - p["box"][1] + p["margin"]) + SZ - 24
    j = int(MIDDLE[0] + box[0] - p["box"][0] + p["margin"]) + SX - 24
    n = SEEN + 49
    s = np.s_[i:i + n, j:j + n]
    h, w = z["z"][s].astype(float), z["water"][s].astype(float)
    assert h.shape == (n, n)
    wet = np.isfinite(w) & (w > h - .02)
    k = nd.distance_transform_edt(~wet, return_distances=False, return_indices=True)
    w = nd.gaussian_filter(w[tuple(k)], 4)
    h = nd.gaussian_filter(h, .9)
    a, b = -(SZ - 24), -(SX - 24)
    return h - w[a, b], w - w[a, b], z["damp"][s] / 250., wet, w[a, b]


RH, RW, RD, RWET, LEVEL = read()


def of_land(T, x, z, order=1):
    v = nd.map_coordinates(T, [np.atleast_1d(z).astype(float) - (SZ - 24), np.atleast_1d(x).astype(float) - (SX - 24)], order=order, mode="nearest")
    return v if np.ndim(x) else v[0]


def noise(long, seed, x0=BX, z0=BZ, n=N, cell=C):
    """noise that belongs to the place: white noise per block of 32 m of the land, blurred. -1 to 1 is its usual step"""
    while long / cell > 24:                                  # wide waves need no small cells
        k = 4
        m = n // k + 2 * 40
        T = noise(long, seed, x0 - 40 * cell * k, z0 - 40 * cell * k, m, cell * k)
        i = (np.arange(n) + .5) / k - .5 + 40
        return nd.map_coordinates(T, np.meshgrid(i, i, indexing="ij"), order=1)
    s = long / cell / 3
    pad = int(4 * s) + 2
    a, b = int(round(z0 / cell)) - pad, int(round(x0 / cell)) - pad
    m, B = n + 2 * pad, int(round(32 / cell))
    W = np.empty((m, m), np.float32)
    for i in range(a // B, (a + m - 1) // B + 1):
        for j in range(b // B, (b + m - 1) // B + 1):
            w = np.random.default_rng([seed, i + 5000, j + 5000, B]).standard_normal((B, B), np.float32)
            i0, j0 = i * B - a, j * B - b
            p, q = max(0, -i0), max(0, -j0)
            e, f = min(B, m - i0), min(B, m - j0)
            W[i0 + p:i0 + e, j0 + q:j0 + f] = w[p:e, q:f]
    return nd.gaussian_filter(W, s)[pad:-pad, pad:-pad] * (2 * np.sqrt(np.pi) * s)


g = (np.arange(N) + .5) * C
GX, GZ = np.meshgrid(BX + g, BZ + g)
GX, GZ = GX.astype(np.float32), GZ.astype(np.float32)


def sample(T, x, z):
    i = np.clip((np.asarray(z, float) - BZ) / C - .5, 0, N - 1.001); j = np.clip((np.asarray(x, float) - BX) / C - .5, 0, N - 1.001)
    a, b = i.astype(int), j.astype(int)
    u, v = i - a, j - b
    return (T[a, b] * (1 - v) + T[a, b + 1] * v) * (1 - u) + (T[a + 1, b] * (1 - v) + T[a + 1, b + 1] * v) * u


def line_far(P, x, z):
    """metres to a line, and which of its points is nearest"""
    d, i = cKDTree(P).query(np.stack([np.ravel(x), np.ravel(z)], 1))
    return d.reshape(np.shape(x)), i.reshape(np.shape(x))


def finely(P, step=.25):
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]
    t = np.arange(0, s[-1], step)
    return np.stack([np.interp(t, s, P[:, k]) for k in (0, 1)], 1)


def cheapest(cost, a, b, cell, x0, z0):
    """the way from a to b that costs least over a table of costs"""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import dijkstra
    n, m = cost.shape
    I = np.arange(n * m).reshape(n, m)
    r, c, w = [], [], []
    for di, dj in ((0, 1), (1, 0), (1, 1), (1, -1)):
        p = np.s_[:n - di, max(0, -dj):m - max(0, dj)]; q = np.s_[di:, max(0, dj):m + min(0, dj)]
        e = (cost[p] + cost[q]) * .5 * np.hypot(di, dj)
        r += [I[p].ravel(), I[q].ravel()]; c += [I[q].ravel(), I[p].ravel()]; w += [e.ravel(), e.ravel()]
    G = coo_matrix((np.concatenate(w), (np.concatenate(r), np.concatenate(c))), (n * m, n * m)).tocsr()
    to = lambda p: int(np.clip((p[1] - z0) / cell, 0, n - 1)) * m + int(np.clip((p[0] - x0) / cell, 0, m - 1))
    _, pre = dijkstra(G, indices=to(a), return_predecessors=True)
    out, k = [], to(b)
    while k >= 0:
        out.append((x0 + (k % m + .5) * cell, z0 + (k // m + .5) * cell)); k = pre[k]
    P = np.array(out[::-1])
    return finely(np.stack([nd.gaussian_filter1d(P[:, k], 2.5) for k in (0, 1)], 1))


# the brook's own line, which way it runs, how it bends
wetd = nd.distance_transform_edt(RWET)
lab, _ = nd.label(RWET)
near_it = np.argwhere(RWET); main = lab == lab[tuple(near_it[np.argmin(((near_it - [24 - SZ, 24 - SX]) ** 2).sum(1))])]      # the one that runs through the middle
ends_ = np.argwhere(main & (wetd > wetd.max() * .3))
half = ends_[:, 0] - ends_[:, 1] * 0
a, b = ends_[np.argmin(ends_.sum(1))], ends_[np.argmax(ends_.sum(1))]
BROOK = cheapest(np.where(main, 1 + 30. / (.3 + wetd) ** 2, 900.), (b[1] + 0., b[0] + 0.), (a[1] + 0., a[0] + 0.), 1., 0., 0.)[::-1] + [SX - 24 - .5, SZ - 24 - .5]
if of_land(RW, *BROOK[0]) < of_land(RW, *BROOK[-1]):
    BROOK = BROOK[::-1]
BROOK = np.stack([nd.gaussian_filter1d(BROOK[:, k], 14) for k in (0, 1)], 1)
RUN = F.unit(np.gradient(BROOK, axis=0))
turn = nd.gaussian_filter1d((RUN[:, 0] * np.gradient(RUN[:, 1]) - RUN[:, 1] * np.gradient(RUN[:, 0])) / .25, 16)      # + : to the right of where it runs (z goes south)
RIFFLE = np.where(np.diff(np.sign(turn)) != 0)[0]            # a brook is shallow between two bends and deep in them
keep = []
for k in RIFFLE:
    if not keep or (k - keep[-1]) * .25 > 16:
        keep.append(k)
RIFFLE = np.array(keep)
say("brook", len(BROOK) * .25, "m, riffles at", BROOK[RIFFLE].round().tolist())

ROAD = finely(np.load(HERE + "/from_grey.npz")["road"].astype(float))

# ---------------------------------------------------------------- the shape of the ground
H = nd.map_coordinates(RH, [GZ - (SZ - 24), GX - (SX - 24)], order=3, mode="nearest")
W = of_land(RW, GX, GZ)
inner = smooth(27., 31.5, np.maximum(np.abs(GX), np.abs(GZ)))      # 0: land.py's own piece, which has its ground already
camp_far = np.hypot(GX - CAMP[0], GZ - CAMP[1])
flat = smooth(13, 5, camp_far) * .75                         # carts need a level place
near_ = camp_far < 6
H = H * (1 - flat) + flat * (H[near_].mean() + .02 * (GX - CAMP[0]))
side = H - W
under = side < 0
shore = nd.distance_transform_edt(~under) * C - nd.distance_transform_edt(under) * C
bf, bi = line_far(BROOK, GX[::4, ::4], GZ[::4, ::4])
up4 = lambda T: nd.zoom(T, 4, order=1, grid_mode=True, mode="nearest")
bi4 = np.repeat(np.repeat(bi, 4, 0), 4, 1)
which = np.sign((GX - BROOK[bi4, 0]) * RUN[bi4, 1] - (GZ - BROOK[bi4, 1]) * RUN[bi4, 0]) * -1     # + : right bank
bend = turn[bi4] * which                                     # + : inside of a bend
s_along = bi4 * .25
rush = np.zeros((N, N), np.float32)
for k in RIFFLE:
    rush = np.maximum(rush, np.exp(-((s_along - k * .25) / 3.6) ** 2))
rush = nd.gaussian_filter(rush, 3) * (np.abs(shore) < 9)
# wet hollows: where the land is dented and water stands close under it
dent = nd.gaussian_filter(RH, 13) - RH
bog = nd.gaussian_filter(smooth(.57, .62, RD) * smooth(.03, .13, dent), 2.5)
slope1 = np.hypot(*np.gradient(nd.gaussian_filter(RH, 3)))
bog *= smooth(.16, .07, slope1)
bog = of_land(bog, GX, GZ) * smooth(12, 24, shore) * smooth(20, 30, camp_far) * inner
WB = of_land(nd.gaussian_filter(RH, 3.5), GX, GZ) - .07
dry = smooth(.0, .5, shore)
H += dry * (.050 * noise(2.6, 1) + .022 * noise(.9, 2) + .008 * noise(.35, 3))
H += bog * (.13 * noise(2.4, 5) + .05 * noise(.8, 6))
cut = smooth(.012, .05, -bend) * smooth(1.6, .0, np.abs(shore - .1))
H = np.where(cut > 0, H + cut * (.34 * smooth(.0, .32, shore) * np.exp(-np.clip(shore - .35, 0, None) / 1.1) - .16 * smooth(.0, -.5, shore)), H)
deep = np.clip(W - H, 0, None)
H = np.where(shore < 0, W - np.minimum(deep, .55 * deep + .12) * (1 - rush) - rush * (.05 + .10 * smooth(0, -2.5, shore)) + .035 * noise(.5, 4) * smooth(0, -.6, shore), H)
H += np.exp(-(shore / .55) ** 2) * (.055 * noise(.7, 41) + .040 * noise(.28, 42)) * (1 - .4 * cut) * (bog < .01)
W = np.where(bog > .02, np.maximum(W, WB - (1 - np.clip(bog * 1.6, 0, 1)) * .5), W)

# ways: the road, a path from it into the camp, and where deer and cooks go down to the fords
cell = 2.
cx = np.arange(BX + cell / 2, BX + N * C, cell); CXX, CZZ = np.meshgrid(cx, cx - BX + BZ)
sl = np.hypot(*np.gradient(of_land(nd.gaussian_filter(RH, 1.5), CXX, CZZ), cell))
cost = 1 + 60 * sl ** 2 + 40 * (sample(shore, CXX, CZZ) < 1) * (1 - sample(rush, CXX, CZZ)) + 6 * sample(bog, CXX, CZZ)
road_d, _ = line_far(ROAD, *CAMP)
fords = BROOK[RIFFLE]
fords = fords[np.abs(fords - [X0 + 112, Z0 + 112]).max(1) < 100]
fords = fords[np.argsort(np.hypot(*(fords - CAMP).T))]
WAYS = [cheapest(cost, CAMP, ROAD[np.argmin(np.hypot(*(ROAD - CAMP).T))], cell, BX, BZ)]
WAYS.append(cheapest(cost, CAMP + [-6, 8], (14., -13.), cell, BX, BZ))
far_side = lambda f: f + (f - CAMP) / np.hypot(*(f - CAMP)) * 16
other = [f for f in fords if np.abs(f).max() > 30][0]
WAYS.append(cheapest(cost, CAMP + [-8, 0], far_side(other), cell, BX, BZ))
say("fords", fords.round().tolist(), "way to", other.round())
WAY = np.concatenate(WAYS)
way_far, _ = line_far(WAY, GX[::2, ::2], GZ[::2, ::2]); way_far = nd.zoom(way_far, 2, order=1, grid_mode=True, mode="nearest")
road_far, _ = line_far(ROAD, GX[::2, ::2], GZ[::2, ::2]); road_far = nd.zoom(road_far, 2, order=1, grid_mode=True, mode="nearest")
trod = smooth(.50, .18, way_far + .06 * noise(.5, 9)) * smooth(-.4, .1, shore) * smooth(6, 9, camp_far)
# the road: two ruts where wheels and hooves keep the earth bare, a crown between them where leaves and grass hold on, and no edge, only fewer and fewer leaves
along_ = noise(3.1, 14)
carriage = smooth(2.7, .95, road_far + .24 * noise(1.9, 12) + .13 * noise(.5, 13)) * inner * smooth(-.4, .1, shore)
rut = smooth(.44, .10, np.abs(road_far - .80 - .07 * along_) + .06 * noise(.7, 10)) * carriage
crown = smooth(.55, .15, road_far + .10 * noise(.6, 15)) * carriage
packed = np.clip(carriage * (.62 + .10 * noise(1.1, 11)) + .30 * rut - .12 * crown, 0, 1)
H -= trod * (.045 + .07 * smooth(1.5, .2, shore))
H += .035 * crown - .03 * carriage - rut * (.065 + .03 * along_) + .030 * np.exp(-((road_far - 1.5) / .30) ** 2) * carriage
say("ground")

# ---------------------------------------------------------------- the trees: where the grey ride has them
MADE = json.load(open(HERE + "/made/floor.json")); BLOB = open(HERE + "/made/floor.bin", "rb").read()
take = lambda q, t="<f4": np.frombuffer(BLOB[q[0]:q[0] + q[1]], t)
OLD = {k: np.concatenate([take(q).reshape(-1, 16) for q in v]) for k, v in MADE["crowds"].items()}
rnd = np.random.default_rng(2461209)
T = np.load(HERE + "/from_grey.npz")["trees"].astype(float)
T = T[(T[:, 0] > SX + 1) & (T[:, 0] < SX + SEEN - 1) & (T[:, 1] > SZ + 1) & (T[:, 1] < SZ + SEEN - 1)]
KIND = ["beech_0", "beech_1", "beech_2", "beech_old", "beech_young", "beech_dead", "oak_0", "oak_1", "oak_2", "oak_old", "oak_wide", "oak_young", "oak_dead", "alder_0", "alder_1", "alder_2", "hornbeam_0", "hornbeam_old", "beech_edge_0", "beech_edge_1", "oak_edge_0", "birch_0", "birch_1", "willow_0",      # these have a picture for far away, in the order of its sheet; floor/trees.gd gets the names from here
        "beech_pole", "beech_sapling", "oak_small", "beech_bush", "hazel_0", "hazel_1", "oak_stump", "oak_stump_small", "oak_stump_old", "beech_stump_old", "beech_stump_torn", "oak_fallen", "beech_fallen", "oak_limb", "alder_young",
        "hornbeam_1", "hornbeam_young", "hawthorn_0", "hawthorn_1", "blackthorn_0", "blackthorn_1", "bramble_0", "bramble_1", "birch_young", "willow_1"]
K = {n: i for i, n in enumerate(KIND)}
TALL_ = dict(beech_0=28.5, beech_1=28.6, beech_2=28.4, beech_old=31.8, beech_young=16.3, beech_dead=14.4, oak_0=30.2, oak_1=31.6, oak_2=27.8, oak_old=27., oak_wide=23.5, oak_young=14.6, oak_dead=14.2, beech_pole=7.7, beech_sapling=2., oak_small=4., beech_bush=1.3, hazel_0=4.3, hazel_1=3., alder_0=17., alder_1=18., alder_2=20.5, alder_young=7.,
             hornbeam_0=14., hornbeam_1=11., hornbeam_old=16., hornbeam_young=5., beech_edge_0=26., beech_edge_1=19., oak_edge_0=23., hawthorn_0=5., hawthorn_1=1.7, blackthorn_0=2.6, blackthorn_1=1.4, bramble_0=1., bramble_1=.6, birch_0=19., birch_1=15., birch_young=5., willow_0=5., willow_1=2.8)      # how high they are made, how thick, how wide their crown
THICK = dict(beech_0=1.03, beech_1=1.02, beech_2=.99, beech_old=1.25, beech_young=.25, beech_dead=.91, oak_0=1.15, oak_1=.95, oak_2=1.4, oak_old=1.8, oak_wide=1.75, oak_young=.25, oak_dead=1.05, beech_pole=.09, beech_sapling=.04, oak_small=.10, beech_bush=.5, hazel_0=.7, hazel_1=.5,
             oak_stump=1.5, oak_stump_small=.4, oak_stump_old=1.6, beech_stump_old=1.2, beech_stump_torn=1.3, alder_0=1.5, alder_1=1.3, alder_2=.55, alder_young=.7,
             hornbeam_0=.4, hornbeam_1=.35, hornbeam_old=.66, hornbeam_young=.08, beech_edge_0=.95, beech_edge_1=.7, oak_edge_0=1.1, hawthorn_0=.3, hawthorn_1=.3, blackthorn_0=.1, blackthorn_1=.1, bramble_0=.1, bramble_1=.1, birch_0=.3, birch_1=.4, birch_young=.06, willow_0=.5, willow_1=.3)      # nobody has to walk round a bramble
WIDE = dict(beech_0=7.4, beech_1=8.2, beech_2=8.2, beech_old=8.6, beech_young=3.9, oak_0=7.4, oak_1=7.2, oak_2=9.6, oak_old=10., oak_wide=13., oak_young=3.8, beech_pole=2., beech_sapling=1.2, oak_small=1.6, beech_bush=.9, hazel_0=2., hazel_1=1.6, alder_0=4.5, alder_1=4.8, alder_2=3.8, alder_young=2., hornbeam_0=4.2, hornbeam_1=3.6, hornbeam_old=5., hornbeam_young=1.5, beech_edge_0=7.5, beech_edge_1=6., oak_edge_0=7.5, hawthorn_0=2.2, hawthorn_1=.9, blackthorn_0=2.2, blackthorn_1=1., birch_0=3., birch_1=2.8, birch_young=1., willow_0=3.4, willow_1=1.8)
THROWS = dict(beech_old=.9, beech_young=.9, oak_0=.8, oak_1=.75, oak_2=.8, oak_old=.75, oak_wide=.75, oak_young=.75, beech_pole=.6, beech_sapling=.25, oak_small=.4, beech_bush=.15, hazel_0=.55, hazel_1=.45, alder_0=.8, alder_1=.8, alder_2=.8, alder_young=.5, hornbeam_young=.5, hawthorn_0=.6, hawthorn_1=.3, blackthorn_0=.4, blackthorn_1=.25, birch_0=.45, birch_1=.45, birch_young=.3, willow_0=.5, willow_1=.35)      # how close it is


def form(h, oak=False):
    """which of the made trees stands for one of this height, how big, how thick"""
    if oak:
        n = "oak_small" if h < 6 else "oak_young" if h < 20 else str(rnd.choice(["oak_0", "oak_1", "oak_2", "oak_old", "oak_dead"], p=[.34, .33, .24, .06, .03]))
    else:
        n = "beech_sapling" if h < 3.6 else "beech_pole" if h < 11.5 else "beech_young" if h < 21.5 else str(rnd.choice(["beech_0", "beech_1", "beech_2", "beech_old", "beech_dead"], p=[.31, .31, .31, .05, .02]))
    s = float(np.clip(h / TALL_[n], .74, 1.62)) if "dead" not in n else rnd.uniform(.8, 1.2)
    return K[n], min(s, 1.15) if n in ("oak_2", "oak_old") else s, THICK[n] * (min(s, 1.15) if n in ("oak_2", "oak_old") else s)


inside = lambda x, z, e=0.: (x > BX + e) & (x < -BX + 2 * (X0 + 112) - e) & (z > BZ + e) & (z < BZ + N * C - e)
OAK = CAMP + [-7.5, -12.5]                                   # the broad old oak that everybody camps under: it stands free
GIANT = []                                                   # gaps: every hectare or two an old one has fallen, and light comes in
for i in range(-5, 4):
    for j in range(-4, 5):
        r = np.random.default_rng([77, i + 50, j + 50])
        if r.random() > .55:
            continue
        p = np.array([j, i]) * 62. + r.uniform(8, 54, 2); q = r.uniform(7.5, 11)
        if (np.abs(p).max() < 44 or np.hypot(*(p - CAMP)) < 36 or not (SX + 12 < p[0] < SX + SEEN - 12 and SZ + 12 < p[1] < SZ + SEEN - 12)):
            continue
        if of_land(RH - RW, *p) < .8 or np.hypot(*(ROAD - p).T).min() < q + 3 or np.hypot(*(BROOK - p).T).min() < 14:
            continue
        w = np.arctan2(STORM[1], STORM[0]) + r.normal() * .22
        GIANT.append((p[0], p[1], q, 16.5, float(w), int(r.integers(1 << 30))))      # where its roots were, how wide the gap, how far it reaches, where it fell to
# the age and closeness of a wood go in patches of half a hectare. South slopes are light and warm, north slopes and plains close up
gx, gz = np.arange(SX, SX + SEEN, 2) + 1., np.arange(SZ, SZ + SEEN, 2) + 1.
ZX, ZZ = np.meshgrid(gx, gz)
south = np.gradient(of_land(nd.gaussian_filter(RH, 5), ZX, ZZ), 2, axis=0)      # + : falls to the north
close = noise(52, 70, SX, SZ, len(gx), 2.) + 2.2 * np.clip(south, -.35, .35)
at_close = lambda x, z: nd.map_coordinates(close, [(np.atleast_1d(z) - SZ) / 2 - .5, (np.atleast_1d(x) - SX) / 2 - .5], order=1, mode="nearest")
x, z, h, kind = T.T
k = at_close(x, z)
light, dark = smooth(.35, 1.0, -k), smooth(.35, 1.1, k)
thick = np.where(h < 21.5, .2, .9)
out = (rnd.random(len(h)) < light * np.where(kind == 0, .25, .62)) | (np.abs(T[:, :2]).max(1) < 32)
out |= (np.hypot(x - CAMP[0], z - CAMP[1]) < 11.5 + 3 * (h > 20)) | (line_far(ROAD, x, z)[0] < 1.9 + thick * .6) | (line_far(WAY, x, z)[0] < .7 + thick * .6)
out |= (of_land(RH - RW, x, z) < .12) | (np.hypot(x - OAK[0], z - OAK[1]) < 7 + .35 * h)
for p in GIANT:
    d = np.hypot(x - p[0], z - p[1])
    c_, s_ = np.cos(p[4]), np.sin(p[4]); u = (x - p[0]) * c_ + (z - p[1]) * s_; v = np.abs((z - p[1]) * c_ - (x - p[0]) * s_)
    out |= (d < p[2]) | ((u > -2.5) & (u < p[3] + 1) & (v < 1.5 + .6 * thick))
FORM = [form(a, b == 0) for a, b in zip(h, kind)]; thick = np.array([f[2] for f in FORM])
put = [(x[i], z[i], thick[i], h[i], *FORM[i][:2]) for i in np.flatnonzero(~out)]
old = []                                                     # the trees round land.py's 20 m: turn, size and lean as they are
for name, rows in OLD.items():
    if name.startswith("trunk_"):
        for r in rows:
            h_ = r[5] * 24 * (1 + .25 * (np.hypot(r[0], r[8]) * .5 > .3)); k_ = form(h_, r[13] > .5 and h_ > 15); old.append((r[3], r[11], k_[2], h_, *k_[:2]))
grid = {}


def room(x, z, t, gap):
    i, j = int(x // 8), int(z // 8)
    return not any((x - a) ** 2 + (z - b) ** 2 < (gap + .9 * (c + t)) ** 2 for p in range(i - 1, i + 2) for q in range(j - 1, j + 2) for a, b, c in grid.get((p, q), ()))


def stand(x, z, t):
    grid.setdefault((int(x // 8), int(z // 8)), []).append((x, z, t))


TREES0 = [tuple(t) for t in MADE["trees"]]
for a, b, c in TREES0:
    stand(a, b, c)
for p in old:
    stand(*p[:3])
stand(*OAK, 1.9)
ALDERS = []                                                  # black alders stand with their feet in the brook, on both banks, and alone in wet hollows
for i in rnd.permutation(len(BROOK)):
    e = rnd.choice([-1, 1]); q = BROOK[i]; o = np.array([-RUN[i, 1], RUN[i, 0]]) * e
    d_ = np.arange(.5, 9, .1); line_ = q + o * d_[:, None]
    if not inside(q[0], q[1], 11):
        continue
    over_ = sample(H - W, line_[:, 0], line_[:, 1]); j = int(np.argmax(over_ > .16))
    if over_[j] < .16 or over_[j] > .42 or np.hypot(*(BROOK[RIFFLE] - q).T).min() < 5 or max(abs(line_[j])) < 34:
        continue
    a_ = line_[j]; n_ = str(rnd.choice(["alder_0", "alder_1", "alder_young"], p=[.34, .42, .24])); s_ = rnd.uniform(.82, 1.12)
    if room(*a_, 1.2, 3.2 if n_ != "alder_young" else 2.) and np.hypot(*(ROAD - a_).T).min() > 4.5 and np.hypot(*(WAY - a_).T).min() > 3.2 and rnd.random() < .22:
        stand(*a_, 1.1); ALDERS.append((*a_, THICK[n_] * s_, TALL_[n_] * s_, K[n_], s_, float(np.arctan2(o[1], -o[0]) + rnd.normal() * .35)))
for x, z in np.c_[rnd.uniform(X0, X0 + 224, 900), rnd.uniform(Z0, Z0 + 224, 900)]:
    if inside(x, z, 11) and max(abs(x), abs(z)) > 34 and sample(bog, x, z) > .35 and .03 < sample(H - W, x, z) < .3 and room(x, z, .5, 2.2):
        stand(x, z, .5); s_ = rnd.uniform(.75, 1.05); ALDERS.append((x, z, .5 * s_, 20. * s_, K["alder_2"], s_, rnd.uniform(0, 6.28)))
put = [p for p in sorted(put, key=lambda p: -p[2]) if room(*p[:3], .55) and not stand(*p[:3])]
put.append((*OAK, 1.75 * 1.05, 24., K["oak_wide"], 1.05))
n0 = len(put)
free = lambda x, z, e: (np.hypot(x - CAMP[0], z - CAMP[1]) > 14.5 and np.hypot(x - OAK[0], z - OAK[1]) > 13.5 - e and np.maximum(abs(x), abs(z)) > 32.3 and SX + 1 < x < SX + SEEN - 1 and SZ + 1 < z < SZ + SEEN - 1 and of_land(RH - RW, x, z) > .25
        and np.hypot(*(ROAD - [x, z]).T).min() > 2.2 and np.hypot(*(WAY - [x, z]).T).min() > .8 and not any(np.hypot(x - p[0], z - p[1]) < p[2] - e or np.hypot(x - p[0] - np.clip((x - p[0]) * np.cos(p[4]) + (z - p[1]) * np.sin(p[4]), -2, p[3]) * np.cos(p[4]), z - p[1] - np.clip((x - p[0]) * np.cos(p[4]) + (z - p[1]) * np.sin(p[4]), -2, p[3]) * np.sin(p[4])) < 1.6 for p in GIANT))
for x, z in np.c_[rnd.uniform(SX, SX + SEEN, 14000), rnd.uniform(SZ, SZ + SEEN, 14000)]:      # a young closed wood: trunk by trunk, none has won yet
    if rnd.random() < .8 * smooth(.35, 1.1, at_close(x, z)[0]):
        h_ = rnd.uniform(12.5, 21); k_ = form(h_); t = k_[2]
        if room(x, z, t, 1.9) and free(x, z, 0):
            stand(x, z, t); put.append((x, z, t, h_, *k_[:2]))
n1 = len(put)
for x, z in np.c_[rnd.uniform(SX, SX + SEEN, 1500), rnd.uniform(SZ, SZ + SEEN, 1500)]:        # and where light comes in the young stand in groups of one age
    if rnd.random() > .10 + .75 * smooth(.3, 1., -at_close(x, z)[0]) + .5 * any(np.hypot(x - p[0], z - p[1]) < p[2] for p in GIANT):
        continue
    lit = float(smooth(.1, .8, -at_close(x, z)[0]))
    if rnd.random() < .12 + .38 * lit:                       # hazel: some bushes together where it is lighter
        for _ in range(int(rnd.integers(1, 5))):
            a, b = np.array([x, z]) + rnd.normal(size=2) * 2.6; n_ = str(rnd.choice(["hazel_0", "hazel_1"])); s_ = rnd.uniform(.8, 1.3)
            if room(a, b, .6, 1.5) and free(a, b, 3):
                stand(a, b, .6); put.append((a, b, .5 * s_, TALL_[n_] * s_, K[n_], s_))
        continue
    oaks_ = rnd.random() < .30 * lit
    age, wide = rnd.choice([1.9, 2.6, 6.5, 9.5], p=[.3, .2, .3, .2]) if not oaks_ else 3.6, rnd.uniform(1.3, 3.4)
    for _ in range(int(rnd.integers(3, 13))):
        d, w = abs(rnd.normal()) * wide, rnd.uniform(0, 6.28)
        a, b, h_ = x + d * np.cos(w), z + d * np.sin(w), age * rnd.uniform(.75, 1.25) * (1.2 - .25 * min(d / wide, 2)); k_ = form(h_, oaks_); t = k_[2]
        if room(a, b, t, .55 + .05 * h_) and free(a, b, 4):
            stand(a, b, t); put.append((a, b, t, h_, *k_[:2]))
n2 = len(put)
for x, z in np.c_[rnd.uniform(SX, SX + SEEN, 2600), rnd.uniform(SZ, SZ + SEEN, 2600)]:        # young beeches that deer bite back every winter, low and dense
    if rnd.random() < .10 + .35 * smooth(-.2, .7, -at_close(x, z)[0]) and room(x, z, .5, 1.1) and free(x, z, 3):
        stand(x, z, .5); s_ = rnd.uniform(.6, 1.35); put.append((x, z, .25 * s_, 1.3 * s_, K["beech_bush"], s_))
n3 = len(put)
for i in range(int((SEEN / 50) ** 2 * 2.2)):                 # stumps: by the road and round the camp they were felled, elsewhere they are old and rotten
    near_road = rnd.random() < .45
    if near_road:
        q = ROAD[rnd.integers(len(ROAD))] + rnd.normal(size=2) * 6 if rnd.random() < .6 else CAMP + F.unit(rnd.normal(size=2)) * rnd.uniform(16, 34)
        n_ = str(rnd.choice(["oak_stump", "oak_stump_small"], p=[.4, .6]))
    else:
        q = np.array([rnd.uniform(SX, SX + SEEN), rnd.uniform(SZ, SZ + SEEN)]); n_ = str(rnd.choice(["oak_stump_old", "beech_stump_old", "beech_stump_torn"], p=[.42, .46, .12]))
    s_ = rnd.uniform(.75, 1.15)
    if room(q[0], q[1], THICK[n_] * s_, .9) and free(q[0], q[1], 3) and np.hypot(*(ROAD - q).T).min() > 2.4 + THICK[n_]:
        stand(q[0], q[1], THICK[n_] * s_); put.append((q[0], q[1], THICK[n_] * s_, .5, K[n_], s_))
r2 = np.random.default_rng(4711)                              # lucky numbers of its own: what stands already stays where it is
FACE = {}
key = lambda x, z: (round(float(x), 3), round(float(z), 3))
LIT = [(*CAMP, 14.5)] + [(p[0], p[1], p[2]) for p in GIANT]    # where the roof is open: the camp, and the gaps of the fallen
for n, (x, z, t, h_, k_, s_) in enumerate(put):              # who stands at their rim has kept its low boughs on the bright side
    if KIND[k_] in ("beech_0", "beech_1", "beech_2", "beech_young", "oak_0", "oak_1", "oak_2", "oak_young") and h_ > 15:
        for q, (a, b, c) in enumerate(LIT):
            d = np.hypot(x - a, z - b)
            if c - 1 < d < c + (7 if q == 0 else 3.5) and np.hypot(x - OAK[0], z - OAK[1]) > 12 and (q == 0 or r2.random() < .55):
                n_ = "oak_edge_0" if "oak" in KIND[k_] else "beech_edge_0" if h_ > 23 else "beech_edge_1"; e = float(np.clip(h_ / TALL_[n_], .82, 1.15))
                put[n] = (x, z, THICK[n_] * e, TALL_[n_] * e, K[n_], e); FACE[key(x, z)] = float(np.arctan2(-(b - z), a - x) + r2.normal() * .25)
                break
n4 = len(put)
oaks = np.array([p[:2] for p in put + old if KIND[p[4]] in ("oak_0", "oak_1", "oak_2", "oak_old")])
moist = noise(34, 81, SX, SZ, len(gx), 2.)
for x, z in np.c_[r2.uniform(SX, SX + SEEN, 8000), r2.uniform(SZ, SZ + SEEN, 8000)]:      # hornbeams bear the shade under oaks, best where it is damp, several together
    near_oak = np.hypot(*(oaks - [x, z]).T).min(); m_ = float(nd.map_coordinates(moist, [[(z - SZ) / 2 - .5], [(x - SX) / 2 - .5]], order=1, mode="nearest")[0]) + 1.2 * (float(of_land(RD, x, z)) - .5)
    if not 2.4 < near_oak < 12 or r2.random() > smooth(-.35, .7, m_) * smooth(-1.1, -.2, at_close(x, z)[0]):
        continue
    n_ = str(r2.choice(["hornbeam_0", "hornbeam_1", "hornbeam_old", "hornbeam_young"], p=[.30, .28, .09, .33])); s_ = r2.uniform(.8, 1.15)
    if room(x, z, THICK[n_] * s_, 1.5 if n_ != "hornbeam_young" else .9) and free(x, z, 4) and np.hypot(x - CAMP[0], z - CAMP[1]) > 20:
        stand(x, z, THICK[n_] * s_); put.append((x, z, THICK[n_] * s_, TALL_[n_] * s_, K[n_], s_))
n5 = len(put)


def thorn(x, z, names, p):
    """one of these, if there is room, and not over a road, a way, water or a fallen trunk"""
    n_ = str(r2.choice(names, p=p)); s_ = r2.uniform(.8, 1.2); w_ = dict(hawthorn_0=1., hawthorn_1=.9, blackthorn_0=2.3, blackthorn_1=1.1, bramble_0=1.8, bramble_1=.9)[n_] * s_
    if (max(abs(x), abs(z)) < 32.3 + w_ or not (SX + 2 < x < SX + SEEN - 2 and SZ + 2 < z < SZ + SEEN - 2) or of_land(RH - RW, x, z) < .3 or np.hypot(*(ROAD - [x, z]).T).min() < 1.3 + w_ or np.hypot(*(WAY - [x, z]).T).min() < .5 + w_
            or np.hypot(x - CAMP[0], z - CAMP[1]) < 12 + w_ or np.hypot(x - OAK[0], z - OAK[1]) < 5 + w_ or not room(x, z, .1, .25 + .75 * w_)):
        return
    for g_ in GIANT:
        c_, s2 = np.cos(g_[4]), np.sin(g_[4]); u = np.clip((x - g_[0]) * c_ + (z - g_[1]) * s2, -2.5, g_[3])
        if np.hypot(x - g_[0] - u * c_, z - g_[1] - u * s2) < .7 + w_:
            return
    stand(x, z, w_ * .8); put.append((x, z, THICK[n_] * s_, TALL_[n_] * s_, K[n_], s_))


def birches(a, b, wide, n):
    """birches come first where light falls in, some of one age together"""
    for _ in range(n):
        x, z = np.array([a, b]) + r2.normal(size=2) * wide; n_ = str(r2.choice(["birch_0", "birch_1", "birch_young"], p=[.42, .20, .38])); s_ = r2.uniform(.78, 1.12)
        clear = all(np.hypot(x - g_[0] - (u := np.clip((x - g_[0]) * np.cos(g_[4]) + (z - g_[1]) * np.sin(g_[4]), -2.5, g_[3])) * np.cos(g_[4]), z - g_[1] - u * np.sin(g_[4])) > 1.3 for g_ in GIANT)
        if clear and room(x, z, THICK[n_] * s_, 1.5) and free(x, z, 30) and np.hypot(x - CAMP[0], z - CAMP[1]) > 22 and np.hypot(x - OAK[0], z - OAK[1]) > 17:
            stand(x, z, THICK[n_] * s_); put.append((x, z, THICK[n_] * s_, TALL_[n_] * s_, K[n_], s_))


grid_near = lambda x, z: [(a, b, c) for p in range(int(x // 8) - 1, int(x // 8) + 2) for q in range(int(z // 8) - 1, int(z // 8) + 2) for a, b, c in grid.get((p, q), ()) if c > .3]
n6 = len(put)
for p in GIANT:
    if r2.random() < .5:
        w = r2.uniform(0, 6.28); birches(p[0] + .45 * p[2] * np.cos(w), p[1] + .45 * p[2] * np.sin(w), 2.6, int(r2.integers(7, 13)))
for x, z in np.c_[r2.uniform(SX, SX + SEEN, 420), r2.uniform(SZ, SZ + SEEN, 420)]:
    if r2.random() < .5 * smooth(.55, 1.3, -at_close(x, z)[0]):
        birches(x, z, 3.4, int(r2.integers(6, 12)))
n7 = len(put)
for i in r2.permutation(len(BROOK)):                          # grey willows between the alders, half a metre to a metre over the water, where light comes in
    e = r2.choice([-1, 1]); q = BROOK[i]; o = np.array([-RUN[i, 1], RUN[i, 0]]) * e; line_ = q + o * np.arange(.5, 9, .1)[:, None]
    if not inside(q[0], q[1], 11) or r2.random() > .05 + .40 * smooth(-.3, .7, -at_close(*q)[0]):
        continue
    over_ = sample(H - W, line_[:, 0], line_[:, 1]); j = int(np.argmax(over_ > .45)); a_ = line_[j]
    if .45 < over_[j] < .9 and max(abs(a_)) > 36 and np.hypot(*(ROAD - a_).T).min() > 5 and np.hypot(*(WAY - a_).T).min() > 3.5 and np.hypot(*(BROOK[RIFFLE] - q).T).min() > 5 and min((np.hypot(a_[0] - a, a_[1] - b) - .5 * c for a, b, c in grid_near(*a_)), default=9) > 1.9:
        put = [p for p in put if np.hypot(p[0] - a_[0], p[1] - a_[1]) > 2.2]      # young ones go under it
        n_ = str(r2.choice(["willow_0", "willow_1"], p=[.6, .4])); s_ = r2.uniform(.8, 1.1); stand(*a_, 1.8); put.append((*a_, THICK[n_] * s_, TALL_[n_] * s_, K[n_], s_))
say("birches", n7 - n6, "willows", sum(KIND[p[4]].startswith("willow") for p in put))
n5 = len(put)
for q, (a, b, c) in enumerate(LIT):                          # thorns stand in front of the rim, brambles creep between them
    for _ in range(26 if q == 0 else 7):
        w, d = r2.uniform(0, 6.28), (r2.uniform(13, 18) if q == 0 else c * r2.uniform(.35, 1.1))
        thorn(a + d * np.cos(w), b + d * np.sin(w), ["hawthorn_0", "hawthorn_1", "blackthorn_0", "blackthorn_1", "bramble_0", "bramble_1"], [.16, .10, .08, .10, .30, .26])
for x, z in np.c_[r2.uniform(SX, SX + SEEN, 3000), r2.uniform(SZ, SZ + SEEN, 3000)]:      # and wherever the wood is open, by the road most of all
    by_road = np.hypot(*(ROAD - [x, z]).T).min() < 7
    if r2.random() < .55 * smooth(.35, 1.2, -at_close(x, z)[0]) * (1. if by_road else .35):
        for _ in range(int(r2.integers(1, 4))):
            thorn(*(np.array([x, z]) + r2.normal(size=2) * 2.2), ["hawthorn_0", "hawthorn_1", "blackthorn_0", "blackthorn_1", "bramble_0", "bramble_1"], [.07, .13, .05, .10, .30, .35])
say("rim", len(FACE), "hornbeams", n6 - n4, "thorns", len(put) - n5)
TREES = np.array([(MADE['beech'][0], MADE['beech'][2], .99, 28.5, 0, 1.)] + old + put + [a[:6] for a in ALDERS])
TURN = {key(*a[:2]): a[6] for a in ALDERS} | FACE
say("trees", len(TREES), "of the grey ride", n0, "close", n1 - n0, "young", n2 - n1, "bitten", n3 - n2, "stumps", n4 - n3, "gaps", [(round(p[0]), round(p[1])) for p in GIANT])

# ---------------------------------------------------------------- shapes of trunks and stones, one for many
ARMS, FEET, BARE, SHAPES = {}, {}, {}, {}                     # BARE: the feet without roots of our own
TALL = 24.


def plain_coat(m, base=0., high=.6, seed=1, north=True, low=True):
    """moss as in land.py, for a shape that will stand in many places"""
    v, n = m["v"], m["n"]
    nn = -n[:, 2] if north else 0 * n[:, 2]
    k = base + .75 * smooth(.15, .85, n[:, 1]) + .25 * smooth(-.2, .8, nn) * (n[:, 1] > -.3)
    if low:
        k = k + 1.15 * smooth(high * (1.0 + .6 * np.clip(nn, -1, 1)), .0, v[:, 1]) * (.45 + .55 * smooth(-.6, .5, nn)) - .45
    k = k + .30 * F.lump(v, seed + 40, .55) + .16 * F.lump(v, seed + 41, .17)
    m["c"][:, 1] = np.clip((k - .42) * 2.2, 0, 1)
    m["c"][:, 0] *= np.clip(.50 + 1.7 * np.clip(v[:, 1] - (0 if low else v[:, 1].min() + .17), 0, .3), 0, 1)
    return m


def shells(m, least=.12):
    k = m["c"][:, 1][m["i"]].max(1) > least
    u, j = np.unique(m["i"][k], return_inverse=True)
    return dict(v=m["v"][u], n=m["n"][u], uv=m["uv"][u], c=m["c"][u], i=j.reshape(-1, 3))


def grown(k):
    """a made tree: where its wood stands on the ground, and roots of our own where its arms go under (they ride on its turn and size)"""
    import trimesh
    g = trimesh.load(HERE + "/../../../../game/assets/great/trees/" + KIND[k] + ".glb").geometry["wood_0"]
    v, _ = trimesh.sample.sample_surface(g.submesh([np.where(g.triangles_center[:, 1] < .8)[0]], append=True), 30000, seed=4)
    v = v[v[:, 1] > -.03]
    BARE[k] = FEET[k] = np.unique(np.round(v[:, [0, 2]] / .1), axis=0) * .1
    if KIND[k] not in ROOTED:
        return
    a = np.degrees(np.arctan2(v[:, 2], v[:, 0])); far = np.hypot(v[:, 0], v[:, 2])
    r = np.random.default_rng(40 + k)
    found = sorted(((float(np.percentile(far[q], 99)), d) for d in range(-180, 180, 6) if (q := np.abs((a - d + 180) % 360 - 180) < 4).any()), reverse=True)
    used, parts, plain, furry, flat = [], [], [], [], lambda x, z: np.zeros(np.shape(x))
    for reach, d in found:
        if len(used) >= 6 or any(abs((d - o + 180) % 360 - 180) < 44 for o in used):
            continue
        used.append(d); w = np.radians(d)
        p, q, _ = F.root_line(np.array([np.cos(w), np.sin(w)]) * (reach - .12), w, r.uniform(1.8, 4.2), flat, r, r.uniform(.055, .085))
        p[:3, 1] -= [.07, .035, .01]
        keep = p[:, 1] + q > -.08
        last = len(keep) - np.argmax(keep[::-1])
        if last > 5:
            parts.append(plain_coat(F.tube(p[:last], q[:last], 10, .85, seed=k + len(used), rough=.16), .2, seed=k + len(used), north=False, low=False))
            e = np.unique(np.r_[np.arange(0, last, 3), last - 1])
            o = np.unique(np.r_[np.arange(0, last, 2), last - 1])
            furry.append(plain_coat(F.tube(p[o], q[o] * 1.04, 6, .85, seed=k, cap=False), .2, seed=k + len(used), north=False, low=False))
            plain.append(plain_coat(F.tube(p[e], q[e], 5, .85, seed=k), .2, seed=k + len(used), north=False, low=False))
            show = p[:last, 1] + q[:last] * .8 > 0
            FEET[k] = np.r_[FEET[k], p[:last][show][:, [0, 2]]]
    SHAPES[f"roots_{k}"] = F.join(parts)
    SHAPES[f"roots_{k}~1"] = F.join(plain)
    SHAPES[f"roots_{k}_coat"] = shells(F.join(furry))


ROOTED = ("beech_0", "beech_1", "beech_2", "beech_old", "oak_0", "oak_1", "oak_2", "oak_old", "oak_wide", "beech_edge_0", "beech_edge_1", "oak_edge_0")
for k in range(len(KIND)):
    grown(k)


def climbing(k):
    """ivy on the trunk of an oak, once for the shape: many stems from one side, they part and wander, and get fewer with the height"""
    import trimesh
    g = trimesh.load(HERE + "/../../../../game/assets/great/trees/" + KIND[k] + ".glb").geometry["wood_0"]
    v, nn = np.array(g.vertices), np.array(g.vertex_normals); ok = (v[:, 1] < 11) & (np.abs(nn[:, 1]) < .6) & (np.hypot(v[:, 0], v[:, 2]) < 1.5)
    v, nn = v[ok], nn[ok]; near, r = cKDTree(v), np.random.default_rng(90 + k)
    side_, fine_, plain_ = r.uniform(0, 6.28), [], []
    for i in range(34):
        top = min(r.gamma(3.2, 1.35) + .8, 9.5); n = int(top / .16) + 4
        a = side_ + r.normal() * .75 + np.cumsum(nd.gaussian_filter1d(r.normal(size=n), 2) * .16); y = np.linspace(r.uniform(.05, .35), top, n)
        _, j = near.query(np.stack([np.cos(a) * .6, y, np.sin(a) * .6], 1))
        p = nd.gaussian_filter1d(v[j] + nn[j] * .012, 1.2, axis=0)
        fine_ += list(F.ivy_line(i, p, nn[j], .072, .062)); e = F.ivy_line(i, p[::2], nn[j][::2], .125, .15, flat=True); plain_.append(e[1])
    SHAPES[f"ivy_{k}"], SHAPES[f"ivy_{k}~1"] = F.join(fine_), F.join(plain_)


IVY = [K["oak_0"], K["oak_1"], K["oak_2"]]
for k in IVY:
    climbing(k)
for k in range(7):
    m = F.stone(50 + k, 4)
    SHAPES[f"stone_{k}"] = plain_coat(F.plainer(m, 700), .02, seed=k, north=False, low=False)
    SHAPES[f"stone_{k}~1"] = plain_coat(F.plainer(m, 130), .02, seed=k, north=False, low=False)
    SHAPES[f"stone_{k}_coat"] = shells(SHAPES[f"stone_{k}"])
say("shapes", {k: len(m["i"]) for k, m in SHAPES.items() if k in ("roots_0", "roots_0_coat", "stone_0")})

# ---------------------------------------------------------------- everything solid, and where nothing grows
full = np.zeros((N, N), np.float32)
CROWD = {}                                                   # name: rows of 16: turn and place (12), then four numbers of its own


def add(name, row):
    CROWD.setdefault(name, []).append(row)


def stamp(x, z, r):
    for a, b, c in zip(np.atleast_1d(x), np.atleast_1d(z), np.broadcast_to(r, np.shape(np.atleast_1d(x)))):
        i, j, k = int((b - BZ) / C), int((a - BX) / C), int(c / C) + 1
        if i + k < 0 or j + k < 0 or i - k >= N or j - k >= N:
            continue
        s = np.s_[max(0, i - k):i + k + 1, max(0, j - k):j + k + 1]
        full[s] = np.maximum(full[s], np.hypot(GX[s] - a, GZ[s] - b) < c)




def ground(x, z):
    return np.where(inside(np.asarray(x), np.asarray(z), .3), sample(H, x, z), of_land(RH, x, z))


def way_up(x, z, e=.15):
    return F.unit(np.stack([ground(x - e, z) - ground(x + e, z), np.full(np.shape(x), 2 * e), ground(x, z - e) - ground(x, z + e)], -1))


def turned(yaw, big, up=None):
    u = np.array([0., 1, 0]) if up is None else up
    t = np.array([np.cos(yaw), 0, -np.sin(yaw)]); t = F.unit(t - u * (t @ u))
    return np.stack([t, u, np.cross(t, u)], 1) * big


def row(M, p, own):
    return np.r_[M[0], p[0], M[1], p[1], M[2], p[2], own]


LOW = ("bramble", "blackthorn", "hawthorn", "hazel", "willow", "beech_bush")      # between the many thin stems of a bush there is light and grass, no black hole
ROAD_AT = cKDTree(ROAD); turned_ = [0, 0]


def off_the_road(k, x, z, s, yaw, least=1.25):
    """the turn nearest to its own in which none of its long roots lies across the road, and whether there is one"""
    p = FEET[k] * s
    if ROAD_AT.query((x, z))[0] > np.hypot(*p.T).max() + least:
        return yaw, True
    span = .7 if "edge" in KIND[k] else np.pi
    w = np.linspace(-span, span, 49); w = yaw + w[np.argsort(np.abs(w), kind="stable")]
    c, d = np.cos(w)[:, None], np.sin(w)[:, None]
    deep = (least - ROAD_AT.query(np.stack([x + c * p[:, 0] + d * p[:, 1], z - d * p[:, 0] + c * p[:, 1]], -1))[0]).clip(0).max(1)
    b = int(np.argmin(deep)); turned_[0] += b > 0; turned_[1] += deep[b] > .05
    return float(w[b]), deep[b] <= .05


OPEN1 = np.zeros((SEEN, SEEN), np.float32)                   # leaves overhead, by the metre
yy, xx = np.mgrid[0:SEEN, 0:SEEN] + .5
ROWS = []                                                    # the trees: turn and place, and the numbers their paints want
for x, z, t, h, k, s in TREES:
    k = int(k)
    yaw = 0. if k == 0 and (x, z) == (MADE["beech"][0], MADE["beech"][2]) else TURN.get((round(x, 3), round(z, 3)), rnd.uniform(0, 6.28))
    short = False
    if KIND[k] in ROOTED and yaw != 0:
        yaw, ok = off_the_road(k, x, z, s, yaw); short = not ok
    y = MADE["beech"][1] if yaw == 0 else float(ground(x, z)) - .04 + (.17 if KIND[k].startswith("alder") else 0)
    M = turned(yaw, s, F.unit(np.array([0, 1., 0]) + rnd.normal(size=3) * [1, 0, 1] * (.012 if t > .3 else .03 if rnd.random() < .8 else .10)))
    ROWS.append(np.r_[row(M, (x, y, z), ((x * 7.13 + z * 3.7) % 1, (x * 3.31 - z * 5.9) % 1, k / 255., (yaw / 6.28318) % 1)), k])
    if inside(x, z, 0):
        c, d = np.cos(yaw) * s, np.sin(yaw) * s
        p = BARE[k] if short else FEET[k]; i, j = ((z - d * p[:, 0] + c * p[:, 1] - BZ) / C).astype(int), ((x + c * p[:, 0] + d * p[:, 1] - BX) / C).astype(int)
        q = (i >= 0) & (j >= 0) & (i < N) & (j < N); full[i[q], j[q]] = np.maximum(full[i[q], j[q]], .3 if KIND[k].startswith(LOW) else 1.)
        if KIND[k] in ROOTED and yaw != 0 and not short:
            add(f"roots_{k}", row(turned(yaw, s), (x, y + .03, z), (rnd.uniform(.85, 1.1), 0, 0, 0)))
        if k in IVY and rnd.random() < .4:
            add(f"ivy_{k}", row(M, (x, y, z), (rnd.uniform(.9, 1.1), rnd.random(), 0, 0)))
    if KIND[k] not in WIDE:
        continue
    wide = WIDE[KIND[k]] * s
    i, j = int(z - SZ), int(x - SX); e = int(wide * 1.5) + 1
    q = np.s_[max(0, i - e):i + e + 1, max(0, j - e):j + e + 1]
    OPEN1[q] += np.exp(-((xx[q] - (x - SX)) ** 2 + (yy[q] - (z - SZ)) ** 2) / (.60 * wide) ** 2) * THROWS.get(KIND[k], 1.)
for r in OLD["bough"]:                                       # the small trees and the oak of land.py
    add("bough", r)
say("feet; turned away from the road", turned_[0], "left without roots", turned_[1])

# fallen trees
BAKED = []                                                   # (paint, shape)
LOGS = [dict(a=MADE["log"][0], b=MADE["log"][1], r=[.34, .21])]


def coat(m, base=0., seed=1):
    v, n = m["v"], m["n"]
    k = base + .75 * smooth(.15, .85, n[:, 1]) + .25 * smooth(-.2, .8, -n[:, 2]) * (n[:, 1] > -.3) + .30 * F.lump(v, seed + 40, .55) + .16 * F.lump(v, seed + 41, .17)
    m["c"][:, 1] = np.clip((k - .42) * 2.2, 0, 1)
    m["c"][:, 0] *= np.clip(.50 + 1.7 * np.clip(v[:, 1] - ground(v[:, 0], v[:, 2]), 0, .3), 0, 1)
    return m


LIES = {}                                                    # of each shape that lies: how deep its underside hangs along its length, and what lives on it
for n in ("oak_fallen", "beech_fallen", "oak_limb"):
    import trimesh
    g = trimesh.load(HERE + "/../../../../game/assets/great/trees/" + n + ".glb").geometry["wood_0"]
    v, nn = np.array(g.vertices), np.array(g.vertex_normals); half_ = v[:, 0].max() - .15
    s = np.arange(-half_, half_, .25); low_, mid_ = [], []
    for x in s:
        q = v[np.abs(v[:, 0] - x) < .3]; q = q[np.abs(q[:, 2] - np.median(q[:, 2])) < .55] if len(q) else np.zeros((1, 3))
        low_.append(np.percentile(q[:, 1], 3)); mid_.append(np.median(q[:, 2]))
    LIES[n] = dict(s=s, low=nd.gaussian_filter1d(np.array(low_), 1.5), mid=np.array(mid_), half=half_)
    if n == "oak_limb":
        continue
    # what lives on it, in its own measures, once for the shape: young trees in rows, sorrel on its back, shelves at its north side
    f_, r = [], np.random.default_rng(len(n))
    back = np.flatnonzero((nn[:, 1] > .72) & (np.abs(v[:, 0]) < half_ - 1.2) & (np.abs(v[:, 2]) < .45) & (v[:, 1] > .45) & (v[:, 1] < 1.25))
    side_ = np.flatnonzero((np.abs(nn[:, 1]) < .3) & (np.abs(v[:, 0]) < half_ - 2) & (np.abs(v[:, 2]) < .7) & (v[:, 1] > .3) & (v[:, 1] < .9))
    for name, many, size in (("sapling", 11, (.35, .95)), ("sorrel", 44, (.6, 1.1)), ("toad", 7, (.7, 1.1))):
        for i in r.choice(back, many, replace=False):
            f_.append((f"{name}_{r.integers(5 if name == 'sapling' else 4 if name == 'sorrel' else 3)}", turned(r.uniform(0, 6.28), r.uniform(*size), nn[i] if name == "sorrel" else F.unit(nn[i] + [0, 2., 0])), v[i] - nn[i] * .012, (r.uniform(.9, 1.1), r.random(), 0, 0)))
    for at_ in r.uniform(-half_ * .6, half_ * .5, 3):        # shelves grow in groups, one over the other
        for i in r.choice(side_[np.argsort(np.abs(v[side_, 0] - at_))[:46]], 7, replace=False):
            o = F.unit(nn[i] * [1, 0, 1]); f_.append(("shelf_1", np.stack([np.cross([0, 1., 0], o), [0, 1., 0], o], 1) * r.uniform(.6, 1.35), v[i] - o * .02, (1.1, 0, 0, 0)))
    LIES[n]["life"] = f_


def lay(n, x, z, d, s):
    """something long comes to lie with its middle here, its thin end towards d. It takes the slope as it is, and where a hollow is left under it earth and leaves have gathered"""
    global H
    d = F.unit(np.asarray(d, float)); L = LIES[n]; u = np.arange(-L["half"], L["half"], .25) * s
    h = nd.gaussian_filter1d(ground(x + d[0] * u, z + d[1] * u), 4)
    b, a = np.polyfit(u, h, 1)
    a += .6 * np.percentile(h - a - b * u, 75) - (.05 if n == "oak_limb" else .10) * s
    along = F.unit(np.array([d[0], b, d[1]])); up = F.unit(np.array([0, 1., 0]) - along * along[1])
    M = np.stack([along, up, np.cross(along, up)], 1) * s
    p = np.array([x, a, z]); k = K[n]
    ROWS.append(np.r_[row(M, p, ((x * 7.13 + z * 3.7) % 1, (x * 3.31 - z * 5.9) % 1, k / 255., 0)), k])
    c = p + (M @ np.stack([L["s"], L["low"], L["mid"]])).T   # its underside
    near = np.maximum(np.abs(GX - x), np.abs(GZ - z)) < L["half"] * s + 2
    i0, i1 = np.flatnonzero(near.any(1))[[0, -1]]; j0, j1 = np.flatnonzero(near.any(0))[[0, -1]]; q = np.s_[i0:i1 + 1, j0:j1 + 1]
    far, i = line_far(c[:, [0, 2]], GX[q], GZ[q])
    H[q] += (np.clip(c[i, 1] + .05 * s - H[q], 0, .24) * smooth(.75, .25, far) * (L["low"][i] < .22)).astype(H.dtype)
    stamp(c[:, 0], c[:, 2], .34 * s if n != "oak_limb" else .10)
    for name, m, o, own in L.get("life", []):
        add(name, row(M / s @ m, p + M @ o, own))
    if n != "oak_limb":
        add(f"log_{k}", row(M, p, (1, 0, 0, 0)))             # its coat of moss
        e = np.array([L["s"][4], L["s"][-6]]) * s; LOGS.append(dict(a=(p + along * e[0] + up * .55 * s).tolist(), b=(p + along * e[1] + up * .5 * s).tolist(), r=[.42 * s, .30 * s]))
    return M, p


def hole(c, d, much, al, ac):
    """a pit or a heap: al long towards d, ac across"""
    global H
    u = (GX - c[0]) * d[0] + (GZ - c[1]) * d[1]; v = (GX - c[0]) * -d[1] + (GZ - c[1]) * d[0]
    H += (much * np.exp(-(u / al) ** 2 - (v / ac) ** 2)).astype(H.dtype)


for n, p in enumerate(GIANT):
    if not inside(p[0], p[1], 18):
        continue
    r = np.random.default_rng(p[5]); w = p[4]; d = np.array([np.cos(w), np.sin(w)]); at_ = np.array(p[:2])
    if n % 5 < 3:                                            # torn out with its roots: a pit behind them, and the earth they threw up
        s = r.uniform(.82, 1.02)
        hole(at_ - d * 1.15 * s, d, -.58 * s, .85 * s, 1.5 * s); hole(at_ + d * .75 * s, d, .16 * s, .7 * s, 1.7 * s)
        lay("oak_fallen", *(at_ + d * 7.5 * s), d, s)
    else:                                                    # broken off: the torn stump stands
        s = r.uniform(.85, 1.05)
        ROWS.append(np.r_[row(turned(-w, s), (at_[0], float(ground(*at_)) - .04, at_[1]), (r.random(), r.random(), K["beech_stump_torn"] / 255., (-w / 6.28318) % 1)), K["beech_stump_torn"]])
        stamp(at_[0], at_[1], .75 * s); TREES0.append((*at_, 1.3 * s))
        lay("beech_fallen", *(at_ + d * (6.8 * s + r.uniform(.9, 1.8))), d, s)
limbs = 0
for x, z, t_, h_, k, s in TREES[1:]:                         # a limb or two under the old oaks
    if KIND[int(k)] in ("oak_2", "oak_old", "oak_0", "oak_wide", "oak_dead") and rnd.random() < .38:
        w = rnd.uniform(0, 6.28); q = np.array([x + np.cos(w) * rnd.uniform(2.6, 6), z + np.sin(w) * rnd.uniform(2.6, 6)]); v_ = rnd.uniform(0, 6.28); s = rnd.uniform(.6, 1.05)
        if inside(q[0], q[1], 4) and max(abs(q)) > 34 and room(q[0], q[1], .2, 1.2) and np.hypot(*(ROAD - q).T).min() > 3.2 and np.hypot(*(WAY - q).T).min() > 2.2 and np.hypot(*(q - CAMP)) > 12 and float(sample(shore, *q)) > 1.5:
            lay("oak_limb", *q, (np.cos(v_), np.sin(v_)), s); stand(q[0], q[1], .8); limbs += 1
ROWS = np.array(ROWS, np.float32)
say("lying", len(LOGS), "limbs", limbs)
for n in ("oak_fallen", "beech_fallen"):                     # their moss as fur, on the upper side where the paint has it too
    g = trimesh.load(HERE + "/../../../../game/assets/great/trees/" + n + ".glb").geometry["wood_0"].simplify_quadric_decimation(face_count=2600)
    v, nn = np.array(g.vertices), np.array(g.vertex_normals); c = np.tile([1., 0, 0, 1], (len(v), 1))
    c[:, 1] = np.clip(1.25 * smooth(.05, .80, nn[:, 1]) - .25 + .30 * F.lump(v, 5, .55) + .16 * F.lump(v, 6, .17), 0, 1) * (v[:, 0] > -6.6 if n == "oak_fallen" else 1)
    SHAPES[f"log_{K[n]}_coat"] = shells(dict(v=v, n=nn, uv=v[:, :2] * 0, c=c, i=np.array(g.faces)))
shore = np.where(bog > .02, nd.distance_transform_edt(H >= W) * C - nd.distance_transform_edt(H < W) * C, shore)

# stones: most in the riffles, some in the brook, a few where a bank is steep enough to lose them
STONES = []
slope = np.hypot(*np.gradient(nd.gaussian_filter(H, 3), C))


def stones():
    kd = {}
    near = lambda x, z: [q for i in (-1, 0, 1) for j in (-1, 0, 1) for q in kd.get((int(x // 2) + i, int(z // 2) + j), ())]
    P = BROOK[rnd.integers(len(BROOK), size=26000)] + rnd.normal(size=(26000, 2)) * 3.4
    P = np.r_[P, np.c_[rnd.uniform(X0, X0 + 224, 9000), rnd.uniform(Z0, Z0 + 224, 9000)]]
    for n, (x, z) in enumerate(P):
        if not inside(x, z, EDGE) or max(abs(x), abs(z)) < 32:
            continue
        s, k = float(sample(shore, x, z)), float(sample(rush, x, z))
        if n < 26000:
            big = rnd.choice([.16, .26, .42, .62], p=[.5, .3, .15, .05]); ok = -6 < s < .25 and rnd.random() < .05 + .8 * k
        else:
            big = rnd.choice([.35, .6, 1.0, 1.5], p=[.4, .32, .2, .08]); ok = s > .5 and rnd.random() < .012 + .5 * smooth(.32, .6, float(sample(slope, x, z)))
        if not ok or any(np.hypot(x - a, z - b) < (big + c) * .46 for a, b, c in near(x, z)):
            continue
        kd.setdefault((int(x // 2), int(z // 2)), []).append((x, z, big)); f = rnd.integers(7)
        low = SHAPES[f"stone_{f}"]["v"][:, 1].min()
        y = float(ground(x, z)) - low * big - big * .17
        add(f"stone_{f}", row(turned(rnd.uniform(0, 6.28), big), (x, y, z), (rnd.uniform(.85, 1.1), 0, 0, 0)))
        stamp(x, z, big * .42); STONES.append((x, z, big))


stones()
say("stones", len(STONES), "logs", len(LOGS))

# ---------------------------------------------------------------- what lies where: the rules of land.py
cover = nd.gaussian_filter(OPEN1, 1.2)
at1 = lambda T, x, z: nd.map_coordinates(T, [z - SZ - .5, x - SX - .5], order=1, mode="nearest")
open1 = np.exp(-2.1 / np.median(cover) * cover)               # half the wood lies under a closed roof
open1 = np.clip(.14 + 1.15 * open1, 0, 1)
damp = np.clip(of_land(RD, GX, GZ) + .35 * np.exp(-np.clip(shore, 0, None) / 2.2) + .35 * bog, 0, 1)
hollow = np.clip((nd.gaussian_filter(H, .9 / C) - H) / .07, -1, 2)
slope = np.hypot(*np.gradient(nd.gaussian_filter(H, 1.), C))
beside = np.clip(nd.gaussian_filter(full, .16 / C) * 2.2 - full, 0, 1)
sky = at1(open1, GX, GZ).astype(np.float32)
sky = np.clip(np.maximum(sky, .30 + .55 * np.exp(-(np.clip(shore + 3.2, 0, None) / 4.5) ** 2) * (bog < .02)) + .06 * noise(2.5, 50), 0, 1)
patchy = noise(1.7, 20) * .6 + noise(.6, 21) * .4
# a meadow: closed turf where the sky is open. TALL_GRASS: how high it stands. Deer keep it short where they graze, people round the camp and along the road; under the rim
# of the wood and where it is damp it goes up to the knee
piece_ = smooth(27., 31.5, np.maximum(np.abs(GX), np.abs(GZ)))      # the first 20 m and round them keep their own floor
turf = smooth(.66, .86, sky + .10 * noise(2.2, 68) + .07 * noise(6, 69)) * smooth(.12, .45, shore) * (1 - .9 * trod) * (1 - np.clip(rut + .35 * carriage, 0, 1)) * (1 - smooth(.8, 1.3, slope)) * (bog < .3) * piece_
TALL_GRASS = smooth(-.55, .75, noise(11, 70) + .5 * noise(3.5, 71) + 1.2 * (damp - .45) + .7 * smooth(1., .8, sky))
TALL_GRASS = TALL_GRASS * (.15 + .85 * smooth(8, 16, camp_far)) * (1 - .85 * np.clip(nd.gaussian_filter(np.maximum(carriage, trod), .8 / C) * 1.6, 0, 1))
litter = .74 + .34 * hollow + .5 * beside + .17 * patchy - .55 * smooth(.75, 1.3, slope) - .62 * trod - .20 * carriage - .34 * rut + .10 * crown + .20 * carriage * noise(.8, 17) - .36 * smooth(.62, .95, sky + .12 * noise(1.6, 23)) * smooth(7, 13, camp_far) + .12 * smooth(.35, .2, sky)
litter *= smooth(.02, .45, shore + .10 * noise(.4, 22)) * (1 - .92 * turf)
humps = -hollow * .55 + .5 * noise(1.2, 30) + .25 * noise(.35, 31)
foot_ = np.zeros((N, N), np.float32)
for x, z, t, _, k in TREES[:, :5]:
    if KIND[int(k)].startswith(("oak_stump", "beech_stump", "hazel", "beech_bush", "alder", "hawthorn", "blackthorn", "bramble", "willow", "birch")):
        t = t * .35                                          # no cushion round these: a stump would drown in it
    i, j, k = int((z - t * .7 - BZ) / C), int((x - BX) / C), int((t * 3.2 + .6) / C)
    if -k < i < N + k and -k < j < N + k:
        s = np.s_[max(0, i - k):i + k + 1, max(0, j - k):j + k + 1]
        foot_[s] = np.maximum(foot_[s], smooth(t * 3.2 + .5, t, np.hypot(GX[s] - x, GZ[s] - z + t * .7)))
moss = smooth(.55, 1.15, humps * .8 + .95 * foot_ + .55 * np.clip(nd.gaussian_filter(full, .3 / C) * 1.5, 0, 1) + .9 * (damp - .6) + .30 * smooth(1.6, .3, shore) + .25 * noise(9, 32))
moss *= smooth(.02, .2, shore) * (1 - trod) * (1 - .93 * carriage) * (1 - .8 * smooth(.5, 1.2, hollow)) * (1 - .6 * smooth(.6, .95, sky)) * (1 - .9 * turf)
bare = np.clip(.5 * trod + smooth(.65, 1.2, slope) * smooth(.0, .1, shore) + .25 * smooth(.9, 1.6, noise(1.1, 33)) * (1 - .7 * turf) + .9 * bog * smooth(.10, -.02, H - W), 0, 1)
bar = smooth(.010, .045, bend) * smooth(1.5, .2, shore + .25 * noise(.8, 34)) * (bog < .02) * (np.abs(shore) < 9)
gravel = np.clip(smooth(.14, -.05, shore) * (bog < .02) + bar, 0, 1)
old_ = smooth(.5, .95, damp + .18 * noise(1.4, 35) + .22 * hollow)
litter = np.clip(litter, 0, 1.3) * (1 - .9 * gravel) * (1 - .55 * moss)
packed = np.maximum(packed, .55 * trod)                      # foot paths are trodden too
LAYERS = np.stack([litter * (1 - old_), litter * old_, moss, np.maximum(gravel, packed)], -1).clip(0, 1)      # the last one is gravel by the water and a road's packed earth up in the wood
H += .035 * beside * dry * inner + .018 * moss * dry * inner
occ = np.clip(1 - .75 * nd.gaussian_filter(full, .10 / C) - .55 * nd.gaussian_filter(full, .38 / C) - .10 * np.clip(hollow, 0, 2), .38, 1)      # between a stump and two trunks it is dark, not black
say("layers; sky", np.percentile(sky, [5, 25, 50, 75, 95]).round(2))

ROADSIDE = carriage * (1 - rut) * (.25 + .75 * smooth(.35, .8, sky)) * smooth(-.3, .7, noise(1.3, 16) + .5 * crown)

# land.py's piece goes in as it is; only from 27 m on it turns into its neighbours
n16 = MADE["n"]
P_LAY = take(MADE["tables"]["layers"], "u1").reshape(n16, n16, 4) / 255.
P_MORE = take(MADE["tables"]["more"], "u1").reshape(n16, n16, 4) / 255.
P_HIGH = take(MADE["tables"]["high"]).reshape(n16, n16, 2)
P_RUSH = take(MADE["tables"]["rush"]).reshape(n16, n16)
g16 = (np.arange(n16) + .5) / 16 - 32
PX, PZ = np.meshgrid(g16, g16)
mix = smooth(27., 31.5, np.maximum(abs(PX), abs(PZ)))
blend = lambda a, b: a * (1 - (mix[..., None] if a.ndim > 2 else mix)) + b * (mix[..., None] if a.ndim > 2 else mix)
fine = lambda T: np.stack([sample(T[..., k], PX, PZ) for k in range(T.shape[-1])], -1) if T.ndim > 2 else sample(T, PX, PZ)
MORE = np.stack([bare, damp, occ, sky], -1).clip(0, 1)
P_LAY, P_MORE = blend(P_LAY, fine(LAYERS)), blend(P_MORE, fine(MORE))
P_HIGH = np.stack([blend(P_HIGH[..., 0], sample(H, PX, PZ)), blend(P_HIGH[..., 1], sample(H - W, PX, PZ))], -1)
s = np.s_[int((-32 - BZ) / C):int((32 - BZ) / C), int((-32 - BX) / C):int((32 - BX) / C)]
half = lambda T: T.reshape(n16 // 2, 2, n16 // 2, 2, *T.shape[2:]).mean((1, 3))
LAYERS[s], MORE[s] = half(P_LAY), half(P_MORE)
W[s] = half(P_HIGH[..., 0] - P_HIGH[..., 1]); H[s] = half(P_HIGH[..., 0]); rush[s] = half(blend(P_RUSH, sample(rush, PX, PZ)))
sky = MORE[..., 3]

# ---------------------------------------------------------------- what grows and lies about
busy = nd.maximum_filter(full, 3) > .5
here = np.maximum(np.abs(GX), np.abs(GZ)) < 32
busy |= here                                                 # there it has been sown
onroad = np.maximum(trod, np.maximum(rut, .8 * carriage))
bare_ = lambda e: 1 - np.clip(onroad * e, 0, 1)
at_camp = smooth(9, 15, camp_far)
wood_edge = smooth(1.3, .3, shore) * smooth(.10, .2, shore)
fernish = np.clip(smooth(.35, 1.1, noise(3.2, 60) + .6 * noise(17, 64) + 2.2 * (damp - .58) + .5 * (sky - .4)) * bare_(1.5) * smooth(.25, .7, shore) * (1 - bar) * at_camp * (1 - .88 * turf), 0, 1)
sorrelish = np.clip(smooth(.0, .8, 1.1 * LAYERS[..., 2] + .6 * foot_ + .35 * noise(1.5, 61) + .3 * noise(14, 65) + .5 * (damp - .5) - .35 * sky) * bare_(2) * smooth(.15, .5, shore) * (1 - bar), 0, 1)
grassish = np.clip(smooth(.60, .95, sky + .18 * noise(1.3, 62) + .10 * noise(6, 66)) * smooth(.08, .3, shore) * bare_(1.5) * (1 - .8 * bar) * (.55 + .45 * at_camp), 0, 1)
young = np.clip(smooth(.3, 1.2, noise(4, 63) + 1.1 * sky) * smooth(.5, 1, shore) * bare_(2) * smooth(11, 17, camp_far) * (1 - .6 * turf), 0, 1)
sedgish = np.clip(wood_edge * (1 - bar * .6) + 1.2 * bog * smooth(-.04, .05, H - W) * smooth(.30, .10, H - W), 0, 1)
COUNT = {}


def sow(name, much, per, space, kinds=4, big=(.8, 1.2), lie=0., bunch=None, sink=0., tint=(.85, 1.12), high=None, first=0):
    """per: so many bunches on a square metre where it grows best. high: a map, so many times its size it gets there; the paint hears it too"""
    n = 0
    M = rnd.poisson(per * 224 * 224)
    X = np.c_[rnd.uniform(X0, X0 + 224, M), rnd.uniform(Z0, Z0 + 224, M)]
    X = X[rnd.random(M) < sample(much, X[:, 0], X[:, 1])]
    w = max(1, int(space / C + .5)) - 1
    for p in X:
        for j in range(1 if bunch is None else rnd.integers(1, bunch[0] + 1)):
            x, z = p + (rnd.normal(size=2) * bunch[1] if j else 0)
            i, l = int((z - BZ) / C), int((x - BX) / C)
            if not inside(x, z, EDGE) or busy[i - w:i + w + 1, l - w:l + w + 1].any() or shore[i, l] < .04 or (j and much[i, l] < .02):      # nor does one of a bunch stray onto the road
                continue
            if space >= .1:
                busy[i - w:i + w + 1, l - w:l + w + 1] = True
            up = F.unit(np.array([0, 1., 0]) * (1 - lie) + way_up(x, z) * lie)
            h = 1. if high is None else float(high[i, l])
            add(f"{name}_{first + rnd.integers(kinds)}", row(turned(rnd.uniform(0, 6.28), rnd.uniform(*big) * h, up), (x, float(ground(x, z)) - sink, z), (rnd.uniform(*tint), rnd.random(), 0 if high is None else min(h, 2.), 0)))
            n += 1
    COUNT[name] = COUNT.get(name, 0) + n


sow("fern", fernish, .42, .22, bunch=(4, .55), big=(.7, 1.4), lie=.35)
sow("sapling", young, .11, .12, bunch=(4, .6), big=(.6, 1.5), kinds=7)
sow("sedge", sedgish, 1.6, .12, big=(.8, 1.25), kinds=3, lie=.3, bunch=(4, .22))
sow("sorrel", sorrelish, .95, .07, bunch=(11, .26), big=(.8, 1.25), lie=.9, sink=.004)
flowery = lambda seed, least: turf * smooth(least, least + .7, noise(4.5, seed) + .5 * noise(1.4, seed + 1))      # each kind in places of its own, not one here and one there
UP = .42 + .80 * TALL_GRASS
over_ = np.clip(nd.gaussian_filter(turf, .45 / C) * 1.5 * (shore > .15) * bare_(1.3) * piece_, 0, 1) * (1 - turf)      # and its rim hangs over the leaf litter for a step or two
sward = np.maximum(turf, over_ * smooth(-.5, .6, noise(.8, 76)))
sow("meadow", sward * (.60 + .40 * TALL_GRASS), 10., .10, kinds=3, big=(.62, 1.28), lie=.35, high=UP)
sow("turf", sward * (1 - .6 * TALL_GRASS), 8., .05, kinds=2, big=(.8, 1.25), lie=.8)
hairy = smooth(-.35, .35, noise(8, 73) + .6 * (damp - .5))
sow("hair", turf * smooth(.38, .8, TALL_GRASS) * hairy * smooth(-.6, .5, noise(2.5, 74)), 1.5, .1, kinds=2, big=(.75, 1.15), lie=.15)
sow("reed", turf * smooth(.45, .85, TALL_GRASS) * (1 - hairy) * smooth(-.5, .5, noise(2.5, 75)), 2.2, .1, kinds=2, big=(.75, 1.15), lie=.15)
for k, (seed, least, per) in enumerate(((80, .25, 1.1), (83, .35, .8), (86, .2, .9), (89, .45, .9))):
    sow("flower", flowery(seed, least) * ((1 - .5 * TALL_GRASS) if k == 2 else 1), per, .07, kinds=1, first=k, big=(.75, 1.2), lie=.1, tint=(.9, 1.08), bunch=(3, .3))
sow("grass", grassish * (1 - turf) * (.35 + .65 * smooth(.72, 1, sky)), 5.5, .05, bunch=(9, .25), big=(.75, 1.5), lie=.5)
sow("grass", ROADSIDE, 9., .04, bunch=(6, .16), big=(.38, .8), lie=.5)      # short grass on the crown and beside the ruts
sow("toad", np.clip(2.5 * beside + .5 * foot_, 0, 1) * bare_(1) * smooth(.3, .6, shore), .05, .07, bunch=(3, .22), big=(.7, 1.1), kinds=3)
say("sown", COUNT)
# how green all that makes the ground from afar, where single blades are no longer drawn: the overview carries it on dry land in the place where the brook keeps its rush
GREEN = np.clip(grassish * (1 - turf) * (.35 + .65 * smooth(.72, 1, sky)) + .8 * ROADSIDE + .45 * sorrelish + .7 * sedgish + .35 * fernish, 0, 1) * (1 - LAYERS[..., 2] * .5)
GREEN = np.maximum(.5 * GREEN * (1 - turf), turf)            # up to .5: single plants over brown ground. From there to 1: turf closes
FREE = MORE[..., 2].copy()
MORE[..., 2] *= 1 - .28 * turf * TALL_GRASS                  # between high blades it is dim, seen from near


def brook_bits():
    P = BROOK[rnd.integers(len(BROOK), size=60000)] + rnd.normal(size=(60000, 2)) * 3.6
    n = [0, 0]
    for x, z in P:
        if not inside(x, z, EDGE) or max(abs(x), abs(z)) < 32:
            continue
        d = float(sample(shore, x, z))
        if not -2.6 < d < .5:
            continue
        b = .5 + .5 * np.sin(z * 1.7 + 2.2 * np.sin(z * .61 + x)); q = float(sample(rush, x, z)); y0 = float(ground(x, z))
        if d < -.9:                                          # out on quiet water leaves drift together in loose flocks
            if rnd.random() > .55 * (1 - q) ** 3 * float(smooth(.25, .95, np.sin(x * 1.1 + 2.0 * np.sin(z * .53)) * np.sin(z * .93 + 1.7 * np.sin(x * .47)))):
                continue
        elif rnd.random() < .45 * b + .35 * q + .30 * float(sample(bar, x, z)):
            size = float(np.clip(rnd.lognormal(-2.45, .45), .035, .24)); n[0] += 1
            add(f"pebble_{rnd.integers(4)}", row(turned(rnd.uniform(0, 6.28), size), (x, y0 + size * .10, z), (rnd.uniform(.75, 1.2), 0, 0, 0)))
            continue
        if d < -.9 or -.45 < d < .03 and rnd.random() < .42 * (1 - b) * (1 - q) + .02:
            y = float(sample(W, x, z)) + .006
            if y > y0 - .01:
                n[1] += 1
                add(f"leaf_{rnd.integers(0, 2)}", row(turned(rnd.uniform(0, 6.28), .072 * rnd.uniform(.75, 1.2)), (x, y, z), (rnd.uniform(.6, 1.), rnd.integers(8) if rnd.random() < .7 else rnd.integers(8, 16), rnd.random(), 0)))
    return n


def twigs():
    n = 0
    for x, z in np.c_[rnd.uniform(X0, X0 + 224, 42000), rnd.uniform(Z0, Z0 + 224, 42000)]:
        k = rnd.choice(3, p=[.45, .35, .20]); l = [.25, .5, .95][k]
        if sample(shore, x, z) < .2 or sample(onroad, x, z) > .5 or rnd.random() < .6 * (sample(sky, x, z) > .8):
            continue
        yaw = np.arctan2(-STORM[1], STORM[0]) + rnd.normal() * .38
        px, pz = x + np.linspace(-.5, .5, 9) * l * np.cos(yaw), z - np.linspace(-.5, .5, 9) * l * np.sin(yaw)
        i, j = ((pz - BZ) / C).astype(int), ((px - BX) / C).astype(int)
        if busy[i, j].any():
            continue
        busy[i, j] = True
        y = ground(px, pz); a = F.unit(np.array([px[-1] - px[0], y[-1] - y[0], pz[-1] - pz[0]]))
        add(f"twig_{k}", row(turned(yaw, 1., F.unit(np.cross(a, np.cross([0, 1, 0], a)))), (x, float(y.mean()) + .009, z), (1, 0, 0, 0))); n += 1
    return n


def road_stones():
    """small ones pressed into the road, larger ones pushed to its sides by wheels"""
    n = 0
    k = rnd.integers(len(ROAD), size=16000); u = F.unit(np.gradient(ROAD, axis=0))
    for (x, z), (a, b) in zip(ROAD[k] + rnd.normal(size=(16000, 2)) * .15, u[k]):
        s = float(rnd.choice([-1, 1]) * (abs(rnd.normal() * .55) if rnd.random() < .6 else rnd.uniform(1.0, 2.1))); x, z = x - b * s, z + a * s
        if not inside(x, z, EDGE) or rnd.random() > .28 + .5 * float(smooth(-.2, .9, np.sin(x * .9 + 2 * np.sin(z * .37)))) or float(sample(shore, x, z)) < .1 or float(sample(rut, x, z)) > .75 and rnd.random() < .6:
            continue
        size = float(np.clip(rnd.lognormal(-3.05 if abs(s) < 1 else -2.7, .42), .022, .17)); n += 1
        add(f"pebble_{rnd.integers(4)}", row(turned(rnd.uniform(0, 6.28), size), (x, float(ground(x, z)) - size * .12, z), (rnd.uniform(.8, 1.2), 0, 0, 0)))
    return n


say("stones of the road", road_stones())
say("pebbles and leaves at the brook", brook_bits(), "twigs", twigs())
OLD_LEAF = 16.
for name, rows in OLD.items():
    if name.startswith(("trunk", "bough")):
        continue
    rows = rows[np.maximum(abs(rows[:, 3]), abs(rows[:, 11])) < OLD_LEAF] if name.startswith("leaf") else rows
    CROWD.setdefault(name, []).extend(rows)
# loose leaves elsewhere: four handfuls for 8 x 8 m, laid down again and again in four turns. Each leaf has its number, and the shader lets it lie where enough gather
for k in range(4):
    r = np.random.default_rng(900 + k); rows = []
    for a, b in r.uniform(-4, 4, (3280, 2)):
        cell_ = r.integers(8) if r.random() < .72 else r.integers(8, 16)
        big = (.070 if cell_ < 8 else .092 if cell_ < 14 else .07) * r.uniform(.75, 1.2)
        rows.append(row(turned(r.uniform(0, 6.28), big, F.unit(np.array([0, 1, 0]) + r.normal(size=3) * [.16, 0, .16])), (a, .002, b), (r.uniform(.62, 1.12), cell_, r.random(), r.random())))
    SHAPES[f"_handful_{k}"] = np.array(rows, np.float32)

# ---------------------------------------------------------------- out
shutil.rmtree(OUT, ignore_errors=True); os.makedirs(OUT)


class File:
    def __init__(self):
        self.parts, self.at, self.told = [], 0, {}

    def give(self, a, t="<f4"):
        b = np.ascontiguousarray(a, t).tobytes()
        b += b"\0" * (-len(b) % 4)
        self.parts.append(b); self.at += len(b)
        return [self.at - len(b), len(b)]

    def shape(self, m):
        d = dict(v=self.give(m["v"]), n=self.give(m["n"]), uv=self.give(m["uv"]), c=self.give(m["c"]), i=self.give(m["i"], "<i4"))
        return d

    def rows(self, a):
        """as the engine wants them: turn and place, a colour of ones, its own numbers. And the box they fill"""
        a = np.asarray(a, np.float32)
        p = a[:, [3, 7, 11]]
        return self.give(np.c_[a[:, :12], np.ones((len(a), 4), np.float32), a[:, 12:]]) + [len(a), *p.min(0).round(2).tolist(), *p.max(0).round(2).tolist()]

    def block(self, a, fine):
        """the same, sorted by small squares, so that the full shapes need only be drawn from those close by: [..., [first, how many, box], ...]"""
        q = np.floor(a[:, [3, 11]] / fine).astype(int)
        u, k = np.unique(q, axis=0, return_inverse=True)
        k = k.ravel(); o = np.argsort(k, kind="stable"); a, k = a[o], k[o]
        subs = []
        for j in range(len(u)):
            e = np.flatnonzero(k == j); p = a[e][:, [3, 7, 11]]
            subs.append([int(e[0]), len(e), *p.min(0).round(2).tolist(), *p.max(0).round(2).tolist()])
        return self.rows(a) + [subs]

    def save(self, name):
        raw = b"".join(self.parts)
        head = json.dumps(self.told, separators=(",", ":")).encode()
        head += b" " * (-len(head) % 4)
        z = zlib.compress(head + raw, 6)
        open(f"{OUT}/{name}.bin", "wb").write(np.array([len(head), len(head) + len(raw)], "<i4").tobytes() + z)
        return len(z), len(raw)


def old_shape(name):
    d = MADE["shapes"][name]
    return dict(v=take(d["v"]).reshape(-1, 3), n=take(d["n"]).reshape(-1, 3), uv=take(d["uv"]).reshape(-1, 2), c=take(d["c"]).reshape(-1, 4), i=take(d["i"], "<i4").reshape(-1, 3))


f = File()
f.told["shapes"] = {}
for name in MADE["shapes"]:
    if not name.startswith(("solid", "moss@", "ivy", "trunk")) and not (name.startswith("leaf") and "~" in name):
        m = old_shape(name)
        if name.startswith("leaf") and not name.endswith("~1"):   # full, half as fine, and from five metres on two triangles
            P, U = m["v"].reshape(5, 5, 3), m["uv"].reshape(5, 5, 2)
            f.told["shapes"][name + "~1"] = f.shape(F.sheet(P[::2, ::2], U[::2, ::2])); f.told["shapes"][name + "~2"] = f.shape(F.sheet(P[::4, ::4], U[::4, ::4]))
        f.told["shapes"][name] = f.shape(m)
for k in range(4):                                           # wood sorrel from eight metres on: half as many leaves, and larger
    f.told["shapes"][f"sorrel_{k}~2"] = f.shape(F.sorrel(k, [10, 13, 8, 15][k], [.11, .14, .09, .15][k], plain=True, big=1.4))
for k in range(4):                                           # grass and sedge from some metres on: fewer and wider blades
    f.told["shapes"][f"grass_{k}~2"] = f.shape(F.grass(k, [4, 5, 3, 6][k], [.20, .27, .16, .24][k] * 1.05, .0155, parts=2))
for k in range(7):                                           # little trees further off: fewer, larger leaves, and stalks that turn to the eye
    f.told["shapes"][f"sapling_{k}~1"] = f.shape(F.sapling(k, [.32, .5, .24, .62, .42, 1.25, 1.7][k], [6, 9, 5, 11, 8, 20, 26][k], (4, 7) if k < 5 else (6, 10), .062 if k < 5 else .072, far=True))
for k in range(3):
    f.told["shapes"][f"sedge_{k}~2"] = f.shape(F.grass(20 + k, 11, .48, .026, (1.5, 2.6), .06, parts=2))
for k, l in enumerate((.25, .5, .95)):                       # a twig seen from some metres: a little roof of two strips
    u = np.linspace(-.5, .5, 4) * l; w = .0075 * np.array([-1, 0, 1.]); U, V = np.meshgrid(u, w, indexing="ij")
    f.told["shapes"][f"twig_{k}~1"] = f.shape(F.facing(F.sheet(np.stack([U, .008 - abs(V) * .8 + 0 * U, V], -1), np.stack([V * 8, U], -1))))
for name, m in SHAPES.items():
    if name[0] != "_":
        f.told["shapes"][name] = f.shape(m)
import meadow
for name, m in meadow.shapes().items():
    f.told["shapes"][name] = f.shape(m)
f.told["handfuls"] = [f.block(SHAPES[f"_handful_{k}"], 4.) for k in range(4)]
say("shapes", f.save("shapes"))

FINE = {"sorrel": 4., "grass": 4., "meadow": 4., "turf": 4., "hair": 4., "reed": 4., "flower": 4., "leaf": 4., "bough": 16., "spray": 16., "ivy": 16.}      # the small squares for full shapes; 8 m for all others
squared = {}
for name, rows in CROWD.items():
    a = np.array(rows, np.float32)
    sq = np.floor((a[:, [3, 11]] - [X0, Z0]) / TILE).astype(int)
    for t in np.unique(sq, axis=0):
        squared.setdefault(tuple(t), {})[name] = a[(sq == t).all(1)]
olds = {}
for name in MADE["shapes"]:
    if name.startswith(("solid", "moss@", "ivy")):
        m = old_shape(name)
        c = m["v"][m["i"]].mean(1)[:, [0, 2]]; q = np.floor((c - [X0, Z0]) / TILE).astype(int)
        for t in np.unique(q, axis=0):
            olds.setdefault(tuple(t), {})[name.split("@")[0]] = olds.get(tuple(t), {}).get(name.split("@")[0], []) + [dict(m, i=m["i"][(q == t).all(1)])]


def trimmed(m):
    u, j = np.unique(m["i"], return_inverse=True)
    return {k: (m[k][u] if k != "i" else j.reshape(-1, 3)) for k in ("v", "n", "uv", "c", "i")}


for paint, m in BAKED:
    t = tuple(np.floor((m["v"][:, [0, 2]].mean(0) - [X0, Z0]) / TILE).astype(int))
    olds.setdefault(t, {}).setdefault("solid_" + paint, []).append(m); olds[t].setdefault("moss", []).append(shells(m))
sizes = np.zeros((2, 2), int)
TILES = []
for tj in range(-RING, NT + RING):
    for ti in range(-RING, NT + RING):
        mine = squared.get((ti, tj), {})
        x0, z0 = X0 + ti * TILE, Z0 + tj * TILE
        walked = 0 <= ti < NT and 0 <= tj < NT
        f = File()
        a = ROWS[(np.floor((ROWS[:, 3] - X0) / TILE) == ti) & (np.floor((ROWS[:, 11] - Z0) / TILE) == tj)]
        f.told["trees"] = []                                 # by squares of 16 m and kind
        q = np.floor((a[:, [3, 11]] - [x0, z0]) / 16).astype(int)
        for u in np.unique(np.c_[q, a[:, 16]], axis=0).astype(int):
            f.told["trees"].append([int(u[2]), *f.rows(a[(q == u[:2]).all(1) & (a[:, 16] == u[2])][:, :16])])
        sizes[0] += f.save(f"far_{ti}_{tj}")
        TILES.append([ti, tj, int(walked)])
        if not walked:
            continue
        f = File(); f.told.update(crowds={}, baked={})
        for name, a in mine.items():
            q = np.floor((a[:, [3, 11]] - [x0, z0]) / 16.).astype(int)
            f.told["crowds"][name] = [f.block(a[(q == s).all(1)], FINE.get(name.split("_")[0], 8.)) for s in np.unique(q, axis=0)]
        for name, ms in olds.get((ti, tj), {}).items():
            f.told["baked"][name] = f.shape(trimmed(F.join([{k: m[k] for k in ("v", "n", "uv", "c", "i")} for m in ms])))
        piece = -32 <= x0 < 32 and -32 <= z0 < 32
        c, L_, M_, Hh, A = (1 / 16, P_LAY, P_MORE, P_HIGH, -32.) if piece else (C, LAYERS, MORE, None, None)
        n = int(TILE / c) + 2
        if piece:                                            # its own fine cells, and a cell of the neighbour round it
            i, j = np.arange(n) - 1 + int((z0 + 32) * 16), np.arange(n) - 1 + int((x0 + 32) * 16)
            i, j = i.clip(0, n16 - 1), j.clip(0, n16 - 1)
            lay, more, hi = L_[np.ix_(i, j)], M_[np.ix_(i, j)], Hh[np.ix_(i, j)].copy()
        else:
            s = np.s_[int((z0 - BZ) / C) - 1:int((z0 - BZ) / C) - 1 + n, int((x0 - BX) / C) - 1:int((x0 - BX) / C) - 1 + n]
            lay, more, hi = L_[s], M_[s], np.stack([H[s], H[s] - W[s]], -1)
        base = round(float(hi[..., 0].mean()), 2)
        hi[..., 0] -= base
        step = .125 if piece else .25
        k = int(8 / step)
        mm = lay[1:-1, 1:-1, 2] * (1 - .6 * np.clip(lay[1:-1, 1:-1, 0], 0, 1))
        mm = nd.maximum_filter(mm, 3).reshape(int(TILE / step), 2, int(TILE / step), 2).max((1, 3)) > .30
        mossy = [f.give(np.flatnonzero(mm[a * k:a * k + k, b * k:b * k + k]), "<i4") for a in range(4) for b in range(4)]
        f.told.update(n=n, base=base, step=step, moss=mossy, low=float(hi[..., 0].min()), top=float(hi[..., 0].max()), leaves=[int(not (piece and max(abs(x0 + b * 8 + 4), abs(z0 + a * 8 + 4)) < OLD_LEAF)) for a in range(4) for b in range(4)],
                layers=f.give(lay * 255 + .5, "u1"), more=f.give(more.clip(0, 1) * 255 + .5, "u1"), high=f.give(hi, "<f2"))
        sizes[1] += f.save(f"near_{ti}_{tj}")
say("tiles", len(TILES), "far", sizes[0] // 1000000, "MB, near", sizes[1] // 1000000, "MB")

# the overview: what whole-picture paints and plain far ground ask. High at 1/4 m, the rest at 1/2
n = SEEN * 4
q = (np.arange(n) + .5) / 4
OX, OZ = np.meshgrid(SX + q, SZ + q)
oh = of_land(RH, OX, OZ); ow = of_land(RW, OX, OZ)
oh = np.where(oh < ow, ow - np.minimum(ow - oh, .55 * (ow - oh) + .12), oh)
two = lambda T, k: T.reshape(T.shape[0] // k, k, T.shape[1] // k, k, *T.shape[2:]).mean((1, 3))
e = int(EDGE / C)
s4 = np.s_[RING * TILE * 4:-RING * TILE * 4, RING * TILE * 4:-RING * TILE * 4]
fade = smooth(0, 6, np.minimum.reduce([OX - X0, X0 + 224 - OX, OZ - Z0, Z0 + 224 - OZ]))[s4]
oh[s4] = oh[s4] * (1 - fade) + fade * two(H, 2)[32:-32, 32:-32]; ow[s4] = ow[s4] * (1 - fade) + fade * two(W, 2)[32:-32, 32:-32]
f = File()
n2 = SEEN * 2
olay = np.zeros((n2, n2, 4)); olay[:] = [.60, .28, .10, 0]
wet2 = two(oh - ow, 2) < 0; olay[wet2] = [0, 0, 0, 1]
spot = np.zeros((n2, n2, 4)); q2 = two(np.stack([OX, OZ], -1), 2)
spot[..., 0] = np.maximum(at1(open1, q2[..., 0], q2[..., 1]), .85 * wet2); spot[..., 1] = 1; spot[..., 2] = .05
spot[..., 3] = np.where(two(oh - ow, 2) > .1, smooth(.60, .90, spot[..., 0] + .12 * noise(6, 69, SX, SZ, n2, .5)), 0)
s2 = np.s_[RING * TILE * 2:-RING * TILE * 2, RING * TILE * 2:-RING * TILE * 2]
fade = fade[::2, ::2, None]; c4 = lambda T: two(T, 4)[16:-16, 16:-16]
olay[s2] = olay[s2] * (1 - fade) + fade * c4(LAYERS)
spot[s2] = spot[s2] * (1 - fade) + fade * np.stack([c4(sky), c4(FREE), c4(np.maximum(bare, packed)), np.where(nd.minimum_filter(c4(H - W), 5) > .1, c4(GREEN), c4(rush))], -1)
_, bi2 = line_far(BROOK, q2[..., 0], q2[..., 1])
run = np.where((_ < 11)[..., None], RUN[bi2], 0)             # other water stands
f.told.update(x=SX, z=SZ, wide=SEEN, tile=TILE, x0=X0, z0=Z0, nt=NT, high_n=n, n=n2, level=LEVEL, kinds=KIND, middle=MIDDLE, camp=CAMP.tolist(), beech=MADE["beech"], tiles=TILES,
    high=f.give(np.stack([oh, oh - ow], -1), "<f2"), layers=f.give(olay.clip(0, 1) * 255 + .5, "u1"), spot=f.give(spot.clip(0, 1) * 255 + .5, "u1"), heights=f.give(two(H, 2)[32:-32, 32:-32], "<f4"),
    run=f.give((np.stack([run[..., 0], run[..., 1]], -1) * .5 + .5) * 255, "u1"), logs=LOGS, stems=np.round(TREES[:, :3], 3).tolist() + [list(t) for t in TREES0],
    fords=fords.tolist(), gaps=[p[:3] for p in GIANT], stones=[list(map(float, s)) for s in STONES if s[2] > .55] + [s for s in MADE["stones"] if s[2] > .55])
# water only where there is some: one sheet of 1 m squares for each tile that has it
say("overview", f.save("all"))
np.savez_compressed(HERE + "/made/map.npz", sky=sky[::4, ::4], layers=LAYERS[::4, ::4], H=H[::4, ::4], W=W[::4, ::4], bog=bog[::4, ::4], trod=trod[::4, ::4], rush=rush[::4, ::4], close=close)

if "map" in sys.argv:
    from PIL import Image
    c = (LAYERS[..., :1] * [.6, .4, .2] + LAYERS[..., 1:2] * [.35, .22, .12] + LAYERS[..., 2:3] * [.2, .5, .1] + LAYERS[..., 3:] * [.5, .5, .5]) * MORE[..., 2:3] * (.25 + 1.0 * sky[..., None])
    c += bare[..., None] * [.25, .2, .15]
    u = H < W; c[u] = c[u] * .5 + [0, .12, .35]
    c = c[::2, ::2]
    for n_, col in (("fern", (0, 1, 0)), ("sorrel", (.6, 1, .5)), ("grass", (1, 1, 0)), ("sapling", (0, 1, 1)), ("sedge", (1, .5, 0)), ("roots", (1, 0, 0))):
        for k, rows in CROWD.items():
            if k.startswith(n_):
                a = np.array(rows); i, j = ((a[:, 11] - BZ) * 4).astype(int), ((a[:, 3] - BX) * 4).astype(int)
                e = 2 if n_ == "roots" else 0
                for p in range(-e, e + 1):
                    for q in range(-e, e + 1):
                        c[(i + p).clip(0, N // 2 - 1), (j + q).clip(0, N // 2 - 1)] = col
    Image.fromarray((c.clip(0, 1) * 255).astype("uint8")).save(sys.argv[2])
