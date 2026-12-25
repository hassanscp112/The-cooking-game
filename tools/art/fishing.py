"""Everything for fishing except the fish: hazel rod, float, and the little felt hood that is hook and bait bag in one.
   python tools/art/fishing.py SCANS_DIR game/fishing/art
Metres, Y up. The rod points along -Z, its butt at +Z, zero is where the right hand holds it. A hood points its tip along -Z, zero is where the
fish's front end sits in it, so a hood and a fish that look the same way need no moving. One picture for all, 512 x 512.
The fork, the stump and the bowl stand at the jetty's foot with their feet at y = 0. The helmet belongs to one very old carp, a metre long,
the cauldron to the giant of the Tigris: it has put its head in there as a fish does with the hoods, and never got it out again."""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scans import grade, read, small  # noqa
from sdfkit import Glb, Noise, hexc, picture, step  # noqa

SCANS, OUT = sys.argv[1:3]
os.makedirs(OUT, exist_ok=True)
S, T = 512, 256                                                        # the picture's side, and that of the photo tiles
folder = lambda n: os.path.join(SCANS, n)
lum = lambda c: c @ [.3, .59, .11]
lerp = lambda a, b, t: np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t
noise = Noise(5)
# where each thing lives in the picture: x0, y0, x1, y1
AT = dict(rod=(0, 0, 256, 48), hood=(0, 48, 144, 192), inner=(144, 48, 208, 112), float=(144, 112, 208, 176), cord=(208, 48, 256, 80), willow=(208, 80, 256, 112), bead=(208, 112, 256, 144), weed=(0, 192, 64, 256), leaf=(160, 192, 224, 256), crumbs=(64, 192, 128, 256),
          bark=(256, 0, 512, 128), top=(256, 128, 384, 256), wood=(384, 128, 512, 256), helmet=(0, 256, 256, 448), dark=(128, 192, 160, 224), copper=(256, 256, 512, 480), rag=(224, 192, 256, 256))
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

# the same stick as it comes out of the forest: a few twigs with leaves still on it. And the cord a cook winds round it
o = Loft()
o.skin(P, 'rod', turn=True)
def leaf(o, at, way, up, l=.115):
    way, up = np.asarray(way, float), np.asarray(up, float)
    way = way / np.linalg.norm(way)
    side = np.cross(way, up)
    side /= np.linalg.norm(side)
    up = np.cross(side, way)
    row = lambda q, w, h: np.array([at + way * l * q - side * w * l + up * h * l, at + way * l * q + up * (h - .12) * l, at + way * l * q + side * w * l + up * h * l])
    o.skin([row(0, .03, 0), row(.35, .38, .05), row(.70, .30, .02), row(1.0, .02, -.12)], 'leaf')


for z, a, l in ((-.55, .6, .20), (-.92, 3.4, .26), (-1.22, 1.9, .24), (-1.50, 5.2, .20), (-1.74, 2.8, .16), (-1.92, .9, .12)):
    out_ = np.array([np.cos(a), np.sin(a), 0])
    p0 = np.array([0, 0, z])
    end = p0 + out_ * l * .62 + [0, 0, -l * .75]
    o.tube([p0, p0 + out_ * l * .30 + [0, 0, -l * .22], end], [.0055, .0042, .002], 'rod', 4)
    leaf(o, end, out_ * .5 + [0, 0, -1], [-np.sin(a), np.cos(a), .3])
    leaf(o, p0 + out_ * l * .30 + [0, 0, -l * .22], out_ + [0, 0, .1], [.2, .3, -1.], .092)
