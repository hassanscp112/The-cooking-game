"""Everything for kebab on the manqal: shapes and pictures.   python tools/art/kebab.py SCANS game/kebab [name ...]
Shapes are distance functions in centimetres (see sdfkit.py), painted from CC0 scans onto one shared picture, kebab.png.
grains.png is minced meat, tiled: how high a strand lies, which strand it is, and specks for onion and herbs; kebab/mince.gdshaderinc colours it by
what is in the mix, so the same picture shows lean meat, fat meat or meat full of parsley."""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scans import Scan  # noqa: E402
from sdfkit import *  # noqa: E402,F403

SCANS, OUT = sys.argv[1:3]
ONLY = sys.argv[3:]
os.makedirs(OUT, exist_ok=True)
scan = lambda n, *a, **k: Scan(os.path.join(SCANS, n), *a, **k)
N1, N2 = Noise(12), Noise(77)
SHEET = 512
sheet = np.ones((SHEET, SHEET, 3)) * .2
glb = Glb()
mat = glb.material('Kebab')


def shade(c, ao, low=.30):
    return c * (low + (1 - low) * np.clip(ao, 0, 1))[:, None]


def worn(c, p, scale=.5, much=.35):
    """stains and wear, so that no large plain area is left"""
    w = N1.fbm(p, scale, 4)
    return c * (1 - much + 2 * much * step(.30, .70, w))[:, None]


def put(name, v, n, t, uv, m, at, size, paint, reach=1., ao=None, f=None):
    """paints a mesh into its rectangle of the sheet and saves it"""
    x, y = at
    w, h = size
    o = ao if ao is not None else occlusion(f, v, n, reach) if f else np.ones(len(v))
    v, n, o = v[m], n[m], o[m]
    img = bake((w, h), uv, t, dict(p=v, n=n, ao=o), paint)
    sheet[y:y + h, x:x + w] = img[..., :3]
    glb.add(name, v * .01, n, (uv * [w, h] + [x, y]) / SHEET, t, mat)
    print(f'{name:16s} {len(t):5d} triangles', (v.min(0)).round(1), (v.max(0)).round(1))


def solid(name, f, lo, hi, cell, tris, at, size, paint, reach=2., eps=.05):
    v, t = mesh(f, lo, hi, cell, tris)
    n = normals_of(f, v, eps)
    m, t, uv = unwrap(v, t, 2, max(size))
    if size[0] != size[1]:
        uv = uv * [max(size) / size[0], max(size) / size[1]]
        assert uv.max() <= 1.001, (name, 'does not fit', uv.max(0))
    put(name, v, n, t, uv, m, at, size, paint, reach, f=f)


# ------------------------------------------------------------ the skewer, the wide flat Iraqi sheesh: one long strip of iron with a point like a
# sword's, and its other end rolled into an eye. Zero is where the meat's side ends and the hand's begins, the tip looks to -Z
IRON = dict(wide=1.25, thick=.17)                  # half width, half thickness
forged, dark_wood, light_wood = scan('iron_worn-dark', .5, .42, (1.0, .96, .92)), scan('wood_oiled-dark', .95, 1.5), scan('wood_oiled-worn-table', .9, 1.35)
rusty, ashy, straw = scan('iron_rust-smooth', .7, .55), scan('ash_fire-pit', .4, .8), scan('reed_thatch', .7, 1.0)
bark = scan('bark_dark-rough', .8, .95)


