"""The road village, camp, bay of the grey ride, turned so that it crosses no brook at a right angle (from above that would be a cross), with its own heights, its bridges,
and the land cut and heaped for it.

    python3 road.py LAND.npz brooks.npz PLACES.json OUT.npz [RIVER_ROAD.json]       # PLACES: grey ride, tools/art/great/grey/places.py

RIVER_ROAD: another line for the road, along a river, and the old one as `old_road_as_short_cut`, which then is a path for feet. It is kept 4 to 16 m from the bank, now close, now a little away.

OUT: road (x, z, height, every metre), path (x, z), bridges (from, to, level, top), ground (z of the whole land with the road in it, earth taken away under the planks), road_far (metres to the road, 4 m)"""
import json, sys, time
import numpy as np
from scipy import ndimage as nd
from scipy.spatial import cKDTree
t0 = time.time(); say = lambda *a: print("%5.1f s" % (time.time() - t0), *a, flush=True)
f = np.load(sys.argv[1]); z, water = f["z"], f["water"]; n = z.shape[0]; B = np.load(sys.argv[2]); P = json.load(open(sys.argv[3]))
wet = np.isfinite(water); deep = np.where(wet, water - z, 0); WIDE = P["road_wide"]
at = lambda a, p: a[np.clip(np.floor(p[:, 1]).astype(int), 0, n - 1), np.clip(np.floor(p[:, 0]).astype(int), 0, n - 1)]
new = json.load(open(sys.argv[5])) if len(sys.argv) > 5 else {}; road = np.array(new.get("road", P["road"]), float)[:, :2]; path = np.array(new.get("old_road_as_short_cut", []), float).reshape(-1, 2); tree = cKDTree(B["P"]); line = B["line"]; houses = np.array([h["at"] for h in P["houses"]]); camp = np.array(P["camp"])


def evenly(p):
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]; u = np.arange(0, s[-1], 1.); return np.stack([np.interp(u, s, p[:, k]) for k in (0, 1)], 1)


def crossings(p):
    d, i = tree.query(p); out = []
    for a in range(1, len(p) - 1):
        if d[a] < 1.5 and d[a] <= d[max(a - 12, 0):a + 13].min():
            t = p[min(a + 3, len(p) - 1)] - p[max(a - 3, 0)]; t /= np.hypot(*t); r = B["RUN"][i[a]]; s = np.degrees(np.arctan2(t[0] * r[1] - t[1] * r[0], t @ r)); out.append((a, i[a], (s + 90) % 180 - 90))
    return out


WET = nd.maximum_filter(deep, 3) > .05


def bad(p, a):
    """how far the road round this place is from what we want: crossings that stand too straight, water on the road, steps"""
    m = slice(max(a - 75, 0), min(a + 76, len(p))); q = p[m]; c = [abs(s) for _, _, s in crossings(q)]
    return sum(3. * max(s - 58, 0) + 12 for s in c) + 1.2 * at(WET, q).sum() + 60 * max(np.abs(np.diff(nd.gaussian_filter1d(at(z, q), 2))).max() - .12, 0)


if new:
    big = nd.binary_opening(wet, np.hypot(*np.mgrid[-3:4, -3:4]) < 3.3); db = (nd.distance_transform_edt(~big) - nd.distance_transform_edt(big)).astype("f4"); db = nd.gaussian_filter(db, 2); gz, gx = np.gradient(nd.gaussian_filter(db, 3)); first = road.copy()
    for turn in range(60):
        u = np.r_[0, np.cumsum(np.hypot(*np.diff(road, axis=0).T))]; want = 9.5 + 3.6 * np.sin(u / 31 + 1.3 * np.sin(u / 83)) + 2.6 * np.sin(u / 74 + 2); d = at(db, road); e = np.arange(len(road)); free = np.clip(np.minimum(np.hypot(*(road - camp).T) - 60, np.minimum(e - new.get("street_ends", 0) - 20, len(road) - 60 - e)) / 40, 0, 1)
        g = np.stack([at(gx, road), at(gz, road)], 1); g /= np.hypot(*g.T)[:, None] + 1e-3; q = (g * (np.clip(want - d, -1.5, 1.5) * np.clip((30 - d) / 8, 0, 1) * free)[:, None]); q = np.stack([nd.gaussian_filter1d(q[:, k], 5, mode="nearest") for k in (0, 1)], 1)
        road = evenly(np.stack([nd.gaussian_filter1d((road + .6 * q)[:, k], 1.5, mode="nearest") for k in (0, 1)], 1))
    d = at(db, road); near = d < 30; say("by the river", round(float(near.mean()), 2), "of the road, metres from its bank (10, 50, 90 %)", np.percentile(d[near], [10, 50, 90]).round(1), "moved at most", round(float(cKDTree(first).query(road)[0].max())), "m")


