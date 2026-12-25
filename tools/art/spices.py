"""Small things of the pantry: salt cellar, two spice bowls, tasting spoon, oil cruet, honey pot, all turned or bent from simple lines,
painted on one picture from CC0 scans.
   python3 tools/art/spices.py SCANS_DIR game/pantry/art
Metres, Y up, zero in the middle of the underside. The spoon lies along Z, its bowl at -Z, zero in the middle of its handle.
Content: the cruet is squat like a small teapot, so that nobody takes it for a wine bottle. No rim has four or eight corners."""
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scans import grade, read, small  # noqa
from sdfkit import Glb, Noise, picture  # noqa

SCANS, OUT = sys.argv[1:3]
os.makedirs(OUT, exist_ok=True)
S = 256
img = np.zeros((S, S, 3))
rng = np.random.default_rng(5)
N = Noise(9)
lum = lambda c: c @ [.3, .59, .11]
step = lambda a, b, x: np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1))


def tile(name, w, h, sat=1., bright=1., tint=(1, 1, 1), crop=None):
    c = grade(read(os.path.join(SCANS, name), crop), sat, bright, tint)
    return np.asarray(Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8)).resize((w, h), Image.LANCZOS), float) / 255


def put(x, y, c):
    img[y:y + c.shape[0], x:x + c.shape[1]] = c
    return x, y, c.shape[1], c.shape[0]


def uv(box, u, v):
    x, y, w, h = box
    return np.stack([(x + .6 + np.clip(u, 0, 1) * (w - 1.2)) / S, (y + .6 + np.clip(v, 0, 1) * (h - 1.2)) / S], -1)


class Mesh:
    def __init__(self):
        self.v, self.u, self.t, self.k = [], [], [], 0

    def grid(self, P, U, up=None):
        """`up`: this side is the one to see, without it the outside"""
        r, k = P.shape[:2]
        i, j = np.meshgrid(np.arange(r - 1), np.arange(k - 1), indexing='ij')
        a = (i * k + j).ravel()
        t = np.concatenate([np.stack([a, a + 1, a + k + 1], -1), np.stack([a, a + k + 1, a + k], -1)])
        q = (P.reshape(-1, 3) - P.reshape(-1, 3).mean(0))[t]
        if (np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]) * (q[:, 0] if up is None else np.array(up))).sum() < 0:
            t = t[:, ::-1]
        self.t.append(t + self.k)
        self.v.append(P.reshape(-1, 3)), self.u.append(U.reshape(-1, 2))
        self.k += r * k

    def done(self):
        v, u, t = np.concatenate(self.v), np.concatenate(self.u), np.concatenate(self.t)
        f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
        ok = np.linalg.norm(f, axis=1) > 1e-12
        t, f = t[ok], f[ok]
        key = np.unique(np.round(v, 5), axis=0, return_inverse=True)[1].ravel()       # seams are soft as well
        n = np.zeros((key.max() + 1, 3))
        for i in range(3):
            np.add.at(n, key[t[:, i]], f)
        n = n[key]
        return v, n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9), u, t


def lathe(m, line, box, seg=15, wob=.012, seed=0., bend=None):
    """a turned wall from the outside of the foot over the rim to the middle inside; `line`: [(radius, height)]"""
    line = np.array(line, float)
    a = np.arange(seg + 1) / seg * 2 * np.pi
    far = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(line, axis=0).T))])
    P = np.zeros((len(line), seg + 1, 3))
    for i, (r, y) in enumerate(line):
        rr = r * (1 + wob * np.sin(a * 2 + seed + y * 30) + wob * .6 * np.sin(a * 3 + seed * 2.3))
        P[i] = np.stack([np.cos(a) * rr, np.full_like(a, y), np.sin(a) * rr], -1)
    if bend:
        P = bend(P, a)
    U = uv(box, np.broadcast_to(a / (2 * np.pi), P.shape[:2]), 1 - np.broadcast_to((far / far[-1])[:, None], P.shape[:2]))
    m.grid(P, U)