def skewer():
    W, H = IRON['wide'], IRON['thick']
    path = [(0, 1.20 - .02, .08, .55)]                                                    # y, z, how far the strip has turned, its half width
    eye, turns = .62, 1.62 * math.pi
    for k in range(9, -1, -1):                                                           # the eye: the strip rolled up over itself
        a = turns * k / 9
        path.append((eye - eye * math.cos(a), 11.6 + eye * math.sin(a), a, W * .80))
    path = path[1:]
    path += [(0, z, 0, w) for z, w in ((8.0, W * .82), (3.0, W * .88), (0.6, W), (-14, W), (-28, W), (-41.2, W), (-43.4, W * .80), (-45.2, W * .44), (-46.2, W * .06))]
    V, U, N = [], [], []
    ring = [(-1, 0), (-.80, 1), (.80, 1), (1, 0), (.80, -1), (-.80, -1)]
    long = 0.
    T, sharp = [], []
    for i, (y, z, a, w) in enumerate(path):
        if i:
            long += math.hypot(y - path[i - 1][0], z - path[i - 1][1])
        h = H * (.45 if i >= len(path) - 2 else 1)
        up = np.array([0, math.cos(a), -math.sin(a)])
        for e in range(6):                                                               # every face has corners of its own, so its edges stay sharp
            for q in (e, (e + 1) % 6):
                x, t = ring[q]
                V.append(np.array([x * w, y, z]) + up * t * h)
                f = np.array([ring[e][0] + ring[(e + 1) % 6][0], 0, 0]) * .5
                f = f * (0 if abs(ring[e][1] + ring[(e + 1) % 6][1]) > 1.5 else 1)
                N.append(f + up * (ring[e][1] + ring[(e + 1) % 6][1]) * .5)
                U.append((long, (e if q == e else e + 1) / 6))
    n = 12
    for i in range(len(path) - 1):
        for e in range(6):
            a, b = i * n + e * 2, i * n + e * 2 + 1
            T += [(a, b, a + n), (b, b + n, a + n)]
    for i in (0, len(path) - 1):                                                         # its two ends
        c = [i * n + e * 2 for e in range(6)]
        T += [(c[0], c[k], c[k + 1]) for k in range(1, 5)]
    V, T, N, U = np.array(V, float), np.array(T), np.array(N, float), np.array(U, float)
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-6)
    fn = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    want = N[T].sum(1)
    want[-8:-4], want[-4:] = [0, 0, 1], [0, 0, -1]
    T = np.where((np.einsum('ij,ij->i', fn, want) < 0)[:, None], T[:, ::-1], T)
    U[:, 0] = .01 + .98 * U[:, 0] / long
    U[:, 1] = .02 + .96 * U[:, 1]

    def paint(at):
        p, face = at['p'], at['uv'][:, 1] * 6
        c = forged.at(p[:, 0] / 9 + p[:, 1] / 5 + face.astype(int) * .37, p[:, 2] / 14)
        c = c * (1.15 + .8 * N2.fbm(p * [1.6, 1, .25], .9, 3))[:, None] * 1.25             # rubbed along its length, a thousand times
        c = c / np.maximum(c.mean(1, keepdims=True), .01) * (.42 * c.mean(1) + .16)[:, None]
        edge = np.maximum(step(.78, .96, np.abs(p[:, 0]) / W), step(-41, -44, p[:, 2]))
        c = mix(c, np.full_like(c, .40) * [1.02, 1.0, .95], edge * .45)
        burnt = step(1.5, -3, p[:, 2]) * step(-43.5, -39, p[:, 2])                         # where the meat and the fire are, it is brown and black
        c = mix(c, c * hexc('#7a4a30') * 1.2, burnt * step(.36, .66, N1.fbm(p, .7, 3)) * .8)
        c = mix(c, c * .45, step(.55, .72, N2.fbm(p + 9, .55, 3)) * .5)
        return np.clip(c, 0, 1)
    return V, N, T, U, paint


def make_skewer():
    v, n, t, uv, paint = skewer()
    sheet[0:24, 0:256] = bake((256, 24), uv, t, dict(p=v, n=n, uv=uv), paint)
    glb.add('Skewer', v * .01, n, uv * [256, 24] / SHEET, t, mat)
    print('Skewer', len(t), 'triangles', v.min(0).round(1), v.max(0).round(1))


# ------------------------------------------------------------ the wide wooden bowl the meat is worked in, and the little one with water
def bowl(R, H, wall, foot):
    def f(p):
        a = np.arctan2(p[..., 2], p[..., 0])
        r = np.hypot(p[..., 0], p[..., 2]) * (1 + .012 * np.sin(a * 2 + 1) + .008 * np.sin(a * 5))
        y = p[..., 1] + .12 * np.sin(a * 3) * (r / R) ** 2
        # a cut ball outside, a flatter one inside
        k = (R * R + H * H) / (2 * H)
        out = np.hypot(r, y - k) - k
        inn = np.hypot(r, y - k - wall * .9) - (k - wall * .15)
        d = np.maximum(np.maximum(out, -inn), y - H)
        base = np.maximum(r - foot, np.abs(y - .6) - .6) - .1
        d = np.maximum(smin(d, base, 1.0), -inn)
        return smax(d, y - H + .1, .35)
    return f


