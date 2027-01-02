"""Which tree stands where on a whole land of 6.6 km: one table, for the near view and the far one.

    python3 plant.py LAND.npz brooks.npz road.npz PLACES.json SHARED.pkl OUT.npz [map.png]      # half a minute

The wood is laid out in stands of about 260 m, each of its own kind by what its ground is like (damp, sun, steepness), no two alike side by side along the road. In them clearings,
wet open ground, gaps where old ones fell. Then the trees are set by size, the biggest first; each asks only for the room it needs. Near the camp they are the floor's own (SHARED, from_floor.py)."""
import json, pickle, sys, time
import numpy as np, numba as nb
from scipy import ndimage as nd
from scipy.spatial import cKDTree
import kinds
from kinds import K
t0 = time.time(); say = lambda *a: print("%5.1f s" % (time.time() - t0), *a, flush=True)
smooth = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
f = np.load(sys.argv[1]); z, water, damp = f["z"], f["water"], f["damp"].astype("f4"); R = np.load(sys.argv[3]); ground = R["ground"]; road = R["road"]; P = json.load(open(sys.argv[4])); S = pickle.load(open(sys.argv[5], "rb"))
n = z.shape[0]; m = n // 4; rng = np.random.default_rng(2461209); MIDDLE = np.array([2494., 4950.]); STORM = np.array([.8, -.6])
four = lambda a: a.reshape(m, 4, m, 4).mean((1, 3)); YY, XX = np.mgrid[:m, :m].astype("f4") * 4 + 2
if damp.max() > 2:
    damp = damp / 250.


def noise(wide, seed):                                       # -1 to 1 is its usual step, a number every 4 m
    a = nd.gaussian_filter(np.random.default_rng([77, seed]).standard_normal((m, m)).astype("f4"), wide / 12., mode="wrap"); return a / a.std()


