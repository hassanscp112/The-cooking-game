"""The gear maker has carved the cooks' own camp: cart, fire, logs, road and stream on a table in the middle of the barn. Whatever they own already
stands there in small, at its real place, and where something is still missing there is an empty hollow. Places come from tools/art/place/layout.json and
game/core/places.gd."""
import json
import math
import os

import numpy as np

import foods
from hand import SOFT, TAU, UP, Bag, place, unit, v3

HERE = os.path.dirname(os.path.abspath(__file__))
K, MID = .074, (0., 1.10)                                      # so small, and what of the camp lies in the middle of the table
HALF, TOP = (1.02, .98), .76
BIG = {'cart': 1.12, 'station': 1.40}                          # toys: the things are a little big for their ground
# the small ones: files and meshes with their places, the same as HANG in game/shops/shops.gd, how many triangles, and [x, z, degrees, height] at the camp.
# height: it stands on the cart's counter, else on the ground or, with a fifth number, on a table so high
S, T, M, N = 'stations/stations.glb', 'tea/art/tea.glb', 'mortar/art/mortar.glb', 'pan/pan.glb'
MINI = {
    'tea': ([(T, 'Trough', (-.17, 0, 0)), (T, 'Kettle', (-.17, .066, 0)), (T, 'Tray', (.22, 0, .02)), (T, 'Quri', (.20, .014, -.05))], 150, (-1.40, -.24, 0, .95)),
    'pan': ([(N, 'Fire_Bowl', (-.10, 0, 0)), (N, 'Pan', (-.10, .062, 0))], 110, (-5.00, -8.45, -106, 0, .80)),
    'manqal': ([('kebab/manqal.glb', 'Manqal', (.11, .727, 0)), ('kebab/manqal.glb', 'Manqal_Under', (.11, .727, 0))], 210, (-4.40, -10.95, -132, 0)),
    'mortar': ([(S, 'Stump', (0, .07, 0)), (M, 'Mortar', (-.12, .92, .02)), (M, 'Mixing_Bowl', (.24, .92, .06))], 200, (5.10, -6.05, 90, 0)),
    'flour_table': ([(S, 'Trough', (-.13, .07, 0))], 160, (4.85, -8.75, 106, 0)),
}
TABLES = [(-5.10, -1.70, -90, .72), (-5.10, -4.95, -90, .72), (-5.00, -8.45, -106, 1.05), (5.10, -2.40, 90, .90)]      # TABLES in game/core/places.gd: what stands there from the first day


def shape(parts, many):
    """several meshes of the game as one, with few triangles: (triangles as corners, their directions)"""
    V, F, n = [], [], 0
    for file, mesh, at in parts:
        j, acc = foods.read_glb(os.path.join(foods.GAME, file))
        q = next(m for m in j['meshes'] if m['name'] == mesh)['primitives'][0]
        v, t = acc(q['attributes']['POSITION']).astype(float), acc(q['indices']).reshape(-1, 3).astype(int)
        V.append(v + at), F.append(t + n)
        n += len(v)
    v, t = np.concatenate(V), np.concatenate(F)
    v, _, t = foods.rounder(v, np.zeros((len(v), 2)), t, many, paint=False)
    return v, t


def wear(b, v, t, tile, size=6.):
    """carved wood: the grain lies on it from the side it looks to"""
    p = v[t]
    f = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    k = np.abs(f).argmax(1)
    u = np.where((k == 0)[:, None, None], p[..., [2, 1]], np.where((k == 1)[:, None, None], p[..., [2, 0]], p[..., [0, 1]]))
    for name in sorted(set(tile)):
        i = np.array(tile) == name
        b.tris(p[i], u[i] * size, name, 0)


def mini(id_):
    """stands on (0, 0, 0), in its real size times K and BIG"""
    parts, many, _ = MINI[id_]
    v, t = shape(parts, many)
    b = Bag(3)
    wear(b, v * K * BIG['station'], t, ['end'] * len(t), 2.)
    return b


def to(x, z, high=0.):
    return v3((x - MID[0]) * K, TOP + high * K, (z - MID[1]) * K)