def paint_bowl(R, H, wood, wet=False):
    def paint(at):
        p, n, ao = at['p'], at['n'], at['ao']
        a = np.arctan2(p[:, 2], p[:, 0])
        r = np.hypot(p[:, 0], p[:, 2])
        c = wood.at(p[:, 0] / 22 + .013 * p[:, 1], p[:, 2] / 22)
        rings = N2.fbm(np.stack([r * 1.6, a * .3, p[:, 1] * .8], -1), .9, 3)              # turned on a lathe
        c = c * (.72 + .55 * rings)[:, None]
        c = worn(c, p, .22, .30)
        rim = step(H - 1.1, H - .3, p[:, 1])
        c = mix(c, c * 1.45, rim * .6)
        crack = step(.05, .0, np.abs(a - 1.9 + .05 * np.sin(p[:, 1] * 2.4))) * step(R * .55, R * .8, r)
        c = c * (1 - .7 * crack)[:, None]
        inside = step(0, .3, -(n[:, 0] * p[:, 0] + n[:, 2] * p[:, 2]) / np.maximum(r, .1) + .2 * n[:, 1])
        c = mix(c, c * hexc('#a07058'), inside * .35)                                    # years of meat and hands
        return shade(c, ao, .32)
    return paint


# ------------------------------------------------------------ a small bowl of beaten copper, heaped with sumac: dark red and dry as dust
def sumac_heap(p):
    a, r = np.arctan2(p[..., 2], p[..., 0]), np.hypot(p[..., 0], p[..., 2])
    high = 2.75 + 1.55 * (1 - np.clip(r / 4.4, 0, 1) ** 1.6) + .16 * np.sin(p[..., 0] * 2.3 + 1) * np.sin(p[..., 2] * 1.9 + a)
    high = high - 1.25 * np.exp(-((p[..., 0] - 1.3) ** 2 + (p[..., 2] + 1.5) ** 2) / 1.7)                   # somebody took a pinch
    k = (5.1 ** 2 + 3.7 ** 2) / 7.4                                                    # it fills the inside of bowl(5.1, 3.7, .55, ..)
    return np.maximum((p[..., 1] - high) * .8, np.hypot(r, p[..., 1] - k - .50) - k)


def sumac_bowl():
    b = bowl(5.1, 3.7, .55, 2.5)
    copper, meal = scan('copper_pot-beaten', 1.0, 1.0), scan('food_flour-close', .0, 1.0)

    def f(p):
        return np.minimum(b(p), sumac_heap(p))

    def paint(at):
        p, n, ao = at['p'], at['n'], at['ao']
        a, r = np.arctan2(p[:, 2], p[:, 0]), np.hypot(p[:, 0], p[:, 2])
        c = copper.at(a / 6.28 * 2.0, p[:, 1] / 7 + r / 9)
        c = c / np.maximum(c.mean(0), .01) * hexc('#7a3414')
        dents = N1.fbm(p, 1.1, 2)
        c = c * (.62 + .75 * dents)[:, None]
        c = mix(c, c * hexc('#5c6a50') * 1.5, step(.56, .72, N2.fbm(p + 4, .5, 3)) * .5)                          # it has gone dull and a little green
        c = mix(c, np.tile(hexc('#d89a62'), (len(c), 1)), step(3.3, 3.62, p[:, 1]) * .55)                          # the rim is rubbed bright
        g = meal.at(p[:, 0] / 9, p[:, 2] / 9).mean(1)
        g = (g - g.mean()) / max(g.std(), 1e-3)
        fine = N2.fbm(p, 3.2, 2) - .5
        red = mix(np.tile(hexc('#2c0c10'), (len(c), 1)), hexc('#5f1f20'), step(-1.3, 1.6, g + fine * 3.0))
        red = mix(red, red * .45, step(.60, .70, N1.fbm(p + 7, 2.6, 2)) * .7)                                      # bits of dark skin
        red = mix(red, np.tile(hexc('#7a3a34'), (len(c), 1)), step(.64, .72, N2.fbm(p + 21, 3.0, 2)) * .5)
        heap = (sumac_heap(p) < b(p) - .02) & (r < 4.75)
        return np.where(heap[:, None], shade(red, ao, .55), shade(c, ao, .32))
    solid('Sumac_Bowl', f, (-6, -.4, -6), (6, 5, 6), .20, 420, (100, 154), (100, 100), paint, 2.)


