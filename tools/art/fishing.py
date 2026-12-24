"""Everything for fishing except the fish: hazel rod, float, and the little felt hood that is hook and bait bag in one.
   python tools/art/fishing.py SCANS_DIR game/fishing/art
Metres, Y up. The rod points along -Z, its butt at +Z, zero is where the right hand holds it. A hood points its tip along -Z, zero is where the
fish's front end sits in it, so a hood and a fish that look the same way need no moving. One picture for all, 256 x 256."""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scans import grade, read, small  # noqa
from sdfkit import Glb, Noise, hexc, picture, step  # noqa

SCANS, OUT = sys.argv[1:3]
os.makedirs(OUT, exist_ok=True)
S = 256
folder = lambda n: os.path.join(SCANS, n)
lum = lambda c: c @ [.3, .59, .11]
lerp = lambda a, b, t: np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t
noise = Noise(5)
# where each thing lives in the picture: x0, y0, x1, y1
AT = dict(rod=(0, 0, 256, 48), hood=(0, 48, 144, 192), inner=(144, 48, 208, 112), float=(144, 112, 208, 176), cord=(208, 48, 256, 80), willow=(208, 80, 256, 112), bead=(208, 112, 256, 144), spare=(0, 192, 256, 256))
sheet = np.zeros((S, S, 3))
glb = Glb()
mat = glb.material('Tackle')


def put(name, img):
    x0, y0, x1, y1 = AT[name]
    sheet[y0:y1, x0:x1] = img


def grid(name):
    """u across, v down, 0..1, one value for every dot of this part of the picture"""
    x0, y0, x1, y1 = AT[name]
    v, u = np.meshgrid((np.arange(y1 - y0) + .5) / (y1 - y0), (np.arange(x1 - x0) + .5) / (x1 - x0), indexing='ij')
    return u, v


def onto(name, u, v):
    x0, y0, x1, y1 = AT[name]
    return np.stack([(x0 + .5 + np.clip(u, 0, 1) * (x1 - x0 - 1)) / S, (y0 + .5 + np.clip(v, 0, 1) * (y1 - y0 - 1)) / S], -1)


class Loft:
    """rings of points; one skin over them, u around and v along"""
    def __init__(self):
        self.v, self.n, self.uv, self.t, self.c = [], [], [], [], 0

    def skin(self, P, name, flip=False, vs=None, turn=False):
        P = np.asarray(P, float)
        m, k = P.shape[:2]
        N = np.zeros_like(P)
        for i in range(m - 1):
            for j in range(k):
                a, b, c, d = P[i, j], P[i, (j + 1) % k], P[i + 1, j], P[i + 1, (j + 1) % k]
                q = np.cross(d - a, c - b)
                for w in ((i, j), (i, (j + 1) % k), (i + 1, j), (i + 1, (j + 1) % k)):
                    N[w] += q
        for e in (0, -1):
            if np.ptp(P[e], axis=0).max() < 1e-6:
                N[e] = N[e].sum(0)
        N /= np.maximum(np.linalg.norm(N, axis=-1, keepdims=True), 1e-12)
        mid = P.mean(1, keepdims=True)
        s = np.sign(np.einsum('ijk,ijk->', N, P - mid)) or 1.
        s = -s if flip else s
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=-1).mean(1))])
        w = np.repeat(run / run[-1] if vs is None else np.asarray(vs, float), k + 1)
        u = np.tile(np.arange(k + 1) / k, m)
        v = np.concatenate([P, P[:, :1]], 1).reshape(-1, 3)
        n = np.concatenate([N, N[:, :1]], 1).reshape(-1, 3) * s
        t = []
        for i in range(m - 1):
            for j in range(k):
                a = i * (k + 1) + j
                b, c, d = a + 1, a + k + 1, a + k + 2
                for f in ((a, b, d), (a, d, c)):
                    q = v[list(f)]
                    g = np.cross(q[1] - q[0], q[2] - q[0])
                    if np.linalg.norm(g) > 1e-12:
                        t.append(f if g @ n[list(f)].sum(0) > 0 else f[::-1])
        self.v.append(v)
        self.n.append(n)
        self.uv.append(onto(name, w, u) if turn else onto(name, u, w))
        self.t.append(np.array(t) + self.c)
        self.c += len(v)
        return self

    def tube(self, line, r, name, k=5, closed=False):
        """a cord or a stick along a line of points"""
        line = np.asarray(line, float)
        m = len(line)
        r = np.broadcast_to(r, m)
        way = np.gradient(line, axis=0) if not closed else np.roll(line, -1, 0) - np.roll(line, 1, 0)
        way /= np.linalg.norm(way, axis=1, keepdims=True)
        up = np.array([.31, .9, .2])
        P = []
        for i in range(m):
            x = np.cross(up, way[i])
            x /= np.linalg.norm(x)
            y = np.cross(way[i], x)
            a = np.arange(k) / k * 2 * np.pi
            P.append(line[i] + r[i] * (np.cos(a)[:, None] * x + np.sin(a)[:, None] * y))
        if closed:
            P.append(P[0])
        else:
            P = [np.tile(line[0], (k, 1))] + P + [np.tile(line[-1], (k, 1))]
        return self.skin(P, name, turn=True)

    def write(self, name):
        v, n, uv, t = np.concatenate(self.v), np.concatenate(self.n), np.concatenate(self.uv), np.concatenate(self.t)
        glb.add(name, v, n, uv, t, mat)
        print('%-12s %4d triangles, %s to %s mm' % (name, len(t), (v.min(0) * 1000).round(), (v.max(0) * 1000).round()))