def _band(b, m, line, half, tile, y):
    """a road or a stream, cut off at the edge of the table"""
    line = np.asarray(line, float)
    p = []
    for a, c in zip(line, line[1:]):
        n = max(1, int(np.linalg.norm(c - a) / .9))
        p += [a + (c - a) * k / n for k in range(n)]
    p = np.array([to(*q) for q in p])
    q = np.gradient(p, axis=0)
    side = unit(np.cross(q, UP)) * half * K
    lim = np.array([HALF[0] - .02, 9, HALF[1] - .02])
    on = np.all(np.abs(p) < lim + np.array([1, 0, 1]) * half * K, 1)
    i = np.nonzero(on)[0]
    L, R = np.clip(p - side, -lim, lim), np.clip(p + side, -lim, lim)
    if not len(i):                                               # it runs past the table since the camp was laid out anew
        return
    P = np.stack([R, L], 1)[i[0]:i[-1] + 1]
    P[..., 1] = TOP + y
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P.mean(1), axis=0), axis=1))])
    b.grid(P, np.stack(np.meshgrid([0, half * K * 4], run * 2), -1), tile, flip=True)


def table(room, at, turn=0.):
    b, r = Bag(77), np.random.default_rng(12)
    d = json.load(open(os.path.join(HERE, '..', 'art', 'place', 'layout.json')))
    w, l = HALF
    # what carries it: four turned legs and a frame, all from one oak
    for x in (-1, 1):
        for z in (-1, 1):
            b.lathe([(.045, 0), (.055, .03), (.036, .12), (.050, .30), (.034, .44), (.052, .52), (.052, TOP - .09)], 16, (x * (w - .10), 0, z * (l - .10)), 'warm', .02)
    for s in (-1, 1):
        b.plank((-w - .03, TOP - .035, s * (l + .012)), (w + .03, TOP - .035, s * (l + .012)), .13, .045, (0, 0, s), 'warm', 2, .004, wob=.06)
        b.plank((s * (w + .012), TOP - .035, -l + .01), (s * (w + .012), TOP - .035, l - .01), .13, .045, (s, 0, 0), 'warm', 2, .004, wob=.06)
    nx, nz = 13, 13
    X, Z = np.meshgrid(np.linspace(-w, w, nx), np.linspace(-l, l, nz))
    e = np.maximum(np.abs(X) / w, np.abs(Z) / l)
    Y = TOP - .004 + .030 * np.clip(e - .72, 0, 1) / .28 * (SOFT(np.stack([X, X * 0, Z], -1), .3) * .5 + .8)
    Y = np.where(e > .99, TOP + .012, Y)
    b.grid(np.stack([X, Y, Z], -1)[::-1], np.stack([X, Z], -1)[::-1] * 1.6, 'moss', b.group())
    _band(b, None, d['road'], 1.35, 'flag', .016)
    _band(b, None, d['stream'], .62, 'glaze', .012) if any(abs(q[0] - MID[0]) * K < w - .05 and abs(q[1] - MID[1]) * K < l - .05 for q in d['stream']) else None
    clear = np.array(d['clearing'], float)

    def within(p):
        a, c = clear, np.roll(clear, -1, 0)
        k = (a[:, 1] > p[1]) != (c[:, 1] > p[1])
        with np.errstate(divide='ignore', invalid='ignore'):
            x = (c[:, 0] - a[:, 0]) * (p[1] - a[:, 1]) / (c[:, 1] - a[:, 1]) + a[:, 0]
        return (k & (p[0] < x)).sum() % 2 == 1
    within_all = lambda P: np.array([within((x / K + MID[0], z / K + MID[1])) for x, z in P[:, [0, 2]]], float)
    q = np.array([to(*p) for p in clear if abs(p[1] - MID[1]) * K < l + .3])                    # the ground they have trodden bare
    q = np.stack([q[:, 0].clip(-w + .03, w - .03), q[:, 2].clip(-l + .03, l - .03)], 1) * .97
    b.slab(q, TOP, TOP + .012, 'mud', skirt=True)
    road, stream = np.array(d['road'], float), np.array(d['stream'], float)

    def off(p, line):
        a, c = line[:-1], line[1:]
        t = np.clip(np.sum((p - a) * (c - a), 1) / np.sum((c - a) ** 2, 1), 0, 1)
        return np.linalg.norm(a + (c - a) * t[:, None] - p, axis=1).min()
    stand = []
    for _ in range(900):                                       # the forest round it, small carved firs and round ones
        p = np.array([r.uniform(-w, w) * .93 / K + MID[0], r.uniform(-l, l) * .93 / K + MID[1]])
        if within(p) or off(p, road) < 2.3 or off(p, stream) < 1.15 or any(np.hypot(*(p - q)) < 1.7 for q in stand):
            continue
        stand.append(p)
        o, h = to(*p) + v3(0, .008, 0), r.uniform(.12, .21)
        if r.random() < .62:
            f = r.uniform(.85, 1.15)                               # carved in three skirts, each cut under the one above
            b.lathe([(.008, h * .20), (.040 * f, h * .19), (.017 * f, h * .47), (.031 * f, h * .45), (.012 * f, h * .72), (.021 * f, h * .70), (.001, h)], 9, o, 'moss', .05, shape=lambda A, H, k=r.uniform(0, 6): 1 + .07 * np.sin(A * 4 + k))
            b.lathe([(.010, 0), (.008, h * .22)], 7, o, 'end', 0)
        else:
            b.lathe([(.008, h * .33), (.030, h * .37), (.043, h * .50), (.041, h * .66), (.026, h * .80), (.001, h * .85)], 9, o, 'warm' if r.random() < .4 else 'moss', .04, shape=lambda A, H, k=r.uniform(0, 6): 1 + .10 * np.sin(A * 3 + k + H * 30))
            b.lathe([(.011, 0), (.008, h * .36)], 7, o, 'end', 0)
    b.soil(lambda p, f, t: ((.42 + .5 * SOFT(p, .22)) * (np.abs(p[:, 1] - TOP) < .03) * (f[:, 1] > .8) * within_all(p), None), 'mud')      # trodden bare in places
    # the cart: its straw roof, and wood for the rest
    v, t = shape([('assets/cart/thin.glb', 'Cart', (0, 0, 0))], 620)
    high = v[t].mean(1)[:, 1]
    s = Bag(5)
    wear(s, v * K * BIG['cart'], t, np.where(high > 2.16, 'straw', 'warm'), 2.)
    b.take(s, place(to(0, 0)))
    # fire, tripod and the logs one sits on
    o = to(*d['fire'])
    b.lathe([(.055, 0), (.050, .014), (.030, .010), (.001, .014)], 9, o, 'fieldstone', .08)
    b.heap(o + UP * .008, .032, .032, .016, 'coal', 2, 7, 2, .004)
    for k in range(3):
        a = .5 + TAU * k / 3
        b.tube([o + v3(math.cos(a), 0, math.sin(a)) * .085, o + UP * .165 - v3(math.cos(a), 0, math.sin(a)) * .012], .005, 4, 'end')
    b.lathe([(.012, .052), (.026, .062), (.028, .078), (.024, .088), (.001, .084)], 8, o, 'copper', 0)
    o = to(*d['camp_fire'])
    b.lathe([(.058, 0), (.052, .014), (.032, .010), (.001, .014)], 9, o, 'fieldstone', .08)
    b.heap(o + UP * .008, .034, .034, .020, 'coal', 4, 7, 2, .004)
    for x, z, deg, half in TABLES:
        q = place(to(x, z), math.radians(deg))
        s = Bag(int(abs(x * 100 + z * 10)))
        s.plank((-half * K * 1.2, .058, 0), (half * K * 1.2, .058, 0), .066, .010, UP, 'warm', 1, 0, 0, .05)
        for sx in (-1, 1):
            s.plank((sx * half * K, .054, 0), (sx * half * K * 1.05, 0, 0), .050, .010, (1, 0, 0), 'end')
        b.take(s, q)
    for q in d['logs']:
        a, c = to(*q['from']) + UP * .014, to(*q['to']) + UP * .014
        b.tube([a, c], q['thick'] * K * .55, 6, 'bark', wob=.05)
    m = place(at, turn)
    for k, (_, _, (x, z, deg, h, *up)) in MINI.items():
        q = to(x, z, h)
        if h:
            q[[0, 2]] = to(0, 0)[[0, 2]] + v3(x, 0, z)[[0, 2]] * K * BIG['cart']
            q[1] = TOP + h * K * BIG['cart']
        elif up:
            q[1] += .063
        else:                                                  # an empty hollow, as long as they don't have it
            b.lathe([(.056, .002), (.052, .008), (.046, .0085), (.040, .003), (.001, .003)], 9, q, 'end', .04)
        room.mark('mini_' + k, m[:3, :3] @ q + m[:3, 3], math.degrees(turn) + deg)
    room.take(b, m)
    room.stop(v3(*at) + UP * (TOP / 2 + .01), (w + .03, TOP / 2 + .01, l + .03), turn)
    room.mark('camp', v3(*at) + UP * TOP, math.degrees(turn))