# ------------------------------------------------------------ the manqal: a long trough of hammered iron. -Z is the cook's side, +X the hot end
TX, TZ, TOP, LOW = 40.0, 22.8, 20.0, 4.2             # half length, half width, how high, where its floor is
PLACES = [(i - 3.5) * 9.0 for i in range(8)]         # skewers lie here
WALL = .55


def bent(p):
    """sheet iron bent by hand is never quite straight"""
    q = p.copy()
    q[..., 2] = q[..., 2] + .35 * np.sin(p[..., 0] * .11 + 1) * step(4, 18, p[..., 1])
    q[..., 0] = q[..., 0] + .3 * np.sin(p[..., 2] * .13) * step(4, 18, p[..., 1])
    return q


def trough(p):
    q = bent(p)
    x, y, z = q[..., 0], q[..., 1], q[..., 2]
    t = np.clip((y - LOW) / (TOP - LOW), 0, 1)
    hx, hz = TX - 1.8 * (1 - t), TZ - 2.4 * (1 - t)                                      # narrower at the bottom
    r = 2.0
    ax, az = np.abs(x) - hx + r, np.abs(z) - hz + r
    side = np.hypot(np.maximum(ax, 0), np.maximum(az, 0)) + np.minimum(np.maximum(ax, az), 0) - r     # distance to the outside, seen from above
    walls = np.maximum(np.abs(side + WALL) - WALL, np.maximum(LOW - y, y - TOP))
    floor_ = np.maximum(side, np.abs(y - LOW - .5) - .5)
    d = np.minimum(walls, floor_)
    rim = np.hypot(np.maximum(np.abs(side + WALL * .8) - .55, 0), y - TOP + .55) - .55                # its edge is rolled over
    d = np.minimum(d, rim)
    # two bands of iron round it, and one on each corner
    band = np.maximum(np.abs(side - .12) - .30, np.abs(np.abs(x) - 24) - 1.5)
    band = np.maximum(band, np.maximum(LOW - .2 - y, y - TOP + 1.3)) - .06
    foot_ = np.maximum(np.abs(y - LOW + .1) - .32, np.maximum(np.abs(np.abs(x) - 24) - 1.5, np.abs(z) - hz)) - .05
    d = np.minimum(d, np.minimum(band, foot_))
    corner = np.maximum(np.abs(side - .10) - .28, np.maximum(3.2 - (np.abs(x) - hx + np.abs(z) - hz + 7.0), np.maximum(LOW + .4 - y, y - TOP + 1.3)))
    d = np.minimum(d, corner - .05)
    # legs: straps that run on down from the bands and turn outward at the ground
    lx, lz = np.abs(np.abs(x) - 31), np.abs(z)
    leg = np.maximum(lx - 1.3, np.abs(lz - (hz - .3 + .9 * step(3.2, .2, y))) - .38)
    leg = np.maximum(leg, np.maximum(y - 6.5, -y)) - .08
    toe = np.maximum(lx - 1.3, np.maximum(np.abs(lz - hz - 1.2) - 1.5, np.abs(y - .42) - .30)) - .08
    d = np.minimum(d, smin(leg, toe, .5))
    # a handle at each end
    hy, hw = 14.6, 6.2
    ex = np.abs(x) - (TX - .6)
    bar = np.hypot(ex - 3.4, y - hy) - .62
    bar = np.maximum(bar, np.abs(z) - hw)
    arms = np.maximum(np.hypot(np.abs(z) - hw, y - hy) - .62, np.abs(ex - 1.6) - 1.9)
    plate = np.maximum(np.maximum(np.abs(ex + .1) - .35, np.abs(np.abs(z) - hw) - 1.5), np.abs(y - hy) - 1.7) - .05
    d = np.minimum(d, np.minimum(smin(bar, arms, .8), plate))
    # rivets
    for rx, ry in [(24, 7.2), (24, 16.6)]:
        d = np.minimum(d, np.sqrt((np.abs(x) - rx) ** 2 + (y - ry) ** 2 + (np.abs(z) - hz - .35) ** 2) - .62)
    # air holes low down in both long sides, round and all alike
    hole = np.hypot((x + 3.0) % 6.0 - 3.0, y - 7.6) - .95
    hole = np.where((np.abs(x) < 21) | ((np.abs(x) > 27) & (np.abs(x) < 29)), hole, 9.)
    d = np.maximum(d, -np.maximum(hole, 12 - np.abs(z)))
    # where the skewers lie: deep notches on the far side, shallow ones on yours
    near = np.min([np.abs(x - c) for c in PLACES], 0)
    notch = np.maximum(near - 1.55 - .25 * np.clip(y - TOP + 1.3, 0, 2), TOP - 1.25 - y)
    d = np.maximum(d, -np.where(z > 0, notch, np.maximum(near - 1.65, TOP - .62 - y)))
    return d