def slanted(road):
    left = set()
    for turn in range(40):                                       # turned in the middle of a long bend, or moved a little along the brook
        todo = sorted(((-abs(s), a) for a, _, s in crossings(road) if abs(s) > 62 and 12 < a < len(road) - 12 and not any(np.hypot(*(road[a] - q)) < 12 for q in left)))
        if not todo:
            break
        a = todo[0][1]; c = road[a].copy(); best = (bad(road, a) - 2, None); u = np.arange(len(road)) - a; near = np.abs(u) < 110; r = B["RUN"][tree.query(c)[1]]
        for w in np.radians(np.r_[-60:61:10]):
            for wide in (12., 18., 26., 36.):
                for off in (-14, -7, 0, 7, 14):
                    g = w * np.exp(-(u / wide) ** 2); q = road - c; p = c + np.stack([q[:, 0] * np.cos(g) - q[:, 1] * np.sin(g), q[:, 0] * np.sin(g) + q[:, 1] * np.cos(g)], 1) + r * (off * np.exp(-(u / 30.) ** 2))[:, None]
                    if np.hypot(*(p[near][:, None] - houses).transpose(2, 0, 1)).min() < 9.5 or np.hypot(*(p[near] - camp).T).min() < 14:
                        continue
                    v = bad(p, a) + abs(np.degrees(w)) * .1 + abs(off) * .2
                    if v < best[0]:
                        best = (v, p, np.degrees(w), wide, off)
        if best[1] is None:
            left.add(tuple(c)); continue
        say("crossing at", a, "m, slant", round(-todo[0][0]), "turned by", round(float(best[2])), "over", best[3], "moved", best[4]); road = evenly(np.stack([nd.gaussian_filter1d(best[1][:, k], 2, mode="nearest") for k in (0, 1)], 1))
    return road


road = slanted(road)
if len(path):
    path = slanted(evenly(path)); say("the path", len(path), "m, slants", [round(abs(float(v))) for _, _, v in crossings(path)])
say("slants now", [round(abs(float(s))) for _, _, s in crossings(road)], len(road), "m")
p = road; y = nd.map_coordinates(z, p[:, ::-1].T - .5, order=1); dp = at(nd.maximum_filter(deep, 3), p); far_wet = nd.distance_transform_edt(~wet)
lab, k = nd.label(nd.binary_closing(np.pad(dp > .05, 8), np.ones(9))[8:-8]); m = []
for i in range(1, k + 1):
    j = np.flatnonzero(lab == i)
    if dp[j].max() < .35:
        continue                                             # a ford
    a, c = max(j[0] - 4, 0), min(j[-1] + 4, len(p) - 1); l = float(np.nanmax(np.where(at(wet, p[j]), at(water, p[j]), -99)))
    if m and a - m[-1][1] < 8:
        m[-1][1] = c; m[-1][2] = max(m[-1][2], l)
    else:
        m.append([a, c, l])
yr = y.copy()
for a, c, l in m:
    yr[a:c + 1] = np.maximum(np.interp(np.arange(a, c + 1), [a, c], [y[a], y[c]]), l + .8)
