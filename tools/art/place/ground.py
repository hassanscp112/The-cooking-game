"""The forest floor, the road and the tracks of the cart in one skin: many small faces where one looks closely, few where the fog is."""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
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
    line = line[at.brim(line)[0] > 1.0]
    # the stream's bed and banks, and the pool's
    w = at.stream
    rows = [np.arange(at._sp - 13, at._sp + 11, .42), np.arange(at._sp - 27, at._sp - 13, .9), np.arange(at._sp + 11, at._sp + 21, .9)]
    beds = np.concatenate([w.point(np.full(11, x) + g.normal(size=11) * .04, np.array([-1.75, -1.15, -.78, -.55, -.30, 0, .30, .55, .78, 1.15, 1.75]) + g.normal(size=11) * .03) for x in np.concatenate(rows)])
    an = 2 * np.pi * np.arange(30) / 30
    k = np.hypot((beds[:, 0] - at.POOL[0]) / at.POOL[2], (beds[:, 1] - at.POOL[1]) / at.POOL[3])
    pool = np.concatenate([np.stack([at.POOL[0] + np.cos(an + e) * (at.POOL[2] + r), at.POOL[1] + np.sin(an + e) * (at.POOL[3] + r)], 1) for r, e in ((-.75, 0), (-.34, .1), (-.16, 0), (-.03, .1), (.08, 0), (.22, .1), (.46, 0), (.85, .1))])
    beds = np.concatenate([beds[k > 1.55], pool])
    line = np.concatenate([line, beds[cKDTree(line).query(beds)[0] > .15]])
    # everything else by dice, the closer to the middle the denser
    have = [line]
    q = (g.random((90000, 2)) * 2 - 1) * at.SPAN + [0, 6]
    q = q[np.hypot(q[:, 0], q[:, 1] - 6) < at.SPAN]
    o = np.maximum(at.outside(q), 0)
    gap = .50 + .085 * np.minimum(o, 26)
    free = (np.abs(r.at(q)[1]) > 2.6 + .35 * gap) & (np.abs(t.at(q)[1]) > 1.6 + .25 * gap) & (at.brim(q)[0] > .55)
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


MAP = (-22., -12., 44.)                                         # the map of the ground: from x, from z, metres wide
DOTS = 512


def kinds(p):
    """what lies here: (mud, leaves, moss), each 0 to 1, for (n, 2) places"""
    q3 = at.lift(p, 5.)
    s, d = at.road.at(p)
    ts, td = at.track.at(p)
    out = at.outside(p)
    fire = np.hypot(p[:, 0] - at.FIRE[0], p[:, 1] - at.FIRE[2])
    rag = at.N1.fbm(q3, .8, 3) - .5
    fine = at.N2.fbm(q3, 2.4, 2) - .5
    edge = .9 * rag + .22 * fine
    on_road = 1 - step(at.HALF - .15, at.HALF + .55, np.abs(d) + edge)
    on_track = 1 - step(at.TRACK_HALF - .1, at.TRACK_HALF + .45, np.abs(td) + edge)
    around = 1 - step(1.7, 3.0, np.hypot(np.maximum(np.abs(p[:, 0]) - 1.6, 0), p[:, 1]) + 1.6 * rag)       # cooks walk round the cart
    camp = 1 - step(2.2, 3.4, fire + 1.8 * rag + .5 * fine)
    path = 1 - step(.45, 1.05, cKDTree(at.curve(np.array(at.L['path_in']), .1)).query(p)[0] + edge)
    between = (1 - step(1.0, 2.0, np.abs(p[:, 0]) + 1.2 * rag)) * ((p[:, 1] > .5) & (p[:, 1] < 4))
    rim = at.brim(p)[0]
    water = 1 - step(.10, .42, rim + .5 * edge)
    fetch = 1 - step(.42, .95, np.hypot(np.maximum(np.abs(p[:, 0] - .5) - .25, 0), np.maximum(np.maximum(-3.3 - p[:, 1], p[:, 1] + 1.2), 0)) + edge)      # trodden by everybody who fetched water
    trod = np.maximum.reduce([on_road, on_track, around, camp, path, between, water, fetch])
    green = step(.50, .62, at.N2.fbm(q3, .7, 3)) * step(-.5, 1.5, out) * (1 - trod)
    green = np.maximum(green, (1 - step(1.2, 2.2, at.near_trunk(p))) * .9 * (1 - trod))
    green = np.maximum(green, .95 * (1 - step(.75, 1.5, rim + .9 * rag)) * step(.02, .16, rim) * (1 - fetch) * step(.40, .50, at.N3.fbm(q3, 1.1, 2)))       # wet banks are green
    green = np.maximum(green, .9 * on_road * step(.50, .60, at.N2.fbm(at.lift(p, 14.), .55, 2)))                                                 # and so are the joints of the old road, in places
    rut = np.exp(-((np.abs(td) - at.WHEEL) / .24) ** 2) * (1 - step(at.TRACK_HALF, at.TRACK_HALF + .3, np.abs(td))) * (1 - .5 * step(.1, .35, rag)) * step(1.6, 2.6, np.hypot(p[:, 0], p[:, 1]))               # the cart brought mud along
    return np.stack([np.maximum.reduce([on_road, rut, water]), 1 - trod, green], 1)