def paint_trough(at):
    p, n, ao = at['p'], at['n'], at['ao']
    a = np.abs(n[:, 2]) > np.abs(n[:, 0])
    u = np.where(a, p[:, 0], p[:, 2])
    v = np.where(np.abs(n[:, 1]) > .7, p[:, 2], p[:, 1])
    c = forged.at(u / 26, v / 26)
    dents = N1.fbm(p, .42, 2)                                                            # hammered: one soft dent beside the next
    c = c * (1.05 + 1.15 * step(.25, .75, dents))[:, None]
    rust = rusty.at(u / 30, v / 30)
    c = mix(c, rust * 1.5, step(.46, .72, N2.fbm(p, .16, 4) + .16 * step(9, 4, p[:, 1])) * .75)
    inside = (np.abs(p[:, 0]) < TX - 1.3) & (np.abs(p[:, 2]) < TZ - 1.3) & (p[:, 1] > LOW)
    side = np.maximum(np.abs(p[:, 0]) - TX, np.abs(p[:, 2]) - TZ)
    c = mix(c, c * hexc('#5a4a42') * .9 + ashy.at(u / 20, v / 20) * .26, inside * .8)     # soot and ash
    rim = step(TOP - 1.3, TOP - .4, p[:, 1]) * step(-1.6, -.9, side)
    c = mix(c, c * 1.3 + .07, rim * step(.35, .6, N1.fbm(p, .8, 3)) * .7)                # rubbed bright by all the skewers
    near = np.min([np.abs(p[:, 0] - q) for q in PLACES], 0)
    c = c * (1 - .35 * step(2.9, 1.5, near) * step(TOP - 4, TOP - .5, p[:, 1]))[:, None]   # burnt fat under each of them
    return shade(c, ao, .34)


