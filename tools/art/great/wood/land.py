"""Saves the first land as the few tables out of which the game makes its wood by itself (maker/, game/great/wood/).

    python3 land.py LAND.npz brooks.npz road.npz plan.npz PLACES.json SHARED.pkl OUT.land [GROUND_FOLDER WORLD_FOLDER]        # all.sh says where each comes from

What is saved: the ground every metre in centimetres, the water's level, damp and wet hollows every 4 m, how brooks bend and rush every 2 m, every tree, the ways.
All in squares of 512 m, each packed by itself (zstd), so that later a rider can load them one after the other. Everything finer comes out of rules.
"""
import json, os, pickle, struct, sys, time, zlib
from concurrent.futures import ThreadPoolExecutor
import numpy as np, zstandard
from scipy import ndimage as nd
from scipy.spatial import cKDTree
import trimesh
import kinds
from kinds import ALL, NAMES, K
import rims
from maker import NAMES as THINGS
t0 = time.time()
say = lambda *a: print("%5.1f s" % (time.time() - t0), *a, flush=True)
smooth = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
Q = 512


def squares(T, per):
    """a table in squares of 512 m, one after the other, and back to front nothing: [bytes, ...]"""
    k = Q // per; m = T.shape[0] // k
    return [T[i * k:(i + 1) * k, j * k:(j + 1) * k] for i in range(m) for j in range(m)]


def told(a):
    """each number as its step from what its neighbours let one guess: small numbers, which pack well"""
    a = a.astype(np.int32); p = a.copy(); p[1:, 1:] = a[1:, 1:] - a[1:, :-1] - a[:-1, 1:] + a[:-1, :-1]; p[0, 1:] = a[0, 1:] - a[0, :-1]; p[1:, 0] = a[1:, 0] - a[:-1, 0]
    p = p.astype(np.int16); u = ((p << 1) ^ (p >> 15)).astype(np.uint16)
    return (u & 255).astype(np.uint8).tobytes() + (u >> 8).astype(np.uint8).tobytes()


