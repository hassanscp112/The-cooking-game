"""The forest floor, the road and the tracks of the cart in one skin: many small faces where one looks closely, few where the fog is."""
import numpy as np
from scipy.interpolate import LinearNDInterpolator
from scipy.spatial import Delaunay, cKDTree

import layout as at
from kit import Shape, step

TILE = 2.


def points():
    g = np.random.default_rng(5)
    out = []

    def ribbon(line, lanes, s0, s1, gap):
        for k, s in enumerate(np.arange(s0, s1, gap)):
            b = np.array(lanes) + g.normal(size=len(lanes)) * .02
            out.append(line.point(np.full(len(b), s) + g.normal(size=len(b)) * gap * .12, b))
    r = at.road
    mid = r.at(np.array([[1., 11.5]]))[0][0]
    fine = [-2.6, -1.95, -1.5, -1.24, -1.08, -.92, -.76, -.58, -.38, -.1, .2, .45, .62, .8, .95, 1.1, 1.26, 1.52, 1.95, 2.6]
    ribbon(r, fine, mid - 12, mid + 15, .42)
    rough = [-2.6, -1.7, -1.2, -1.0, -.75, -.2, .3, .7, 1.0, 1.25, 1.7, 2.6]
    ribbon(r, rough, 1., mid - 12, 1.1), ribbon(r, rough, mid + 15, r.s[-1] - 1, 1.1)
    t = at.track
    ribbon(t, [-1.6, -1.25, -1.1, -.95, -.78, -.6, -.3, .1, .4, .6, .8, .98, 1.14, 1.3, 1.6], 2.6, t.s[-1] - .4, .45)
    line = np.concatenate(out)
    keep = np.ones(len(line), bool)                            # where track and road meet, the road's own points win
    n_road = len(line) - 15 * len(np.arange(2.6, t.s[-1] - .4, .45))
    dist = cKDTree(line[:n_road]).query(line[n_road:])[0]
    keep[n_road:] = (dist > .22) & (np.abs(r.at(line[n_road:])[1]) > 2.0)
    line = line[keep]
    # everything else by dice, the closer to the middle the denser
    have = [line]
    q = (g.random((90000, 2)) * 2 - 1) * at.SPAN + [0, 6]
    q = q[np.hypot(q[:, 0], q[:, 1] - 6) < at.SPAN]
    o = np.maximum(at.outside(q), 0)
    gap = .50 + .085 * np.minimum(o, 26)
    fire = np.hypot(q[:, 0] - at.FIRE[0], q[:, 1] - at.FIRE[2])
    gap = np.where(fire < 4.4, .36, gap)                       # the long shadows of the logs need corners
    free = (np.abs(r.at(q)[1]) > 2.6 + .35 * gap) & (np.abs(t.at(q)[1]) > 1.6 + .25 * gap)
    q, gap = q[free], gap[free]
    cell, bins = 3., {}
    kept = []
    fixed = cKDTree(line)
    d0 = fixed.query(q)[0]
    for i in range(len(q)):
        if d0[i] < gap[i] * .8:
            continue
        c = (int(q[i][0] // cell), int(q[i][1] // cell))
        ok = True
        for a in (-1, 0, 1):
            for b in (-1, 0, 1):
                for j in bins.get((c[0] + a, c[1] + b), ()):
                    if (q[i][0] - q[j][0]) ** 2 + (q[i][1] - q[j][1]) ** 2 < gap[i] ** 2:
                        ok = False
                        break
        if ok:
            bins.setdefault(c, []).append(i), kept.append(i)
    rim = 2 * np.pi * np.arange(64) / 64
    have += [q[kept], np.stack([np.cos(rim), np.sin(rim)], 1) * (at.SPAN + .5) + [0, 6]]
    return np.concatenate(have)


def colours(p, h):
    q3 = at.lift(p, 5.)
    s, d = at.road.at(p)
    ts, td = at.track.at(p)
    out = at.outside(p)
    fire = np.hypot(p[:, 0] - at.FIRE[0], p[:, 1] - at.FIRE[2])
    rag = at.N1.fbm(q3, .8, 3) - .5
    on_road = 1 - step(at.HALF - .1, at.HALF + .5, np.abs(d) + .9 * rag)
    on_track = 1 - step(at.TRACK_HALF, at.TRACK_HALF + .45, np.abs(td) + .8 * rag)
    around = 1 - step(1.7, 3.0, np.hypot(np.maximum(np.abs(p[:, 0]) - 1.6, 0), p[:, 1]) + 1.6 * rag)       # cooks walk round the cart
    camp = 1 - step(2.3, 3.5, fire + 1.8 * rag)
    walk = np.array(at.L['path_in'])
    path = 1 - step(.5, 1.15, cKDTree(at.curve(walk, .1)).query(p)[0] + .8 * rag)
    between = 1 - step(1.0, 2.0, np.abs(p[:, 0]) + np.where((p[:, 1] > .5) & (p[:, 1] < 4), 0, 9) + 1.2 * rag)
    trod = np.maximum.reduce([on_road, on_track, around, camp, path, between])
    green = step(.50, .60, at.N2.fbm(q3, .7, 3)) * step(-.5, 1.5, out) * (1 - trod)
    green = np.maximum(green, (1 - step(1.2, 2.2, at.near_trunk(p))) * .9 * (1 - trod))
    foot = .35 + .65 * step(.7, 2.1, at.near_trunk(p))
    cart = np.hypot(np.maximum(np.abs(p[:, 0]) - 1.35, 0), np.maximum(np.abs(p[:, 1]) - .45, 0))
    logs = np.ones(len(p))
    for i in range(len(at.L['logs'])):
        a, b, r = at.log_ends(i)
        u = np.clip(((p - a[[0, 2]]) @ (b - a)[[0, 2]]) / ((b - a)[[0, 2]] @ (b - a)[[0, 2]]), 0, 1)
        logs = np.minimum(logs, .4 + .6 * step(r * .6, r * 1.9, np.linalg.norm(p - (a[[0, 2]] + (b - a)[[0, 2]] * u[:, None]), axis=1)))
    shade = foot * logs * (1 - .70 * step(.8, .0, cart)) * (1 - .18 * step(0, 8, out))
    see = at.seen(np.stack([p[:, 0], h + .03, p[:, 1]], 1))
    return np.stack([shade, 1 - trod, green, see], 1)


def ground():
    p = points()
    h = at.height(p)
    tri = Delaunay(p)
    t = tri.simplices
    v = np.stack([p[:, 0], h, p[:, 1]], 1)
    n = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    t = np.where((n[:, 1] < 0)[:, None], t[:, ::-1], t)
    s = Shape()
    s.mesh(v, t, p / TILE, colours(p, h))
    return s, LinearNDInterpolator(tri, h), (p, t)
