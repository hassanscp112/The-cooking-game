"""Saves the first land as the few tables out of which the game makes its wood by itself (maker/, game/great/wood/).

    python3 land.py GROUND_FOLDER OUT.land [shared.pkl]        # GROUND_FOLDER: world-system/ground/land-world8-246_1209

What is saved: the ground every metre in centimetres, the water's level, damp and wet hollows every 4 m, how brooks bend and rush every 2 m, every tree, the ways.
All in squares of 512 m, each packed by itself (zstd), so that later a rider can load them one after the other. Everything finer comes out of rules.
"""
import json, os, pickle, struct, sys, time
import numpy as np, zstandard
from scipy import ndimage as nd
from scipy.spatial import cKDTree
t0 = time.time()
say = lambda *a: print("%5.1f s" % (time.time() - t0), *a, flush=True)
smooth = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
Q = 512


def whole(folder):
    """the sixteen pieces of a land as one table each"""
    box = json.load(open(folder + "/land.json"))["box"]; n = int(box[2] - box[0]); T = {}
    for d in sorted(os.listdir(folder)):
        if not os.path.isdir(f"{folder}/{d}"):
            continue
        j = json.load(open(f"{folder}/{d}/ground.json")); z = np.load(f"{folder}/{d}/ground.npz"); m = int(j["margin"]); b = j["box"]
        x0, z0, w, h = int(b[0] - box[0]), int(b[1] - box[1]), int(b[2] - b[0]), int(b[3] - b[1])
        for k in ("z", "water", "damp", "soil", "kind", "sun"):
            T.setdefault(k, np.zeros((n, n), z[k].dtype))[z0:z0 + h, x0:x0 + w] = z[k][m:m + h, m:m + w]
    return box, n, T


def squares(T, per):
    """a table in squares of 512 m, one after the other, and back to front nothing: [bytes, ...]"""
    k = Q // per; m = T.shape[0] // k
    return [T[i * k:(i + 1) * k, j * k:(j + 1) * k] for i in range(m) for j in range(m)]


def told(a):
    """each number as its step from what its neighbours let one guess: small numbers, which pack well"""
    a = a.astype(np.int32); p = a.copy(); p[1:, 1:] = a[1:, 1:] - a[1:, :-1] - a[:-1, 1:] + a[:-1, :-1]; p[0, 1:] = a[0, 1:] - a[0, :-1]; p[1:, 0] = a[1:, 0] - a[:-1, 0]
    p = p.astype(np.int16); u = ((p << 1) ^ (p >> 15)).astype(np.uint16)
    return (u & 255).astype(np.uint8).tobytes() + (u >> 8).astype(np.uint8).tobytes()


