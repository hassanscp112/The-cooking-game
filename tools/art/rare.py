"""What only people bring who have been very far away, see game/rare/README.md: the white truffle of the desert, a piece of wild comb cut off a cliff,
red prawns from deep water, pods of vanilla. (Cloudberries are strewn by the handful: tools/art/toppings.py.)
   python3 tools/art/rare.py SCANS game/rare [NAMES]
rare.glb, a picture for each (skin above, inside below left; the prawn has itself done beside it) and shapes.gd. Centimetres in here, metres in the game."""
import os
import sys

import numpy as np
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scans import Scan  # noqa: E402
from sdfkit import Glb, Noise, bake, cone, ellipsoid, hexc, mesh, mix, normals_of, occlusion, picture, smax, smin, step, unwrap  # noqa: E402

SCANS, OUT = sys.argv[1:3]
S = lambda n, *a, **k: Scan(os.path.join(SCANS, n), *a, **k)
BIG = 1.28                                                     # food is a little larger than life
soft, fine = Noise(5), Noise(12)
glb, lines = Glb(), []
mat = glb.material('Food')
lum = lambda c: c @ [.3, .59, .11]


def grain(scan, p, n, much, k=1.):
    """only the relief of a scan, about 1"""
    g = lum(scan.on(p, n, much))
    return np.clip(1 + (g / lum(scan.c).mean() - 1) * k, .45, 1.6)[:, None]


def write(name, f, lo, hi, cell, tris, paints, inside, spine, shade=.45, reach=1.2, more=''):
    """paints: one for its skin, a second one for the same skin done. spine: (from, to, [places with a width]) in cm"""
    v, t = mesh(f, lo, hi, cell, tris)
    n = normals_of(f, v)
    m, idx, uv = unwrap(v, t, 2, 256)
    p, q = v[m], n[m]
    wide = 256 // len(paints)
    sheet = np.zeros((256, 256, 3))
    for i, paint in enumerate(paints):
        def col(at):
            a, k = at['p'], at['n'] / np.maximum(np.linalg.norm(at['n'], axis=-1, keepdims=True), 1e-9)
            o = occlusion(f, a, k, reach)
            return np.clip(paint(a, k), 0, 1) * (1 - shade * (1 - o))[:, None]
        sheet[:128, i * wide:(i + 1) * wide] = bake((wide, 128), uv, idx, dict(p=p, n=q), col)
    s = inside.shape[0]
    sheet[128:128 + s, :s] = inside
    if len(paints) > 1:
        sheet[128:, 128:] = inside.mean((0, 1))
    uv = uv * [wide, 128] / 256
    k = BIG * .01
    glb.add(name, p * k, q, uv, idx, mat)
    picture(os.path.join(OUT, name.lower() + '.png'), sheet)
    tri = v[t]
    vol = abs(np.einsum('ij,ij->i', tri[:, 0], np.cross(tri[:, 1], tri[:, 2])).sum() / 6) * k ** 3
    lines.append('\t%s = {from = %.4f, to = %.4f, volume = %.3e, spine = [%s]%s},' % (
        name.lower(), spine[0] * k, spine[1] * k, vol, ', '.join('Vector3(%.4f, %.4f, %.4f)' % tuple(np.asarray(a) * k) for a in spine[2]), more))
    print('%-15s %4d triangles, %4.0f cm3, %s .. %s mm' % (name, len(t), vol * 1e6, (v.min(0) * k * 1000).round(), (v.max(0) * k * 1000).round()))


def square(n=128):
    y, x = (np.mgrid[:n, :n] + .5) / n * 2 - 1
    return x * 1.06, y * 1.06


# ------------------------------------------------------------ the white truffle of the desert: pale as bread dough, smooth, with lobes, a little sand in its folds
def truffle_body(p):
    d = ellipsoid(p, (0, 2.35, 0), (3.5, 2.35, 3.1))
    for c, r in (((2.0, 2.1, 1.2), (1.9, 1.7, 1.8)), ((-2.2, 2.4, .9), (1.7, 1.8, 1.9)), ((.3, 2.9, -1.9), (2.0, 1.7, 1.6)), ((-.5, 3.3, 1.2), (2.0, 1.5, 1.7))):
        d = smin(d, ellipsoid(p, c, r), .35)
    d = d + .55 * (soft.fbm(p + 9, .42, 2) - .5) + .10 * (soft(p, 1.6) - .5)
    d = smin(d, ellipsoid(p, (.3, .35, -.2), (.9, .75, .8)), .5)                                       # where it hung on its root
    return smax(d, -p[..., 1], .35)