# ------------------------------------------------------------ the fan: a square of plaited palm leaf on one side of a stick, like a flag
def fan():
    """zero is where the hand holds the stick, the leaf is towards -Z, its flat sides look up and down"""
    V, U, T = [], [], []
    nx, nz = 7, 7
    for k in range(2):                                                                   # upper and under side
        base = len(V)
        for i in range(nz + 1):
            for j in range(nx + 1):
                s, t = j / nx, i / nz
                x = -.5 + 23.0 * s + .5 * math.sin(t * 5)
                z = -9.0 - 21.0 * t - 1.4 * s + .9 * math.sin(s * 4 + 1) * t
                y = 1.1 * math.sin(s * 2.6 + .4) * s + .5 * math.sin(t * 6 + 2 * s) * s
                if (i, j) == (nz, nx):
                    x, z = x - 1.6, z + 2.0                                              # a corner burnt away
                if (i, j) == (0, nx):
                    x, z = x - .6, z - .9
                V.append((x, y + (.16 if k == 0 else -.16), z))
                U.append((.02 + .96 * s, .02 + .96 * t))
        for i in range(nz):
            for j in range(nx):
                a, b, c, d = base + i * (nx + 1) + j, base + i * (nx + 1) + j + 1, base + (i + 1) * (nx + 1) + j, base + (i + 1) * (nx + 1) + j + 1
                T += [(a, b, c), (b, d, c)] if k == 0 else [(a, c, b), (b, c, d)]
    V, U, T = np.array(V, float), np.array(U), np.array(T)
    N = np.zeros_like(V)
    fn = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    if fn[0][1] < 0:                                                                     # the upper side looks up
        T = T[:, ::-1]
        fn = -fn
    for k in range(3):
        np.add.at(N, T[:, k], fn)
    N /= np.linalg.norm(N, axis=1, keepdims=True)

    def paint(at):
        u, v = at['uv'][:, 0], at['uv'][:, 1]
        n_ = 15.0
        a, b = (u + v) * n_, (u - v) * n_                                                # strips run aslant, over two and under two
        ia, ib = np.floor(a), np.floor(b)
        over = ((ia + ib) % 4 < 2)
        w = np.where(over, a - ia, b - ib)
        l = np.where(over, b, a)
        which = np.where(over, ia * 7 + 3, ib * 13 + 1)
        tone = np.modf(np.abs(np.sin(which * 12.9898) * 43758.5))[0]
        c = straw.at(l / 9, which * .13 + w * .05)
        c = c / np.maximum(c.mean(0), .01) * hexc('#a8803c')
        c = c * (.62 + .55 * tone)[:, None] * (.45 + .75 * np.sin(np.clip(w, 0, 1) * math.pi) ** .6)[:, None]
        green = (np.abs(ia % 10 - 4) < 1) & over
        c = mix(c, c * hexc('#5a8a4a') * 1.5, green * .55)                               # a few strips were dyed
        edge = np.minimum(np.minimum(u, 1 - u), np.minimum(v, 1 - v))
        c = mix(c, c * .62, step(.055, .03, edge))
        burnt = step(.34, .10, np.hypot(1 - u, 1 - v) + .10 * N1.fbm(np.stack([u, v, v * 0], -1) * 9, 1., 3)) + step(.20, .06, np.hypot(1 - u, v))
        return mix(c, np.full_like(c, .035), np.clip(burnt, 0, 1) * .92)
    return V, N, T, U, paint


def stick(p):
    z = p[..., 2]
    r = np.hypot(p[..., 0] + .12 * np.sin(z * .3), p[..., 1])
    knob = np.sqrt(p[..., 0] ** 2 + p[..., 1] ** 2 + (z - 7.6) ** 2 * .7) - 1.05
    d = np.maximum(r - .78 - .10 * np.sin(z * 1.1) * .4, np.maximum(-30.6 - z, z - 7.6)) - .05
    return smin(d, knob, .5)


def paint_stick(at):
    p, ao = at['p'], at['ao']
    c = light_wood.at(np.arctan2(p[:, 1], p[:, 0]) / 6.28, p[:, 2] / 18)
    c = worn(c, p * [1.5, 1.5, .3], .8, .3)
    tied = (np.abs((p[:, 2] + 9.5) % 6.8 - .8) < .55) & (p[:, 2] < -8.5)                  # sewn on with cord
    c = mix(c, straw.at(p[:, 0], p[:, 2] / 3) * .8, tied * .8)
    return shade(c, ao, .5)


def make_fan():
    v, n, t, uv, paint = fan()
    img = bake((112, 112), uv, t, dict(uv=uv, p=v), paint)
    sheet[24:136, 72:184] = img
    vs, ts = mesh(stick, (-2, -2, -32), (2, 2, 10), .30, 150)
    ns = normals_of(stick, vs, .05)
    ms, ts, us = unwrap(vs, ts, 1, 64)
    sheet[88:152, 0:64] = bake((64, 64), us, ts, dict(p=vs[ms], n=ns[ms], ao=occlusion(stick, vs, ns, .8)[ms]), paint_stick)
    glb.add('Fan', np.concatenate([v, vs[ms]]) * .01, np.concatenate([n, ns[ms]]),
            np.concatenate([(uv * 112 + [72, 24]) / SHEET, (us * 64 + [0, 88]) / SHEET]), np.concatenate([t, ts + len(v)]), mat)
    print('Fan', len(t) + len(ts), 'triangles')