def heap(m, r, y, high, box, seed=0, rings=4, seg=15):
    """what is in it, a loose heap, a little dented where somebody took some"""
    a = np.arange(seg + 1) / seg * 2 * np.pi
    P = np.zeros((rings + 1, seg + 1, 3))
    for i in range(rings + 1):
        q = r * (1 - i / rings)
        x, z = np.cos(a) * q, np.sin(a) * q
        h = high * (1 - (q / r) ** 1.6) + (1 - (q / r) ** 4) * high * .5 * np.sin(x * 90 + seed) * np.cos(z * 80 + seed * 2)
        h = h - high * .8 * np.exp(-((x - r * .35) ** 2 + (z + r * .3) ** 2) / (r * .38) ** 2) * (1 - (q / r) ** 4)
        P[i] = np.stack([x, y + h, z], -1)
    U = uv(box, P[..., 0] / r * .5 + .5, P[..., 2] / r * .5 + .5)
    m.grid(P, U, (0, 1, 0))


def bar(m, line, wide, box, seg=6, flat=1.):
    """a handle: a bent bar through these points; `wide`: radius at every point"""
    c = np.array(line, float)
    t = np.gradient(c, axis=0)
    t /= np.linalg.norm(t, axis=1, keepdims=True)
    side = np.array([0, 0, 1.])
    a = np.arange(seg + 1) / seg * 2 * np.pi
    P = np.zeros((len(c), seg + 1, 3))
    for i in range(len(c)):
        up = np.cross(side, t[i])
        P[i] = c[i] + np.cos(a)[:, None] * side * wide[i] * flat + np.sin(a)[:, None] * up * wide[i]
    U = uv(box, np.broadcast_to(a / (2 * np.pi), P.shape[:2]), np.broadcast_to(np.linspace(0, 1, len(c))[:, None], P.shape[:2]))
    m.grid(P, U)


# ------------------------------------------------------------ paint: v runs from the middle inside (0) over the rim to the foot (1)
def shaded(c, dark_in=.45, rim=.5, light=.18, foot=.75, stains=.25):
    h, w = c.shape[:2]
    v = (np.arange(h) + .5) / h
    k = np.where(v < rim, dark_in + (1 - dark_in) * step(0, rim, v), foot + (1 - foot) * (1 - step(rim + .1, 1., v)))
    k = k + light * np.exp(-((v - rim) / .035) ** 2)
    c = c * k[:, None, None]
    a = np.arange(w) / w * 2 * np.pi
    drip = np.sin(a * 5 + 2 * np.sin(a * 2)) * .5 + .5
    return c * (1 - stains * (drip[None, :] * step(rim, 1, v)[:, None])[..., None])


red = tile('clay_fired-pot', 128, 48, .8, .86, (1.06, .92, .80), (0, .66, .98, .98))
red2 = tile('clay_fired-pot', 128, 48, .75, .66, (1.05, .95, .84), (0, .66, .98, .98))[:, ::-1]
pale = tile('clay_fired-pot', 128, 72, .8, 1.0, (1.05, .98, .84), (0, .42, .98, .62))
dark = tile('clay_fired-pot', 128, 72, .9, .62, (.86, 1.0, .62), (0, .42, .98, .62))        # olive glaze
wood = tile('wood_oiled-worn-table', 128, 48, .75, 1.45, (1.03, .98, .90))
P_WOOD = put(0, 0, shaded(wood, .55, .52))
P_RED = put(128, 0, shaded(red, .5, .5))
P_RED2 = put(128, 48, shaded(red2, .5, .5))
g = shaded(dark, .35, .42, .2, .8)
v = (np.arange(72) + .5) / 72                                                              # the glaze stops above the foot, bare clay below
a = np.arange(128) / 128 * 2 * np.pi
edge = .80 + .025 * np.sin(a * 3 + 1) + .018 * np.sin(a * 7)
bare = step(-.01, .015, v[:, None] - edge[None, :])[..., None]
P_CRUET = put(0, 48, g * (1 - bare) + shaded(np.asarray(Image.fromarray((red * 255).astype(np.uint8)).resize((128, 72)), float) / 255, .35, .42) * bare)
P_HONEY = put(0, 120, shaded(pale, .4, .46, .15, .72, .35))
spoon = tile('wood_oiled-worn-table', 128, 40, .6, 2.0, (1.02, .99, .90))
sx = (np.arange(128) + .5) / 128
P_SPOON = put(128, 96, spoon * (1 - .42 * (1 - step(.0, .16, sx)))[None, :, None])         # the bowl's end is dark from years of soup
P_GRIP = put(128, 136, tile('clay_fired-pot', 40, 40, .9, .62, (.86, 1.0, .62), (0, .42, .4, .62)))
P_GRIP2 = put(168, 136, tile('clay_fired-pot', 40, 40, .8, .95, (1.05, .98, .84), (.4, .42, .8, .62)))