SAND, HIDE = S('ground_earth-stony', .7, 1.), S('leather_fine-brown', .3, 1.)


def truffle_skin(p, n):
    g = soft.fbm(p, .55, 3)
    c = mix(hexc('#d6bd94'), hexc('#f6e8c9'), np.clip((g - .28) * 2.4, 0, 1)) * grain(HIDE, p, n, 4., .45)
    c = mix(c, hexc('#8f6a42'), np.exp(-(np.abs(fine.fbm(p + 2, .34, 2) - .5) / .010) ** 2) * .55 * step(.50, .62, soft(p + 11, .5)))           # fine cracks, where it pushed the sand up
    c = mix(c, hexc('#b98f5e'), step(.60, .74, fine(p, .9)) * .45)                                     # where it was nearest to the sun it is a little darker
    fold = step(.20, -.10, truffle_body(p + n * .8) - .8 + .18) * 1.
    dust = np.clip(fold * 1.1 + step(.62, .80, fine(p + 4, 1.9)) * .5 + step(.5, -.9, n[:, 1]) * .45, 0, 1)
    c = mix(c, np.array(hexc('#a8703c')) * grain(SAND, p, n, 3., .8), dust * .75)
    return c


def truffle_cut():
    x, y = square()
    r = np.hypot(x, y)
    at = np.stack([x * 2.2 + 5, y * 2.2 + 5, 0 * x + 3], -1)
    g = soft.fbm(at, 1., 3)
    vein = np.exp(-(np.abs(g - .47) / .016) ** 2) + .8 * np.exp(-(np.abs(g - .57) / .013) ** 2)
    c = mix(hexc('#ead2a4'), hexc('#f6e9c8'), np.clip((g - .3) * 2.4, 0, 1))
    c = mix(c, hexc('#fdf8e8'), np.clip(vein, 0, 1) * .9)                                              # white veins between pale yellow pockets
    c = mix(c, hexc('#d9b57c'), step(.07, .0, np.abs(g - .36)) * .45)
    c = mix(c, hexc('#b88f5c'), step(.93, 1.0, r))
    return c * (.95 + .10 * fine(at * 6, 1.))[..., None]


# ------------------------------------------------------------ wild comb: a piece broken off a great one. Two layers of cells back to back, the upper ones partly closed with wax
CELL = .92                                                     # from wall to wall, centimetres: larger than life, or one sees only dots
TALL = 2.6


def hexes(x, z, a=CELL):
    """how far to the nearest wall, which cell it is, and the place in it"""
    h = a * np.sqrt(3)
    i0, k0 = np.round(x / a), np.round(z / h)
    i1, k1 = np.round((x - a / 2) / a), np.round((z - h / 2) / h)
    dx0, dz0, dx1, dz1 = x - i0 * a, z - k0 * h, x - i1 * a - a / 2, z - k1 * h - h / 2
    one = dx0 ** 2 + dz0 ** 2 < dx1 ** 2 + dz1 ** 2
    dx, dz = np.where(one, dx0, dx1), np.where(one, dz0, dz1)
    at = np.stack([x - dx, 0 * x, z - dz], -1)                                                         # the middle of its cell
    wall = a / 2 - np.maximum(np.abs(dx), np.maximum(np.abs(dx * .5 + dz * np.sqrt(3) / 2), np.abs(dx * .5 - dz * np.sqrt(3) / 2)))
    return wall, at, dx, dz


def comb_line(p):
    """its outline from above: three sides cut with a knife, one where it was torn"""
    x, z = p[..., 0], p[..., 2]
    w = .35 * (soft(np.stack([x, 0 * x + 3, z], -1), .9) - .5)
    a = smax(np.abs(x + .05 * z) - 3.4 + w, z - 2.7 + w * .6, .5)
    return smax(a, -z - 2.5 - .5 * np.sin(x * 1.1 + .6) - .30 * np.sin(x * 2.7) + w, .35)