TREES_AT = os.path.dirname(os.path.abspath(__file__)) + "/../../../../game/assets/great/trees/"
f = np.load(sys.argv[1]); BR, RO, PL = (np.load(p) for p in sys.argv[2:5]); places = json.load(open(sys.argv[5])); S = pickle.load(open(sys.argv[6], "rb"))
z, water, damp, box = RO["ground"], f["water"], f["damp"].astype("f4"), f["box"] if "box" in f else np.array([173056., 32768.]); n = z.shape[0]; M = np.array([2494, 4950]); say("read", n)
damp = damp if damp.max() > 2 else damp * 250
LOW = max(float(z.min()), -345.); z = np.maximum(z, LOW)
# the maker lays a soft hill round every number (a cubic spline), which blurs by .577: so less is blurred here than wood.py does (.9)
h = nd.gaussian_filter(z, np.sqrt(.9 ** 2 - 1 / 3))
ground = nd.gaussian_filter(z, .9)
wet = np.isfinite(water) & (water > z - .02)
far, k = nd.distance_transform_edt(~wet, return_indices=True); far = far.astype("f4")
w = nd.gaussian_filter(water[tuple(k)], 4); del k
say("water on", wet.mean().round(3), "of the land")
# hollows further off that lie lower than the brook hold no water
w = np.where(far > 9, np.minimum(w, nd.minimum_filter(ground, 9) - .25), w)
four = lambda a, f=4: a.reshape(n // f, f, n // f, f).mean((1, 3))
w4 = np.round((four(w) - LOW) * 100).clip(0, 65535).astype("u2")
near = nd.distance_transform_edt(~(nd.zoom(w4 / 100. + LOW, 4, order=1, grid_mode=True, mode="nearest") > ground)) < 19
watery = near.reshape(n // 32, 32, n // 32, 32).any((1, 3)).astype("u1"); del near, far
bog, bend, rush, run = PL["bog"].copy(), BR["bend"], BR["rush"], BR["run"]; LEVEL = S["LEVEL"]
# the camp stands level and dry
camp = S["CAMP"] + M; q = np.s_[int(camp[1]) - 40:int(camp[1]) + 41, int(camp[0]) - 40:int(camp[0]) + 41]; yy, xx = np.mgrid[q] + .5; c = np.hypot(xx - camp[0], yy - camp[1]); bog[q] *= smooth(20, 30, c); flat = smooth(13, 5, c) * .75
h[q] += flat * (ground[q][c < 6].mean() + .02 * (xx - camp[0]) - ground[q])
# its brook as the floor's thread laid it, and at its ends over into the one of the whole land
P = S["BROOK"] + M; x0, z0 = np.maximum((P.min(0) - 20) // 2, 0).astype(int); x1, z1 = np.minimum((P.max(0) + 20) // 2, n // 2).astype(int)
gz, gx = np.mgrid[z0:z1, x0:x1] * 2. + 1; d, i = cKDTree(P).query(np.stack([gx, gz], -1)); R = S["RUN"][i]
side = -np.sign((gx - P[i, 0]) * R[..., 1] - (gz - P[i, 1]) * R[..., 0]); s = np.s_[z0:z1, x0:x1]; ok = (d < 11) * smooth(0, 60, np.minimum(i, len(P) - 1 - i)); al = i * .25; r = np.zeros(al.shape)
for a in S["RIFFLE"]:
    r = np.maximum(r, np.exp(-((al - a * .25) / 3.6) ** 2))
bend[s] = bend[s] * (1 - ok) + S["turn"][i] * side * ok; rush[s] = rush[s] * (1 - ok) + r * ok; run[s] = run[s] * (1 - ok[..., None]) + R * ok[..., None]
# ways: footpaths of the camp, and the road; on a bridge there are planks and no ruts
road = RO["road"]; on = np.ones(len(road), bool); ways = []
for a, b, *_ in RO["bridges"].astype(int):
    on[a + 1:b - 1] = False
for l in S["WAYS"]:
    l = l[::4] + M; ways.append(np.c_[l[:-1], l[1:], np.zeros(len(l) - 1)])
if "path" in RO.files and len(RO["path"]) > 1:
    l = RO["path"][::4]; ways.append(np.c_[l[:-1], l[1:], np.zeros(len(l) - 1)])
ways.append(np.c_[road[:-1, :2], road[1:, :2], np.ones(len(road) - 1)][on[:-1] & on[1:]]); ways = np.concatenate(ways).astype("<f4")
LIE = ("oak_fallen", "beech_fallen", "oak_limb")


# beside the road a tree is turned until none of its long roots lies across it, and no fallen trunk or limb either: a horse would walk through them
def arms():
    """{kind: points of what reaches far out of it on the ground, in its own metres}"""
    b = open(TREES_AT + "../floor/wood/shapes.bin", "rb").read(); long = struct.unpack("<i", b[:4])[0]; raw = zlib.decompress(b[8:]); shapes = json.loads(raw[:long])["shapes"]; o = {}
    numbers = (0, 1, 2, 3, 6, 7, 8, 9, 10, 18, 19, 20)        # as wood.gd, KINDS.roots
    for k in kinds.ROOTED:
        at, many = shapes["roots_%d" % numbers[kinds.ROOTED.index(k)]]["v"]; v = np.frombuffer(raw[long + at:long + at + many], "<f4").reshape(-1, 3); o[K[k]] = np.unique(np.round(v[v[:, 1] > -.06][:, [0, 2]] / .15), axis=0) * .15
    for k in LIE:
        o[K[k]] = np.stack([S["LIES"][k]["s"], S["LIES"][k]["mid"]], 1)
    return o


def out_of_the_way(T, line, wide):
    """turns for trees: 0 as before. line: every metre of a way, kept free `wide` metres to each side"""
    tree = cKDTree(line); d = tree.query(T[:, :2])[0]; worst = []
    for k, v in arms().items():
        for i in np.where((T[:, 2] == k) & (d < np.hypot(*v.T).max() * T[:, 3] + wide))[0]:
            own = (T[i, 4] - 1) / 254 * 2 * np.pi; w = own + np.linspace(0, 2 * np.pi, 48, endpoint=False) * (T[i, 4] > 0) + np.linspace(0, 2 * np.pi, 48, endpoint=False) * (T[i, 4] == 0) if "edge" not in NAMES[k] else own + np.linspace(-.7, .7, 29)[np.argsort(abs(np.linspace(-.7, .7, 29)), kind="stable")]
            c, e = np.cos(w)[:, None] * T[i, 3], np.sin(w)[:, None] * T[i, 3]; q = np.stack([T[i, 0] + c * v[:, 0] + e * v[:, 1], T[i, 1] - e * v[:, 0] + c * v[:, 1]], -1); inside = (wide - tree.query(q)[0]).clip(0).max(1)
            best = np.argmax(inside <= 0) if (inside <= 0).any() else int(np.argmin(inside)); T[i, 4] = np.round((w[best] / (2 * np.pi)) % 1 * 254) % 254 + 1
            if inside[best] > 0: worst.append((round(float(inside[best]), 2), NAMES[k], i))
    return sorted(worst, reverse=True)


# trees, in the order of the tiles of 32 m
T = PL["trees"].copy(); say("turned by the road, still in it", len(a := out_of_the_way(T, road[:, :2], 1.6)), a[:12])
short_ = np.zeros(len(T), bool); short_[[i for deep, k, i in a if k not in LIE]] = True; here = np.ones(len(T), bool); here[[i for _, k, i in a if k in LIE]] = False; T, short_ = T[here], short_[here]
assert ((T[:, :2] >= 0).all(1) & (T[:, :2] < n).all(1)).all(); T = T[(T[:, :2] >= 0).all(1) & (T[:, :2] < n).all(1)]; tile = (T[:, 1] // 32).astype(int) * (n // 32) + (T[:, 0] // 32).astype(int); px, pz = ((T[:, :2] % 32) * 16).astype(int).T
o = np.lexsort((px, tile)); many = np.bincount(tile, minlength=(n // 32) ** 2).astype("u2")
trees = many.tobytes() + px[o].astype("u2").tobytes() + pz[o].astype("u2").tobytes() + b"".join(v[o].astype("u1").tobytes() for v in (T[:, 2], np.round((T[:, 3] - .25) * 100).clip(0, 255), T[:, 4])); say("trees", len(T))
# the kinds: how thick, how wide, how close, whether the floor lays roots and ivy round it, no cushion, lifted over water, lies. And where the wood of each stands on the ground
floor_ = {k: i for i, k in enumerate(S["KIND"])}; table, feet = [], []
for k, (tall, thick, wide, close) in ALL.items():
    table.append((tall, thick, wide, close, kinds.ROOTED.index(k) if k in kinds.ROOTED else -1, kinds.IVY.index(k) if k in kinds.IVY else -1, .35 if any(a in k for a in kinds.LOW) else 1., .17 if k.startswith("alder") else 0., LIE.index(k) if k in LIE else -1, float(NAMES.index(k) < kinds.PICTURED)))
    if k in floor_:
        feet.append(S["FEET"][floor_[k]])
    else:
        g = trimesh.load(TREES_AT + k + ".glb").geometry["wood_0"]; v, _ = trimesh.sample.sample_surface(g.submesh([np.where(g.triangles_center[:, 1] < .8)[0]], append=True), 30000, seed=4); v = v[v[:, 1] > -.03]; feet.append(np.unique(np.round(v[:, [0, 2]] / .1), axis=0) * .1)
LIFE = {n: i for i, n in enumerate(THINGS)}; lies = []
for k in LIE:
    L = S["LIES"][k]; life = L.get("life", []); lies += [len(L["s"]), len(life), L["half"]] + np.stack([L["s"], L["low"], L["mid"]], 1).ravel().tolist()
    for name, m_, o_, own in life:
        lies += [LIFE[name], *np.asarray(m_).ravel(), *o_, *own]
# the floor of each hollow, for the mist: every 16 m the lowest ground within 45 m, smoothed
q = z.reshape(n // 4, 4, n // 4, 4).min((1, 3)); y, x = np.ogrid[-11:12, -11:12]; mist = nd.gaussian_filter(nd.minimum_filter(q, footprint=x * x + y * y <= 128), 5.6).reshape(n // 16, 4, n // 16, 4).mean((1, 3)) - LEVEL
told_ = dict(kinds=NAMES, camp=(camp - M).tolist(), **{k: (np.array(places[k]) - M).tolist() for k in ("village", "bay", "hill", "north", "wood")}, houses=[dict(at=(np.array(v["at"]) - M).tolist(), turn=v["turn"], walls=v["walls"], name=v["name"]) for v in places["houses"]], road_wide=places["road_wide"],
    road=np.round(road - [*M, LEVEL], 2).tolist(), path=np.round(RO["path"] - M, 2).tolist() if "path" in RO.files else [], bridges=[dict(a=int(a), b=int(b), level=round(float(l - LEVEL), 2), top=round(float(t - LEVEL), 2)) for a, b, l, t in RO["bridges"]])
# what lies beyond the land: every 16 m as far as 1.5 km out, and every 73 m out of the map of the whole world, which is further than one sees on this round world. Height or water in 1/4 m (i2), water, wood (u1)
def beyond(h, water, wood):
    return np.round(h * 4).clip(-32768, 32767).astype("<i2").tobytes() + np.round(np.stack([water, wood], 2) * 255).astype("u1").tobytes()


if len(sys.argv) > 9:
    F = np.load(sys.argv[8] + "/far.npz"); fz, fw = F["z"][:2400, :2400], F["water"][:2400, :2400]; isw = np.isfinite(fw) | (fz < 0); top = np.where(isw, np.fmax(np.nan_to_num(fw, nan=0), fz), fz); sl = np.hypot(*np.gradient(nd.gaussian_filter(fz, 1.5), 4)); m16 = lambda a: a.reshape(600, 4, 600, 4).mean((1, 3))
    r_ = nd.gaussian_filter(np.random.default_rng(8).standard_normal(fz.shape), 7.5); r_ /= r_.std(); wood = np.clip(.5 + (r_ + 1.1) / .5, 0, 1) * ~isw * np.clip((1.1 - sl) / .2, 0, 1); far_ = dict(x=float(F["X"][0]) - box[0] - 2494, z=float(F["Z"][0]) - box[1] - 4950, cell=16, n=600); parts_far = beyond(m16(top) - LEVEL, m16(isw.astype("f4")), m16(wood))
    c = 300000 / 8192; R = 792; r0, c0 = int(box[1] / c) + 91 - R, int(box[0] / c) + 91 - R; rows, cols = np.arange(r0, r0 + 2 * R), np.arange(c0, c0 + 2 * R) % 8192; W_ = sys.argv[9]; more = np.load(W_ + "/fine_more.npz"); G_ = np.load(W_ + "/fine.npy", mmap_mode="r")[rows][:, cols] / 8.; sea = more["sea"][rows][:, cols]; lake = more["lake"][rows][:, cols] > 0; level = more["level"][rows][:, cols] / 8.
    iw = sea | lake; top = np.where(sea, 0, np.where(lake, np.maximum(level, 0), np.maximum(G_, .5))); kind_ = np.load(W_ + "/biome.npy", mmap_mode="r")[np.clip(rows // 4, 0, 1023)][:, (cols // 4) % 2048]; wo = np.array([0, .97, .75, .7, .86, .9, .85, .22, .05, .15, .06, .03, .35, .01, .9, 0, 0])[np.clip(kind_, 0, 16)] * ~iw; m2 = lambda a: a.reshape(R, 2, R, 2).mean((1, 3))
    world_ = dict(x=c0 * c - box[0] - 2494, z=r0 * c - box[1] - 4950, cell=2 * c, n=R); parts_world = beyond(m2(top) - LEVEL, m2(iw.astype("f4")), m2(nd.gaussian_filter(wo.astype("f4"), 2) * ~iw)); told_.update(far=far_, world=world_)
pack = zstandard.ZstdCompressor(level=19); parts = []


def give(which, square, raw, b=None):
    b = b or pack.compress(raw); parts.append((which, square, len(raw), b)); return len(b)


sizes = dict(head=give(0, 0, struct.pack("<8d", n, box[0], box[1], *M, LEVEL, LOW, S["closed"])))
sizes["kinds"] = give(14, 0, struct.pack("<i", len(table)) + np.array(table, "<f4").tobytes())
raws = [told(a) for a in squares(np.round((h - LOW) * 100).clip(0, 65535).astype("u2"), 1)]
with ThreadPoolExecutor(4) as pool:
    sizes["ground"] = sum(give(1, k, a, b) for k, (a, b) in enumerate(zip(raws, pool.map(lambda a: zstandard.ZstdCompressor(level=19).compress(a), raws))))
sizes["water"] = give(2, 0, told(w4))
sizes["damp"] = give(3, 0, np.round(four(damp)).astype("u1").tobytes())
sizes["bog"] = give(4, 0, np.round(four(bog) * 255).clip(0, 255).astype("u1").tobytes())
sizes["bend"] = give(5, 0, np.round(bend * 1000).clip(-127, 127).astype("i1").tobytes())
sizes["rush"] = give(6, 0, np.round(rush * 255).clip(0, 255).astype("u1").tobytes())
sizes["run"] = give(7, 0, np.round(run * 127).clip(-127, 127).astype("i1").tobytes())
sizes["watery"] = give(8, 0, watery.tobytes())
sizes["trees"] = give(9, 0, trees)
sizes["short"] = give(20, 0, np.where(short_[o])[0].astype("<u4").tobytes())
sizes["rims"] = give(23, 0, b"".join(np.r_[rims.rim(k).T.ravel(), .9 if k.split("_")[0] in ("bramble", "blackthorn") or k == "hawthorn_1" else .5 if k == "willow_0" else 0].astype("<f4").tobytes() for k in NAMES))
sizes["ways"] = give(10, 0, ways.tobytes())
sizes["places"] = give(11, 0, np.array([camp], "<f4").tobytes())
sizes["feet"] = give(12, 0, struct.pack("<%di" % len(feet), *map(len, feet)) + np.concatenate([np.round(v * 100) for v in feet]).astype("<i2").tobytes())
sizes["stones"] = give(13, 0, np.array(S["stone_low"], "<f4").tobytes())
sizes["lies"] = give(15, 0, np.array(lies, "<f4").tobytes())
sizes["told"] = give(16, 0, json.dumps(told_, separators=(",", ":")).encode())
sizes["mist"] = give(17, 0, mist.astype("<f4").tobytes())
if len(sys.argv) > 9:
    sizes["beyond"] = give(18, 0, parts_far) + give(19, 0, parts_world)
with open(sys.argv[7], "wb") as f:                           # how many parts, for each: which, which square, bytes unpacked, bytes packed, from where. Then the parts
    f.write(struct.pack("<i", len(parts))); at = 4 + 20 * len(parts)
    for a, b, c, d in parts:
        f.write(struct.pack("<5i", a, b, c, len(d), at)); at += len(d)
    for p in parts:
        f.write(p[3])
say("saved", round(at / 1e6, 2), "MB:", {k: round(v / 1e6, 2) for k, v in sizes.items()})
