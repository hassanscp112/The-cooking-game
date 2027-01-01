"""What tools/art/meats.py builds the meats with. Each one is a few distance functions in life-size centimetres (Y up, Z along it): its outside, its bones,
its fat. From these come its shape, its skin and a small block of numbers that tells the game what lies at every place in it (`deep`), so a cut shows the
true bone and the true fat whichever way it goes. See game/meats/README.md"""
import os
import sys

import numpy as np
import xatlas
from PIL import Image
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scans import read  # noqa
from sdfkit import Noise, bake, box, cone, ellipsoid, hexc, mesh, normals_of, occlusion, smax, smin, sphere, step  # noqa

BIG = 1.28                                   # food is a little larger than life, like the tools
M = BIG / 100.                               # from life-size centimetres to the game's metres
W, H = 512, 512                              # the sheet: upper half its skin, lower left a round slice of it for whoever needs one picture only
FAR = 9.
L3 = lambda q: np.asarray(q)[..., None]
V = lambda *a: np.array(a, float)
mix = lambda a, b, t: np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t
N1, N2, N3 = Noise(5), Noise(17), Noise(29)
# how far each number of `deep` reaches, life-size centimetres: bone, fat (both less than 0 inside it), and how deep under the skin
BONE, FAT, DEEP = 1.0, .8, 3.2


def tube(p, pts, k=.6):
    """round cones one after the other, (x, y, z, radius). Many short ones get a small k, or each joint is a bead"""
    k = min(k, 2.4 / len(pts) ** 1.5) if len(pts) > 5 else k
    d = None
    for a, b in zip(pts[:-1], pts[1:]):
        c = cone(p, a[:3], b[:3], a[3], b[3])
        d = c if d is None else smin(d, c, k)
    return d


def path(pts, n=9):
    """a smooth line of (x, y, z, radius) through these"""
    q = np.asarray(pts, float)
    t = np.linspace(0, len(q) - 1, n)
    from scipy.interpolate import CubicSpline
    return CubicSpline(np.arange(len(q)), q)(t)


def ell2(x, y, c, r):
    """distance to an ellipse, good enough near its edge"""
    a, b = (x - c[0]) / r[0], (y - c[1]) / r[1]
    k0 = np.hypot(a, b)
    return k0 * (k0 - 1) / np.maximum(np.hypot(a / r[0], b / r[1]), 1e-6)


def wob(p, scale, much, n=N1):
    return (n.fbm(p + 40., scale, 3) - .5) * 2 * much


_scan = {}


def grain_of(name, soft):
    if (name, soft) not in _scan:
        g = read(os.path.join(SCANS[0], name)) @ [.3, .59, .11]
        e = ndimage.gaussian_filter(g, .8, mode='wrap') - ndimage.gaussian_filter(g, soft, mode='wrap')
        _scan[name, soft] = np.clip(e / e.std(), -2.6, 2.6)
    return _scan[name, soft]


SCANS = ['']


def onto(name, p, n, px=60., soft=12):
    """a scan laid on from three sides, px: its dots for a centimetre. About -2.6 to 2.6"""
    g = grain_of(name, soft)
    w = np.abs(n) ** 4
    w /= w.sum(-1, keepdims=True)
    o = 0
    for k, (a, b) in enumerate(((2, 1), (0, 2), (0, 1))):
        o = o + w[..., k] * ndimage.map_coordinates(g, [(p[..., b] * px + 300 + 77 * k) % g.shape[0], (p[..., a] * px + 211 * k) % g.shape[1]], order=1, mode='grid-wrap')
    return o