def grain(scale, seed, w=40):
    q = np.random.default_rng(seed).random((w * scale, w * scale))
    from scipy import ndimage
    q = ndimage.gaussian_filter(q, scale * .42, mode='wrap')[::scale, ::scale]
    return (q - q.min()) / (q.max() - q.min())


base = tile('food_flour-close', 40, 40, .4, 1., (1, 1, 1))
b = lum(base) / lum(base).mean()
q, q2, q3 = grain(3, 1), grain(3, 2), grain(4, 3)
salt = np.stack([.60 + .17 * q, .585 + .17 * q, .55 + .16 * q], -1) * (b[..., None] * .5 + .5)
salt = np.where((q2 > .78)[..., None], [.84, .83, .79], salt) * np.where((q3 < .2)[..., None], .80, 1.)
P_SALT = put(0, 196, salt)
pep = np.array([.20, .155, .115]) * (.7 + .7 * q)[..., None]
pep = np.where((q2 > .72)[..., None], [.42, .36, .27], pep) * np.where((q3 < .25)[..., None], .45, 1.)
P_PEPPER = put(40, 196, pep)
tur = np.array([.84, .50, .06]) * (.80 + .28 * q)[..., None] * (b[..., None] * .5 + .5)
P_TURMERIC = put(80, 196, tur * np.where((q3 < .22)[..., None], .84, 1.))
hon = np.array([.62, .30, .035]) * (.85 + .15 * q)[..., None]
P_IN = put(120, 196, hon)

glb = Glb()
mat = glb.material('Spices')


def save(name, m):
    v, n, u, t = m.done()
    glb.add(name, v, n, u, t, mat)
    print('%-14s %4d triangles, %s' % (name, len(t), np.round(v.max(0) - v.min(0), 3)))


m = Mesh()                                                                                  # a turned wooden cellar, wide and low
lathe(m, [(0, .0), (.046, .0), (.050, .004), (.047, .012), (.058, .024), (.066, .040), (.066, .053), (.062, .057), (.057, .054), (.056, .040)], P_WOOD, 17, .006, 1.)
heap(m, .0565, .043, .016, P_SALT, 1.)
save('Salt_Cellar', m)
for name, clay, stuff, seed in (('Pepper_Bowl', P_RED2, P_PEPPER, 2.), ('Turmeric_Bowl', P_RED, P_TURMERIC, 4.)):
    m = Mesh()
    lathe(m, [(0, .0), (.024, .0), (.027, .005), (.040, .016), (.049, .031), (.052, .043), (.050, .046), (.046, .043), (.044, .032)], clay, 15, .016, seed)
    heap(m, .0445, .034, .017, stuff, seed)
    save(name, m)