def comb_body(p):
    y = p[..., 1] - TALL / 2
    bulge = .30 * (soft(p, .35) - .5)
    return smax(comb_line(p), np.abs(y) - TALL / 2 + bulge, .30)


WAX = S('mortar_plaster-broken', .2, 1.)


def cells(u, y, at):
    """cut through along their length: a sheet of wax between two layers. Those below stand half a cell aside, as bees build them: no wall ever meets another one across the sheet"""
    q = u / CELL + np.where(y > 0, 0., .5) + .10 * np.abs(y)
    edge = CELL / 2 - np.abs(q - np.round(q)) * CELL
    k = np.sin((np.round(q) + 3 * np.sign(y)) * 7.77) * .5 + .5
    honey = mix(hexc('#9c4a08'), hexc('#ef9a1e'), np.clip(k * .55 + .7 * soft(at, 1.3) - .1 + .25 * (edge / CELL), 0, 1))
    wax = mix(hexc('#d9a24a'), hexc('#f6dc9e'), soft(at, 2.))
    return mix(honey, wax, np.clip(step(.10, .04, edge) + step(.13, .05, np.abs(y)) + step(TALL / 2 - .20, TALL / 2 - .08, np.abs(y)), 0, 1)), wax


def comb_skin(p, n):
    wall, at, dx, dz = hexes(p[:, 0], p[:, 2])
    at = at + np.array([0, 9, 0]) * np.sign(n[:, 1:2])
    shut = soft(at, .30) + .18 * (fine(at, 1.3) - .5) > .56                                            # closed with wax in patches, not here and there
    luck = fine(at + 3, 1.7)
    wax = mix(hexc('#d39a44'), hexc('#f3d48c'), soft(p, 1.3)) * grain(WAX, p, n, 3., .30)
    deep = np.clip(.30 + .55 * luck + .9 * dz / CELL, 0, 1)                                            # a well of honey: light falls in from one side
    honey = mix(hexc('#8a3a05'), hexc('#f09a20'), deep)
    honey = mix(honey, hexc('#ffe3a0'), step(.13, .05, np.hypot(dx + .12, dz - .16)) * .85)
    lid = mix(hexc('#cf9a48'), hexc('#f2d494'), np.clip(.25 + .8 * step(.0, .26, wall) + .6 * (soft(p + 3, 2.) - .5), 0, 1))
    top = mix(mix(honey, wax, step(.12, .05, wall)), mix(lid, hexc('#a8702a'), step(.07, .01, wall) * .7), shut * 1.)
    u = np.where(np.abs(n[:, 0]) > np.abs(n[:, 2]), p[:, 2], p[:, 0])
    side, _ = cells(u, p[:, 1] - TALL / 2, p)
    side = mix(side, hexc('#b4600c'), step(.58, .78, soft(p * [1, .35, 1] + 20, 1.0)) * .75)             # honey has run over it
    return mix(side, top, step(.45, .75, np.abs(n[:, 1])))


def comb_cut():
    x, y = square()
    X, Y = x * 3.5, -y * 3.5
    return cells(X, Y, np.stack([X, Y, 0 * X], -1))[0]


# ------------------------------------------------------------ a red prawn from the deep: as the shrimp of the basket (make_seafood.py), half as long again, red before it ever saw a fire
L = 8.6
SHELL = S('clay_tiles', .9, .7)


