"""The clay oven on its own two wheels, what burns in it, its long wooden peel, and a pizza to try it with.
   python3 tools/art/oven.py SCANS_DIR game/oven
The dome is modelled in centimetres and saved in metres, Y up. The zero point of the oven is the middle of its floor inside;
the mouth looks towards +Z. FLOOR is how high that is over the ground.
Vertex colours of the dome: r inside, g shade in the corners.
Its wheels have seven spokes and the floor has no tiles: four spokes, or tiles, would be crosses."""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scans import Scan
from sdfkit import Glb, Noise, bake, hexc, mesh, normals_of, occlusion, picture, smax, smin, step, unwrap
from solids import TILE, V, Part, ends, lathe, rod, rods, smooth, unit

SCANS, OUT = sys.argv[1:3]
os.makedirs(OUT, exist_ok=True)
folder = lambda n: os.path.join(SCANS, n)
N1, N2 = Noise(17), Noise(41)
mix = lambda a, b, t: np.asarray(a, float) * (1 - np.asarray(t)[..., None]) + np.asarray(b, float) * np.asarray(t)[..., None]
FLOOR = 1.02
IN = V(46, 39, 48)                                   # half sizes of the room inside
OUTER = V(55, 49, 57)
MOUTH = (21.5, 26.)                                  # half its width, its height


def egg(p, r):
    q = p / r
    k0 = np.linalg.norm(q, axis=-1)
    return k0 * (k0 - 1) / np.maximum(np.linalg.norm(q / r, axis=-1), 1e-6)


def arch(p, w, h):
    """an opening with a round top and straight sides, as deep as you like"""
    x, y = p[..., 0], p[..., 1]
    q = (np.abs(x / w) ** 2.5 + np.abs(np.maximum(y, 0) / h) ** 2.3) ** (1 / 2.4)
    return (q - 1) * min(w, h) * .9


def room(p):
    """below 0 inside the oven, mouth included"""
    d = egg(p, IN)
    d = smin(d, smax(arch(p, *MOUTH), 34 - p[..., 2], 2.), 3.)
    return np.maximum(d, -p[..., 1])


def clay(p):
    lump = 1.5 * (N1.fbm(p, .075, 3) - .5) * 2 + .5 * (N2(p, .30) - .5)
    d = egg(p, OUTER)
    y = p[..., 1]
    drum = np.maximum(np.hypot(p[..., 0], p[..., 2]) - (54.5 - 3.5 * step(0, -38, y)), np.maximum(y - 6, -40 - y))
    d = smin(d, drum, 6.)
    collar = smax(arch(p - V(0, -1, 0), MOUTH[0] + 8.5, MOUTH[1] + 9.), np.maximum(p[..., 2] - 63.5, 40 - p[..., 2]), 2.5)
    sill = np.maximum(np.maximum(np.abs(p[..., 0]) - 30, p[..., 2] - 68), np.maximum(y, -9 - y)) - .6     # a shelf before the mouth, to rest the peel on
    flue = np.maximum(np.hypot(p[..., 0], p[..., 2] - 47) - (9.5 - .05 * (y - 40)), np.maximum(y - 69, 24 - y))
    d = smin(d, np.maximum(collar, -9 - y), 4.)
    d = smin(d, flue, 5.)
    d = smin(d, sill, 1.5)
    hole = np.maximum(np.hypot(p[..., 0], p[..., 2] - 47) - 5.2, 20 - y)
    d = d - lump * .55
    return smax(smax(d, -(room(p) - .25 * lump), 1.5), -hole, 1.)