def spout(P, a):
    """the rim drawn out into a lip towards -X, away from the handle, as if pinched with two fingers"""
    k = step(.095, .128, P[..., 1])
    near = np.exp(-((a - np.pi) / .42) ** 2)[None, :]
    out = P.copy()
    out[..., 0] -= .020 * k * near
    out[..., 1] += .006 * k * near
    out[..., 2] *= 1 - .35 * k * near
    return out


m = Mesh()
lathe(m, [(0, .0), (.034, .0), (.038, .004), (.052, .022), (.060, .045), (.056, .068), (.040, .088), (.026, .100), (.023, .110), (.028, .124), (.030, .130),
          (.027, .131), (.024, .124), (.019, .110), (.018, .098), (.0, .094)], P_CRUET, 15, .012, 3., spout)
bar(m, [(.024, .117, 0), (.045, .124, 0), (.066, .112, 0), (.074, .088, 0), (.068, .064, 0), (.052, .050, 0)], [.0075, .0075, .0078, .0078, .0076, .0085], P_GRIP, 6, 1.35)
save('Oil_Cruet', m)


def lip(P, a):
    k = step(.090, .108, P[..., 1])
    near = np.exp(-(np.minimum(a, 2 * np.pi - a) / .5) ** 2)[None, :]
    out = P.copy()
    out[..., 0] += .013 * k * near
    return out


m = Mesh()
lathe(m, [(0, .0), (.042, .0), (.046, .004), (.064, .024), (.072, .050), (.067, .078), (.054, .093), (.052, .100), (.057, .109),
          (.053, .110), (.048, .101), (.050, .092), (.061, .076), (.064, .050), (.0, .046)], P_HONEY, 17, .012, 5., lip)
for s in (1., -1.):                                                                         # two small ears
    k = Mesh()
    bar(k, [(-.012, .088, s * .055), (-.012, .090, s * .074), (0., .084, s * .080), (.012, .090, s * .074), (.012, .088, s * .055)], [.006] * 5, P_GRIP2, 5)
    m.v += k.v; m.u += k.u; m.t += [t + m.k for t in k.t]; m.k += k.k
save('Honey_Pot', m)

m = Mesh()                                                                                  # the spoon: a hollow oval that runs out into a flat handle
z = np.array([-.150, -.146, -.134, -.116, -.098, -.084, -.074, -.062, -.02, .05, .11, .130, .136])
w = np.array([.000, .012, .021, .0245, .021, .013, .0075, .0062, .0060, .0066, .0082, .0070, .000])
deep = np.array([0, .003, .0095, .0125, .0095, .003, 0, 0, 0, 0, 0, 0, 0])
thick = np.array([.001, .0035, .0045, .005, .005, .006, .0062, .0055, .005, .005, .005, .004, .001])
rise = np.array([.0045, .003, .0005, 0, .001, .005, .009, .012, .014, .013, .010, .009, .009])
x = np.linspace(-1, 1, 7)
top = np.stack([np.stack([x * w[i], rise[i] + deep.max() + thick[i] * .5 - deep[i] * (1 - x ** 2), np.full(7, z[i])], -1) for i in range(len(z))])
low = np.stack([np.stack([x * w[i], rise[i] + deep.max() - thick[i] * .5 * np.sqrt(np.clip(1 - x ** 2, 0, 1)) + thick[i] * .5 * np.abs(x) ** 3 - deep[i] * (1 - x ** 2), np.full(7, z[i])], -1) for i in range(len(z))])
along = np.broadcast_to(((z - z[0]) / (z[-1] - z[0]))[:, None], top.shape[:2])
across = np.broadcast_to(x[None], top.shape[:2])
m.grid(top, uv(P_SPOON, along, across * .22 + .26), (0, 1, 0))
m.grid(low, uv(P_SPOON, along, across * .22 + .74), (0, -1, 0))
save('Tasting_Spoon', m)
picture(os.path.join(OUT, 'spices.png'), img)
glb.save(os.path.join(OUT, 'spices.glb'))