o.write('Stick')
o = Loft()
loops = [[np.cos(b) * .0165, np.sin(b) * .0165, -.0075 * b / (2 * np.pi)] for b in np.linspace(0, 2 * np.pi * 9, 63)]      # nine turns towards the tip, z = 0 is where they begin
o.tube(loops, .0034, 'cord', 4)
o.write('Wrap')
u, v = grid('rod')
bark, bare = small(grade(read(folder('bark_dark-smooth')), .8, 1.25, (1.10, .95, .78)), T), small(grade(read(folder('wood_beam-rough')), .85, 1.15, (1.08, .95, .74)), T)
pick = lambda c, x, y: c[(np.asarray(y) * T).astype(int) % T, (np.asarray(x) * T).astype(int) % T]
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
CLOSED = [(.108, .060, .101, .000, .09), (.096, .053, .094, -.001, .08), (.082, .0475, .0885, -.001, .04), (.070, .0445, .0855, -.001, .015), (.056, .048, .088, -.001, .04), (.030, .054, .088, -.002, .06, 0, .02), (-.004, .055, .083, -.004, .05, 0, .035),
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
        o.tube([[np.sin(b) * .0485, np.cos(b) * .0885 - .001, .070] for b in np.arange(16) / 16 * 2 * np.pi], .0052, 'cord', 5, True)
        for x, l in ((-.010, .058), (.012, .044)):
            o.tube([[.030 + x, -.070, .068], [.036 + x * 2, -.083, .072], [.036 + x * 3, -.083 - l * .6, .074], [.034 + x * 3.4, -.083 - l, .080]], .0040, 'cord', 4)
        b = np.array([.034, -.081, .070])
        e = np.arange(6) / 6 * 2 * np.pi
        o.skin([b + [0, d, 0] + np.stack([np.cos(e) * r, 0 * e, np.sin(e) * r], 1) for d, r in ((.013, 0), (.010, .009), (0, .013), (-.010, .009), (-.013, 0))], 'bead')
    o.tube([end + q for q in np.array([[-.002, .012, .012], [0, 0, 0], [.005, -.009, -.006], [.002, -.019, -.010], [-.003, -.010, -.008], [0, 0, 0]])], .0034, 'cord', 4)      # the loop for the line
    o.write(name)


hood(CLOSED, 'Hood_Shut', False)
hood(OPEN, 'Hood_Open', True)
u, v = grid('hood')
felt = small(grade(read(folder('cloth_felt-dirty')), .5, 1.0), T)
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
cork = pick(small(grade(read(folder('bark_pine')), .8, 1.35, (1.15, .98, .75)), T), u * .8, v * .8)
c = np.where((y < .036)[..., None], cork, hexc('#ddd2b4') * (.86 + .14 * noise(np.stack([u * 30, v * 40, 0 * u], -1)))[..., None])
c = np.where(((y > .072) & (y < .104))[..., None], hexc('#a13a24') * (.85 + .2 * noise(np.stack([u * 30, v * 30, 0 * u], -1)))[..., None], c)
c = np.where((np.abs(y - .036) < .004)[..., None], c * .45, c)
c = np.where((y < -.056)[..., None], bare[:1, :1] * .8, c)
put('float', c)

# ------------------------------------------------------------ cord, willow, bead
rope = small(grade(read(folder('cloth_burlap-dense')), .8, 1.0, (1., .92, .78)), T)
u, v = grid('cord')
put('cord', pick(rope, u * .5, v * .5) * (.62 + .45 * (((u * 14 + v * 1.0) % 1) > .35))[..., None])
u, v = grid('willow')
put('willow', pick(bark, v * .4, u * 1.2) * [1.35, 1.2, .9])
u, v = grid('bead')
put('bead', pick(bare, u * .3, v * .3) * [1.05, .88, .66])

# ------------------------------------------------------------ the forked branch a rod leans in: a Y, its two arms never the same
def branch(o, line, r, k=6):
    line = np.asarray(line, float)
    return o.tube(line, r, 'bark', k)


f = Loft()
branch(f, [[.004, -.16, 0], [0, .06, .004], [.010, .26, .008], [.002, .43, 0], [-.006, .50, 0]], [.019, .020, .017, .019, .015], 7)
branch(f, [[-.004, .46, 0], [-.034, .535, .004], [-.052, .61, .010], [-.049, .69, .012]], [.014, .014, .012, .009])
branch(f, [[.002, .455, 0], [.030, .53, -.004], [.040, .585, -.008], [.055, .635, -.004]], [.013, .013, .012, .010])
f.write('Fork')

# ------------------------------------------------------------ the stump with the bait bowl on it
o = Loft()
B = np.arange(14) / 14 * 2 * np.pi
round_ = lambda r, y, wob, tilt=0.: np.stack([np.sin(B) * r * (1 + wob * np.sin(B * 3 + 1) + wob * .7 * np.sin(B * 5)), y + tilt * np.sin(B + .8), np.cos(B) * r * (1 + wob * np.sin(B * 3 + 1) + wob * .7 * np.sin(B * 5))], 1)
o.skin([round_(.275, -.06, .16), round_(.225, .03, .13), round_(.185, .12, .08), round_(.172, .26, .05), round_(.176, .385, .05, .008), round_(.168, .397, .05, .008)], 'bark')
rim = round_(.168, .397, .05, .008)
o.v.append(np.concatenate([rim, [[0, .400, 0]]]))                      # the sawn top, laid flat into its picture
o.n.append(np.tile([0., 1., 0.], (15, 1)))
o.uv.append(onto('top', np.concatenate([.5 + rim[:, 0] / .38, [.5]]), np.concatenate([.5 + rim[:, 2] / .38, [.5]])))
o.t.append(np.array([[i, (i + 1) % 14, 14] for i in range(14)]) + o.c)
o.c += 15
o.write('Stump')

b = Loft()
C = np.arange(12) / 12 * 2 * np.pi
hoop = lambda r, y, w=0.: np.stack([np.sin(C) * r, y + w * np.sin(C * 2 + 1), np.cos(C) * r], 1)
b.skin([hoop(0, 0), hoop(.045, 0), hoop(.050, .004), hoop(.078, .028), hoop(.090, .052, .002), hoop(.086, .054, .002), hoop(.074, .033), hoop(.046, .013), hoop(0, .011)], 'wood')
b.write('Bait_Bowl')
h = Loft()
h.skin([hoop(.072, .026), hoop(.060, .038, .002), hoop(.036, .046, .003), hoop(0, .050)], 'crumbs')
for i in range(7):
    a, r = i * 2.4, .014 + .0065 * i
    c = np.array([np.sin(a) * r, .049 - .012 * (r / .06) ** 1.5, np.cos(a) * r])
    e = np.arange(5) / 5 * 2 * np.pi + i
    h.skin([c + [0, -.004, 0] + np.stack([np.cos(e) * .008, 0 * e, np.sin(e) * .007], 1), c + [0, .003, 0] + np.stack([np.cos(e) * .006, 0 * e, np.sin(e) * .007], 1), np.tile(c + [0, .006, 0], (5, 1))], 'crumbs')
h.write('Bait')

# ------------------------------------------------------------ the sunken trunk: it lies along z, its thick end under water, y = 0 is the surface
o = Loft()
line = np.array([[.10, -.62, 1.9], [.04, -.40, 1.3], [0, -.16, .6], [-.03, .10, -.1], [.02, .36, -.8], [.05, .58, -1.45], [.03, .72, -1.95]])
branch(o, line, [.235, .225, .205, .195, .180, .165, .150], 9)
tip, ax = line[-1], (line[-1] - line[-2]) / np.linalg.norm(line[-1] - line[-2])      # splintered where it broke, never a flat cut
for b, l in ((.3, .30), (1.7, .16), (2.9, .24), (4.1, .10), (5.3, .20)):
    q = np.cross(ax, [0, 1, 0]); q /= np.linalg.norm(q); w = np.cross(ax, q)
    e = tip + (q * np.cos(b) + w * np.sin(b)) * .095
    o.tube([e - ax * .10, e + ax * l * .5, e + ax * l], [.055, .038, .004], 'bark', 4)
branch(o, [[.02, .20, -.45], [.26, .42, -.62], [.42, .70, -.60], [.46, .84, -.66]], [.060, .050, .036, .010], 6)      # two stumps of branches, on one side each, at different heights
branch(o, [[.02, .50, -1.25], [-.16, .66, -1.42], [-.22, .78, -1.40]], [.045, .036, .008], 5)
o.write('Trunk')

# ------------------------------------------------------------ the old carp's helmet: a plain old iron pot of a helmet, dented and rusty. One slit to look out of,
# nothing on it that goes along: a slit and a ridge would make a sign that doesn't belong here
H = [(.150, .150, .222, .000, .02), (.128, .128, .200, .000, .02), (.085, .112, .184, .000, 0, 0, .010), (.040, .112, .185, 0, 0, 0, .018), (-.010, .114, .187, 0, 0, 0, .020), (-.060, .113, .184, 0, 0, .002, .024), (-.110, .108, .174, 0, 0, .004, .028),
     (-.160, .096, .154, -.002, 0, .006, .03), (-.205, .076, .121, -.003, 0, .008, .03), (-.240, .049, .078, -.004, 0, .010, .02), (-.258, .022, .034, -.004, 0, .010)]
h = Loft()
out = [ring(*r) for r in H]
h.skin(out + [np.tile([.010, -.004, -.262], (K, 1))], 'helmet')
h.skin([ring(r[0] - .002, r[1] * k, r[2] * k, r[3]) for r, k in zip(H[:4], (.965, .95, .94, .80))] + [np.tile([0, 0, H[3][0]], (K, 1))], 'dark', flip=True)
h.tube([ring(*H[0])[i] * [1.0, 1.0, 1] for i in range(K)], .0075, 'helmet', 5, True)
slit = lambda z, g: np.array([[np.sin(b) * .1165, -np.cos(b) * .1905, z + g * np.sin((b / .95 + 1) / 2 * np.pi)] for b in np.linspace(-.95, .95, 9)])
h.tube(slit(-.052, -.016), .0070, 'helmet', 4)
h.tube(slit(-.052, .016), .0070, 'helmet', 4)
h.tube([[.010 + .017 * np.cos(b), -.004, -.270 - .017 * np.sin(b)] for b in np.arange(8) / 8 * 2 * np.pi], .0052, 'helmet', 4, True)      # the ring on top, for a feather once, now for your line
for b, l, w in ((.9, .20, .009), (1.35, .13, .007), (2.5, .16, .008), (4.4, .23, .009), (5.2, .10, .006)):                                  # waterweed
    p = np.array([np.sin(b) * .140, np.cos(b) * .212, .135])
    h.tube([p, p * [1.06, 1.06, 1] + [0, 0, l * .35], p * [1.02, 1.0, 1] + [.012, 0, l * .7], p * [1.05, 1.03, 1] + [0, 0, l]], [w, w, w * .8, w * .3], 'weed', 3)
h.write('Helmet')

u, v = grid('bark')                                                     # tubes lie along u, the stump goes round with it: bark looks right both ways
c = pick(small(grade(read(folder('bark_pine')), .85, 1.2, (1.05, .95, .84)), T), u * 1.0, v * .5)
put('bark', c * [.86, .93, .98] * (.50 + .30 * noise(np.stack([u * 7, v * 5, 0 * u], -1)))[..., None])
u, v = grid('top')
r = np.hypot(u - .5, v - .5) * 2
g = pick(bare, u * .5, v * .5)
years = .80 + .20 * np.sin((r + .05 * noise(np.stack([u * 5, v * 5, 0 * u], -1))) * 62)
c = g * [1.18, 1.05, .86] * years[..., None] * lerp(1.05, .62, step(.55, .92, r))[..., None]
c = np.where((np.abs(np.sin(np.arctan2(v - .5, u - .5) * .5 + .6)) < .012 + .012 * r)[..., None] & (r < .8)[..., None], c * .42, c)      # one crack from the heart to the bark
put('top', c)
u, v = grid('wood')
put('wood', pick(bare, u * .8, v * .6) * [.92, .78, .62] * (.72 + .4 * np.abs(np.sin(v * 9)))[..., None])
u, v = grid('crumbs')
g = noise(np.stack([u * 22, v * 22, 0 * u], -1))
put('crumbs', hexc('#cfc4ae') * (.55 + .75 * g)[..., None])             # pale: it takes the colour of what was thrown in
u, v = grid('weed')
put('weed', hexc('#3f4a22') * (.6 + .7 * noise(np.stack([u * 9, v * 30, 0 * u], -1)))[..., None])
u, v = grid('leaf')                                                     # hazel in autumn: yellow, green along the veins
vein = np.minimum(np.abs(u - .5) * 3, np.abs(((v * 6 + np.abs(u - .5) * 3) % 1) - .5) * 2.4)
k_ = (step(.05, .8, vein) * (.4 + .6 * noise(np.stack([u * 4, v * 4, 0 * u], -1))))[..., None]
put('leaf', hexc('#5d6426') * (1 - k_) + hexc('#a87f2c') * k_)
u, v = grid('dark')
put('dark', np.zeros(u.shape + (3,)) + hexc('#0b0a09'))
u, v = grid('helmet')
a = (u - .5) * 2 * np.pi                                                # 0 is where the face would be
base = .55 + .5 * noise.fbm(np.stack([np.cos(a) * 3, np.sin(a) * 3, v * 9], -1), 1., 4)
c = hexc('#5c584f') * base[..., None]
rust = step(.42, .66, noise.fbm(np.stack([np.cos(a) * 2.2 + 5, np.sin(a) * 2.2, v * 6], -1), 1., 4) + .25 * (v < .12) + .18 * np.exp(-((v - .47) / .07) ** 2))
c = lerp(c, np.stack([.30 * base + .05, .155 * base + .03, .080 * base + .015], -1), (rust * .92)[..., None])
spots = noise(np.stack([u * 60, v * 60, 0 * u], -1))
c = np.where((spots > .80)[..., None], c * .55, c)
run = [r[0] for r in H] + [-.262]                                       # where along the skin a ring lies, 0..1
L = np.concatenate([[0], np.cumsum([np.linalg.norm(ring(*H[i + 1]) - ring(*H[i]), axis=1).mean() for i in range(len(H) - 1)]), ])
tot = L[-1] + np.linalg.norm(ring(*H[-1]) - [.010, -.004, -.262], axis=1).mean()
place = lambda z: np.interp(-z, [-q for q in run[:-1]], L / tot)
eye = place(-.052)
bow = np.cos(np.clip(np.abs(a) / .95, 0, 1) * np.pi / 2)
hole = (np.abs(a) < .93) & (np.abs(v - eye) < .034 * bow)
c = np.where(hole[..., None], hexc('#050505'), c)
c = np.where((np.abs(v - place(.128)) < .008)[..., None], c * .5, c)
riv = np.hypot(((u * 16) % 1 - .5) / 16 * .95, (v - place(.107)) * .5) < .0085
c = np.where(riv[..., None], hexc('#8d8676') * base[..., None] * 1.1, c)
put('helmet', c)

# ------------------------------------------------------------ the giant's cauldron: a camp kettle of beaten copper, green with age, squeezed narrow by a big neck.
# Zero is where the front of the fish sits in it. Its bow hangs forward over the bottom: there your line is tied, and there one takes hold and pulls
C_ = [(.150, .121, .166, .004), (.140, .127, .172, .004), (.122, .112, .157, .003), (.092, .110, .155, .002, 0, 0, .010), (.050, .124, .170, 0, 0, 0, .020), (-.010, .136, .184, -.002, 0, .002, .026), (-.070, .138, .186, -.004, 0, .003, .030),
      (-.125, .128, .173, -.005, 0, .004, .034), (-.168, .106, .144, -.004, 0, .005, .030), (-.196, .072, .098, -.003, 0, .005, .02), (-.208, .034, .046, -.002, 0, .005)]
h = Loft()
h.skin([ring(*r) for r in C_] + [np.tile([.005, -.002, -.211], (K, 1))], 'copper')
h.skin([ring(r[0] - .001, r[1] * k, r[2] * k, r[3]) for r, k in zip(C_[:6], (.95, .93, .93, .93, .80, .70))] + [np.tile([0, 0, C_[6][0]], (K, 1))], 'dark', flip=True)
h.tube([ring(*C_[1])[i] for i in range(K)], .0085, 'copper', 5, True)
bow = [[.004 + .010 * np.sin(b * 2), np.sin(b) * .196 + .002, .064 - np.cos(b) * .352] for b in np.linspace(-1.50, 1.50, 15)]      # from an eye above over the bottom to an eye below
h.tube(bow, .0085, 'helmet', 5)
for y in (.180, -.176):                                                 # the eyes it hangs in
    h.tube([[np.cos(b) * .004, y + np.sin(b) * .017, .060 + np.cos(b) * .017] for b in np.arange(7) / 7 * 2 * np.pi], .0070, 'copper', 4, True)
for i in range(11):                                                     # what is stuffed in round its neck: old wet cloth and weed
    b = i / 11 * 2 * np.pi + .25 * np.sin(i * 5.)
    q = np.array([np.sin(b) * .104, np.cos(b) * .150 + .003, .128])
    out_ = np.array([np.sin(b), np.cos(b), 0])
    l = .030 + .022 * (.5 + .5 * np.sin(i * 7.3))
    h.tube([q - [0, 0, .03], q + out_ * .006 + [0, 0, l * .5], q - out_ * .004 + [.004 * np.sin(i), -.010, l]], [.021, .018, .005], 'rag', 4)
for b, l, w in ((.7, .30, .012), (1.5, .17, .010), (2.3, .24, .011), (3.5, .13, .009), (4.3, .33, .012), (5.4, .20, .010)):      # waterweed
    p = np.array([np.sin(b) * .122, np.cos(b) * .168, .140])
    h.tube([p, p * [1.10, 1.06, 1] + [0, 0, l * .35], p * [.98, 1.0, 1] + [.012, 0, l * .7], p * [1.02, 1.03, 1] + [0, 0, l]], [w, w, w * .8, w * .3], 'weed', 3)
h.write('Cauldron')
u, v = grid('copper')
a = (u - .5) * 2 * np.pi
beaten = small(grade(read(folder('copper_pot-stained'), (.03, .60, .43, .98)), .82, .66, (1.10, .84, .66)), T)
c = pick(beaten, np.abs(u * 2 - 1) * 1.0, v * 1.0)                      # there and back again, so it closes where it meets itself
cell = 15.                                                              # hammer marks, in rows that are shifted
row = np.floor(v * 13)
hx, hy = (u * cell + .5 * (row % 2)) % 1 - .5, (v * 13) % 1 - .5
mark = np.hypot(hx, hy)
c = c * (1.07 - .17 * step(.12, .62, mark) + .10 * np.exp(-(((hx + .16) ** 2 + (hy + .16) ** 2) / .018)))[..., None]
soot = step(.50, .92, v + .22 * (noise.fbm(np.stack([np.cos(a) * 2, np.sin(a) * 2, v * 6], -1), 1., 3) - .5))      # it hung over many fires
c = lerp(c, hexc('#1d1713') * (.7 + .6 * noise(np.stack([np.cos(a) * 9, np.sin(a) * 9, v * 22], -1)))[..., None], soot[..., None] * .72)
f_ = noise.fbm(np.stack([np.cos(a) * 2.4 + 9, np.sin(a) * 2.4, v * 5], -1), 1., 4)
green = step(.44, .72, f_ + .16 * step(.20, .05, v) + .10 * step(.35, .62, mark))
c = lerp(c, np.stack([.17 + .08 * f_, .27 + .12 * f_, .22 + .10 * f_], -1), green[..., None] * .72)
run_ = step(.62, .80, noise(np.stack([np.cos(a) * 7, np.sin(a) * 7, 0 * u], -1))) * step(.65, .25, v)      # green tears down from its rim
c = lerp(c, hexc('#5f8574') * .82, run_[..., None] * .45)
c = np.where((np.abs(v - .115) < .010)[..., None], c * .5, c)           # shade under the lip
put('copper', c)
u, v = grid('rag')
put('rag', pick(rope, u * .6, v * .8) * [.60, .58, .46] * (.55 + .6 * noise(np.stack([u * 5, v * 14, 0 * u], -1)))[..., None])

if __name__ == "__main__":
    glb.save(os.path.join(OUT, 'tackle.glb'))
    picture(os.path.join(OUT, "tackle.png"), sheet)
