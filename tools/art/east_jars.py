"""The jars of the far trader's stall: a squat jug of sesame oil, a small bowl of Sichuan pepper, painted on one picture from CC0 scans.
   python3 tools/art/east_jars.py SCANS_DIR game/east/art
Metres, Y up, zero in the middle of the underside. The helpers are those of spices.py.
Content: the jug is wide and low with an ear, so that nobody takes it for a wine jar. No rim has four or eight corners."""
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



def grain(scale, seed, w=40):
    q = np.random.default_rng(seed).random((w * scale, w * scale))
    from scipy import ndimage
    q = ndimage.gaussian_filter(q, scale * .42, mode='wrap')[::scale, ::scale]
    return (q - q.min()) / (q.max() - q.min())



hexc = lambda h: np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255
mix = lambda a, b, t: a + (b - a) * t
v = lambda h: (np.arange(h) + .5) / h
around = lambda w: np.arange(w) / w * 2 * np.pi


def glazed(w, h, over, under, line, rim, seed=0., run=.05):
    """two glazes: the dark one was poured over the pale clay from above and stopped in runs. `line`: how far down it came"""
    clay = tile('clay_fired-pot', w, h, .55, 1., (1, 1, 1), (0, .42, .98, .62))
    g = lum(clay) / lum(clay).mean()
    a = around(w)
    edge = line + run * (.6 * np.sin(a * 3 + seed) + .4 * np.sin(a * 7 + seed * 2)) + run * .5 * np.maximum(np.sin(a * 11 + seed), 0) ** 3
    k = step(-.012, .012, v(h)[:, None] - edge[None, :])
    c = mix(hexc(over)[None, None] * (.72 + .28 * g[..., None]), hexc(under)[None, None] * g[..., None], k[..., None])
    c = mix(c, hexc(under)[None, None] * .55, (.6 * np.exp(-((v(h)[:, None] - edge[None, :]) / .014) ** 2))[..., None])      # thick and pale where it stopped
    return shaded(c, .40, rim, .22, .80, .15)


P_SESAME = put(0, 0, glazed(128, 80, '#43301f', '#a9895c', .78, .43, 1.))
P_BOWL = put(128, 0, glazed(128, 48, '#6f8a78', '#8e7150', .86, .50, 2., .03))      # a thin green glaze
P_EAR = put(128, 48, tile('clay_fired-pot', 40, 32, .5, .46, (1.05, .86, .66), (0, .42, .4, .62)))
q, q2, q3 = grain(3, 1), grain(3, 2), grain(4, 3)
husk = mix(hexc('#5a2117'), hexc('#9a4a2c'), np.clip(q, 0, 1)[..., None])
husk = np.where((q2 > .70)[..., None], hexc('#c08a5a'), husk)                            # the pale inside of a husk that looks up
husk = np.where((q3 < .24)[..., None], hexc('#1c1210'), husk)                            # and now and then a black seed
P_HUSK = put(168, 48, husk)
P_ONE = put(208, 48, tile('clay_fired-pot', 24, 24, 1.1, .62, (1.25, .70, .52), (.4, .42, .8, .62)))

glb = Glb()
mat = glb.material('Jars')


def save(name, m):
    a, n, u, t = m.done()
    glb.add(name, a, n, u, t, mat)
    print('%-14s %4d triangles, %s' % (name, len(t), np.round(a.max(0) - a.min(0), 3)))


def lip(y0, y1, far):
    def bend(P, a):
        """the rim drawn out into a lip towards -X, away from the ear"""
        k = step(y0, y1, P[..., 1])
        near = np.exp(-((a - np.pi) / .40) ** 2)[None, :]
        out = P.copy()
        out[..., 0] -= far * k * near
        out[..., 1] += far * .3 * k * near
        out[..., 2] *= 1 - .30 * k * near
        return out
    return bend


m = Mesh()
lathe(m, [(0, .0), (.040, .0), (.044, .004), (.063, .018), (.070, .036), (.064, .055), (.046, .071), (.031, .081), (.028, .090), (.033, .104), (.035, .110),
          (.032, .111), (.028, .103), (.023, .090), (.024, .080), (.0, .076)], P_SESAME, 15, .010, 1., lip(.078, .108, .020))
bar(m, [(.029, .100, 0), (.050, .109, 0), (.074, .100, 0), (.085, .078, 0), (.081, .054, 0), (.064, .040, 0)], [.0078, .0080, .0082, .0082, .0080, .0090], P_EAR, 6, 1.35)
save('Sesame_Jug', m)