def dome(glb, m):
    f = clay
    v, t = mesh(f, (-60, -42, -60), (60, 72, 72), 1.5, 3400)
    n = normals_of(f, v, .3)
    k, t, uv = unwrap(v, t, 2, 512)
    v, n = v[k], n[k]
    inside = lambda p: step(3.2, 1.4, room(p)) * step(60, 55, p[..., 2])
    ao = occlusion(f, v, n, 9.)
    wall = Scan(folder('mortar_plaster-broken'), .92, 1.02, (1.06, .90, .72), 512)
    pale = Scan(folder('mortar_plaster-broken'), .45, 1.30, (1.02, .97, .88), 512)
    ash = Scan(folder('ash_fire-pit'), .35, .9, (1., .96, .9), 512, (.28, .40, .72, .84))

    def paint(at):
        p, q = at['p'], at['n']
        i = inside(p)
        c = wall.on(p, q, 95.)
        low = step(2, -34, p[..., 1])
        c = mix(c, c * [.50, .45, .40], low * .8 * (.6 + .8 * N1(p, .12)))                             # splashed from below
        d = p - V(0, 28, 62)
        lick = np.exp(-(d[..., 0] / (17 + .3 * np.maximum(d[..., 1], 0))) ** 2) * step(-6, 6, d[..., 1]) * step(48, 4, d[..., 1]) * step(20, 44, p[..., 2])
        lick = np.clip(lick * (1.25 - .9 * N2.fbm(p, .16, 3)) * 1.5, 0, 1)                                   # smoke has licked up over the mouth
        rim = step(8, 0, np.abs(arch(p, *MOUTH))) * step(40, 50, p[..., 2])
        c = mix(c, c * [.17, .15, .14], np.maximum(lick, rim * .85) * (1 - i))
        c = mix(c, c * [.25, .22, .2], step(60, 68, p[..., 1]))
        c2 = pale.on(p, q, 80.)
        floor = step(.6, .92, q[..., 1]) * step(3, 1, p[..., 1])
        c2 = mix(c2, ash.on(p, q, 70.) * 1.5 + .06, floor * .55)
        return np.clip(mix(c, c2, i) * (.42 + .58 * at['ao'])[..., None], 0, 1)
    img = bake(512, uv, t, dict(p=v, n=n, ao=ao), paint)
    picture(os.path.join(OUT, 'clay.png'), img)
    C = np.stack([inside(v), .35 + .65 * ao, 0 * ao, np.ones(len(v))], -1)
    glb.add('Dome', v * .01, n, uv, t, m, colours=C)
    print('Dome       %5d triangles' % len(t))
    return len(t)


# ------------------------------------------------------------ wood
def beam(part, a, b, w, h, up=V(0, 1, 0), shade=.9, seed=0, cut=None):
    """a squared timber from a to b, a little crooked"""
    g = np.random.default_rng(seed + int(abs(a @ [31, 57, 97]) * 100))
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = unit(b - a)
    s = unit(np.cross(d, up))
    u = np.cross(s, d)
    L = np.linalg.norm(b - a)
    q = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    ring = lambda c, k: np.array([c + s * x * w / 2 * (1 + g.uniform(-.05, .05)) + u * y * h / 2 * (1 + g.uniform(-.05, .05)) for x, y in q])
    R0, R1 = ring(a, 0), ring(b, 1)
    o = g.random(2)
    T, W, C = [], [], []
    for i in range(4):
        j = (i + 1) % 4
        wide = (w, h)[i % 2]
        A, B, D, E = R0[i], R0[j], R1[j], R1[i]
        uvs = [o + [0, 0], o + [wide / TILE * 1.4, 0], o + [wide / TILE * 1.4, L / TILE], o + [0, L / TILE]]
        for t, k in (((A, B, D), (0, 1, 2)), ((A, D, E), (0, 2, 3))):
            T.append(t), W.append([uvs[x] for x in k])
    T = np.array(T)
    m = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])
    if ((m * (T.mean(1) - (a + b) / 2)).sum(1)).sum() < 0:
        T, W = T[:, ::-1], [x[::-1] for x in W]
    y = T[..., 1]
    part.flat(T, W, np.stack([shade * (.72 + .28 * smooth(-.9, -.4, y)), 0 * y, .5 * smooth(-.70, -.94, y), .85 + 0 * y], -1))
    for r, o_ in ((R0, -d), (R1, d)):
        ends(cut if cut is not None else part, np.concatenate([r, r[:1]]), o_, (.9, 0, 0, .8))


