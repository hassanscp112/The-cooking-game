"""Everything of the bakery (game/dough): the skin of the dough, and the tools with their one picture.
   python make_bakery.py SCANS_DIR OUT_DIR [dough|tools]"""
import os
import sys

import numpy as np
import xatlas
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scans import Scan, grade, read  # noqa: E402
from sdfkit import Glb, Noise, bake, hexc, mix, picture, step  # noqa: E402

SRC, OUT = sys.argv[1:3]
WHAT = sys.argv[3:] or ['dough', 'tools']
os.makedirs(OUT, exist_ok=True)
scan = lambda n: os.path.join(SRC, n)


def settings(path, more=''):
    if not os.path.exists(path + '.import'):              # smaller copies for far away, or the dots shimmer
        with open(path + '.import', 'w') as f:
            f.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=0\nmipmaps/generate=true\ndetect_3d/compress_to=0\n' + more)


# ------------------------------------------------------------ the skin of the dough: 24 cm for one repeat. Alpha: how high its lumps stand
def around(seed, cells, s):
    """soft noise that repeats, 0..1"""
    g = np.random.default_rng(seed).random((cells, cells))
    y, x = (np.mgrid[:s, :s] + .5) / s * cells
    return ndimage.map_coordinates(g, [y, x], order=3, mode='grid-wrap')


def lumps(seed, cells, s):
    """round lumps close together that repeat: distance to the nearest middle, 1 there"""
    g = np.random.default_rng(seed)
    p = (np.stack(np.meshgrid(np.arange(cells), np.arange(cells), indexing='ij'), -1) + .15 + .7 * g.random((cells, cells, 2))) / cells
    p, size = p.reshape(-1, 2), .7 + .6 * g.random(cells * cells)
    y, x = (np.mgrid[:s, :s] + .5) / s
    out = np.full((s, s), 9.)
    for (a, b), k in zip(p, size):
        d = np.hypot((y - a + .5) % 1 - .5, (x - b + .5) % 1 - .5) * cells / k
        out = np.minimum(out, d)
    return np.clip(1 - out, 0, 1)


def dough():
    s = 256
    a = grade(read(scan('food_flour-close'), size=s), 1., 1.)
    b = grade(read(scan('food_flour'), size=s), 1., 1.)
    fine = (a.mean(-1) - ndimage.uniform_filter(a.mean(-1), 24, mode='wrap')) * 2.6 + (b.mean(-1) - ndimage.uniform_filter(b.mean(-1), 24, mode='wrap')) * 1.6
    big = .6 * around(3, 5, s) + .4 * around(4, 11, s)
    c = mix(hexc('#a98a5c'), hexc('#d2b98a'), step(.25, .75, big))
    c = c * (1 + fine * .55)[..., None]
    pits = lumps(8, 26, s) * step(.62, .74, around(9, 26, s))                  # where little bubbles broke open
    c = mix(c, hexc('#8a6a40'), step(.45, .75, pits) * .45)
    high = .55 * lumps(11, 9, s) + .30 * lumps(12, 19, s) + .25 * around(13, 30, s)
    high = np.clip((high - high.min()) / (high.max() - high.min()), 0, 1)
    path = os.path.join(OUT, 'dough.png')
    picture(path, np.concatenate([np.clip(c, 0, 1), .02 + .98 * high[..., None]], -1))
    settings(path, 'process/fix_alpha_border=false\nprocess/premult_alpha=false\n')
    print('dough mean', (c.mean((0, 1)) * 255).round())


# ------------------------------------------------------------ the tools
def lathe(line, n=14, x=False):
    """line: (radius, height) from below to above. x: lies along x instead of standing"""
    line = np.array(line, float)
    a = np.arange(n) * 2 * np.pi / n
    v = np.stack([np.outer(line[:, 0], np.cos(a)), np.repeat(line[:, 1:2], n, 1), np.outer(line[:, 0], np.sin(a))], -1).reshape(-1, 3)
    t = []
    for i in range(len(line) - 1):
        for k in range(n):
            p, q = i * n + k, i * n + (k + 1) % n
            t += [[p, p + n, q + n], [p, q + n, q]]
    v = np.concatenate([v, [[0, line[0, 1], 0], [0, line[-1, 1], 0]]])
    m = len(v)
    for k in range(n):
        if line[0, 0] > 1e-4:
            t.append([m - 2, k, (k + 1) % n])
        if line[-1, 0] > 1e-4:
            o = (len(line) - 1) * n
            t.append([m - 1, o + (k + 1) % n, o + k])
    if x:
        v = v[:, [1, 2, 0]]
    return v, np.array(t)


