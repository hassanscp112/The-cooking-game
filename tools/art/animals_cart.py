"""The hand cart with the whole raw animals: a flat bed on two slices of a trunk, straw on it, two shafts to pull it by.
   python3 tools/art/animals_cart.py SCANS game/animals
Metres, Y up, zero on the ground in the middle of the bed, which runs along X; the shafts reach out at -X, one stands at +Z.
The numbers of its top stand in game/animals/cart.gd, too. Tiles as in game/look/scan.gdshader: wood, straw, a cut trunk.
The wheels are whole slices: spokes would be crosses. So would be a rail that runs across the shafts, there is none."""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scans import read  # noqa: E402
from sdfkit import Glb, hexc, picture  # noqa: E402
from solids import *

SCANS, OUT = sys.argv[1:3]
TOP, LONG, DEEP = .46, .80, .46                                # of the boards: how high, and half of the bed
STRAW = .045
g = np.random.default_rng(8)

# the straw: grey thatch, made warm again. A small tile, its dots as large as those of the wood beside it
q = read(os.path.join(SCANS, 'reed_thatch'), (.05, .30, .45, .70), 256)
l = q @ [.3, .59, .11]
l = np.clip((l - np.percentile(l, 2)) / (np.percentile(l, 98) - np.percentile(l, 2)), 0, 1)[..., None]
picture(os.path.join(OUT, 'straw.png'), hexc('#3a2a14') * (1 - l) ** 1.5 + hexc('#c9a860') * l ** 1.1)

p = Part()


def block(lo, hi, shade, turn=0.):
    """a sawn piece of wood, a little crooked"""
    T, W, C = [], [], []
    lo, hi = V(*lo), V(*hi)
    mid = (lo + hi) / 2
    c, s_ = math.cos(turn), math.sin(turn)
    at = g.uniform(0, 1, 2)
    for ax in range(3):
        a, b = (ax + 1) % 3, (ax + 2) % 3
        for s in (0, 1):
            q = []
            for i, j in ((0, 0), (1, 0), (1, 1), (0, 1)):
                v = V(0, 0, 0)
                v[ax], v[a], v[b] = (lo, hi)[s][ax], (lo, hi)[i][a], (lo, hi)[j][b]
                q.append(v)
            q = q if s else q[::-1]
            for t in ((0, 1, 2), (0, 2, 3)):
                t = np.array([q[k] for k in t])
                long = int(np.argmax(hi - lo))                 # the grain runs along the piece
                other = [k for k in range(3) if k != ax and k != long]
                W.append(np.stack([t[:, other[0]] / TILE * 1.5 + at[0], t[:, long if long != ax else other[-1]] / TILE * 1.5 + at[1]], -1))
                r = t - mid
                T.append(mid + np.stack([r[:, 0] * c + r[:, 2] * s_, r[:, 1], -r[:, 0] * s_ + r[:, 2] * c], -1))
                C.append(np.ones((3, 4)) * [shade * (.9, 1.12, .8)[ax] * (1 if s or ax != 1 else .45), 0, 0, .9])
    p.flat(T, W, np.array(C))


# the bed: five boards along it, not all of the same length, and two bearers below
w = 2 * DEEP / 5
for i in range(5):
    z = -DEEP + i * w
    a, b = g.uniform(-.018, .012, 2)
    block((-LONG + a, TOP - .032, z + .004), (LONG + b, TOP + g.uniform(-.003, .003), z + w - .004), g.uniform(.80, 1.02))
for x in (-.52, .52):
    block((x - .035, TOP - .085, -DEEP + .03), (x + .035, TOP - .032, DEEP - .03), .55)
# low boards round it: the straw stays in. The one in front is lower
for z, h in ((-DEEP - .012, .115), (DEEP + .012, .050)):
    block((-LONG - .01, TOP - .055, z - .012), (LONG + .01, TOP + h, z + .012), .92)
for x in (-LONG - .012, LONG + .012):
    block((x - .012, TOP - .05, -DEEP + .002), (x + .012, TOP + .075, DEEP - .002), .86)