m = Mesh()
lathe(m, [(0, .0), (.022, .0), (.025, .006), (.030, .009), (.047, .022), (.053, .038), (.0535, .044), (.050, .045), (.046, .038), (.040, .027)], P_BOWL, 15, .010, 4.)
heap(m, .0450, .032, .014, P_HUSK, 3.)
r = np.random.default_rng(8)
for i in range(26):                                                                          # husks that lie on top: little split balls, open upwards or to a side
    a, d = i * 2.39996, .040 * np.sqrt((i + .5) / 26)
    o = np.array([np.cos(a) * d, .032 + .014 * (1 - (d / .045) ** 1.6) + .0012, np.sin(a) * d])
    R = r.uniform(.0030, .0038)
    t = np.linspace(0, 2 * np.pi, 7)
    A, B = np.linalg.qr(r.normal(size=(3, 3)))[0][:2]
    C = np.cross(A, B)
    if C[1] < 0:
        C = -C
    P = np.stack([o + (np.cos(t)[:, None] * A + np.sin(t)[:, None] * B) * R * k + C * R * h for k, h in ((.05, -.9), (.85, -.35), (.95, .35), (.62, .30), (.05, -.45))])
    U = uv(P_ONE, np.broadcast_to(t / (2 * np.pi), P.shape[:2]), np.broadcast_to(np.array([.9, .7, .5, .2, .1])[:, None], P.shape[:2]))
    m.grid(P, U)
save('Sichuan_Bowl', m)


# ------------------------------------------------------------ a nest of dry rice noodles, as it lies in a basket or a shop (in the kitchen it is noodles/bundle.gd)
def nest_picture(n=128, k=4):
    from PIL import ImageDraw
    r = np.random.default_rng(12)
    p = Image.new('RGB', (n * k, n * k), (74, 66, 54))
    d = ImageDraw.Draw(p)
    for i in range(150):
        out = r.uniform(.30, .80) * .5
        b, c = r.uniform(0, 2 * np.pi), (.5 - out) * .80
        a = r.uniform(0, 2 * np.pi) + np.linspace(0, r.uniform(2.5, 5.5), 40)
        x = (.5 + np.cos(b) * c + np.cos(a) * out * (1 + .12 * np.sin(a * .7 + i))) * n * k
        y = (.5 + np.sin(b) * c + np.sin(a) * out * (1 + .12 * np.sin(a * .7 + i))) * n * k
        deep = .55 + .45 * i / 150
        col = np.array([205, 204, 196]) * deep * r.uniform(.92, 1.04)
        q = list(zip(x, y))
        d.line(q, fill=tuple(int(t) for t in col * .58), width=int(5.6 * k * n / 128), joint='curve')
        d.line(q, fill=tuple(int(t) for t in col), width=int(3.4 * k * n / 128), joint='curve')
    return np.asarray(p.resize((n, n), Image.LANCZOS), float) / 255


P_NEST = put(0, 88, nest_picture())
strip = np.ones((12, 24, 3)) * np.array([.79, .785, .75])
strip[:2] *= .60
strip[-2:] *= .60
P_STRIP = put(136, 96, strip)
m = Mesh()
a = np.arange(16) / 15 * 2 * np.pi
line = [(.054, .001), (.061, .008), (.060, .018), (.050, .028), (.032, .034), (.0, .030)]
P = np.stack([np.stack([np.cos(a) * r * (1 + .03 * np.sin(a * 3 + i)), np.full_like(a, y) + .0015 * np.sin(a * 5 + i * 2) * (r > 0), np.sin(a) * r * (1 + .03 * np.sin(a * 3 + i))], -1) for i, (r, y) in enumerate(line)])
far = np.array([1.0, .96, .88, .72, .46, .0])[:, None]
m.grid(P, uv(P_NEST, .5 + np.cos(a)[None] * .5 * far, .5 + np.sin(a)[None] * .5 * far))
r = np.random.default_rng(4)
for i in range(9):                                                                           # a few that stand off it
    out, b = r.uniform(.026, .040), i * 2.39996
    c = (.058 - out)
    t = r.uniform(0, 6.28) + np.linspace(0, r.uniform(2.6, 4.6), 13)
    x, z = np.cos(b) * c + np.cos(t) * out, np.sin(b) * c + np.sin(t) * out
    d = np.hypot(x, z)
    y = np.interp(d, [0, .032, .050, .060, .066], [.031, .0345, .029, .019, .010]) + .0015 + .0012 * np.sin(t * 2 + i)
    n = np.stack([np.cos(t), np.zeros_like(t), np.sin(t)], -1)
    q = np.stack([x, y, z], -1)
    lean = np.array([0, 1, 0]) * np.clip((d - .040) / .025, 0, 1)[:, None] * -.0022
    P = np.stack([q - n * .0026 - lean, q + n * .0026 + lean])
    U = uv(P_STRIP, np.broadcast_to(np.linspace(0, 1, 13), (2, 13)), np.array([[0.], [1.]]) * np.ones((1, 13)))
    m.grid(P, U, (0, 1, 0))
save('Noodle_Nest', m)
picture(os.path.join(OUT, 'jars.png'), img)
glb.save(os.path.join(OUT, 'jars.glb'))