def prawn(p):
    s = np.clip((p[..., 2] + L / 2) / L, 0, 1)
    k = np.clip(1.25 - 1.05 * s ** 1.25, .16, 1.2) * np.clip(.80 + s * 3., 0, 1)
    rings = .11 * np.abs(np.sin(np.pi * np.clip(s, 0, .82) * 6 / .82)) ** .5
    d = np.hypot(p[..., 0] / .80, (p[..., 1] - .12 * np.sin(np.pi * s)) / 1.05) - k - rings
    d = smax(d * .8, np.abs(p[..., 2]) - L / 2, .35)
    for a, l in ((-.66, 2.0), (0., 1.7), (.66, 2.0)):
        c = np.array([np.sin(a) * l * .62, 0, L / 2 + .15 + np.cos(a) * l * .55])
        q = p - c
        q = np.stack([q[..., 0] * np.cos(a) - q[..., 2] * np.sin(a), q[..., 1], q[..., 0] * np.sin(a) + q[..., 2] * np.cos(a)], -1)
        d = smin(d, ellipsoid(q, (0, 0, 0), (.60, .20, 1.35)), .12)
    for i in range(5):                                                                                 # short swimming legs under each ring, leaning back
        z = -3.4 + i * 1.28
        y = -np.clip(1.25 - 1.05 * ((z + L / 2) / L) ** 1.25, .16, 1.2) * 1.02
        for x in (-.34, .34):
            d = smin(d, cone(p, (x, y + .12, z), (x * 1.25, y - .42, z + .50), .17, .09), .10)
    return d


def ring(p):
    s = np.clip((p[:, 2] + L / 2) / L, 0, 1)
    return s, np.abs(np.sin(np.pi * np.clip(s, 0, .82) * 6 / .82))


def raw_prawn(p, n):
    s, k = ring(p)
    c = mix(hexc('#a51810'), hexc('#d83a22'), np.clip(soft(p, 1.1) * 1.2 - .1, 0, 1)) * grain(SHELL, p, n, 3., .25)
    c = mix(c, hexc('#f0745a'), step(-.15, -.75, n[:, 1]) * .65)                                         # paler below
    c = mix(c, hexc('#7c0d0a'), step(.34, .06, k) * .75)                                                 # a dark line where one ring slides under the next
    c = mix(c, hexc('#ef6a4c'), step(.60, .80, fine(p, 1.7)) * .35)
    c = mix(c, hexc('#e9b6a0'), step(.02, .0, s))                                                        # the end where its head was
    return mix(c, np.array(hexc('#8e0f0b')) * (.8 + .5 * fine(p, 2.))[:, None], step(.985, 1.03, (p[:, 2] + L / 2) / L))


def done_prawn(p, n):
    s, k = ring(p)
    c = mix(hexc('#d84a1c'), hexc('#f58a4a'), np.clip(soft(p, 1.1) * 1.3 - .15, 0, 1)) * grain(SHELL, p, n, 3., .2)
    c = mix(c, hexc('#f7c9a2'), step(.1, -.6, n[:, 1]) * .60)
    c = mix(c, hexc('#b82c0e'), step(.55, .15, k + .5 * (fine(p, 1.4) - .5)) * .75)
    c = mix(c, hexc('#f8e2cb'), step(.02, .0, s))
    return mix(c, np.array(hexc('#c2300f')) * (.8 + .4 * fine(p, 2.))[:, None], step(.97, 1.02, (p[:, 2] + L / 2) / L))


def prawn_cut():
    x, y = square()
    r = np.hypot(x, y)
    at = np.stack([x * 3, y * 3, 0 * x], -1)
    c = mix(hexc('#d9a08c'), hexc('#f0c6b2'), soft(at, 1.3))
    c = mix(c, hexc('#c0301c'), step(.82, .97, r))
    return mix(c, hexc('#5a2018'), step(.15, .08, np.hypot(x, y + .70)) * .8)


# ------------------------------------------------------------ a pod of vanilla: long, nearly black, soft as leather, wrinkled along its length, with a hook where it hung
LONG = 15.5


def way(z):
    """how the pod is bent: to the side, and up at its hook"""
    return .55 * np.sin(z * .21 + .4), .42 + .9 * step(5.6, 8.0, z) ** 2 * 1.0


def pod(p):
    x, y = way(p[..., 2])
    a = np.arctan2(p[..., 1] - y, p[..., 0] - x)
    s = (p[..., 2] + LONG / 2) / LONG
    k = np.interp(s, [0, .03, .12, .5, .82, .93, 1.], [.16, .28, .42, .46, .36, .22, .17])
    k = k * (1 + .07 * np.sin(a * 5 + p[..., 2] * .35) + .05 * np.sin(a * 8 - p[..., 2] * .5 + 1) + .08 * (soft(p, .8) - .5))
    d = np.hypot((p[..., 0] - x) / 1.12, (p[..., 1] - y) / .88) - k
    return smax(d * .9, np.abs(p[..., 2]) - LONG / 2, .15)