# ---------------------------------------------------------------- what the ground is like
wet = np.isfinite(water) & (water > z - .02); sea = wet & (np.abs(water) < .01)
sea = nd.binary_opening(sea[::4, ::4], iterations=3)
ds = (nd.distance_transform_edt(~sea) * 4).astype("f4"); dwf = nd.distance_transform_edt(~wet).astype("f4"); dw = four(dwf)
h4 = nd.gaussian_filter(four(ground), 1.5); gz, gx = np.gradient(h4, 4.); steep = np.hypot(gx, gz); south = -gz      # + : falls to the south, into the sun
d4 = nd.gaussian_filter(four(damp), 2); hollow = np.clip((nd.gaussian_filter(h4, 12) - h4) / 3, -1, 1)
land = four(wet.astype("f4")) < .3; rank = lambda a: (np.searchsorted(np.sort(a[land][::16]), a) / max(1, land.sum() // 16)).astype("f4")
moist = np.clip(.75 * rank(d4) + .25 * rank(hollow), 0, 1); sunny = np.clip(rank(south + .15 * steep), 0, 1)
near_wet = nd.distance_transform_edt(~wet, return_distances=False, return_indices=True); level = nd.gaussian_filter(water[near_wet[0], near_wet[1]], 2); del near_wet
g1 = nd.gaussian_filter(ground, .7); over = g1 - level       # over the next water
dent = nd.gaussian_filter(ground, 13) - nd.gaussian_filter(ground, .9); slope1 = np.hypot(*np.gradient(nd.gaussian_filter(ground, 3)))
bog = nd.gaussian_filter(smooth(.57, .62, damp) * smooth(.03, .13, dent), 2.5) * smooth(.16, .07, slope1) * smooth(12, 24, dwf); del dent, slope1
say("ground read; damp", np.percentile(d4[land], [5, 50, 95]).round(2), "boggy", (bog > .3).mean().round(4))
camp = np.array(P["camp"], float); off = lambda q: np.hypot(XX - q[0], YY - q[1])
RT = cKDTree(road[:, :2]); road4 = RT.query(np.c_[XX.ravel(), YY.ravel()], distance_upper_bound=90)[0].reshape(m, m); road4 = np.where(np.isfinite(road4), road4, 90).astype("f4")
houses = np.array([h["at"] for h in P["houses"]])

# ---------------------------------------------------------------- open places. `glade`: metres inside one (+), or from its edge (-)
glade = np.full((m, m), -99., "f4"); rag = noise(26, 1) * .14 + noise(60, 2) * .10


def open_up(at, r, ragged=1.):
    x0, x1 = int(max((at[0] - r * 1.8) // 4 - 12, 0)), int(min((at[0] + r * 1.8) // 4 + 13, m)); y0, y1 = int(max((at[1] - r * 1.8) // 4 - 12, 0)), int(min((at[1] + r * 1.8) // 4 + 13, m)); s = np.s_[y0:y1, x0:x1]
    glade[s] = np.maximum(glade[s], r * (1 + ragged * rag[s]) - np.hypot(XX[s] - at[0], YY[s] - at[1]))


T0 = S["TREES"]; lo = np.floor(T0[:, :2].min(0)) + MIDDLE; hi = np.ceil(T0[:, :2].max(0)) + MIDDLE      # the floor's own piece of wood
home = lambda x, y, e=0.: (x > lo[0] - e) & (x < hi[0] + e) & (y > lo[1] - e) & (y < hi[1] + e)
# in the wood: where wide waves of luck run high, more on dry sunny ground, none on steep and none in the floor's piece. Ragged, some long, 20 to 110 m
luck_ = noise(112, 1) + .36 * noise(42, 2) + .10 * noise(18, 3) + .45 * noise(700, 4) + .55 * (sunny - .5) - .3 * (moist - .5) - 2.5 * smooth(.35, .6, steep); ok = land & ~home(XX, YY, 14) & (ds > 40); luck_ = np.where(ok, luck_, -9)
glass = luck_ > np.quantile(luck_[ok], 1 - .118); lab, k = nd.label(glass); size = np.bincount(lab.ravel()); glass &= (size[lab] > 22)      # smaller than 350 m2 is no clearing
glade = np.maximum(glade, ((nd.distance_transform_edt(glass) - nd.distance_transform_edt(~glass)) * 4).astype("f4") + np.where(glass, -2, 2)); glade = np.where(glade < -60, -99, glade).astype("f4"); size = size[np.unique(lab[glass])]
glades = size; say("clearings", len(size), "metres across, 10 50 90 %:", np.sqrt(np.percentile(size, [10, 50, 90]) * 16 / .785).round())
open_up(P["hill"], 50, .5); open_up(P["north"], 16, .5); open_up(P["bay"], 17, .5)
for h in houses:
    open_up(h, 27, .5)
# brook meadows: where the ground by a brook lies flat and low, sedge and grass, and light down to the water
mead = np.where((ds > 60) & ~home(XX, YY, 20), np.minimum(np.minimum((noise(95, 3) - .55) * 30, 24 + 8 * noise(30, 4) - dw), (.13 - steep) * 200), -99); glade = np.maximum(glade, np.where(dw > -1, mead, -99).astype("f4"))
strip = 13 + 5 * noise(40, 5); glade = np.maximum(glade, np.where(ds < 60, strip - ds, -99).astype("f4"))      # the shore itself is open
# where the road goes along a river, every other stretch of its bank is open, so that one rides beside the water and sees over it
big = nd.binary_opening(wet, np.hypot(*np.mgrid[-3:4, -3:4]) < 3.3); db = four(nd.distance_transform_edt(~big).astype("f4")); ra = RT.query(np.c_[XX.ravel(), YY.ravel()], distance_upper_bound=90)[1].reshape(m, m).astype("f4"); win = np.sin(ra / 27 + 1.4 * np.sin(ra / 71)) + .25 * noise(20, 41)
view = np.where((win > -.15) & (road4 < 20) & (db < 24) & ~home(XX, YY, 8), np.minimum(np.minimum(13 - road4, 22 - db), (win + .15) * 20), -99); glade = np.maximum(glade, view.astype("f4")); say("open bank by the road", int(((view > 0) & land).sum() * 16), "m2"); del big, ra
open_ = (glade > 0) & land; say("glades", len(glades), "open ground", (open_.sum() / land.sum()).round(3), "of it by brooks", ((mead > 0) & land).sum() / land.sum())

# ---------------------------------------------------------------- stands
HALL, MIXED, LIGHT, SHADE, THICKET, YOUNG = range(6); TYPES = ["old beech hall", "beech of all ages", "light oak", "oak over hornbeam", "young thicket", "storm wood"]
W = 262.; c = int(np.ceil(n / W)) + 2; C = (np.stack(np.meshgrid(np.arange(c), np.arange(c)), -1).reshape(-1, 2) - .5 + rng.uniform(-.34, .34, (c * c, 2))) * W
wx, wz = XX + 34 * noise(120, 6) + 9 * noise(30, 7), YY + 34 * noise(120, 8) + 9 * noise(30, 9); cell = cKDTree(C).query(np.c_[wx.ravel(), wz.ravel()], workers=-1)[1].reshape(m, m)
cnt = np.maximum(np.bincount(cell.ravel(), land.ravel(), len(C)), 1e-9); mean = lambda a: np.bincount(cell.ravel(), (a * land).ravel(), len(C)) / cnt
M_, S_, E_ = mean(moist), mean(sunny), mean(steep)
wish = np.stack([.9 * smooth(.35, .7, M_) * (1.1 - .7 * S_) + .15, np.full(len(C), .62), 1.9 * smooth(.62, .25, M_) * (.35 + .9 * S_) + .06, 1.0 * smooth(.25, .5, M_) * smooth(.9, .55, M_) * smooth(.35, .15, E_) + .05, np.full(len(C), .36), np.full(len(C), .36)], 1)
pairs = set()
for a, b in ((cell[:, 1:], cell[:, :-1]), (cell[1:], cell[:-1])):
    q = a != b; pairs |= set(map(tuple, np.unique(np.sort(np.c_[a[q], b[q]], 1), axis=0)))
by = {k: set() for k in range(len(C))}
for a, b in pairs:
    by[a].add(b); by[b].add(a)
rc = cell[(road[:, 1] // 4).astype(int), (road[:, 0] // 4).astype(int)]; order = list(dict.fromkeys(rc.tolist())); order += [k for k in range(len(C)) if k not in set(order)]
kind = np.full(len(C), -1); had = []
for k in order:
    w = wish[k] * rng.uniform(.55, 1.45, 6)
    for o in by[k]:
        if kind[o] >= 0: w[kind[o]] *= .12
    if len(had) < len(set(rc.tolist())):                     # along the road no kind comes back at once
        for a, o in enumerate(had[:-4:-1]): w[o] *= (.02, .35, .7)[a]
    kind[k] = int(w.argmax()); had.append(kind[k])
here = cKDTree(C).query(camp)[1]
stand = kind[cell].astype("u1"); share = np.bincount(stand[land], minlength=6) / land.sum(); say("stands", {t: round(float(v), 2) for t, v in zip(TYPES, share)})
seq = [TYPES[kind[k]] for k in rc]; runs = [(seq[a], int(b - a)) for a, b in zip(np.r_[0, np.flatnonzero(rc[1:] != rc[:-1]) + 1], np.r_[np.flatnonzero(rc[1:] != rc[:-1]) + 1, len(rc)])]; say("along the road:", runs)

# ---------------------------------------------------------------- setting trees: who stands keeps others off
MOST = 6_000_000
G = 4.; gn = int(n / G); head = np.full((gn, gn), -1, "i4"); nxt = np.zeros(MOST, "i4"); QX, QZ, QC, QO = np.zeros(MOST, "f4"), np.zeros(MOST, "f4"), np.zeros(MOST, "i1"), np.zeros(MOST, "f4"); many = np.zeros(1, "i8")


@nb.njit
def throw(x, z, cls, need, own, head, nxt, QX, QZ, QC, QO, many, G, n):
    """each in turn: does it find its room? need: metres to those of class 0 tall, 1 half grown, 2 small, 3 what lies or is kept free. own: how far tall and half grown ones must keep from it"""
    ok = np.zeros(len(x), np.bool_); gn = head.shape[0]
    for k in range(len(x)):
        if not (1 < x[k] < n - 1 and 1 < z[k] < n - 1):
            continue
        r = need[k].max(); r = max(r, 12. if cls[k] < 2 else 0.); e = int(r / G) + 1; i, j = int(z[k] / G), int(x[k] / G); free = True
        for a in range(max(i - e, 0), min(i + e + 1, gn)):
            for b in range(max(j - e, 0), min(j + e + 1, gn)):
                q = head[a, b]
                while q >= 0:
                    d = (QX[q] - x[k]) ** 2 + (QZ[q] - z[k]) ** 2; w = need[k, QC[q]]
                    if cls[k] < 2: w = max(w, QO[q])
                    if d < w * w:
                        free = False; break
                    q = nxt[q]
                if not free: break
            if not free: break
        if free:
            ok[k] = True; q = many[0]; QX[q], QZ[q], QC[q], QO[q] = x[k], z[k], cls[k], own[k]; nxt[q] = head[i, j]; head[i, j] = q; many[0] += 1
    return ok


OUT = []
def keep(x, z, k, s, t=None):
    OUT.append(np.c_[x, z, k, s, np.zeros(len(x)) if t is None else t])
def set_(x, z, cls, need, own=0.):
    l = len(x); return throw(x.astype("f8"), z.astype("f8"), np.full(l, cls, "i1") if np.ndim(cls) == 0 else cls.astype("i1"), np.broadcast_to(np.array(need, "f4").T if np.ndim(need) > 1 else np.array(need, "f4"), (l, 4)).copy(), np.broadcast_to(np.float32(own), (l,)).copy(), head, nxt, QX, QZ, QC, QO, many, G, float(n))
def columns(*c):                                             # needs that differ from tree to tree
    l = max(np.size(v) for v in c); return np.stack([np.broadcast_to(np.float32(v), (l,)) for v in c])
see = lambda T, x, z: T[np.clip((z // 4).astype(int), 0, m - 1), np.clip((x // 4).astype(int), 0, m - 1)]
fine = lambda T, x, z: T[np.clip(z.astype(int), 0, n - 1), np.clip(x.astype(int), 0, n - 1)]
anywhere = lambda a_metre: rng.uniform(0, n, (int(a_metre * n * n), 2)).T
mix = lambda x, z, e=9.: see(stand, x + rng.normal(size=len(x)) * e, z + rng.normal(size=len(x)) * e)      # stands grow into each other
turned = lambda yaw: (np.round((np.asarray(yaw) / (2 * np.pi)) % 1 * 254) % 254 + 1)
def pick(table, who):
    """table[type]: {name: share}"""
    o = np.zeros(len(who), "i4"); u = rng.random(len(who))
    for t, d in enumerate(table):
        q = who == t; c = np.cumsum(list(d.values())); o[q] = np.array([K[a] for a in d])[np.searchsorted(c / c[-1], u[q]).clip(0, len(d) - 1)]
    return o
TALL = np.array([v[0] for v in kinds.ALL.values()]); THICK = np.array([v[1] for v in kinds.ALL.values()])
good = np.clip(.45 + .55 * moist - .25 * smooth(.35, .8, steep), 0, 1) * (.55 + .45 * smooth(10, 110, ds)) + .10 * noise(70, 10)      # how high trees get here

# the floor's own trees round the camp
name = S["KIND"]; kk = np.array([K[name[int(k)]] for k in T0[:, 4]]); tt = np.zeros(len(T0))
for a, (x, y) in enumerate(T0[:, :2]):
    w = S["TURN"].get((round(x, 3), round(y, 3)))
    if w is not None: tt[a] = turned(w)
tt[0] = 255                                                  # land.py's old beech: as it was made
free = RT.query(T0[:, :2] + MIDDLE)[0] > 2.3 + .7 * THICK[kk] * T0[:, 5] + np.isin(kk, [K["oak_limb"]]) * 3; free[0] = True; say("home trees in the way of the road", int((~free).sum())); T0, kk, tt = T0[free], kk[free], tt[free]
c0 = np.where(TALL[kk] * T0[:, 5] > 20, 0, np.where(TALL[kk] > 7, 1, 2)); x, y = (T0[:, :2] + MIDDLE).T; a = set_(x, y, c0, (0, 0, 0, 0)); keep(x[a], y[a], kk[a], T0[a, 5], tt[a]); n_home = a.sum()
outside = lambda x, y, e=0.: ~home(x, y, e)

# ways and waters keep their room as if something lay there
q = road[::2, :2]; set_(q[:, 0], q[:, 1], 3, (0, 0, 0, 0), 3.2)

# the fallen: one in every hectare or two, more where the storm went, all to the same side
low = 62.; GI = []
i, j = np.mgrid[:int(n / low), :int(n / low)].reshape(2, -1); x, y = (j + rng.uniform(.12, .88, len(j))) * low, (i + rng.uniform(.12, .88, len(i))) * low; w = np.arctan2(STORM[1], STORM[0]) + rng.normal(size=len(x)) * .2
p = np.array([.34, .5, .36, .34, .10, .95])[see(stand, x, y)]; ok = (rng.random(len(x)) < p) & outside(x, y, 18) & (see(glade, x, y) < -6) & (fine(dwf, x, y) > 8) & (see(steep, x, y) < .5) & (see(road4, x, y) > 13) & (see(ds, x, y) > 30)
e = np.stack([x + np.cos(w) * 15, y + np.sin(w) * 15], 1); ok &= (fine(dwf, *e.T) > 4) & (see(road4, *e.T) > 6) & (fine(bog, x, y) < .2); x, y, w = x[ok], y[ok], w[ok]; torn = rng.random(len(x)) < .55; r = rng.uniform(7.2, 10.5, len(x))
S["GIANT"] = [g for g in S["GIANT"] if RT.query(np.array(g[:2]) + MIDDLE + np.arange(0, 17)[:, None] * [np.cos(g[4]), np.sin(g[4])])[0].min() > 3]; home_g = np.array([(*(np.array(g[:2]) + MIDDLE), g[4]) for g in S["GIANT"]]); g_r = np.array([g[2] for g in S["GIANT"]]); x, y, w, r, torn = np.r_[home_g[:, 0], x], np.r_[home_g[:, 1], y], np.r_[home_g[:, 2], w], np.r_[g_r, r], np.r_[np.arange(len(home_g)) % 5 < 3, torn]; fresh = np.arange(len(x)) >= len(home_g)
set_(x[fresh], y[fresh], 3, (0, 0, 0, 0), r[fresh])
for d in np.arange(1.5, 16.6, 1.5):
    set_(x + np.cos(w) * d, y + np.sin(w) * d, 3, (0, 0, 0, 0), 2.2)
yaw = turned(-w); w = -(yaw - 1) / 254 * 2 * np.pi; d = np.stack([np.cos(w), np.sin(w)], 1); s = rng.uniform(.82, 1.03, len(x)); q = np.c_[x, y] + d * np.where(torn, 7.5 * s, 6.8 * s + rng.uniform(.9, 1.8, len(x)))[:, None]
keep(q[:, 0], q[:, 1], np.where(torn, K["oak_fallen"], K["beech_fallen"]), s, yaw); b = ~torn; keep(x[b], y[b], np.full(b.sum(), K["beech_stump_torn"]), s[b], yaw[b]); set_(x[b], y[b], 3, (0, 0, 0, 0), 2.)
gaps = np.c_[x, y, r]; say("fallen", len(x), "torn out with their roots", int(torn.sum()))
gap4 = np.zeros((m, m), "f4"); gt = cKDTree(gaps[:, :2]); dd, ii = gt.query(np.c_[XX.ravel(), YY.ravel()], distance_upper_bound=14); ok = np.isfinite(dd); gap4.ravel()[ok] = smooth(1.15, .7, dd[ok] / gaps[ii[ok], 2])

# alders: their feet at the water's edge, in rows with gaps, and thin ones in wet hollows
q = np.argwhere((dwf > .9) & (dwf < 5) & (over > .17) & (over < .42)); q = q[rng.permutation(len(q))]; y, x = (q + rng.uniform(0, 1, q.shape)).T
dz_, dx_ = np.gradient(nd.gaussian_filter(dwf, 1)); o = np.stack([fine(dx_, x, y), fine(dz_, x, y)], 1); o /= np.maximum(np.hypot(*o.T), 1e-6)[:, None]; del dx_, dz_
row_ = see(noise(55, 11), x, y); bare = see(mead, x, y) > 0; ok = (rng.random(len(x)) < np.where(bare, .05, .30) * smooth(-.5, .6, row_)) & outside(x, y, 2) & (see(road4, x, y) > 5) & (see(ds, x, y) > 25); x, y, o = x[ok], y[ok], o[ok]
k = np.array([K["alder_0"], K["alder_1"], K["alder_young"]])[rng.choice(3, len(x), p=[.34, .42, .24])]; a = set_(x, y, np.where(k == K["alder_young"], 1, 0), columns(4.2, 3, 1.4, 1.5)); keep(x[a], y[a], k[a], rng.uniform(.82, 1.12, a.sum()), turned(np.arctan2(o[a, 1], -o[a, 0]) + rng.normal(size=a.sum()) * .35)); banks = a.sum()
q = np.argwhere(bog > .35); q = q[rng.random(len(q)) < .25]; y, x = (q + rng.uniform(0, 1, q.shape)).T; ok = outside(x, y, 2) & (see(noise(22, 12), x, y) > -.1) & (see(glade, x, y) < 2); x, y = x[ok], y[ok]; a = set_(x, y, 0, (3.2, 2.5, 1.5, 1.5)); keep(x[a], y[a], np.full(a.sum(), K["alder_2"]), rng.uniform(.75, 1.05, a.sum())); say("alders by the water", banks, "in hollows", a.sum())

# grey willow: round heaps where the bank lies in the light, between the alders
q = np.argwhere((dwf > .8) & (dwf < 6) & (over > .35) & (over < 1.)); q = q[rng.permutation(len(q))[:len(q) // 3]]; y, x = (q + rng.uniform(0, 1, q.shape)).T
ok = (rng.random(len(x)) < .05 * smooth(-.4, .9, see(noise(40, 31), x, y)) * np.where((see(mead, x, y) > 0) | (see(glade, x, y) > -3), 3., .25)) & outside(x, y, 6) & (see(road4, x, y) > 6) & (see(ds, x, y) > 12); x, y = x[ok], y[ok]
k = np.where(rng.random(len(x)) < .5, K["willow_0"], K["willow_1"]); a = set_(x, y, 1, columns(5, np.where(k == K["willow_0"], 4.5, 3), 2.2, 1.8)); keep(x[a], y[a], k[a], rng.uniform(.75, 1.15, a.sum())); say("willows", a.sum())

# birches came first where the wood had fallen or was young: a handful together, white against the dark
x, y = anywhere(.0016); g = see(glade, x, y); t = see(stand, x, y); p = np.array([.0, .03, .10, .03, .22, .34])[t] * (.4 + .6 * see(gap4, x, y)) + .30 * smooth(-16, -6, g); ok = (rng.random(len(x)) < p) & (g < -3) & outside(x, y, 12) & (see(ds, x, y) > 30) & (see(noise(160, 33), x, y) > -.3); x, y = x[ok], y[ok]
q = np.repeat(np.arange(len(x)), rng.integers(4, 9, len(x))); d = np.abs(rng.normal(size=len(q))) * 4.2; w = rng.uniform(0, 2 * np.pi, len(q)); x, y = x[q] + d * np.cos(w), y[q] + d * np.sin(w); k = np.array([K["birch_0"], K["birch_1"], K["birch_young"]])[rng.choice(3, len(x), p=[.42, .24, .34])]
ok = outside(x, y, 3) & (fine(dwf, x, y) > 2) & (fine(bog, x, y) < .5) & (see(road4, x, y) > 3) & (see(steep, x, y) < .7); x, y, k = x[ok], y[ok], k[ok]; a = set_(x, y, np.where(k == K["birch_young"], 2, 1), columns(3.4, 2.4, 1.1, 1.3)); keep(x[a], y[a], k[a], rng.uniform(.8, 1.18, a.sum())); say("birches", a.sum())

# wide old oaks that had room all their life: at the edge of open places, some alone in them
x, y = anywhere(.004); g = see(glade, x, y); ok = outside(x, y, 6) & (((g > -7) & (g < 1)) | ((g > 13) & (rng.random(len(x)) < .22))) & (see(ds, x, y) > 18) & (fine(dwf, x, y) > 4) & (fine(bog, x, y) < .2) & (see(road4, x, y) > 6.5) & (see(steep, x, y) < .4) & (rng.random(len(x)) < .12)
x, y = x[ok], y[ok]; ok = np.hypot(x[:, None] - houses[None, :, 0], y[:, None] - houses[None, :, 1]).min(1) > 19; x, y = x[ok], y[ok]; a = set_(x, y, 0, (21, 9, 2, 3), 10.5); keep(x[a], y[a], np.full(a.sum(), K["oak_wide"]), np.clip(.72 + .38 * see(good, x[a], y[a]) + rng.normal(size=a.sum()) * .05, .7, 1.12)); say("wide oaks", a.sum())

# the edge of every open place: trees that are green down to the deer's line on the side of the light, thorns before them, brambles between
gy_, gx_ = np.gradient(nd.gaussian_filter(np.maximum(glade, -40), 1)); rim = lambda x, y: np.arctan2(see(gy_, x, y), see(gx_, x, y))      # which way the light is
x, y = anywhere(.022); g = see(glade, x, y) + rng.normal(size=len(x)) * .8; ok = outside(x, y, 2) & (g > -5.5) & (g < -.5) & (fine(dwf, x, y) > 2.5) & (fine(over, x, y) > .35) & (fine(bog, x, y) < .3) & (see(road4, x, y) > 4) & (see(steep, x, y) < .6) & (see(noise(30, 20), x, y) > -1.1); x, y = x[ok], y[ok]
k = np.where(rng.random(len(x)) < .15 + .7 * np.isin(see(stand, x, y), [LIGHT, SHADE]), K["oak_edge_0"], np.where(rng.random(len(x)) < .55, K["beech_edge_0"], K["beech_edge_1"])); a = set_(x, y, 0, columns(rng.uniform(8.2, 11.5, len(x)), 3, 1.5, 2.2)); keep(x[a], y[a], k[a], np.clip(.72 + .45 * see(good, x[a], y[a]) + rng.normal(size=a.sum()) * .06, .74, 1.2), turned(-rim(x[a], y[a]) + rng.normal(size=a.sum()) * .3)); edge = a.sum()
x, y = anywhere(.05); g = see(glade, x, y); t = see(stand, x, y); hole_ = see(gap4, x, y); ok = outside(x, y, 2) & (((g > -2) & (g < 6.5) & (rng.random(len(x)) < .55)) | ((g > 6.5) & (rng.random(len(x)) < .05)) | ((t == YOUNG) & (rng.random(len(x)) < .05 + .2 * hole_))) & (see(road4, x, y) > 3) & (fine(dwf, x, y) > 1.8) & (fine(bog, x, y) < .2) & (see(ds, x, y) > 9) & (see(noise(24, 21), x, y) > -.5); x, y, t = x[ok], y[ok], t[ok]
ok = np.hypot(x[:, None] - houses[None, :, 0], y[:, None] - houses[None, :, 1]).min(1) > 20; x, y = x[ok], y[ok]; k = np.array([K[v] for v in ("hawthorn_0", "hawthorn_1", "blackthorn_0", "blackthorn_1", "bramble_0", "bramble_1")])[rng.choice(6, len(x), p=[.15, .12, .17, .16, .22, .18])]
w = np.array([v[2] for v in kinds.ALL.values()])[k]; a = set_(x, y, 2, columns(w * .9 + 1.2, w * .6 + .8, w * .9 + 1.6, w * .7 + .8)); keep(x[a], y[a], k[a], rng.uniform(.75, 1.2, a.sum())); say("edge trees", edge, "thorns and brambles", a.sum())

# the roof of the wood
grow = lambda x, y, e=0.: outside(x, y) & (fine(bog, x, y) < .3) & (fine(dwf, x, y) > 1.6) & (fine(over, x, y) > .3) & (rng.random(len(x)) > smooth(.6, 1.05, see(steep, x, y)))
ROOF = [dict(beech_0=.31, beech_1=.31, beech_2=.28, beech_old=.09, beech_dead=.01), dict(beech_0=.28, beech_1=.28, beech_2=.26, beech_old=.03, oak_0=.06, oak_1=.04, oak_2=.03, beech_dead=.02), dict(oak_0=.30, oak_1=.24, oak_2=.28, oak_old=.10, oak_dead=.03, beech_1=.03, hornbeam_old=.02),
        dict(oak_0=.34, oak_1=.30, oak_2=.20, oak_old=.05, oak_dead=.02, beech_0=.05, hornbeam_old=.04), dict(oak_old=.3, beech_old=.4, oak_2=.2, oak_dead=.1), dict(beech_0=.2, beech_2=.2, oak_1=.2, oak_2=.12, beech_dead=.2, oak_dead=.08)]
COAST = dict(oak_0=.3, oak_2=.35, oak_old=.2, hornbeam_old=.15)
x, y = anywhere(.085); g = see(glade, x, y); ok = grow(x, y) & (g < -1.2); x, y, g = x[ok], y[ok], g[ok]; t = mix(x, y); k = pick(ROOF + [COAST], np.where(rng.random(len(x)) < smooth(70, 25, see(ds, x, y)), 6, t))
SPACE = np.array([7.7, 7.0, 9.4, 8.5, 25., 14.5]); need = SPACE[t] * rng.uniform(.88, 1.22, len(x)) * (1 - .12 * smooth(-16, -3, g)); thick = THICK[k]; ok = see(road4, x, y) > 2.3 + thick * .7; x, y, t, k, need, thick = (v[ok] for v in (x, y, t, k, need, thick))
h = TALL[k] * 0 + 25. + 12 * see(good, x, y) + rng.normal(size=len(x)) * 1.6; dead = np.isin(k, [K["beech_dead"], K["oak_dead"]]); s = np.where(dead, rng.uniform(.8, 1.2, len(x)), np.clip(h / np.where(TALL[k] > 20, TALL[k], 22), .74, 1.35)); big = np.isin(k, [K["oak_2"], K["oak_old"]]); s = np.where(big, np.minimum(s, 1.15), s)
a = set_(x, y, 0, columns(need, 2.5, 1.2, 1.6 + thick * .5)); keep(x[a], y[a], k[a], s[a]); say("tall trees", a.sum(), "a hectare by kind of stand:", {TYPES[q]: int(((t == q) & a).sum() / max((stand[land] == q).sum() * 16 / 1e4, 1)) for q in range(6)})

# half grown ones, trunk by trunk: none has won yet
MID = [dict(beech_young=1), dict(beech_young=.92, hornbeam_1=.08), dict(hornbeam_1=.45, oak_young=.35, hornbeam_0=.2), dict(hornbeam_0=.40, hornbeam_1=.38, hornbeam_old=.08, beech_young=.14), dict(beech_young=.80, oak_young=.12, hornbeam_1=.08), dict(beech_young=.75, oak_young=.25)]
x, y = anywhere(.16); g = see(glade, x, y); ok = grow(x, y) & (g < -.5); x, y, g = x[ok], y[ok], g[ok]; t = mix(x, y); clump = see(noise(17, 13), x, y); hole_ = see(gap4, x, y)
p = np.select([t == q for q in range(6)], [.02 * np.ones(len(x)), .28 * smooth(.2, 1.1, clump), .10 * smooth(0, 1, clump), .85 * smooth(-1.1, .1, clump), smooth(-1.5, -.6, clump), .8 * smooth(.1, .9, clump)]); p = np.maximum(p, .5 * hole_ * smooth(.1, .8, clump)); p = np.maximum(p, .25 * smooth(-9, -2, g))
ok = rng.random(len(x)) < p; x, y, t, clump, g = (v[ok] for v in (x, y, t, clump, g)); k = pick(MID, t); need1 = np.array([6., 4.4, 5., 4.4, 2.45, 3.1])[t] * rng.uniform(.85, 1.25, len(x)); need0 = np.array([4., 3.4, 4., 3.5, 2.8, 3.])[t]; ok = see(road4, x, y) > 2.6; x, y, k, need1, need0, t = (v[ok] for v in (x, y, k, need1, need0, t))
h = (11.5 + 8 * np.clip(.5 + .25 * see(noise(38, 14), x, y), 0, 1) + rng.normal(size=len(x)) * 1.4) * (.8 + .3 * see(good, x, y)); s = np.where(TALL[k] > 14.5, np.clip(h / TALL[k], .74, 1.35), np.clip(h / 16 + rng.normal(size=len(x)) * .08, .74, 1.25)); a = set_(x, y, 1, columns(need0, need1, .9, 1.3)); keep(x[a], y[a], k[a], s[a]); say("half grown", a.sum(), {TYPES[q]: int(((t == q) & a).sum() / max((stand[land] == q).sum() * 16 / 1e4, 1)) for q in range(6)})

# the young stand in groups of one age, where light comes in; hazel and little oaks where it is lighter still; the edge of every open place is a belt of them
x, y = anywhere(.0105); g = see(glade, x, y); t = mix(x, y); belt = smooth(-9, -5, g) * smooth(6, 1.5, g); hole_ = see(gap4, x, y); light = np.clip(np.array([.03, .22, .85, .18, .35, .75])[t] + .8 * belt + .5 * hole_, 0, 1); p = np.clip(np.array([.03, .15, .50, .16, .34, .70])[t] * (g < 0) + 1.0 * belt + .45 * hole_, 0, 1) + .05 * (g > 6)
ok = (rng.random(len(x)) < p) & grow(x, y); x, y, light, t, belt, g = (v[ok] for v in (x, y, light, t, belt, g)); l = len(x); hazel = rng.random(l) < .10 + .42 * light * np.where(t == THICKET, .4, 1); oaks = ~hazel & (rng.random(l) < .34 * light * np.where(np.isin(t, [LIGHT, SHADE]), 1.3, .6))
age = np.where(oaks, 3.6, np.array([1.9, 2.6, 6.5, 9.5])[rng.choice(4, l, p=[.3, .2, .3, .2])]); wide = rng.uniform(1.3, 3.4, l); c = np.where(hazel, rng.integers(1, 6, l), rng.integers(3, 13, l)); q = np.repeat(np.arange(l), c); first = np.r_[True, q[1:] != q[:-1]]
d = np.abs(rng.normal(size=len(q))) * np.where(hazel[q], 2.9, wide[q]); w = rng.uniform(0, 2 * np.pi, len(q)); X, Y = x[q] + d * np.cos(w), y[q] + d * np.sin(w); h = age[q] * rng.uniform(.75, 1.25, len(q)) * (1.2 - .25 * np.minimum(d / wide[q], 2))
k = np.where(hazel[q], np.where(rng.random(len(q)) < .55, K["hazel_0"], K["hazel_1"]), np.where(oaks[q], K["oak_small"], np.where(h < 3.6, K["beech_sapling"], K["beech_pole"]))); hb = ~hazel[q] & ~oaks[q] & (h > 4) & (rng.random(len(q)) < np.array([0, .05, .3, .6, .08, .1])[t[q]]); k = np.where(hb, K["hornbeam_young"], k)
s = np.where(hazel[q], rng.uniform(.8, 1.3, len(q)), np.clip(h / TALL[k], .74, 1.62)); need = np.where(hazel[q], 1.5, .55 + .05 * h); ok = grow(X, Y) & (see(road4, X, Y) > 2.5) & (see(glade, X, Y) < np.where(belt[q] > .3, 7, 30)); X, Y, k, s, need, h = (v[ok] for v in (X, Y, k, s, need, h))
a = set_(X, Y, 2, columns(1.5 + .05 * h, 1.1, need, 1.)); keep(X[a], Y[a], k[a], s[a]); say("young and hazel", a.sum())
x, y = anywhere(.017); g = see(glade, x, y); t = mix(x, y); p = np.array([.05, .12, .34, .12, .05, .35])[t] * (g < 0) + .45 * smooth(-7, -3, g) * smooth(9, 2, g) + .02 * (g > 6); ok = (rng.random(len(x)) < p) & grow(x, y) & (see(road4, x, y) > 2.5); x, y = x[ok], y[ok]; a = set_(x, y, 2, (1.5, .9, 1.0, 1.)); keep(x[a], y[a], np.full(a.sum(), K["beech_bush"]), rng.uniform(.6, 1.35, a.sum())); say("bitten by deer", a.sum())

# stumps: felled by the road and round the houses, old and rotten elsewhere; limbs under old oaks
c = int(len(road) * .22); q = road[rng.integers(len(road), size=c), :2] + rng.normal(size=(c, 2)) * 6; u = houses[rng.integers(len(houses), size=40)] + rng.normal(size=(40, 2)) * 26; x, y = np.r_[q, u].T; k = np.where(rng.random(len(x)) < .4, K["oak_stump"], K["oak_stump_small"]); X, Y = anywhere(.0006); x, y, k = np.r_[x, X], np.r_[y, Y], np.r_[k, np.array([K["oak_stump_old"], K["beech_stump_old"], K["beech_stump_torn"]])[rng.choice(3, len(X), p=[.42, .46, .12])]]
s = rng.uniform(.75, 1.15, len(x)); ok = grow(x, y) & (see(road4, x, y) > 2.9 + THICK[k]) & (see(glade, x, y) < 12); x, y, k, s = x[ok], y[ok], k[ok], s[ok]; a = set_(x, y, 2, columns(THICK[k] * .5 + 1.3, 1.5, 1.3, 1.6)); keep(x[a], y[a], k[a], s[a]); stumps = a.sum()
T = np.concatenate(OUT); q = T[np.isin(T[:, 2], [K[a] for a in ("oak_2", "oak_old", "oak_0", "oak_wide", "oak_dead")])]; q = q[rng.random(len(q)) < .38]; w = rng.uniform(0, 2 * np.pi, len(q)); d = rng.uniform(2.6, 6, len(q)); x, y = q[:, 0] + np.cos(w) * d, q[:, 1] + np.sin(w) * d; ok = grow(x, y) | home(x, y); ok &= (fine(dwf, x, y) > 1.6) & (see(road4, x, y) > 6.5) & (np.hypot(x - camp[0], y - camp[1]) > 13) & (see(steep, x, y) < .4); x, y = x[ok], y[ok]; a = set_(x, y, 2, (1.9, 1.5, 1.5, 2.6)); keep(x[a], y[a], np.full(a.sum(), K["oak_limb"]), rng.uniform(.6, 1.05, a.sum()), turned(rng.uniform(0, 6.28, a.sum())))
T = np.concatenate(OUT); say("stumps", stumps, "limbs", a.sum(), "; all", len(T), "at home", n_home); c = np.bincount(T[:, 2].astype(int), minlength=len(kinds.NAMES)); print({k: int(v) for k, v in zip(kinds.NAMES, c)})
np.savez(sys.argv[6], trees=T.astype("f4"), stand=stand, glade=glade, bog=bog.astype("f4"), gaps=gaps.astype("f4"), cells=C, kind=kind)
if len(sys.argv) > 7:                                        # a map: stands as colours, open places light, water blue
    from PIL import Image
    col = np.array([[38, 72, 52], [66, 110, 60], [150, 150, 70], [100, 120, 50], [60, 140, 110], [140, 100, 80]], float)[stand]; col = np.where(open_[..., None], [225, 215, 150], col); light = np.clip(1 + (gx * .6 + gz * .5), .6, 1.4)[..., None]; col = np.where(land[..., None], col * light, [60, 110, 170]); col = np.where(four((bog > .3).astype("f4"))[..., None] > .3, [70, 160, 190], col)
    i, j = (road[:, 1] // 4).astype(int), (road[:, 0] // 4).astype(int)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1): col[i + a, j + b] = [255, 255, 255]
    Image.fromarray(col.clip(0, 255).astype("u1")).save(sys.argv[7])
say("saved")