# the axle and its two wheels, slices of a trunk with their bark
R = .285
for s in (-1, 1):
    z0, z1 = s * (DEEP + .040), s * (DEEP + .105)
    an = np.linspace(0, 2 * math.pi, 17)
    wob = 1 + .022 * np.sin(an * 2 + s) + .014 * np.sin(an * 5 + 1)
    ring = lambda z, k: np.stack([.06 + np.cos(an) * R * wob * k, R + np.sin(an) * R * wob * k, np.full(17, z)], -1)
    rows = np.stack([ring(z0, .97), ring(z0 * .7 + z1 * .3, 1.), ring(z0 * .3 + z1 * .7, 1.), ring(z1, .97)])
    U = np.stack([np.broadcast_to(np.arange(4)[:, None] * .02, (4, 17)), np.broadcast_to(an / (2 * math.pi) * 2 * math.pi * R / TILE * 1.5, (4, 17))], -1)
    p.grid(rows, U, np.ones((4, 17, 4)) * [.5, 0, 0, .8], closed=False, soft=False, flip=s < 0)
    for z, face in ((z1, s), (z0, -s)):
        r, c, T, W = ring(z, .97), V(.06, R, z + face * .004), [], []
        for j in range(16):
            t = np.array([c, r[j], r[j + 1]])
            if np.cross(t[1] - t[0], t[2] - t[0])[2] * face < 0:
                t = t[::-1]
            T.append(t)
            W.append(np.stack([.5 + (t[:, 0] - .06) / R * .47, .5 + (t[:, 1] - R) / R * .47], -1))
        p.flat(T, W, np.ones((16, 3, 4)) * [.95 if face == s else .45, 0, 1., .85])
    P, U = rods([V(.06, R, z1 - s * .01), V(.06, R, z1 + s * .035)], .034, 7, TILE, rough=.04, seed=3 + s)
    p.grid(P, U, np.ones(P.shape[:2] + (4,)) * [.7, 0, 0, .8], soft=False, flip=True)
    ends(p, P[-1], V(0, 0, s), [.8, 0, 0, .8])
P, U = rods([V(.06, R, -DEEP - .05), V(.06, R, DEEP + .05)], .036, 7, TILE, rough=.05, seed=2)
p.grid(P, U, np.ones(P.shape[:2] + (4,)) * [.45, 0, 0, .7], soft=False, flip=True)
for z in (-.36, .36):
    block((.0, R + .02, z - .04), (.12, TOP - .03, z + .04), .5)
# the shafts, and two legs that keep the bed level while nobody pulls
for s in (-1, 1):
    z = s * .33
    path = [V(-.30, TOP - .062, z), V(-.80, TOP - .066, z), V(-1.10, TOP - .09, z + s * .012), V(-1.34, TOP - .075, z + s * .004)]
    P, U = rods(path, lambda i, _: (.030, .029, .025, .021)[i], 7, TILE, rough=.06, seed=11 + s, around=.14)
    p.grid(P, U, np.ones(P.shape[:2] + (4,)) * [.82, 0, 0, .9], soft=False, flip=True)
    ends(p, P[-1], V(-1, 0, 0), [.9, 0, 0, .9])
    a, b = V(-.66, TOP - .04, z), V(-.70, -.03, z + s * .03)
    P, U = rods([a, (a + b) / 2 + [.008, 0, .006 * s], b], lambda i, _: (.032, .030, .028)[i], 7, TILE, rough=.06, seed=21 + s, around=.14)
    p.grid(P, U, np.ones(P.shape[:2] + (4,)) * [.6, 0, 0, .8], soft=False, flip=True)