def normals(v, t, sharp=50.):
    """soft over soft edges, hard over hard ones: corners are doubled where faces differ too much"""
    f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    keep = np.linalg.norm(f, axis=1) > 1e-12
    t, f = t[keep], f[keep]
    u = f / np.linalg.norm(f, axis=1)[:, None]
    at = {}
    for k, tri in enumerate(t):
        for c in range(3):
            at.setdefault(tri[c], []).append((k, c))
    V, N, T = [], [], np.zeros_like(t)
    lim = np.cos(np.radians(sharp))
    for i, who in at.items():
        groups = []
        for k, c in who:
            for g in groups:
                if any(u[k] @ u[m] > lim for m, _ in g):
                    g.append((k, c))
                    break
            else:
                groups.append([(k, c)])
        for g in groups:
            n = sum(f[k] for k, _ in g)
            for k, c in g:
                T[k, c] = len(V)
            V.append(v[i])
            N.append(n / np.linalg.norm(n))
    return np.array(V), np.array(N), T


N1 = Noise(5)


def pin():
    """a long, thin rolling pin, as for flatbread"""
    v, t = lathe([(.006, -.250), (.0145, -.2485), (.0175, -.240), (.0195, -.20), (.0208, -.10), (.021, 0), (.0208, .10), (.0195, .20), (.0175, .240), (.0145, .2485), (.006, .250)], 14, True)
    wood = Scan(scan('wood_oiled-worn-table'), .8, 1.35, (1.08, .97, .80))

    def paint(p, n):
        a = np.arctan2(p[:, 1], p[:, 2]) / (2 * np.pi)
        c = wood.at(p[:, 0] / .55, a * .32 + .1)
        c = c * (.80 + .45 * N1.fbm(p * [30, 200, 200], 1., 3))[:, None]
        flour = step(.50, .66, N1.fbm(p * [60, 160, 160], 1., 3)) * step(.21, .10, np.abs(p[:, 0]))     # where it works it stays floury
        c = mix(c, hexc('#cdb893'), flour * .55)
        return c * (1 - .35 * step(.236, .249, np.abs(p[:, 0])))[:, None]
    return v, t, paint


TOOLS = {'Pin': pin}


def tools():
    size = 512
    parts = []
    a = xatlas.Atlas()
    for name, make in TOOLS.items():
        v, t, paint = make()
        v, n, t = normals(v, t)
        a.add_mesh(v.astype(np.float32), t.astype(np.uint32), n.astype(np.float32))
        parts.append((name, v, n, t, paint))
    co, po = xatlas.ChartOptions(), xatlas.PackOptions()
    co.max_iterations = 4
    po.padding, po.resolution, po.bilinear = 3, size, False
    a.generate(co, po)
    g = Glb()
    mat = g.material('Bakery')
    img = np.zeros((size, size, 3))
    full = np.zeros((size, size), bool)
    scale = np.array([a.width, a.height], float) / max(a.width, a.height, size)
    for k, (name, v, n, t, paint) in enumerate(parts):
        m, idx, uv = a[k]
        m, idx = m.astype(int), idx.astype(int)
        uv = uv * scale
        got = bake(size, uv, idx, dict(p=v[m], n=n[m]), lambda at: np.concatenate([np.clip(paint(at['p'], at['n']), 0, 1), np.ones((len(at['p']), 1))], -1))
        on = np.zeros((size, size), bool)
        for tri in (uv[idx] * size):                       # only its own part of the picture, and a little around it
            x0, y0 = np.floor(tri.min(0) - 2).astype(int).clip(0)
            x1, y1 = np.ceil(tri.max(0) + 2).astype(int)
            on[y0:y1, x0:x1] = True
        on &= ~full
        img[on] = got[on][:, :3]
        full |= on
        g.add(name, v[m], n[m], uv, idx, mat)
        print('%-8s %4d triangles, %s .. %s' % (name, len(idx), v.min(0).round(3), v.max(0).round(3)))
    g.save(os.path.join(OUT, 'bakery.glb'))
    path = os.path.join(OUT, 'bakery.png')
    picture(path, img)
    settings(path)


if 'dough' in WHAT:
    dough()
if 'tools' in WHAT:
    tools()
