"""Everything for the shawarma: the look of stacked meat, the long knife, the pan that catches the shavings.   python tools/art/shawarma.py SCANS game/shawarma [name ...]
Shapes are distance functions in centimetres (see sdfkit.py), painted from CC0 scans onto one shared picture, shawarma.png.
flesh.png is the grain of the meat, tiled: r how high a fibre lies, g the fat that runs through it, b big soft folds; shawarma/flesh.gdshaderinc colours it.
The fibres come from a scan of cedar bark, whose strips lie on each other like cooked meat does."""
import math
import os
import sys

import numpy as np
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scans import Scan, read  # noqa: E402
from sdfkit import *  # noqa: E402,F403

SCANS, OUT = sys.argv[1:3]
ONLY = sys.argv[3:]
os.makedirs(OUT, exist_ok=True)
folder = lambda n: os.path.join(SCANS, n)
scan = lambda n, *a, **k: Scan(folder(n), *a, **k)
N1, N2 = Noise(23), Noise(58)
SHEET = 512
sheet = np.ones((SHEET, SHEET, 3)) * .2
lum = lambda c: c @ [.3, .59, .11]


def even(q, k):
    """without its big shades, one size of contrast everywhere"""
    q = q - ndimage.gaussian_filter(q, k, mode='wrap')
    s = np.sqrt(ndimage.gaussian_filter(q * q, k * 1.5, mode='wrap'))
    return q / np.maximum(s, 1e-4)


def small(q, S):
    k = q.shape[0] // S
    return q[:S * k, :S * k].reshape(S, k, S, k).mean((1, 3))


def rank(q):
    """the same share of dots at every height, so that a threshold is a share"""
    o = np.empty(q.size)
    o[np.argsort(q, None)] = np.linspace(0, 1, q.size)
    return o.reshape(q.shape)


def flesh(S=256):
    fibre = small(even(lum(read(folder('bark_cedar'))), 10), S)                          # its strips run up the picture: round the roll
    veins = small(even(lum(read(folder('leather_cracked'))), 40), S)
    folds = small(even(lum(read(folder('bark_pale-peeling'))), 60), S).T
    return np.stack([rank(fibre), rank(ndimage.gaussian_filter(veins, .6, mode='wrap')), rank(ndimage.gaussian_filter(folds, 1.2, mode='wrap'))], -1)


# ------------------------------------------------------------ shapes
glb = Glb()
mat = glb.material('Shawarma')
MIX = lambda a, b, t: a * (1 - t)[:, None] + b * t[:, None]


def solid(name, f, lo, hi, cell, tris, at, size, paint, reach=2., eps=.05):
    """meshes a distance function, paints it into its rectangle of the sheet and saves it"""
    v, t = mesh(f, lo, hi, cell, tris)
    onto(name, f, v, t, normals_of(f, v, eps), at, size, paint, reach)


def onto(name, f, v, t, n, at, size, paint, reach=2.):
    """the same for a mesh that is there already"""
    m, t, uv = unwrap(v, t, 2, max(size))
    uv = uv * [max(size) / size[0], max(size) / size[1]]
    assert uv.max() <= 1.001, (name, 'does not fit', uv.max(0))
    v, n = v[m], n[m]
    img = bake(size, uv, t, dict(p=v, n=n, ao=occlusion(f, v, n, reach)), paint)
    x, y = at
    sheet[y:y + size[1], x:x + size[0]] = img[..., :3]
    glb.add(name, v * .01, n, (uv * size + [x, y]) / SHEET, t, mat)
    print(f'{name:16s} {len(t):5d} triangles', v.min(0).round(1), v.max(0).round(1))


def shade(c, ao, low=.35):
    return c * (low + (1 - low) * np.clip(ao, 0, 1))[:, None]


forged, dark_wood, copper = scan('iron_worn-dark', .5, .42, (1.0, .96, .92)), scan('wood_oiled-dark', .95, 1.5), scan('copper_pot-beaten', .85, .95)
light_wood = scan('wood_oiled-worn-table', .9, 1.35)


# the long knife: a narrow blade of 32 cm for the roll and for thin raw slices, and a round grip. Its edge is down (-Y), its tip looks to -Z.
# No guard: a bar across a blade would be a cross
HEEL, TIP = -5.5, -37.5


def blade_line(z):
    """top and bottom of the blade there"""
    t = np.clip((HEEL - z) / (HEEL - TIP), 0, 1)
    low = -2.75 + .30 * t + 2.6 * np.clip((t - .72) / .28, 0, 1) ** 2.4
    top = 1.45 - .10 * t - .95 * np.clip((t - .80) / .20, 0, 1) ** 1.6
    return top, low