POD = S('leather_wrinkled', .5, 1.)


def pod_skin(p, n):
    x, y = way(p[:, 2])
    a = np.arctan2(p[:, 1] - y, p[:, 0] - x)
    line = np.sin(a * 7 + p[:, 2] * .35 + 5 * soft(p, .45)) * (.4 + .6 * fine(p, .9))
    c = mix(hexc('#1c0e08'), hexc('#4c2c1b'), np.clip(.42 + .30 * line + .9 * (soft(p, 1.2) - .5), 0, 1)) * grain(POD, p, n, 3., .6)
    c = mix(c, hexc('#7a5236'), step(.45, .75, line) * .30)
    return mix(c, hexc('#6b4527'), step(6.9, 7.7, p[:, 2]) * .7)


def pod_cut():
    x, y = square()
    r, a = np.hypot(x, y), np.arctan2(y, x)
    at = np.stack([x * 9, y * 9, 0 * x + 2], -1)
    c = mix(hexc('#3a2012'), hexc('#6a4226'), soft(at, .6))
    room = step(.62 + .06 * np.sin(a * 3), .52 + .06 * np.sin(a * 3), r)                               # full of seeds, finer than dust, in dark oil
    seeds = step(.42, .60, fine(at, 3.1))
    return mix(c, mix(hexc('#4a2a14'), hexc('#0b0605'), seeds), room)


def spine_of(v, lo, hi, axis, n=16):
    """the middle of every slice and how wide it is"""
    out = []
    for z in np.linspace(lo, hi, n):
        q = v[np.abs(v[:, axis] - z) < (hi - lo) / n * .9]
        o = [0, 1] if axis == 2 else [0, 2]
        if len(q) < 4:
            out.append(out[-1] if out else [0, 0, 1])
            continue
        m = (q[:, o].max(0) + q[:, o].min(0)) / 2
        out.append([m[0], m[1], max((q[:, o].max(0) - q[:, o].min(0)).max() / 2, .05)])
    return lo, hi, out


dense = lambda f, lo, hi, cell: mesh(f, lo, hi, cell, 9000)[0]
ALL = dict(
    Desert_Truffle=lambda: write('Desert_Truffle', truffle_body, (-5, -1, -5), (5, 6.5, 5), .20, 520, [truffle_skin], truffle_cut(),
                                 spine_of(dense(truffle_body, (-5, -1, -5), (5, 6.5, 5), .2), 0, 5.0, 1), .55, 1.4),
    Honeycomb=lambda: write('Honeycomb', comb_body, (-4.5, -1, -4.5), (4.5, 3.6, 4), .12, 560, [comb_skin], comb_cut(),
                            (-3.1, 2.7, [[0, TALL / 2, 3.5]] * 16), .40, .5),
    Red_Prawn=lambda: write('Red_Prawn', prawn, (-2.8, -2.3, -5), (2.8, 2, 8.2), .14, 420, [raw_prawn, done_prawn], prawn_cut(),
                            spine_of(dense(prawn, (-2.8, -2.3, -5), (2.8, 2, 8.2), .14), -L / 2, 6.5, 2), .45, .8),
    Vanilla=lambda: write('Vanilla', pod, (-1.6, -.6, -8.2), (1.6, 2.4, 8.2), .085, 420, [pod_skin], pod_cut(),
                          spine_of(dense(pod, (-1.6, -.6, -8.2), (1.6, 2.4, 8.2), .085), -LONG / 2, LONG / 2, 2), .5, .4),
)
os.makedirs(OUT, exist_ok=True)
for k, make in ALL.items():
    if len(sys.argv) < 4 or k.lower() in sys.argv[3:]:
        make()
if len(sys.argv) < 4:
    glb.save(os.path.join(OUT, 'rare.glb'))
    with open(os.path.join(OUT, 'shapes.gd'), 'w') as o:
        o.write('extends RefCounted\n## Made by tools/art/rare.py, see assets/food/shapes.gd\n\nconst ALL := {\n' + '\n'.join(lines) + '\n}\n')
