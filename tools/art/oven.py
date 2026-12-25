"""The clay oven on its own two wheels, see oven_tools.py for the peel and the door. The fire in it is fire/hearth.gd.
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
SLOT = (14., 55.5, 60.5)                             # the gap in the sill, before the door: half its width, from here to there. Embers fall through it
HOLE = (16.5, 21., -31.)                             # and lie in the ash hole under the mouth: half its width, its height, its floor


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


def ashes(p):
    """below 0 in the ash hole and in the gap over it"""
    d = smax(arch(p - V(0, HOLE[2], 0), HOLE[0], HOLE[1]), np.maximum(26 - p[..., 2], HOLE[2] - p[..., 1]), 1.)
    gap = np.maximum(np.maximum(np.abs(p[..., 0]) - SLOT[0], np.abs(p[..., 2] - (SLOT[1] + SLOT[2]) / 2) - (SLOT[2] - SLOT[1]) / 2), np.maximum(p[..., 1] - 4, -16 - p[..., 1]))
    return np.minimum(d, gap)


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
    lip = np.maximum(np.maximum(np.abs(p[..., 0]) - 21.5, p[..., 2] - 65.), np.maximum(y + 28.5, -40 - y))      # the floor of the ash hole reaches out as far as the sill,
    wing = np.maximum(np.maximum(np.abs(np.abs(p[..., 0]) - 19.) - 2.4, p[..., 2] - 63.), np.maximum(y + 8, -40 - y))   # with a low wall at both sides that carries it
    d = smin(d, smin(lip, wing, 2.), 3.)
    hole = np.maximum(np.hypot(p[..., 0], p[..., 2] - 47) - 5.2, 20 - y)
    d = d - lump * .55
    d = smax(smax(d, -(room(p) - .25 * lump), 1.5), -hole, 1.)
    return smax(d, -(ashes(p) - .15 * lump), .8)


def dome(glb, m):
    f = clay
    v, t = mesh(f, (-60, -42, -60), (60, 72, 72), 1.4, 3700)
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
        a = step(1.6, .2, ashes(p) + 1.4) * step(-1, -6, p[..., 1])                                            # the ash hole is black, its floor grey
        a = np.maximum(a, step(1.2, .1, ashes(p) + 1.) * step(-.5, -2.5, p[..., 1]) * step(54, 55, p[..., 2]))
        c = mix(c, c * [.16, .14, .13], a)
        c = mix(c, ash.on(p, q, 70.) * 1.5 + .05, a * step(.6, .9, q[..., 1]) * .9)
        c = mix(c, c * [.26, .22, .20], step(5, 0, np.abs(arch(p - V(0, HOLE[2], 0), HOLE[0], HOLE[1]))) * step(50, 58, p[..., 2]) * step(-6, -9, p[..., 1]) * (1 - a))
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


if __name__ == '__main__':
    glb = Glb()
    m = {k: glb.material(k) for k in ('clay', 'wood', 'cut')}
    n = dome(glb, m['clay'])
    w, c = wagon()
    n += w.put(glb, 'Wagon', m['wood']) + c.put(glb, 'Wagon_Ends', m['cut'])
    glb.save(os.path.join(OUT, 'oven.glb'))
    print('together', n)