box, n, T = whole(sys.argv[1]); say("read", n)
S = pickle.load(open(sys.argv[3], "rb")) if len(sys.argv) > 3 else None
z, water, damp = T["z"], T["water"], T["damp"]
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
watery = near.reshape(n // 32, 32, n // 32, 32).any((1, 3)).astype("u1")
# wet hollows, as wood.py: where the land is dented and water stands close under it
RD = damp / 250.
dent = nd.gaussian_filter(ground, 13) - ground
slope1 = np.hypot(*np.gradient(nd.gaussian_filter(ground, 3)))
bog = nd.gaussian_filter(smooth(.57, .62, RD) * smooth(.03, .13, dent), 2.5) * smooth(.16, .07, slope1) * smooth(12, 24, far)
places = []
bend, rush, run = np.zeros((n // 2, n // 2), "f4"), np.zeros((n // 2, n // 2), "f4"), np.zeros((n // 2, n // 2, 2), "f4")
trees, ways = np.zeros((0, 4)), []
if S:                                                        # the 200 m the floor's thread has made: its brook, its ways, its trees
    M = np.array([2494, 4950]); camp = S["CAMP"] + M; places.append(camp)
    yy, xx = np.mgrid[:n, :n].astype("f4") + .5; c = np.hypot(xx - camp[0], yy - camp[1]); bog *= smooth(20, 30, c); flat = smooth(13, 5, c) * .75
    lift = flat * (ground[c < 6].mean() + .02 * (xx - camp[0]) - ground); h += lift; ground += lift; del yy, xx, c, flat, lift
    P = S["BROOK"] + M; x0, z0 = np.maximum((P.min(0) - 20) // 2, 0).astype(int); x1, z1 = np.minimum((P.max(0) + 20) // 2, n // 2).astype(int)
    gz, gx = np.mgrid[z0:z1, x0:x1] * 2. + 1; d, i = cKDTree(P).query(np.stack([gx, gz], -1)); R = S["RUN"][i]
    side = -np.sign((gx - P[i, 0]) * R[..., 1] - (gz - P[i, 1]) * R[..., 0]); s = np.s_[z0:z1, x0:x1]; ok = d < 11
    bend[s] = S["turn"][i] * side * ok
    al = i * .25; r = np.zeros(al.shape)
    for q in S["RIFFLE"]:
        r = np.maximum(r, np.exp(-((al - q * .25) / 3.6) ** 2))
    rush[s] = r * ok; run[s] = R * ok[..., None]
    for kind, lines in ((0, S["WAYS"]), (1, [S["ROAD"]])):
        for l in lines:
            l = l[::4] + M; ways.append(np.c_[l[:-1], l[1:], np.full(len(l) - 1, kind)])
    A = S["TREES"]; trees = np.c_[A[:, :2] + M, A[:, 4], A[:, 5]]
trees = trees[(trees[:, :2] >= 0).all(1) & (trees[:, :2] < n).all(1)]
tile = (trees[:, 1] // 32).astype(int) * (n // 32) + (trees[:, 0] // 32).astype(int)
px, pz = ((trees[:, :2] % 32) * 16).astype(int).T
o = np.lexsort((px, tile)); many = np.bincount(tile, minlength=(n // 32) ** 2).astype("u2")
trees_ = many.tobytes() + px[o].astype("u2").tobytes() + pz[o].astype("u2").tobytes() + trees[o, 2].astype("u1").tobytes() + np.round((trees[o, 3] - .25) * 100).clip(0, 255).astype("u1").tobytes()
say("trees", len(trees))
pack = zstandard.ZstdCompressor(level=19); parts = []


def give(which, square, raw):
    b = pack.compress(raw); parts.append((which, square, len(raw), b)); return len(b)


head = [n, box[0], box[1], *(S and (2494, 4950, S["LEVEL"]) or (n / 2, n / 2, 0)), LOW, S["closed"] if S else 1.]
sizes = dict(head=give(0, 0, struct.pack("<8d", *head)))
sizes["ground"] = sum(give(1, k, told(a)) for k, a in enumerate(squares(np.round((h - LOW) * 100).clip(0, 65535).astype("u2"), 1)))
sizes["water"] = give(2, 0, told(w4))
sizes["damp"] = give(3, 0, np.round(four(damp.astype("f4"))).astype("u1").tobytes())
sizes["bog"] = give(4, 0, np.round(four(bog) * 255).clip(0, 255).astype("u1").tobytes())
sizes["bend"] = give(5, 0, np.round(bend * 1000).clip(-127, 127).astype("i1").tobytes())
sizes["rush"] = give(6, 0, np.round(rush * 255).clip(0, 255).astype("u1").tobytes())
sizes["run"] = give(7, 0, np.round(run * 127).clip(-127, 127).astype("i1").tobytes())
sizes["watery"] = give(8, 0, watery.tobytes())
sizes["trees"] = give(9, 0, trees_)
sizes["ways"] = give(10, 0, np.concatenate(ways).astype("<f4").tobytes() if ways else b"")
sizes["places"] = give(11, 0, np.array(places, "<f4").tobytes())
if S:
    sizes["feet"] = give(12, 0, struct.pack("<9i", *[len(S["FEET"][k]) for k in range(9)]) + np.concatenate([np.round(S["FEET"][k] * 100) for k in range(9)]).astype("<i2").tobytes())
    sizes["stones"] = give(13, 0, np.array(S["stone_low"], "<f4").tobytes())
with open(sys.argv[2], "wb") as f:                           # how many parts, for each: which, which square, bytes unpacked, bytes packed, from where. Then the parts
    f.write(struct.pack("<i", len(parts))); at = 4 + 20 * len(parts)
    for a, b, c, d in parts:
        f.write(struct.pack("<5i", a, b, c, len(d), at)); at += len(d)
    for p in parts:
        f.write(p[3])
say("saved", round(at / 1e6, 2), "MB:", {k: round(v / 1e6, 2) for k, v in sizes.items()})
