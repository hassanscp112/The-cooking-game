"""The butcher's block behind the manqal: a slice of a thick trunk on three legs, held by an iron hoop, a shelf behind it for two crates, and a lamp on a bent iron.
python tools/art/kebab_block.py SCANS game/kebab
Centimetres; zero is on the ground under the middle of the block, +Z is where the cook stands."""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scans import Scan  # noqa: E402
from sdfkit import *  # noqa: E402,F403

SCANS, OUT = sys.argv[1:3]
scan = lambda n, *a, **k: Scan(os.path.join(SCANS, n), *a, **k)
N1, N2 = Noise(31), Noise(8)
S = 512
glb = Glb()
mat = glb.material('Block')

HX, HZ, TOP, THICK = 32., 34., 88., 27.
SHELF, BACK = 94., 63.5                       # how high the crates stand, how far back the shelf goes
HOOK = np.array([-28.5, 0, -59.5])            # where the lamp's iron stands
LAMP = np.array([-28.5, 128.6, -43.0])        # the middle of the lamp's bowl
HOOP = TOP - 18.5


def out(p, grow=0.):
    """how far a place is outside of the trunk, seen from above: no tree is round, and this one was hewn a little square"""
    x, z = p[..., 0], p[..., 2]
    a = np.arctan2(z / HZ, x / HX)
    k = (np.abs(x / HX) ** 4.4 + np.abs(z / HZ) ** 4.4 + 1e-9) ** (1 / 4.4)
    lump = 1 - .022 + .016 * np.sin(a * 3 + 1) + .012 * np.sin(a * 7 + 2) + .008 * np.sin(a * 13)
    return (k / lump - 1) * 29. - grow