# ------------------------------------------------------------ the rod: a hazel stick, a bit crooked, the bark cut away where one holds it
LONG, BUTT = 2.05, .42
zs = np.concatenate([np.linspace(BUTT, -.12, 6), np.linspace(-.30, -LONG, 13)])
rod = Loft()
P = []
for i, z in enumerate(zs):
    q = (BUTT - z) / (BUTT + LONG)
    r = (.0165 * (1 - q) ** .8 + .0042) * (1 + .10 * np.sin(q * 41) * (q > .25))
    a = np.arange(7) / 7 * 2 * np.pi
    c = np.array([.012 * np.sin(q * 9.) * q, .010 * np.sin(q * 6.5 + 1.) * q, z])
    P.append(c + np.stack([np.cos(a) * r, np.sin(a) * r, 0 * a], 1))
P = [np.tile(P[0].mean(0), (7, 1))] + P + [np.tile(P[-1].mean(0), (7, 1))]
rod.skin(P, 'rod', turn=True)
tip = P[-1][0]
loops = [tip + [np.cos(b) * .008, np.sin(b) * .008, .02 + .004 * b] for b in np.arange(0, 12.6, 1.05)]      # cord wound round the end
rod.tube(loops, .0032, 'cord', 4)
rod.write('Rod')
u, v = grid('rod')
bark, bare = small(grade(read(folder('bark_dark-smooth')), .8, 1.25, (1.10, .95, .78)), S), small(grade(read(folder('wood_beam-rough')), .85, 1.15, (1.08, .95, .74)), S)
pick = lambda c, x, y: c[(np.asarray(y) * S).astype(int) % S, (np.asarray(x) * S).astype(int) % S]
c = pick(bark, v * .5, u * 3.)
c = lerp(c, c * [1.5, 1.45, 1.3], step(.60, .75, noise(np.stack([u * 60, v * 4, 0 * u], -1)))[..., None] * .5)       # pale spots, as hazel has
edge = .36 + .015 * np.sin(v * 13)
c = lerp(pick(bare, v * .3, u * 2.), c, step(edge - .01, edge + .01, u)[..., None])
c = np.where((np.abs(u - edge) < .006)[..., None], c * .45, c)
for k in (.52, .68, .83):                                              # knots
    c = np.where((np.abs(u - k) < .008)[..., None], c * .55, c)
put('rod', c * (.72 + .28 * np.sin(v * np.pi))[..., None])

# ------------------------------------------------------------ the hood
K = 24
A = np.arange(K) / K * 2 * np.pi
FOLDS = 7


def ring(z, w, h, y=0., ruffle=0., x=0., lump=0.):
    f = 1 + ruffle * np.sin(A * FOLDS + .6) + .45 * ruffle * np.sin(A * 4 + 2.) + lump * np.sin(A * 3 + z * 55) + .7 * lump * np.sin(A * 2 - z * 38 + 1)
    return np.stack([x + np.sin(A) * w * f, y + np.cos(A) * h * f, z + .06 * ruffle * np.cos(A * 5) + .10 * lump * np.sin(A * 2 + 1)], 1)