def wagon():
    """a low cradle of timber on two wheels, a leg at the mouth's side, two shafts to pull it by"""
    p, cut = Part(), Part()
    y = -.44
    for x in (-.40, .40):                            # the shafts run through as its long beams
        beam(p, V(x, y, .50), V(x * .78, y + .10, -1.55), .085, .105, cut=cut)
    for k, z in enumerate((.46, .27, .08, -.11, -.30, -.47)):
        beam(p, V(-.50, y + .075, z), V(.50, y + .075 + .004 * k, z), .175, .045, seed=k, shade=.85 + .1 * (k % 2), cut=cut)
    beam(p, V(-.60, y - .10, -.02), V(.60, y - .10, -.02), .075, .085, cut=cut)
    for x in (-.36, .36):
        beam(p, V(x, y - .04, .47), V(x * 1.10, -FLOOR - .02, .52), .070, .070, up=V(0, 0, 1), cut=cut)
    beam(p, V(-.10, y + .02, -.60), V(-.10, -FLOOR - .02, -.72), .060, .060, up=V(0, 0, 1), cut=cut)
    R = .455
    c = V(0, y - .10, -.02)
    for sx in (-1, 1):
        at = c + V(sx * .645, 0, 0)
        turn = lambda q: V(sx * q[1], q[0] * math.cos(q[2]), q[0] * math.sin(q[2]))
        n = 16
        prof = [(R - .068, -.032), (R, -.034), (R, .034), (R - .068, .032), (R - .068, -.032)]
        an = np.arange(n + 1) * 2 * math.pi / n
        P = np.array([[at + turn((r, w, a)) for a in an] for r, w in prof])
        U = np.stack(np.broadcast_arrays(np.array([0, .04, .08, .12, .16])[:, None], an * R / TILE), -1)
        S = np.stack([.80 + .2 * N2(P * 3, 5.), 0 * P[..., 0], .55 * smooth(-.70, -.93, P[..., 1]), 0 * P[..., 0] + .85], -1)
        p.grid(P, U, S, soft=False, flip=sx > 0)
        for k in range(7):
            a = k * 2 * math.pi / 7 + .2
            d = V(0, math.cos(a), math.sin(a))
            beam(p, at + d * .07, at + d * (R - .05), .048, .036, up=V(1, 0, 0), shade=.95, seed=k)
        hub = [(0, -.075), (.055, -.075), (.080, -.03), (.080, .03), (.060, .085), (0, .085)]
        an = np.arange(9) * 2 * math.pi / 8
        P = np.array([[at + turn((r, w, a)) for a in an] for r, w in hub])
        U = np.stack(np.broadcast_arrays(np.arange(6)[:, None] * .03, an / 6.28 * .25), -1)
        p.grid(P, U, np.ones(P.shape[:2] + (4,)) * [.7, 0, 0, .85], soft=False, flip=sx > 0)
    return p, cut


def peel():
    """zero is the middle of its blade; the handle runs towards +Z"""
    p = Part()
    outline = [(-.165, .10), (-.175, -.02), (-.160, -.13), (-.110, -.185), (0, -.20), (.110, -.185), (.160, -.13), (.175, -.02), (.165, .10), (.110, .165), (.035, .205), (-.035, .205), (-.110, .165)]
    top, low = [], []
    for x, z in outline:
        thin = .0035 + .006 * smooth(-.20, .05, z)
        top.append(V(x, thin, z)), low.append(V(x * .985, -.004, z * .985))
    k = len(outline)
    T, W, C = [], [], []
    uv = lambda q: (q[0] / TILE * 2.2 + .3, q[2] / TILE * 2.2 + .2)
    mt, ml = V(0, .009, 0), V(0, -.004, 0)
    for i in range(k):
        j = (i + 1) % k
        for t in ([mt, top[j], top[i]], [ml, low[i], low[j]], [top[i], top[j], low[j]], [top[i], low[j], low[i]]):
            t = np.array(t)
            m = np.cross(t[1] - t[0], t[2] - t[0])
            want = V(0, 1, 0) if t[0] is mt or np.allclose(t[0], mt) else V(0, -1, 0) if np.allclose(t[0], ml) else V(t[:, 0].mean(), 0, t[:, 2].mean())
            if m @ want < 0:
                t = t[::-1]
            T.append(t), W.append([uv(q) for q in t]), C.append([[.95, .55 * smooth(-.08, -.20, q[2]), 0, .8] for q in t])
    p.flat(T, W, C)
    line = [V(0, .004, .185), V(0, .006, .26), V(0, .010, .60), V(0, .018, 1.00), V(0, .022, 1.24)]
    P, U = rods(line, lambda i, a: [.017, .0145, .014, .0145, .0165][i], 8, TILE * .6, start=V(0, 1, 0), around=.2)
    p.grid(P, U, np.ones(P.shape[:2] + (4,)) * [.85, 0, 0, .8])
    ends(p, P[-1], unit(line[-1] - line[-2]), (.8, 0, 0, .8))
    return p