class Meat:
    name = ''
    lo, hi = (-8, -1, -9), (8, 7, 9)
    cell, tris = .16, 760
    deep_cell = .16
    grain = (0, 0, 1)                        # the way its fibres run
    lean = ('#45120d', '#7a2a1f')            # raw: dark and light meat
    white = ('#c79a72', '#e6cba0')           # and its fat
    done = ('#3b2318', '#a8835f')            # cooked
    gold = ('#9a6a34', '#d2a868')            # its fat then
    rosy = 0.                                # how pink its middle still is when it is just done
    marbled = 0.                             # how much fat runs through the meat in fine lines
    period = 1.5                             # and how far apart they lie, centimetres
    bundle = .30                             # how thick its bundles of fibres are
    marrow = .32                             # so far under a bone's skin it is marrow
    inner = ('#8f6a4a', '#b8946c')           # and its colour: hardly darker, or a sawn bone looks like an eye
    fibrous = 1.                             # how clearly one sees them
    slice_y = None                           # the round slice for its plain picture: None across its length, else so high above the board
    minced = 0.
    gloss = .10
    skinned = 0.                             # a bird: so much of its outside is skin, 0 or 1
    hide = ('#cda876', '#ecd6a8')
    pores = 0.
    shade = .50                              # how dark its folds are painted

    def f(s, p):
        raise NotImplementedError

    def bone(s, p):
        return np.full(p.shape[:-1], FAR)

    def fat(s, p):
        return np.full(p.shape[:-1], FAR)

    def tone(s, p):
        """which muscle is darker, 0 to 1"""
        return np.clip(.5 + wob(p, .30, .55), 0, 1)

    def goose(s, p):
        """where its feathers were: small bumps, never in rows. How far the next one is, and a number of its own"""
        if not hasattr(s, '_goose'):
            from scipy.spatial import cKDTree
            r = np.random.default_rng(3)
            q = r.uniform(s.lo, s.hi, (60000, 3))
            q = q[np.abs(s.f(q)) < .12]
            keep = []
            tree = None
            for a in np.array_split(q, max(1, len(q) // 400)):
                for b in a:
                    if not keep or np.min(np.sum((np.array(keep[-900:]) - b) ** 2, 1)) > .30 ** 2:
                        keep.append(b)
            s._goose = cKDTree(np.array(keep)), r.random(len(keep))
        d, i = s._goose[0].query(p)
        return d, s._goose[1][i]

    def bare(s, p):
        """how far a place on a bone is from the meat"""
        return np.zeros(len(p)) + 1.

    def open(s, p, n):
        """a bird or something in a coat: where its skin is off and one sees into it, 0 or 1"""
        return np.zeros(len(p))

    def paint(s, c, p, n, o):
        """last changes to its skin. o: what was found at this place"""
        return c

    # ---- the same sums as in meats/meat.gdshaderinc
    def axes(s):
        g = V(*s.grain) / np.linalg.norm(s.grain)
        a = np.cross(g, V(0, 1, 0) if abs(g[1]) < .8 else V(1, 0, 0))
        a /= np.linalg.norm(a)
        return a, np.cross(g, a), g

    def marble(s, p):
        a, b, g = s.axes()
        u, v, w = p @ a, p @ b, p @ g
        x = v / s.period + .34 * np.sin(u * .95 + .8 * np.sin(w * .45)) + .17 * np.sin(u * 2.3 + v * .9 + w * .30 + 1.) + .045 * np.sin(u * 6.1 - v * 2.3 + 2.)
        off = np.abs(x - np.floor(x) - .5) * s.period * .85
        k = np.floor(x)
        gate = np.sin(u * 1.9 + k * 2.4 + .7 * np.sin(w * .7)) + .55 * np.sin(u * 4.3 + k * 4.1 + w * .5) + .35 * np.sin(w * 1.3 + k * 1.7)
        thick = .075 * s.marbled * np.clip(gate * .9 + .15, 0, 1)
        return step(thick + .018, thick - .018, off) * step(.004, .02, thick)

    def look(s, p, n):
        """raw: [colour, what is there], where p lies on its skin and n looks out"""
        q = p - n * .04
        b, f, t = s.bone(q), s.fat(q), s.tone(q)
        a, b_, g = s.axes()
        across = np.stack([p @ a, p @ b_, (p @ g) * .22], -1)
        fib = (N2.fbm(across + 30, 5.2, 3) - .5) * 3.2
        fine = onto('leather_fine-brown', p, n, 46., 9)
        t = np.clip(t + .18 * fib * s.fibrous + .07 * fine, 0, 1)
        c = mix(hexc(s.lean[0]), hexc(s.lean[1]), L3(t))
        if s.minced:
            c = mix(c, hexc(s.white[0]), L3(step(.60, .72, N3.fbm(p + 20, 2.6, 2)) * .55 * s.minced))
        m = s.marble(p)
        wht = mix(hexc(s.white[0]), hexc(s.white[1]), L3(np.clip(.58 + .22 * onto('leather_wrinkled', p, n, 40., 14) + wob(p, .7, .5, N3), 0, 1)))
        c = mix(c, mix(hexc(s.lean[1]), wht, .80), L3(m * .85))
        fa = step(.03, -.03, f)
        c = mix(c, wht, L3(fa))
        c = mix(c, c * V(.84, .72, .66), L3(step(.10, .0, np.abs(f - .05)) * .35))          # a thin dark line where meat meets fat
        bo = step(.03, -.03, b)
        if s.skinned:
            hide = mix(hexc(s.hide[0]), hexc(s.hide[1]), L3(np.clip(.52 + .16 * onto('leather_wrinkled', p, n, 34., 18) + .10 * fine + wob(p, .5, .5, N3), 0, 1)))
            if s.pores:
                d, t = s.goose(p)
                hide = hide * L3(1 + .20 * s.pores * step(.085, .03, d) * (.6 + .8 * t) - .17 * s.pores * step(.20, .10, d) * step(.05, .10, d))
            c = mix(c, hide, L3(1 - s.open(p, n)))
        hard = mix(hexc('#94836a'), hexc('#e0d6ba'), L3(np.clip(.60 + .24 * onto('mortar_wall-smeared', p, n, 30., 30) + wob(p * V(1, 1, .4), 1.3, .5), 0, 1)))
        hard = mix(hard, hexc('#8a4a36'), L3(step(.56, .70, N3.fbm(p * V(1.2, 1.2, .5) + 9, 1.1, 3)) * .42 * step(1.6, .2, s.bare(p))))      # scraps of meat still on it, close to where it comes out
        c = mix(c, hard, L3(bo))
        return c, dict(bone=bo, fat=fa, tone=t, fine=fine, wht=wht, marble=m, fib=fib)


def charts(v, t, per):
    """unwraps it and lays the patches side by side into the upper half of the sheet. per: dots for a centimetre, less if it doesn't fit"""
    a = xatlas.Atlas()
    a.add_mesh(v.astype(np.float32), t.astype(np.uint32))
    co, po = xatlas.ChartOptions(), xatlas.PackOptions()
    co.max_iterations, co.max_cost = 4, 3.
    po.padding, po.texels_per_unit, po.bilinear, po.rotate_charts_to_axis = 2, 8., False, True
    a.generate(co, po)
    m, idx, uv = a[0]
    uv = uv * [a.width, a.height] / 8.                       # centimetres
    import scipy.sparse as sp
    from scipy.sparse.csgraph import connected_components
    e = np.concatenate([idx[:, :2], idx[:, 1:]])
    n, lab = connected_components(sp.coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(len(m), len(m))), directed=False)
    boxes = []
    for k in range(n):
        q = lab == k
        uv[q] -= uv[q].min(0)
        if np.ptp(uv[q][:, 1]) > np.ptp(uv[q][:, 0]):
            uv[q] = np.stack([uv[q][:, 1], np.ptp(uv[q][:, 0]) - uv[q][:, 0]], -1)
        boxes.append(uv[q].max(0))
    boxes = np.array(boxes)
    order = np.argsort(-boxes[:, 1])
    while True:
        at, x, y, row = np.zeros((n, 2)), 2., 2., 0.
        sky = np.full(W, 2.)                                 # the lowest free line at every column
        ok = True
        for k in order:
            w, h = np.ceil(boxes[k] * per).astype(int) + 4
            if w > W - 4:
                ok = False
                break
            best = min(((sky[i:i + w].max(), i) for i in range(1, W - w, 3)), key=lambda q: q[0])
            if best[0] + h > H // 2 - 2:
                ok = False
                break
            at[k] = best[1] + 1, best[0] + 1
            sky[best[1]:best[1] + w] = best[0] + h
        if ok:
            break
        per *= .96
    return m.astype(int), idx.astype(int), (uv * per + at[lab] + .5) / [W, H], per


def build(s):
    """all there is to one of them, in the game's metres"""
    v, t = mesh(s.f, s.lo, s.hi, s.cell, s.tris)
    low = v[:, 1].min()
    n = normals_of(s.f, v, .05)
    m, idx, uv, per = charts(v, t, 15.)
    v, n = v[m], n[m]

    def paint(a):
        p, k = a['p'], a['n'] / np.linalg.norm(a['n'], axis=-1, keepdims=True)
        p = p - k * s.f(p)[:, None]
        k = normals_of(s.f, p, .06)
        c, o = s.look(p, k)
        c = s.paint(c, p, k, o)
        return c * L3(1 - s.shade + s.shade * np.clip(occlusion(s.f, p, k, 1.5) * 1.08, 0, 1))
    sheet = bake((W, H), uv, idx, dict(p=v, n=n), paint)
    sheet[H // 2:] = 0

    # its spine: the middle and the half width of every slice along Z
    zs = np.linspace(v[:, 2].min() + .02, v[:, 2].max() - .02, 16)
    g = .12
    xs, ys = np.arange(s.lo[0], s.hi[0], g), np.arange(s.lo[1], s.hi[1], g)
    X, Y = np.meshgrid(xs, ys, indexing='ij')
    spine, ratio = [], []
    for z in zs:
        on = s.f(np.stack([X, Y, np.full(X.shape, z)], -1)) < 0
        if on.sum() < 6:
            spine.append(None)
            continue
        x, y = X[on], Y[on]
        c = V((x.max() + x.min()) / 2, (y.max() + y.min()) / 2)
        r = V(np.ptp(x), np.ptp(y)) / 2 + g / 2
        spine.append((c, r))
        ratio.append((r, on.sum()))
    near = [q for q in spine if q]
    spine = [q if q else min(near, key=lambda o: abs(spine.index(o) - i)) if False else q for i, q in enumerate(spine)]
    for i in range(16):
        if spine[i] is None:
            spine[i] = next(spine[j] for k in range(16) for j in (i - k, i + k) if 0 <= j < 16 and spine[j] is not None)
    r = sum(q[0] * q[1] for q in ratio) / sum(q[1] for q in ratio)
    wide = r / np.sqrt(r[0] * r[1])
    spine = [np.append(c, max((q / wide).mean(), .2)) for c, q in spine]

    # a round slice out of its thick part
    i = max(range(3, 13), key=lambda j: spine[j][2])
    px = 256
    b, a = np.meshgrid(np.linspace(-1.06, 1.06, px), np.linspace(-1.06, 1.06, px), indexing='ij')
    k = np.maximum(np.hypot(a, b), 1e-6)
    k = np.minimum(k, .93) / k
    look = V(0, 0, 1.)
    p = np.stack([spine[i][0] + a * k * spine[i][2] * wide[0], spine[i][1] + b * k * spine[i][2] * wide[1], np.full(a.shape, zs[i])], -1).reshape(-1, 3)
    if s.slice_y is not None:
        look = V(0, 1., 0)
        x, y, z, r = s.slice_y                               # its middle, and how wide
        p = np.stack([x + a * k * r, np.full(a.shape, y), z + b * k * r], -1).reshape(-1, 3)
    was, s.skinned = s.skinned, 0.
    c, _ = s.look(p, np.tile(look, (len(p), 1)))
    s.skinned = was
    sheet[H // 2:, :px] = c.reshape(px, px, 3)

    # what lies at every place in it
    lo, hi = v.min(0) - .12, v.max(0) + .12
    size = np.ceil((hi - lo) / s.deep_cell).astype(int) + 1
    ax = [lo[j] + np.arange(size[j]) * s.deep_cell for j in range(3)]
    G = np.stack(np.meshgrid(*ax, indexing='ij'), -1)
    d = -s.f(G)
    deepest = float(np.percentile(d[d > 0], 99.5))
    block = np.stack([.5 + .5 * s.bone(G) / BONE, .5 + .5 * s.fat(G) / FAT, s.tone(G), d / DEEP], -1)
    block = (np.clip(block, 0, 1) * 255 + .5).astype(np.uint8)
    cols = int(np.ceil(np.sqrt(size[2] * size[1] / size[0])))
    rows = int(np.ceil(size[2] / cols))
    deep = np.zeros((rows * size[1], cols * size[0], 4), np.uint8)
    for j in range(size[2]):
        y, x = j // cols * size[1], j % cols * size[0]
        deep[y:y + size[1], x:x + size[0]] = block[:, :, j].transpose(1, 0, 2)

    up = V(0, low, 0)
    q = (v - up)[idx]
    vol = float(np.einsum('ij,ij->i', q[:, 0], np.cross(q[:, 1], q[:, 2])).sum() / 6)
    if vol < 0:
        idx, vol = idx[:, ::-1], -vol
    R = lambda a: [round(float(x), 5) for x in np.ravel(a)]
    about = dict(name=s.name, volume=round(vol * M ** 3, 9), ends=R([zs[0] * M, zs[-1] * M]), spine=[R((q - [0, low, 0]) * M) for q in spine], wide=R(wide),
                 lo=R((v.min(0) - up) * M), hi=R((v.max(0) - up) * M), deep_from=R((lo - up) * M), deep_cell=round(s.deep_cell * M, 6), deep_size=[int(x) for x in size], deep_cols=cols,
                 reach=R([BONE * M, FAT * M, DEEP * M]), deepest=round(deepest * M, 5), axes=[R(a) for a in s.axes()], marbled=s.marbled, period=round(s.period * M, 5),
                 bundle=round(s.bundle * M, 5), fibrous=s.fibrous, inner=s.inner, marrow=round(s.marrow * M, 5), rosy=s.rosy, minced=s.minced, gloss=s.gloss, skinned=s.skinned, lean=s.lean, white=s.white, done=s.done, gold=s.gold,
                 tris=len(idx), per=round(per, 1))
    return dict(v=(v - up) * M, n=n, uv=uv, t=idx, sheet=sheet, deep=deep, about=about)


def save(path, img):
    Image.fromarray(img if img.dtype == np.uint8 else (np.clip(np.nan_to_num(img), 0, 1) * 255 + .5).astype(np.uint8)).save(path, optimize=True)