def ground_map(high):
    """the picture behind `map` in look/ground.gdshader"""
    u = (np.arange(DOTS) + .5) / DOTS * MAP[2]
    x, z = np.meshgrid(MAP[0] + u, MAP[1] + u)
    p = np.stack([x.ravel(), z.ravel()], 1)
    h = high(p)
    see = np.mean([at.seen(np.stack([p[:, 0], h + .02, p[:, 1]], 1), flame=at.FLAME + o) for o in ([.16, 0, .1], [-.16, .1, .05], [.02, -.1, -.17])], 0)
    c = np.concatenate([kinds(p), see[:, None]], 1).reshape(DOTS, DOTS, 4)
    c = gaussian_filter(c, (1., 1., 0))                                               # no stairs in the borders
    return Image.fromarray((np.clip(c, 0, 1) * 255 + .5).astype(np.uint8), 'RGBA')


def wet(p):
    """0 dry to 1 under water: the ruts of the road and of the cart, a few low spots where people walk"""
    s, d = at.road.at(p)
    ts, td = at.track.at(p)
    q = at.lift(p, 7.)
    big, small = at.N1.fbm(q, .45, 2), at.N2.fbm(q, 1.6, 2)
    rut = np.clip(-at.ruts(s, d, at.HALF, 1., 1.) * 1.05, 0, 1) * (1 - step(at.HALF - .1, at.HALF + .3, np.abs(d)))
    out = rut * step(.30, .56, big + .35 * (small - .5)) + .75 * step(.60, .70, small + .4 * (big - .5)) * (1 - step(at.HALF - .5, at.HALF, np.abs(d)))
    cart = np.clip(-at.ruts(ts, td, at.TRACK_HALF, 1., 9.), 0, 1) * (1 - step(at.TRACK_HALF, at.TRACK_HALF + .3, np.abs(td))) * step(2.6, 3.6, np.hypot(p[:, 0], p[:, 1]))
    out = np.maximum(out, cart * step(.44, .62, small) * .9)
    fire = np.hypot(p[:, 0] - at.FIRE[0], p[:, 1] - at.FIRE[2])
    trod = kinds(p)[:, 1] < .5
    logs = np.min([np.abs(np.hypot(*(p - (at.log_ends(i)[0] + at.log_ends(i)[1])[[0, 2]] / 2).T)) for i in range(2)], 0)
    out = np.maximum(out, .85 * step(.63, .73, at.N3.fbm(q, 1.2, 2)) * trod * step(1.25, 1.9, fire) * step(.5, .9, logs) * step(.7, 1.3, np.hypot(np.maximum(np.abs(p[:, 0]) - 1.72, 0), np.maximum(np.abs(p[:, 1]) - .74, 0))))
    rim = at.brim(p)[0]
    out = np.where(rim < .9, np.maximum(out * step(.2, .9, rim), .42 * step(.42, .05, rim)), out)                 # damp earth round the stream, the water there has its own shape
    return np.clip(out, 0, 1)


def wet_map():
    n = 1024
    u = (np.arange(n) + .5) / n * MAP[2]
    x, z = np.meshgrid(MAP[0] + u, MAP[1] + u)
    w = gaussian_filter(wet(np.stack([x.ravel(), z.ravel()], 1)).reshape(n, n), .8)
    return Image.fromarray((w * 255 + .5).astype(np.uint8), 'L')


def shades(p):
    """darker under the cart, beside the logs, between the roots and deep in the forest"""
    foot = .35 + .65 * step(.7, 2.1, at.near_trunk(p))
    cart = np.hypot(np.maximum(np.abs(p[:, 0]) - 1.35, 0), np.maximum(np.abs(p[:, 1]) - .45, 0))
    logs = np.ones(len(p))
    for i in range(len(at.L['logs'])):
        a, b, r = at.log_ends(i)
        ab = (b - a)[[0, 2]]
        u = np.clip(((p - a[[0, 2]]) @ ab) / (ab @ ab), 0, 1)
        logs = np.minimum(logs, .4 + .6 * step(r * .6, r * 1.9, np.linalg.norm(p - (a[[0, 2]] + ab * u[:, None]), axis=1)))
    return foot * logs * (1 - .70 * step(.8, .0, cart)) * (1 - .18 * step(0, 8, at.outside(p)))


def ground():
    p = points()
    h, top = at.height(p, feet=False), at.height(p)
    tri = Delaunay(p)
    t = tri.simplices
    v = np.stack([p[:, 0], h, p[:, 1]], 1)
    n = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    t = np.where((n[:, 1] < 0)[:, None], t[:, ::-1], t)
    s = Shape()
    k = shades(p)
    s.mesh(v, t, p / TILE, np.stack([k, k, k, 0 * k + 1], 1))
    return s, LinearNDInterpolator(tri, top)