def logs():
    """three split pieces, side by side and all pointing inwards, as the fire has eaten into them"""
    p = Part()
    g = np.random.default_rng(6)
    for k, (x, z, w, lift) in enumerate(((-.335, .00, .052, .045), (-.225, -.05, .046, .045), (-.285, -.06, .044, .092))):
        a, b = V(x, lift, z + .13), V(x + .03, lift + .012, z - .15)
        beam(p, a, b, w * 1.3, w, up=V(.3, 1, 0), seed=k + 3, shade=.55)
    for i in range(len(p.c)):
        p.c[i][:, 1] = .40 + .5 * (p.v[i][:, 2] < 0)
        p.c[i][:, 0] = np.maximum(p.c[i][:, 0], .8)
    return p


def embers():
    """a heap against the left wall; uv as the camp fire's bed: 0..1 across"""
    p = Part()
    K, rings = 16, 5
    a = np.arange(K + 1) / K * 2 * np.pi
    P, U = np.zeros((rings, K + 1, 3)), np.zeros((rings, K + 1, 2))
    g = np.random.default_rng(2)
    w = 1 + .10 * np.sin(a * 3 + 1) + .07 * np.sin(a * 5)
    w[-1] = w[0]
    for i in range(rings):
        r = i / (rings - 1)
        h = .040 * (1 - r ** 2) + (g.random(K + 1) - .5) * .014 * (0 < i < rings - 1)
        h[-1] = h[0]
        P[i] = np.stack([-.265 + np.cos(a) * r * .150 * w, .003 + h, -.02 + np.sin(a) * r * .235 * w], -1)
        U[i] = np.stack([.5 + .5 * np.cos(a) * r, .5 + .5 * np.sin(a) * r], -1)
    p.grid(P, U, np.ones(P.shape[:2] + (4,)), soft=False, flip=True)
    return p


# ------------------------------------------------------------ the pizza of the test: the real one is dough you have pulled out yourself
SPREAD = 1.22


def pizza():
    """rings x spokes; the shader lifts the rim and melts the cheese. uv: from above, 0..1 across"""
    p = Part()
    R = .165
    K = 36
    rs = np.array([0, .18, .36, .54, .70, .80, .86, .92, .97, 1.0, .985])
    hs = np.array([.006, .006, .006, .006, .0065, .0085, .013, .0145, .011, .005, .0005])
    a = np.arange(K + 1) / K * 2 * np.pi
    w = 1 + .018 * np.sin(a * 2 + 1) + .014 * np.sin(a * 3) + .010 * np.sin(a * 7 + 2)
    w[-1] = w[0]
    P = np.stack([np.cos(a) * w * rs[:, None] * R, np.repeat(hs[:, None], K + 1, 1) * (1 + .16 * np.sin(a * 4 + 2) * (rs[:, None] > .8) + .10 * np.sin(a * 7) * (rs[:, None] > .8)), np.sin(a) * w * rs[:, None] * R], -1)
    P[:, -1] = P[:, 0]
    far = np.concatenate([[0], np.cumsum(np.hypot(np.diff(rs * R), np.diff(hs * 2.0)))])
    far = far / far[-1]                              # the picture is laid over the rim, not projected on it
    print('the sauce ends at %.3f of the picture' % np.interp(.80, rs[:-1], far[:-1]))
    U = np.stack([.5 + .5 * np.cos(a) * far[:, None], .5 + .5 * np.sin(a) * far[:, None]], -1)
    p.grid(P, U, np.stack(np.broadcast_arrays(step(.74, .90, rs)[:, None], 1., 1., np.ones(K + 1)), -1))
    return p