# the straw, thrown on: hollow where they lie, thick at the edges, hanging over in front
nx, nz = 23, 13
X, Z = np.meshgrid(np.linspace(-LONG + .015, LONG - .015, nx), np.linspace(-DEEP + .012, DEEP + .055, nz), indexing='ij')
bump = lambda a, b, c: np.sin(X * a + b) * np.sin(Z * a * 1.3 + c)
Y = TOP + STRAW + .012 * bump(9, 1, 2) + .010 * bump(17, 3, 1) + g.uniform(-.006, .006, X.shape)
Y += .028 * smooth(.62, .8, np.abs(X)) + .030 * smooth(-.32, -.46, Z)
Y -= .110 * smooth(DEEP - .01, DEEP + .055, Z) ** 1.5 * (1 + .5 * np.sin(X * 11)) 
Z = Z + .018 * np.sin(X * 23) * smooth(DEEP - .02, DEEP + .055, Z)
P = np.stack([X + .012 * np.sin(Z * 19), Y, Z], -1)
U = np.stack([(X + .05 * np.sin(Z * 9 + X * 4)) * 1.5, (Z * .55 + .06 * np.sin(X * 7 + 1)) * 1.5], -1)
sh = .86 + .16 * bump(13, 0, 4) + g.uniform(-.10, .10, X.shape)
p.grid(P, U, np.stack([sh, np.ones_like(sh), 0 * sh, .9 + 0 * sh], -1), closed=False, soft=False, flip=False)
# and single stalks that stick out of it. None may lie across another: two of them would be a cross
T, W, C, lies = [], [], [], []


def across(a, b, c, d):
    """do these two cross, seen from this side?"""
    k = lambda p, q, r: (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0])
    m = .30                                                    # and nearly crossing counts as well
    a, b = a - (b - a) * m, b + (b - a) * m
    c, d = c - (d - c) * m, d + (d - c) * m
    return k(a, b, c) * k(a, b, d) < 0 and k(c, d, a) * k(c, d, b) < 0


tries = 0
while len(lies) < 210 and tries < 9000:
    tries += 1
    e = g.random()
    front = e > .72
    x, z = g.uniform(-LONG, LONG - .1), DEEP + g.uniform(-.02, .05) if front else g.uniform(-DEEP + .02, DEEP - .06)
    a = g.normal(1.57, .5) if front else g.normal(.35, .55) + .8 * math.sin(x * 4 + z * 3)
    d = V(math.cos(a), -g.uniform(.5, 1.4) if front else g.uniform(-.02, .16), abs(math.sin(a)) if front else math.sin(a))
    d = d / np.linalg.norm(d) * g.uniform(.06, .15)
    a = V(x, TOP + STRAW - .025 if front else TOP + STRAW + .010, z)
    b = a + d
    if abs(b[0]) > LONG + .01 or b[2] < -DEEP + .01 or any(across(a[[0, 2]], b[[0, 2]], c[[0, 2]], e_[[0, 2]]) or (front and across(a[[0, 1]], b[[0, 1]], c[[0, 1]], e_[[0, 1]])) for c, e_ in lies):
        continue
    lies.append((a, b))
    o = np.cross(d, [0, 1, 0])
    o = o / np.linalg.norm(o) * .0032
    up = V(0, .0045, 0)
    u = g.uniform(0, 1, 2)
    for t in ([a - o, a + up, b + up], [a - o, b + up, b - o], [a + up, a + o, b + o], [a + up, b + o, b + up]):
        t = np.array(t)
        if np.cross(t[1] - t[0], t[2] - t[0])[1] < 0:
            t = t[::-1]
        T.append(t)
        W.append(u + np.array([[0, 0], [.003, 0], [.003, .05]]))
        C.append(np.ones((3, 4)) * [g.uniform(1.0, 1.5), 1, 0, 1])
p.flat(T, W, np.array(C))
glb = Glb()
p.put(glb, 'Cart', glb.material('Cart'))
n = np.concatenate(p.n)
v = np.concatenate(p.v)
print('cart: %d triangles, the straw looks up: %.2f' % (sum(len(t) for t in p.t), n[(v[:, 1] > TOP + .03) & (np.abs(v[:, 0]) < .6) & (np.abs(v[:, 2]) < .3)][:, 1].mean()))
glb.save(os.path.join(OUT, 'cart.glb'))