# z, half width, half height, y, folds, x, dents: soft old felt, its tip has lain bent for years
CLOSED = [(.108, .060, .098, .003, .10), (.096, .053, .089, .004, .10), (.082, .046, .082, .005, .05), (.070, .0425, .078, .005, .02), (.056, .047, .081, .004, .06), (.030, .054, .085, .000, .07, 0, .02), (-.004, .055, .083, -.004, .05, 0, .035),
          (-.036, .054, .078, -.003, .02, .001, .05), (-.068, .049, .068, -.001, 0, .003, .06), (-.098, .042, .055, .002, 0, .006, .07), (-.124, .036, .044, .003, 0, .011, .05), (-.146, .025, .031, .001, 0, .017, .06),
          (-.166, .024, .028, -.007, 0, .023, .05), (-.184, .017, .019, -.020, 0, .028, .05), (-.198, .010, .011, -.035, 0, .031)]
OPEN = [(.105, .074, .074, 0, .0), (.085, .070, .072, 0, .03, 0, .02), (.055, .064, .068, 0, .04, 0, .03), (.012, .060, .064, .001, .03, 0, .04), (-.034, .053, .058, .002, .0, .001, .05), (-.068, .047, .051, .003, 0, .003, .06),
        (-.098, .040, .044, .003, 0, .006, .07), (-.124, .034, .036, .003, 0, .011, .05), (-.146, .024, .026, .001, 0, .017, .06), (-.166, .023, .025, -.007, 0, .023, .05), (-.184, .016, .018, -.020, 0, .028, .05), (-.198, .010, .011, -.035, 0, .031)]


def hood(rings, name, open_):
    o = Loft()
    out = [ring(*r) for r in rings]
    end = np.array([.033, -.050, -.206])
    out.append(np.tile(end, (K, 1)))
    o.skin(out, 'hood')
    lining = [ring(r[0] - .001, r[1] * k, r[2] * k, *r[3:5]) for r, k in zip(rings[:6], (.985, .93, .88, .84, .78, .60))]
    lining.append(np.tile([0, 0, rings[7][0]], (K, 1)))
    o.skin(lining, 'inner', flip=True)
    if open_:                                                          # a ring of willow keeps it open
        o.tube([[np.sin(b) * .075, np.cos(b) * .075, .100] for b in np.arange(14) / 14 * 2 * np.pi], .0062, 'willow', 5, True)
    else:                                                              # the cord, pulled tight, and its two ends with a wooden bead
        o.tube([[np.sin(b) * .0465, np.cos(b) * .0815 + .005, .070] for b in np.arange(16) / 16 * 2 * np.pi], .0052, 'cord', 5, True)
        for x, l in ((-.010, .058), (.012, .044)):
            o.tube([[.030 + x, -.062, .068], [.036 + x * 2, -.076, .072], [.036 + x * 3, -.076 - l * .6, .074], [.034 + x * 3.4, -.076 - l, .080]], .0040, 'cord', 4)
        b = np.array([.034, -.074, .070])
        e = np.arange(6) / 6 * 2 * np.pi
        o.skin([b + [0, d, 0] + np.stack([np.cos(e) * r, 0 * e, np.sin(e) * r], 1) for d, r in ((.013, 0), (.010, .009), (0, .013), (-.010, .009), (-.013, 0))], 'bead')
    o.tube([end + q for q in np.array([[-.002, .012, .012], [0, 0, 0], [.005, -.009, -.006], [.002, -.019, -.010], [-.003, -.010, -.008], [0, 0, 0]])], .0034, 'cord', 4)      # the loop for the line
    o.write(name)


hood(CLOSED, 'Hood_Shut', False)
hood(OPEN, 'Hood_Open', True)
u, v = grid('hood')
felt = small(grade(read(folder('cloth_felt-dirty')), .5, 1.0), S)
g = lum(pick(felt, u * 1.1, v * 1.1))
g = np.clip(1 + (g / g.mean() - 1) * 1.5, .5, 1.6)
a = u * 2 * np.pi
fold = np.sin(a * FOLDS + .6) * step(.50, .08, v) + .5 * np.sin(a * 4 + 2) * step(.6, .1, v)      # the same folds as in the shape, darker in the deep
c = hexc('#b9b2a6') * g[..., None]                                     # pale: every hood gets its colour in the game
c = c * (1 + .30 * fold)[..., None]
long = noise.fbm(np.stack([np.cos(a) * 2.2, np.sin(a) * 2.2, v * 9], -1), 1., 3)
c = c * (.62 + .76 * step(.25, .75, long))[..., None]                  # worn and faded in places
c = c * (.70 + .36 * step(-1, .8, np.cos(a)))[..., None]               # lighter from above
for k, w in ((.60, .5), (.70, .7), (.79, .8), (.87, .6)):              # creases across, where the tip bends
    c = c * (1 - .42 * w * np.exp(-((v - k - .018 * np.sin(a * 2 + k * 40)) / .011) ** 2) * step(-.5, .6, np.sin(a * 1 + k * 9)))[..., None]