def pizza_paint():
    n = 256
    y, x = (np.mgrid[:n, :n] + .5) / n * 2 - 1
    x, y = x * SPREAD, y * SPREAD                                            # from here on 1 is where the rim would end if it were flat
    r, a = np.hypot(x, y), np.arctan2(y, x)
    P = np.stack([x, y, 0 * x], -1) * 10 + 20
    flour = Scan(folder('food_flour-close'), .9, 1., (1., .95, .84), 256)
    sauce = Scan(folder('clay_fired-pot'), 1.0, 1., (1, 1, 1), 256, (0, .66, .9, .98))
    herb = Scan(folder('leaves_ivy'), 1., 1., (1, 1, 1), 128, (.09, .13, .24, .28))
    c = flour.at(x * .5, y * .5) * (.93 + .14 * N1.fbm(P, .8, 3))[..., None]
    s = sauce.at(x * .42 + .5, y * .42 + .5)
    g = (s @ [.3, .59, .11])
    red = mix(hexc('#6d1206'), hexc('#c23a14'), np.clip((g - g.mean()) / g.std() * .12 + .5 + (N2.fbm(P, 1.3, 4) - .5) * 1.8, 0, 1))
    edge = r + .05 * np.sin(a * 5 + 1) + .03 * np.sin(a * 11) + (N1(P, 1.6) - .5) * .07
    on = step(.80, .77, edge)
    c = mix(c, red, on)
    # cheese: torn pieces. The field says how much heat a place needs until the cheese has run there: 0 where a piece lies
    gen = np.random.default_rng(12)
    field = np.full((n, n), 9.)
    pts = []
    while len(pts) < 17:
        q = gen.uniform(-.68, .68, 2)
        if np.hypot(*q) < .64 and all(np.hypot(*(q - o)) > .235 for o in pts):
            pts.append(q)
    for q in pts:
        w = gen.uniform(.062, .092)
        b = gen.uniform(0, 6.28, 2)
        d, an = np.hypot(x - q[0], y - q[1]), np.arctan2(y - q[1], x - q[0])
        field = np.minimum(field, d - w * (1 + .22 * np.sin(an * 2 + b[0]) + .16 * np.sin(an * 3 + b[1])))
    need = np.clip(field / .13, 0, 1) + (N2.fbm(P, 1.7, 3) - .5) * .35 * step(0, .03, field)
    need = np.where(edge > .80, 1.5, need)
    grain = np.clip(.5 + (N1.fbm(P, 2.2, 3) - .5) * 1.9, 0, 1)                # dark blisters come up here first
    leaf = np.zeros((n, n))
    for q in ((-.30, .22), (.34, -.12), (.02, -.44), (.12, .40), (-.40, -.28)):
        b = gen.uniform(0, 6.28)
        u, w = (x - q[0]) * math.cos(b) + (y - q[1]) * math.sin(b), -(x - q[0]) * math.sin(b) + (y - q[1]) * math.cos(b)
        leaf = np.maximum(leaf, step(.004, -.006, np.abs(w) - .062 * np.clip(1 - (u / .13) ** 2, 0, 1)) * (np.abs(u) < .13))
    green = herb.at(x * 2.2, y * 2.2)
    c = mix(c, green * [.55, .72, .35], leaf)
    picture(os.path.join(OUT, 'pizza.png'), np.concatenate([c, leaf[..., None] * 0 + 1], -1)[..., :3])
    picture(os.path.join(OUT, 'pizza_melt.png'), np.stack([np.clip(need / 1.5, 0, 1), grain, leaf], -1))


if __name__ == '__main__':
    glb = Glb()
    m = {k: glb.material(k) for k in ('clay', 'wood', 'cut', 'ember', 'pizza')}
    n = dome(glb, m['clay'])
    w, c = wagon()
    n += w.put(glb, 'Wagon', m['wood']) + c.put(glb, 'Wagon_Ends', m['cut']) + peel().put(glb, 'Peel', m['wood']) + logs().put(glb, 'Logs', m['wood'])
    n += embers().put(glb, 'Embers', m['ember']) + pizza().put(glb, 'Pizza', m['pizza'])
    pizza_paint()
    glb.save(os.path.join(OUT, 'oven.glb'))
    print('together', n)