# ------------------------------------------------------------ a stick out of the camp fire: -Z is the end that burns
def brand(p):
    z = p[..., 2]
    bend = .8 * np.sin(z * .09 + .6)
    x, y = p[..., 0] - bend + .8 * math.sin(.6), p[..., 1] - .35 * np.sin(z * .14)
    a = np.arctan2(y, x)
    r = np.hypot(x, y) + .10 * np.sin(a * 3 + z * .2) + .07 * np.sin(z * .9 + a)
    R = 1.25 + .012 * z - .75 * step(-18, -27.5, z)
    d = np.maximum(r - R, np.maximum(-27 - z, z - 20.5)) - .08
    # a twig that broke off
    return smin(d, cone(p, (.4, .4, 6.5), (1.9, 1.5, 8.6), .55, .42), .6)


def paint_brand(at):
    p, n, ao = at['p'], at['n'], at['ao']
    a = np.arctan2(p[:, 1], p[:, 0])
    c = bark.at(a / 6.28 * 1.0, p[:, 2] / 13)
    c = mix(c, light_wood.at(p[:, 0] / 5, p[:, 1] / 5) * 1.3, step(20.1, 20.4, p[:, 2]))
    coal = step(-6, -15, p[:, 2] + 6 * (N1.fbm(p, .35, 3) - .5))
    char_ = ashy.at(a / 3, p[:, 2] / 6) * .16
    c = mix(c, char_, coal)
    glows = coal * step(-17, -23, p[:, 2]) * step(.50, .62, N2.fbm(p, 1.0, 3))
    c = mix(c, np.tile(np.array([1., .36, .05]), (len(c), 1)), glows)
    return shade(c, np.maximum(ao, glows), .4)


# ------------------------------------------------------------ the pail the charcoal comes in: a deep basket of palm leaf
def basket(R, H):
    def f(p):
        a = np.arctan2(p[..., 2], p[..., 0])
        y = p[..., 1] + .35 * np.sin(a * 2 + .6) * np.clip(p[..., 1] / H, 0, 1)
        t = np.clip(y / H, 0, 1)
        wide = R * (.74 + .26 * np.sin(np.clip(t, 0, 1) * 1.5) ** .8)
        r = np.hypot(p[..., 0], p[..., 2]) * (1 + .02 * np.sin(a * 2)) + .10 * np.cos(y * 2 * math.pi / 1.5)     # coil upon coil
        d = np.maximum(np.maximum(r - wide, y - H), -y)
        d = np.maximum(d, -np.maximum(r - wide + .95, 1.0 - y))
        rim = np.hypot(r - wide + .4, y - H) - .72
        return smin(d, rim, .3) - .05
    return f


def paint_basket(R, H):
    def paint(at):
        p, n, ao = at['p'], at['n'], at['ao']
        a = np.arctan2(p[:, 2], p[:, 0])
        row = np.floor(p[:, 1] / 1.5)
        w = p[:, 1] / 1.5 - row
        k = a / 6.2832 * 30 + .5 * (row % 2) + w * .5
        stitch = k - np.floor(k)
        tone = np.modf(np.abs(np.sin(np.floor(k) * 7.1 + row * 31.7) * 43758.5))[0]
        c = straw.at(a / 6.28 * 4, p[:, 1] / 9)
        c = c / np.maximum(c.mean(0), .01) * hexc('#8f6a36')
        c = c * (.60 + .5 * tone)[:, None] * (.5 + .6 * np.sin(np.clip(stitch, 0, 1) * math.pi) ** .7)[:, None] * (.6 + .5 * np.sin(np.clip(w, 0, 1) * math.pi))[:, None]
        inside = step(0, .3, -(n[:, 0] * p[:, 0] + n[:, 2] * p[:, 2]) / np.maximum(np.hypot(p[:, 0], p[:, 2]), .1) + .3 * n[:, 1])
        c = mix(c, c * .22, inside * .85)                                                # black from the charcoal
        c = mix(c, c * .35, step(.52, .78, N1.fbm(p, .3, 4)) * .6)
        return shade(c, ao, .35)
    return paint