yr = nd.gaussian_filter1d(yr, 7, mode="nearest"); bridges = []
for a, c, l in m:
    if c > len(p) - 4:
        continue
    a0, c0 = a, c
    while (yr[a] < l + .25 or far_wet[int(p[a, 1]), int(p[a, 0])] < 2) and a > max(a0 - 6, 0): a -= 1
    while (yr[c] < l + .25 or far_wet[int(p[c, 1]), int(p[c, 0])] < 2) and c < min(c0 + 6, len(p) - 1): c += 1
    s = np.arange(a, c + 1); top = max(float(np.maximum(np.interp(s, [a, c], [yr[a], yr[c]]), l + .55).max()), l + .9); e = min(6, (c - a) / 3)
    yr[a:c + 1] = np.interp(s, [a, a + e, c - e, c], [yr[a], top, top, yr[c]]); bridges.append([a, c, l, top])
for i in range(1, len(yr)): yr[i] = max(yr[i], yr[i - 1] - .15)
for i in range(len(yr) - 2, -1, -1): yr[i] = max(yr[i], yr[i + 1] - .15)
say("bridges", [(int(a), int(c - a), round(t - l, 1)) for a, c, l, t in bridges], "steepest", np.abs(np.gradient(yr)).max().round(3))
# the land cut and heaped for it, but not under the bridges: there the earth stays well under the planks
on = np.ones(len(p), bool)
for a, c, *_ in bridges:
    on[a + 1:c] = False
g = z.copy(); x0, z0 = np.maximum(np.floor(p.min(0)).astype(int) - 20, 0); x1, z1 = np.minimum(np.ceil(p.max(0)).astype(int) + 20, n)
R = cKDTree(p); rf = np.full((n // 4, n // 4), 99., "f4"); cells = np.argwhere(nd.distance_transform_edt(~nd.binary_dilation(np.histogram2d(p[:, 1], p[:, 0], bins=(n // 16, n // 16), range=((0, n), (0, n)))[0] > 0, iterations=1)) == 0)
for i, j in cells:                                           # only where the road is
    s = np.s_[i * 16:i * 16 + 16, j * 16:j * 16 + 16]; zz, xx = np.mgrid[s]; q = np.c_[xx.ravel() + .5, zz.ravel() + .5]; d, w = R.query(q, distance_upper_bound=14); ok = np.isfinite(d)
    if not ok.any():
        continue
    o = g[s].ravel(); wt = wet[s].ravel(); k = ok & on[np.minimum(w, len(p) - 1)] & ~wt; h = yr[w[k]]
    t = np.clip((d[k] - WIDE / 2 - .3) / (1.5 + 2.2 * np.minimum(np.abs(h - o[k]), 4)), 0, 1); t = t * t * (3 - 2 * t); o[k] = h * (1 - t) + o[k] * t; g[s] = o.reshape(16, 16)
for a, c, *_ in bridges:
    u = np.arange(a, c + .01, .25); q = np.stack([np.interp(u, np.arange(len(p)), v) for v in (*p.T, yr)], 1); lo = np.floor(q[:, :2].min(0)).astype(int) - 5; hi = np.ceil(q[:, :2].max(0)).astype(int) + 6
    zz, xx = np.mgrid[lo[1]:hi[1], lo[0]:hi[0]]; d = np.hypot(xx[..., None] + .5 - q[:, 0], zz[..., None] + .5 - q[:, 1]); k = d.argmin(-1); d = d.min(-1); inside = np.minimum(u[k] - a, c - u[k]); s = np.s_[lo[1]:hi[1], lo[0]:hi[0]]
    most = q[k, 2] - .05 - .40 * np.clip(inside / 1.5, 0, 1) + .8 * np.maximum(d - 2.3, 0); g[s] = np.where((d < 4) & (inside > .3), np.minimum(g[s], most), g[s])
say("earth moved, m3:", round(float(np.abs(g - z).sum())))
np.savez(sys.argv[4], path=path.astype("f4"), road=np.c_[p, yr].astype("f4"), bridges=np.array(bridges, "f4"), ground=g.astype("f4")); say("saved")
