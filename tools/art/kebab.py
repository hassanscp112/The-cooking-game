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


# ------------------------------------------------------------ the skewer: zero is where the iron leaves the grip, the tip looks to -Z
IRON = dict(long=46.0, wide=.62, thick=.17)        # half width, half thickness
GRIP = 11.5
forged, dark_wood, light_wood = scan('iron_worn-dark', .5, .42, (1.0, .96, .92)), scan('wood_oiled-dark', .95, 1.5), scan('wood_oiled-worn-table', .9, 1.35)


def skewer():
    rows = [(1.2, .40, .30), (0, .42, .30), (-1.6, .40, .28), (-3.4, .60, .18)]           # a round tang goes over into the flat blade
    rows += [(-z, IRON['wide'], IRON['thick']) for z in (12, 24, 34, 41)] + [(-44.2, .42, .13), (-46.0, .06, .05)]
    V, U, T = [], [], []
    ring = [(-1, 0), (-.72, 1), (.72, 1), (1, 0), (.72, -1), (-.72, -1)]
    for i, (z, w, h) in enumerate(rows):
        for k in range(7):
            x, y = ring[k % 6]
            V.append((x * w, y * h, z))
            U.append((.01 + .98 * (1.2 - z) / 47.2, .02 + .96 * k / 6))
    for i in range(len(rows) - 1):
        for k in range(6):
            a, b, c, d = i * 7 + k, i * 7 + k + 1, i * 7 + 7 + k, i * 7 + 8 + k
            T += [(a, c, b), (b, c, d)]
    V, T = np.array(V, float), np.array(T)
    q = V[T]
    if np.einsum('ij,ij->i', q[:, 0] - [0, 0, -22], np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0])).sum() < 0:
        T = T[:, ::-1]
    N = np.array([(ring[k % 6][0] * .35, ring[k % 6][1] or .001, 0) for i in range(len(rows)) for k in range(7)], float)
    N /= np.linalg.norm(N, axis=1, keepdims=True)

    def paint(at):
        p = at['p']
        c = forged.at(p[:, 0] / 9 + p[:, 1] / 5, p[:, 2] / 14)
        c = c * (.75 + .6 * N2.fbm(p * [1, 1, .4], .8, 3))[:, None]
        burnt = step(-5, -9, p[:, 2]) * step(-44, -38, p[:, 2])                  # where the meat and the fire are, it is black and brown
        c = mix(c, c * hexc('#6a4a38') * 1.1, burnt * step(.35, .6, N1.fbm(p, .9, 3)))
        edge = step(.80, .98, np.abs(p[:, 0]) / IRON['wide'])
        return mix(c, np.full_like(c, .42), edge * .55)
    return V, N, T, np.array(U), paint


def grip(p):
    r = np.hypot(p[..., 0], p[..., 1] * 1.12)
    z = p[..., 2]
    R = 1.02 + .20 * np.sin(np.clip((z - 1.0) / 9.5, 0, 1) * math.pi) + .16 * step(9.2, 10.6, z)
    d = np.maximum(r - R, np.maximum(.25 - z, z - GRIP + .1)) - .10
    ring_ = np.maximum(np.abs(r - .95) - .28, np.abs(z - .75) - .62) - .06
    return smin(d, ring_, .15)


def paint_grip(at):
    p, n, ao = at['p'], at['n'], at['ao']
    a = np.arctan2(p[:, 1], p[:, 0])
    c = light_wood.at(a / 6.28 * 1.0, p[:, 2] / 13)
    c = worn(c, p * [1.5, 1.5, .35], .8, .35)
    c = mix(c, c * hexc('#7c5638'), step(3.0, 1.4, p[:, 2]) * .8)                  # scorched near the fire
    iron_ = forged.at(a, p[:, 2] / 6) * 1.25
    c = mix(c, iron_, step(1.46, 1.38, p[:, 2]))
    c = c * (1 - .55 * step(.16, .05, np.abs(p[:, 2] - 1.45)))[:, None]
    c = c * (1 - .4 * step(.12, .04, np.abs(p[:, 2] - 9.3)))[:, None]
    return shade(c, ao, .45)


def make_skewer():
    v, n, t, uv, paint = skewer()
    vg, tg = mesh(grip, (-1.9, -1.9, 0), (1.9, 1.9, 12), .12, 130)
    ng = normals_of(grip, vg, .05)
    mg, tg, ug = unwrap(vg, tg, 1, 64)
    img = bake((256, 24), uv, t, dict(p=v, n=n, ao=np.ones(len(v))), paint)
    sheet[0:24, 0:256] = img
    wood = bake((64, 64), ug, tg, dict(p=vg[mg], n=ng[mg], ao=occlusion(grip, vg, ng, .8)[mg]), paint_grip)
    sheet[24:88, 0:64] = wood
    u1, u2 = uv * [256, 24] / SHEET, (ug * 64 + [0, 24]) / SHEET
    glb.add('Skewer', np.concatenate([v, vg[mg]]) * .01, np.concatenate([n, ng[mg]]), np.concatenate([u1, u2]), np.concatenate([t, tg + len(v)]), mat)
    print('Skewer', len(t) + len(tg), 'triangles')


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


# ------------------------------------------------------------ minced meat
def grains(S=128, seed=5):
    """r: height of the strand here, g: which strand (0..1), b: speck number (0: none), all of it repeats"""
    r = np.random.default_rng(seed)
    high = np.zeros((S, S))
    who = np.zeros((S, S))
    Y, X = np.mgrid[:S, :S] + .5
    for i in range(760):
        x, y, a = r.random() * S, r.random() * S, r.random() * 2 * math.pi
        bend = r.normal(0, .22)
        n, rad, lift, num = r.integers(5, 13), r.uniform(1.7, 2.7), r.random() * .55, r.random()
        for k in range(n):
            x, y, a = x + math.cos(a) * 1.3, y + math.sin(a) * 1.3, a + bend
            x0, y0 = int(x), int(y)
            for dy in range(-3, 4):
                for dx in range(-3, 4):
                    px, py = x0 + dx, y0 + dy
                    d = math.hypot(px + .5 - x, py + .5 - y) / rad
                    if d < 1:
                        h = lift + .45 * math.sqrt(1 - d * d) * (1 - .35 * abs(2 * k / (n - 1) - 1) ** 3)
                        if h > high[py % S, px % S]:
                            high[py % S, px % S], who[py % S, px % S] = h, num
    speck = np.zeros((S, S))
    for i in range(330):                                                                 # chopped onion and herbs: little crooked chips
        x, y, num, a = r.random() * S, r.random() * S, r.uniform(.02, 1), r.random() * math.pi
        w, h = r.uniform(1.0, 2.4), r.uniform(.7, 1.5)
        for dy in range(-4, 5):
            for dx in range(-4, 5):
                u, v = dx * math.cos(a) + dy * math.sin(a), -dx * math.sin(a) + dy * math.cos(a)
                if abs(u) < w and abs(v) < h:
                    speck[int(y + dy) % S, int(x + dx) % S] = num
    return np.stack([high / high.max(), who, speck], -1)


if __name__ == '__main__':
    picture(os.path.join(OUT, 'grains.png'), grains())
    make_skewer()
    f = bowl(15.5, 8.2, 1.3, 7.0)
    solid('Basin', f, (-17, -.4, -17), (17, 9, 17), .42, 900, (0, 256), (256, 256), paint_bowl(15.5, 8.2, light_wood), 5.)
    glb.save(os.path.join(OUT, 'kebab.glb'))
    picture(os.path.join(OUT, 'kebab.png'), sheet)