def block(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    hollow = 1.0 * np.exp(-(((x + 5) / 17) ** 2 + ((z - 9) / 14) ** 2)) + .25 * (N1.fbm(p, .09, 2) - .5)     # where the knife has come down for years
    side = out(p)
    rough = .9 * (np.abs(N2.fbm(p * [1, .28, 1], .22, 3) - .5) * 2 - .35) * step(TOP - .5, TOP - 3, y)             # furrows of the bark, up and down
    d = np.maximum(side + rough, np.maximum(y - TOP + hollow, TOP - THICK - y + .8 * np.sin(x * .2) * np.sin(z * .17)))
    a = np.arctan2(z, x)
    for w, deep in ((2.25, 13.), (-.35, 8.)):                                             # it has split a little as it dried, from the bark inwards
        b = np.abs((a - w + np.pi) % (2 * np.pi) - np.pi) * np.hypot(x, z)
        d = np.maximum(d, -np.maximum(b - .55 * step(-deep, 0, side), np.maximum(-deep - side, TOP - 17 - y)))
    d = np.minimum(d, np.maximum(np.abs(side + rough * .3 + .1) - .55, np.abs(y - HOOP) - 1.6) - .05)       # an iron hoop keeps it from splitting further
    for lx, lz in ((-20, 20), (21, 16), (2, -24)):                                        # three stout legs, let in from below
        h = (TOP - THICK - y) / (TOP - THICK)
        q = np.hypot(x - lx * (1 + .22 * h), z - lz * (1 + .22 * h))
        d = np.minimum(d, np.maximum(q - 5.4 + 1.3 * h + .3 * np.sin(np.arctan2(z - lz, x - lx) * 5), np.maximum(y - TOP + THICK + 2, -y - 4)) * .95)
    return d


BOARDS = [((.4 * (-1) ** k, SHELF - 1.1, zz), (HX + 1.6 - k * .5, 1.1, 7.1)) for k, zz in enumerate((-41.6, -56.2))]      # the shelf: two boards
for _s in (-1, 1):                                                                        # on two posts, and their other ends in the block
    BOARDS += [((_s * 22, SHELF - 3.9, -46.5), (1.8, 1.8, 15.5)), ((_s * 22, 43, -60.8), (1.9, 47.3, 1.9))]


def crate(c, h):
    """a board with sharp edges"""
    V, N, T = [], [], []
    for ax in range(3):
        for s_ in (-1, 1):
            n = np.zeros(3)
            n[ax] = s_
            u, w = np.eye(3)[(ax + 1) % 3], np.eye(3)[(ax + 2) % 3]
            k = len(V)
            V += [np.array(c) + (n + u * i + w * j) * h for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            N += [n] * 4
            T += [(k, k + 1, k + 2), (k, k + 2, k + 3)] if s_ > 0 else [(k, k + 2, k + 1), (k, k + 3, k + 2)]
    return np.array(V, float), np.array(N, float), np.array(T)


def trunk(k=44):
    """made ring by ring, so that its top stays as smooth as a top that has been worked on for years"""
    w = np.arange(k) / k * 2 * math.pi
    way = np.stack([np.cos(w), 0 * w, np.sin(w)], -1)
    lo, hi = np.zeros(k), np.full(k, 60.)
    for _ in range(40):                                                                   # where the bark is, in every direction
        m = (lo + hi) / 2
        inn = out(way * m[:, None]) < 0
        lo, hi = np.where(inn, m, lo), np.where(inn, hi, m)
    edge = lo
    V, N, T = [], [], []

    def rings(rows, up=None):
        base = len(V)
        for g, y in rows:
            q = way * (edge * g + 0.)[:, None]
            q[:, 1] = y(q) if callable(y) else y
            V.extend(q)
        n = len(rows)
        P = np.array(V[base:]).reshape(n, k, 3)
        for i in range(n):
            for j in range(k):
                a_, b_ = P[min(i + 1, n - 1), j] - P[max(i - 1, 0), j], P[i, (j + 1) % k] - P[i, j - 1]
                m = np.cross(b_, a_)
                if up:
                    m = np.array([0, 1., 0]) if i == 0 else m * np.sign(m[1] or 1)
                else:
                    m = m * np.sign(m @ way[j] or 1)
                N.append(m / max(np.linalg.norm(m), 1e-6))
        for i in range(n - 1):
            for j in range(k):
                a_, b_, c_, d_ = base + i * k + j, base + i * k + (j + 1) % k, base + (i + 1) * k + j, base + (i + 1) * k + (j + 1) % k
                T.extend([(a_, b_, c_), (b_, d_, c_)] if i or not up else [(a_, d_, c_)])
    hollow = lambda q: TOP - 1.0 * np.exp(-(((q[:, 0] + 5) / 17) ** 2 + ((q[:, 2] - 9) / 14) ** 2)) - .25 * (N1.fbm(q, .09, 2) - .5)
    rings([(1e-4, hollow), (.2, hollow), (.4, hollow), (.6, hollow), (.8, hollow), (.955, hollow), (.985, TOP - .8)], True)
    furrow = 1 + .020 * np.sin(np.arange(k) * 2.4) + .012 * np.sin(np.arange(k) * 5.1 + 1)
    rings([(.985, TOP - .8), (.99 * furrow, TOP - 3), (furrow, TOP - 11), (1.005 * furrow, TOP - 20), (.99 * furrow, TOP - THICK + 1), (.94, TOP - THICK)])
    rings([(1.004, HOOP + 1.7), (1.034, HOOP + 1.5), (1.034, HOOP - 1.5), (1.004, HOOP - 1.7)])
    return np.array(V), np.array(N), np.array(T)


def tube(line, r, k=6):
    """a bent iron, or a leg. r: one for every place, or one for all"""
    line = np.array(line, float)
    r = np.broadcast_to(r, len(line))
    V, N, T = [], [], []
    for i, q in enumerate(line):
        d = line[min(i + 1, len(line) - 1)] - line[max(i - 1, 0)]
        d /= np.linalg.norm(d)
        x = np.array([1., 0, 0])
        x = x - d * (x @ d)
        x /= np.linalg.norm(x)
        y = np.cross(d, x)
        for j in range(k):
            w = 2 * math.pi * j / k
            N.append(x * math.cos(w) + y * math.sin(w))
            V.append(q + N[-1] * r[i])
        if i:
            for j in range(k):
                a_, b_, c_, d_ = (i - 1) * k + j, (i - 1) * k + (j + 1) % k, i * k + j, i * k + (j + 1) % k
                T += [(a_, b_, c_), (b_, d_, c_)]
    return np.array(V), np.array(N), np.array(T)


LEGS = [tube([(lx * 1.22, -4, lz * 1.22), (lx * 1.12, 28, lz * 1.12), (lx, 63, lz)], (4.1, 4.7, 5.6), 9) for lx, lz in ((-20, 20), (21, 16), (2, -24))]
RACK = []                                                                                  # two irons on the shelf's front hold three skewers, one above the other
for _x in (-15.5, 15.5):
    RACK.append(tube([(_x, SHELF - 1.9, -34.2), (_x, 104.4, -34.2)], .38, 5))
    RACK += [tube([(_x, h, -34.2), (_x, h - .1, -32.6), (_x, h + .9, -31.9)], .3, 5) for h in (95.4, 98.8, 102.2)]
CROOK = [HOOK + [0, SHELF - .2, 0], HOOK + [0, 141, 0]] + [HOOK + [0, 141 + 8.5 * math.sin(w), 8.5 - 8.5 * math.cos(w)] for w in np.linspace(.4, math.pi + .35, 9)]
CROOK[-1] = np.append(CROOK[-1][:2], LAMP[2] + .5)


def lamp(p):
    """a little oil lamp of burnt clay with a spout, on two wires"""
    q = p - LAMP
    x, y, z = q[..., 0], q[..., 1], q[..., 2]
    r = np.hypot(x, z)
    body = np.sqrt((r / 4.4) ** 2 + ((y + .2) / 2.3) ** 2)
    d = (body - 1) * 2.2
    spout = cone(q, np.array([0, -.3, 2.5]), np.array([0, 1.0, 6.4]), 1.7, 1.0)
    d = smin(d, spout, 1.0)
    top = np.sqrt((r / 1.7) ** 2 + ((y - 2.1) / .7) ** 2) - 1
    d = smin(d, top * .7, .4)
    hole = np.sqrt(x ** 2 + ((z - 6.6) * .9) ** 2 + (y - 1.7) ** 2) - .8
    d = np.maximum(d, -hole)
    for s in (-1, 1):                                                                       # the wires, together at the crook's end
        a, b = np.array([s * 3.4, 1.2, 0]), np.array([0, 9.4, .5])
        d = np.minimum(d, cone(q, a, b, .22, .22))
    return d


oak, plank = scan('wood_beam-rough', .85, .78, (1.03, .97, .88)), scan('wood_planks-dark-worn', .85, .95)
bark = scan('bark_dark-rough', .8, .95)
end = Scan(os.path.join(SCANS, 'wood_end-grain-cracked'), .95, 1.0, (1.05, .95, .82), 512)
iron, clay = scan('iron_worn-dark', .5, .62, (1.0, .96, .92)), scan('clay_fired-pot', .9, .85)


def paint_block(at):
    p, n, ao = at['p'], at['n'], at['ao']
    x, y, z = p.T
    a, side = np.arctan2(z, x), out(p)
    up = step(.55, .8, n[:, 1])
    trunk = (side < 1.4) & (y > TOP - THICK - 1.) & (y < TOP + .6)
    c = oak.at(np.where(np.abs(n[:, 0]) > np.abs(n[:, 2]), z, x) / 34, y / 60)
    r = np.clip(1 + side / 31., 0, 1.03)                                                   # 0 in the heart .. 1 at the bark
    m = np.hypot(x - 7, z + 9) / 38.
    top = end.at(.5 + .455 * r * np.cos(a), .5 + .455 * r * np.sin(a))
    q = m + (r - m) * r ** 1.5 + .030 * (N1.fbm(p, .13, 3) - .5) * 4
    lines = np.array([.07, .16, .24, .33, .40, .49, .56, .64, .71, .79, .86, .92])       # its years: the scan's own are too fine for so few dots
    ring = np.min(np.abs(q[:, None] - lines) / np.array([.016, .011, .014, .010, .015, .010, .013, .010, .014, .010, .012, .010]), -1)
    top = top / np.maximum(top.mean(0), .01) * hexc('#7c5b3c')
    top = top * (1 - .34 * np.clip(1.25 - ring, 0, 1))[:, None] * (1.14 - .26 * r)[:, None]
    work = np.exp(-(((x + 5) / 23) ** 2 + ((z - 9) / 17) ** 2))                               # where one chops: dark from meat and fat, and full of scars
    cuts = np.zeros(len(p))
    rng = np.random.default_rng(3)
    for k in range(90):
        w, cx, cz, l = rng.normal(-1.15, .32), rng.normal(-5, 11), rng.normal(9, 9), rng.uniform(3, 9)
        u, v = (x - cx) * math.cos(w) + (z - cz) * math.sin(w), -(x - cx) * math.sin(w) + (z - cz) * math.cos(w)
        cuts = np.maximum(cuts, step(.26, .05, np.abs(v)) * step(l, l * .7, np.abs(u)))
    top = mix(top, top * hexc('#96604a') * 1.05, work * (.30 + .5 * N1.fbm(p, .16, 3)))
    top = mix(top, top * .50, cuts * .75)
    top = mix(top, bark.at(a * 2, r * 3) * .8, step(.965, .99, r))
    skin = bark.at(a * 34 / 30, y / 40) * 1.0
    skin = mix(skin, skin * .5, step(.52, .40, np.abs(N2.fbm(p * [1, .28, 1], .22, 3) - .5) * 2 + .25) * .5)
    skin = mix(skin, hexc('#8a6440') * (.7 + .5 * N1.fbm(p * [1, .3, 1], .5, 3))[:, None], step(TOP - 3.0, TOP - 1.2, y) * .8)      # the bark is rubbed off along the edge
    b = mix(skin, top, up)
    c = np.where(trunk[:, None], b, c)
    hoop = trunk & (np.abs(y - HOOP) < 1.9) & (side > -1.2)
    c = np.where(hoop[:, None], iron.at(a * 2, y / 18) * (.7 + .8 * N2.fbm(p, .3, 3))[:, None], c)
    shelf = (z < -HZ - .1) & (np.abs(y - SHELF + 1.1) < 1.3) & (np.abs(x) < 34.5)
    c = np.where(shelf[:, None], plank.at(x / 60 + (z < -49) * .37, z / 34) * .95, c)
    hook = (np.hypot(x - HOOK[0], np.where(y > 141, 0, z - HOOK[2])) < 1.7) & (y > SHELF - .1)
    c = np.where(hook[:, None], iron.at(x / 9, (y + z) / 14) * .95, c)
    rack = (np.abs(np.abs(x) - 15.5) < .7) & (y > SHELF - 2.4) & (z > -34.75) & (z < -31.4)
    c = np.where(rack[:, None], iron.at(x / 9, (y + z) / 14) * .95, c)
    c = c * (.72 + .56 * N1.fbm(p, .11, 4))[:, None]
    c = mix(c, c * .45, step(16, 0, y) * .8)                                                  # mud
    return c * (.30 + .70 * np.clip(ao, 0, 1))[:, None]


def paint_lamp(at):
    p, n, ao = at['p'], at['n'], at['ao']
    q = p - LAMP
    c = clay.on(q, n, 12.) * 1.1
    wire = (q[:, 1] > 1.4) & (np.hypot(q[:, 0], q[:, 2]) > .9) & (np.abs(q[:, 2]) < 1.2) | (q[:, 1] > 3.4)
    c = np.where(wire[:, None], iron.at(q[:, 0] / 5, q[:, 1] / 5) * .8, c)
    soot = step(3.4, 6.2, q[:, 2])
    c = mix(c, c * .22, soot)
    return c * (.35 + .65 * np.clip(ao, 0, 1))[:, None]


sheet = np.ones((S, S, 3)) * .2


def solid(name, parts, at, size, paint, f, reach):
    k, V, N, T = 0, [], [], []
    for v, n, t in parts:
        q = v[t]
        flip = np.einsum('ij,ij->i', np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]), n[t].sum(1)) < 0
        V.append(v), N.append(n), T.append(np.where(flip[:, None], t[:, ::-1], t) + k)
        k += len(v)
    v, n, t = np.concatenate(V), np.concatenate(N), np.concatenate(T)
    ao = occlusion(f, v, n, reach)
    m, t, uv = unwrap(v, t, 2, size)
    v, n, ao = v[m], n[m], ao[m]
    sheet[at[1]:at[1] + size, at[0]:at[0] + size] = bake((size, size), uv, t, dict(p=v, n=n, ao=ao), paint)[..., :3]
    print(name, len(t), 'triangles', v.min(0).round(1), v.max(0).round(1), 'uv', uv.max(0).round(2))
    return v, n, (uv * size + at) / S, t


def shape(f, lo, hi, cell, tris):
    v, t = mesh(f, lo, hi, cell, tris)
    return v, normals_of(f, v, .06), t


every = lambda p: np.min([block(p)] + [box(p, c, h, 0.) for c, h in BOARDS], 0)
a = solid('Block', [trunk()] + LEGS + [crate(c, np.array(h)) for c, h in BOARDS] + [tube(CROOK, .6)] + RACK, (0, 0), 448, paint_block, every, 6.)
b = solid('Lamp', [shape(lamp, LAMP - [6, 4, 6], LAMP + [6, 11, 9], .18, 380)], (448, 448), 64, paint_lamp, lamp, 1.5)
glb.add('Block', np.concatenate([a[0], b[0]]) * .01, np.concatenate([a[1], b[1]]), np.concatenate([a[2], b[2]]), np.concatenate([a[3], b[3] + len(a[0])]), mat)
glb.save(os.path.join(OUT, 'block.glb'))
picture(os.path.join(OUT, 'block.png'), sheet)