def long_knife(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    top, low = blade_line(z)
    thick = .19 * np.clip((y - low) / 1.9, .10, 1)
    blade = np.maximum(np.maximum(np.abs(x) - thick, np.maximum(y - top, low - y)), np.maximum(TIP - z, z - (HEEL + 2.2)))
    r = 1.35 - .10 * np.cos((z - 3.) / 7.2 * math.pi) + .14 * np.exp(-((z - 10.6) / 1.1) ** 2)
    grip = np.maximum(np.hypot(x, y * .94) - r, np.maximum(-4.2 - z, z - 11.6))
    ring = np.maximum(np.hypot(x, y) - 1.48, np.abs(z + 4.1) - .75)
    neck = cone(p, np.array([0, -.3, -6.6]), np.array([0, 0, -4.4]), .55, 1.2)
    return smin(np.minimum(np.minimum(blade, neck), grip), ring, .15) * .9


def paint_knife(at):
    p, n = at['p'], at['n']
    top, low = blade_line(p[:, 2])
    steel = forged.at(p[:, 2] / 13 + p[:, 0], p[:, 1] / 9 + .3) * 1.5
    steel = steel * (1.1 + .7 * N2.fbm(p * [1, .35, 2.2], .8, 3))[:, None]
    edge = step(.75, .15, p[:, 1] - low)                                                    # ground bright along its edge
    steel = MIX(steel, np.full_like(steel, .56) * [1.0, .98, .93], edge * .75)
    steel = MIX(steel, steel * hexc('#8a5a38') * 1.5, step(.45, .70, N1.fbm(p, .35, 3)) * .55 * (1 - edge))
    wood = dark_wood.at(p[:, 2] / 16, np.arctan2(p[:, 0], p[:, 1]) / 6.283 * .7) * 1.15
    wood = wood * (.8 + .5 * N1.fbm(p * [1, 1, .4], .7, 3))[:, None]
    ring = forged.at(p[:, 2] / 9, p[:, 0] / 9) * 1.2
    c = np.where((p[:, 2] < -4.9)[:, None], steel, np.where((p[:, 2] < -3.35)[:, None], ring, wood))
    return shade(c, at['ao'], .45)


# the pan on the front wall of the hearth: long, low, beaten copper gone dark, its rim rolled
PAN = (34.5, 9.6, 4.6)                                 # half its length, half its width, how high; the same numbers are in game/shawarma/shawarma.gd


def pan(p):
    """for the shade in its corners only"""
    L, W, H = PAN
    x, y, z = np.abs(p[..., 0]), p[..., 1], np.abs(p[..., 2])
    d = lambda g: smax(x - (L - 1.6 + .30 * y + g), z - (W - 1.6 + .30 * y + g), 2.2)
    return np.maximum(np.maximum(np.maximum(d(0.), -y), y - H), -np.maximum(d(-.38), .40 - y))


def pan_mesh():
    """beaten out of one sheet: a flat floor, leaning walls, a rolled rim. Dented a little, like everything that has been on a cart for years"""
    L, W, H = PAN
    g = np.random.default_rng(8)
    k = 4
    line = []
    for qx, qz, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for i in range(k):
            a = math.radians(a0 + 90 * i / (k - 1))
            line.append((qx, qz, math.cos(a), math.sin(a)))
    def ring(out, y, r=2.2, dent=0.):
        q = np.array([[qx * (L - 1.6 - r) + (r + out) * c, y, qz * (W - 1.6 - r) + (r + out) * s] for qx, qz, c, s in line])
        return q + g.normal(0, 1, q.shape) * [dent, dent * .7, dent]
    rings = [ring(0, 0), ring(.30 * H - .1, H - .35, dent=.10), ring(.30 * H + .45, H + .02, dent=.08), ring(.30 * H + .25, H + .50, dent=.06), ring(.30 * H - .30, H + .20, dent=.06), ring(-.40, .55)]
    v, t, n = [], [], []
    def face(ps):
        ps = np.array(ps)
        w = np.cross(ps[1] - ps[0], ps[2] - ps[0])
        o = len(v)
        v.extend(ps), n.extend([w / max(np.linalg.norm(w), 1e-9)] * len(ps))
        t.extend([[o, o + i, o + i + 1] for i in range(1, len(ps) - 1)])
    m = len(line)
    for a, b in zip(rings, rings[1:]):
        for i in range(m):
            j = (i + 1) % m
            face([a[i], b[i], b[j], a[j]])
    face(rings[0]), face((rings[-1] - [0, .1, 0])[::-1])
    return np.array(v), np.array(t), np.array(n)


def paint_pan(at):
    p, n = at['p'], at['n']
    c = np.median(copper.on(p, n, 26.), 0) * [1.0, .86, .74]      # only its colour: the scanned sheets have joints and rivets, and those made crosses
    c = c * (.74 + .34 * step(.25, .75, N1.fbm(p, .22, 4)) + .22 * step(.55, .75, N2.fbm(p, .9, 3)))[:, None]      # beaten and rubbed
    ins = step(-.2, .5, n[:, 1]) * step(3.2, .5, p[:, 1])
    fat = step(.36, .66, N2.fbm(p + [23, 0, 9], .11, 3))
    c = MIX(c, c * [.42, .30, .22], ins * (.45 + .45 * fat))                                    # old fat has burnt on to its floor
    c = MIX(c, c * .35, step(1.2, -.1, p[:, 1]) * (1 - ins) * .8)                          # and soot on to its outside
    c = MIX(c, c * 1.55, step(PAN[2] - .3, PAN[2] + .3, p[:, 1]) * .8)
    return shade(np.clip(c, 0, 1), at['ao'], .40)


if __name__ == '__main__':
    picture(os.path.join(OUT, 'flesh.png'), flesh())
    solid('Long_Knife', long_knife, (-2, -3.6, -38.5), (2, 2.4, 12.6), .20, 620, (0, 0), (192, 192), paint_knife, 1.2)
    onto('Pan', pan, *pan_mesh(), (256, 0), (256, 256), paint_pan, 4.)
    glb.save(os.path.join(OUT, 'shawarma.glb'))
    picture(os.path.join(OUT, 'shawarma.png'), sheet)