# ------------------------------------------------------------ minced meat
def grains(S=128, seed=5):
    """Soft strands of meat that lie over each other, and what is chopped into it; all of it repeats. r: how high the strand lies here, g: which strand
    (0..1), b: the number of a white bit (0: none), a: the number of a green bit (1: none). The more there is of something, the more numbers show"""
    r = np.random.default_rng(seed)
    high = np.zeros((S, S))
    who = np.zeros((S, S))

    def dab(x, y, rad, put):
        n = int(rad) + 2
        for dy in range(-n, n + 1):
            for dx in range(-n, n + 1):
                put(int(math.floor(x)) + dx, int(math.floor(y)) + dy)

    for i in range(1150):
        x, y, a = r.random() * S, r.random() * S, r.random() * 2 * math.pi
        bend, n, rad, lift, num = r.normal(0, .16), int(r.integers(5, 15)), r.uniform(1.9, 3.1), r.random() * .52, r.random()
        for k in range(n):
            x, y, a = x + math.cos(a) * 1.1, y + math.sin(a) * 1.1, a + bend
            fat = rad * (1 - .45 * abs(2 * k / (n - 1) - 1) ** 3)

            def put(px, py):
                d = math.hypot(px + .5 - x, py + .5 - y) / fat
                if d < 1:
                    h = lift + .48 * math.sqrt(1 - d * d)
                    if h > high[py % S, px % S]:
                        high[py % S, px % S], who[py % S, px % S] = h, num
            dab(x, y, fat, put)
    white, green = np.zeros((S, S)), np.ones((S, S))
    for i in range(300):                                                                 # tail fat and onion: little blunt cubes, no two alike
        x, y, num, a, w, h = r.random() * S, r.random() * S, (i + .5) / 300, r.random() * math.pi, r.uniform(1.3, 3.0), r.uniform(1.1, 2.1)

        def put(px, py):
            u, v = px + .5 - x, py + .5 - y
            u, v = u * math.cos(a) + v * math.sin(a), -u * math.sin(a) + v * math.cos(a)
            if abs(u / w) ** 3 + abs(v / h) ** 3 < 1:
                white[py % S, px % S] = max(num, .004)
        dab(x, y, 3.2, put)
    for i in range(280):                                                                 # parsley: flakes and bits of stalk
        x, y, num, a = r.random() * S, r.random() * S, (i + .5) / 300, r.random() * math.pi
        w, h, curl = (r.uniform(1.2, 2.3), r.uniform(.8, 1.4), 0) if r.random() < .75 else (r.uniform(2.4, 3.4), .62, r.uniform(-.12, .12))

        def put(px, py):
            u, v = px + .5 - x, py + .5 - y
            u, v = u * math.cos(a) + v * math.sin(a), -u * math.sin(a) + v * math.cos(a)
            if (u / w) ** 2 + ((v - curl * u * u) / h) ** 2 < 1:
                green[py % S, px % S] = num
        dab(x, y, 3.6, put)
    return np.stack([high / high.max(), who, white, np.maximum(green, .004)], -1)


if __name__ == '__main__':
    g = grains()
    picture(os.path.join(OUT, 'grains.png'), g)
    r = g[:, :, 0]                                                                       # for the light, softer. A file of its own: a phone can't look at one picture sharply and softly at once
    picture(os.path.join(OUT, 'relief.png'), sum(np.roll(r, (y, x), (0, 1)) * (.36, .13, .03)[abs(x) + abs(y)] for x in (-1, 0, 1) for y in (-1, 0, 1)))
    make_skewer()
    f = bowl(15.5, 8.2, 1.3, 7.0)
    solid('Basin', f, (-17, -.4, -17), (17, 9, 17), .42, 900, (0, 256), (256, 256), paint_bowl(15.5, 8.2, light_wood), 5.)
    make_fan()
    solid('Brand', brand, (-3.5, -3, -29), (4, 3.4, 22), .26, 260, (0, 160), (96, 96), paint_brand, 1.5)
    solid('Manqal', trough, (-46, -.5, -27), (46, 21.5, 27), .36, 2300, (256, 256), (256, 256), paint_trough, 6.)
    solid('Coal_Basket', basket(10.5, 12.0), (-13, -.8, -13), (13, 13.6, 13), .34, 620, (320, 0), (192, 192), paint_basket(10.5, 12.0), 5.)
    solid('Water_Bowl', bowl(8.2, 5.4, .9, 3.6), (-9.5, -.4, -9.5), (9.5, 6.2, 9.5), .26, 420, (184, 24), (128, 128), paint_bowl(8.2, 5.4, dark_wood), 3.)
    sumac_bowl()
    glb.save(os.path.join(OUT, 'kebab.glb'))
    picture(os.path.join(OUT, 'kebab.png'), sheet)