c = np.where((np.abs(v - .016) < .011)[..., None], c * .55, c)         # the hem, and big stitches along it
c = np.where(((np.abs(v - .045) < .010) & ((u * 24) % 1 < .5))[..., None], hexc('#efe2bd'), c)
c = c * (1 - .55 * np.exp(-((v - .118) / .022) ** 2))[..., None]       # deep shade under the cord
seam = np.abs(((u + .5) % 1) - .5)                                      # one seam along the top
c = np.where((seam < .007)[..., None], c * .45, c)
c = np.where(((seam < .030) & (seam > .007) & ((v * 26) % 1 < .32) & (v > .15))[..., None], hexc('#efe2bd') * .9, c)
for x0, y0, w, h, col in ((.30, .44, .085, .085, '#9c8a62'), (.74, .30, .07, .06, '#6f6a5c')):      # patches
    px, py = (u - x0) / w, (v - y0) / h
    on = np.maximum(np.abs(px + .12 * py), np.abs(py - .1 * px))
    c = np.where((on < 1)[..., None], hexc(col) * g[..., None], c)
    c = np.where(((on > .80) & (on < 1.16) & (((px - py) * 3.2) % 1 < .5))[..., None], hexc('#2b2218'), c)
wet = step(.30, .85, noise.fbm(np.stack([np.cos(a) * 3, np.sin(a) * 3, v * 6], -1), 1., 3) + (v - .5) * .3)
c = lerp(c, c * [.70, .68, .62], wet[..., None] * .55)
put('hood', c)
u, v = grid('inner')
put('inner', hexc('#6d6250') * (lum(pick(felt, u, v)) / lum(felt).mean())[..., None] * lerp(.85, .10, step(0., .55, v))[..., None])

# ------------------------------------------------------------ the float: a fat turnip of cork with a painted stub, big enough for a far look
f = Loft()
e = np.arange(8) / 8 * 2 * np.pi
f.skin([np.stack([np.cos(e) * r, 0 * e + y, np.sin(e) * r], 1) for y, r in ((-.115, .0), (-.108, .007), (-.070, .009), (-.052, .026), (-.022, .044), (.006, .046), (.028, .030), (.040, .019), (.085, .017), (.130, .020), (.140, .012), (.142, .0))], 'float',
       vs=np.array([-.115, -.110, -.070, -.052, -.022, .006, .028, .040, .085, .130, .140, .142]) / .257 + .4475)
f.write('Float')
u, v = grid('float')
y = v * .257 - .115
cork = pick(small(grade(read(folder('bark_pine')), .8, 1.35, (1.15, .98, .75)), S), u * .8, v * .8)
c = np.where((y < .036)[..., None], cork, hexc('#ddd2b4') * (.86 + .14 * noise(np.stack([u * 30, v * 40, 0 * u], -1)))[..., None])
c = np.where(((y > .072) & (y < .104))[..., None], hexc('#a13a24') * (.85 + .2 * noise(np.stack([u * 30, v * 30, 0 * u], -1)))[..., None], c)
c = np.where((np.abs(y - .036) < .004)[..., None], c * .45, c)
c = np.where((y < -.056)[..., None], bare[:1, :1] * .8, c)
put('float', c)

# ------------------------------------------------------------ cord, willow, bead
rope = small(grade(read(folder('cloth_burlap-dense')), .8, 1.0, (1., .92, .78)), S)
u, v = grid('cord')
put('cord', pick(rope, u * .5, v * .5) * (.62 + .45 * (((u * 14 + v * 1.0) % 1) > .35))[..., None])
u, v = grid('willow')
put('willow', pick(bark, v * .4, u * 1.2) * [1.35, 1.2, .9])
u, v = grid('bead')
put('bead', pick(bare, u * .3, v * .3) * [1.05, .88, .66])
if __name__ == "__main__":
    glb.save(os.path.join(OUT, 'tackle.glb'))
    picture(os.path.join(OUT, "tackle.png"), sheet)
