"""Everything that gets cut: a closed skin, and a picture of what is inside.   python make_food.py SCANS_DIR OUT_DIR

A piece remembers where it sat in the whole vegetable, so its cut faces are painted by place, whatever way the knife went:
  disc     carrot, onion, meat: a photo of a cut disc, as wide as the vegetable is there (the `spine` says where its middle is and how wide)
  profile  mushroom: a picture of the middle, by distance from the axis and height
One picture for each food, 256 x 256: the skin in the upper half, the inside below left."""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scans import Scan, grade, read, small  # noqa
from sdfkit import Glb, Noise, bake, hexc, mesh, normals_of, occlusion, picture, step, unwrap  # noqa

SCANS, OUT = sys.argv[1:3]
os.makedirs(OUT, exist_ok=True)
S = 256
BIG = 1.28                                 # food is a little larger than life, like the tools: it is what the game is about
folder = lambda n: os.path.join(SCANS, n)
raw = lambda n, f='colour': np.asarray(Image.open(os.path.join(folder(n), f + '.jpg')).convert('RGB'), float) / 255
lum = lambda c: c @ [.3, .59, .11]
mix = lambda a, b, t: np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t      # t comes ready to spread over the colours


def size(c, w, h):
    return np.asarray(Image.fromarray((np.clip(c, 0, 1) * 255 + .5).astype(np.uint8)).resize((w, h), Image.LANCZOS), float) / 255


def pick(c, x, y):
    """soft look-up in a picture, in pixels"""
    return np.stack([ndimage.map_coordinates(c[..., k], [y, x], order=1, mode='nearest') for k in range(3)], -1)


def discs(name):
    """every cut disc in a scan: middle, and how far it reaches in 256 directions"""
    on = np.asarray(Image.open(os.path.join(folder(name), 'opacity.jpg')).convert('L'), float) > 128
    lab, n = ndimage.label(ndimage.binary_opening(on, iterations=3))
    out = []
    for k in range(1, n + 1):
        m = lab == k
        if m.sum() < 8000:
            continue
        cy, cx = ndimage.center_of_mass(m)
        a = np.arange(256) / 256 * 2 * np.pi
        r = np.array([max(q for q in range(10, 260) if m[int(np.clip(cy + np.sin(b) * q, 0, 1023)), int(np.clip(cx + np.cos(b) * q, 0, 1023))]) for b in a])
        out.append((cx, cy, ndimage.gaussian_filter1d(r, 2, mode='wrap')))
    return sorted(out, key=lambda d: (round(d[1] / 200), d[0]))


def round_disc(c, d, px, keep=.965):
    """one disc of a scan, pulled into a true circle that fills a square picture (a bit more, so the edge never shows)"""
    Y, X = np.meshgrid(np.linspace(-1.06, 1.06, px * 4), np.linspace(-1.06, 1.06, px * 4), indexing='ij')
    a, s = np.arctan2(Y, X), np.minimum(np.hypot(X, Y), 1.0) * keep
    r = np.interp(a % (2 * np.pi), np.arange(257) / 256 * 2 * np.pi, np.append(d[2], d[2][0])) * s
    return size(pick(c, d[0] + np.cos(a) * r, d[1] + np.sin(a) * r), px, px)


# ------------------------------------------------------------ shapes: rings along a line, always closed
class Body:
    """rings: list of (centre 3, right 3, up 3, radius of every spoke). First and last ring shrink to a point"""
    def __init__(self, rings, k):
        P = []
        for c, x, y, r in rings:
            a = np.arange(k) / k * 2 * np.pi
            P.append(np.asarray(c) + np.outer(np.cos(a) * r, x) + np.outer(np.sin(a) * r, y))
        P = np.array(P)
        P[0], P[-1] = P[0].mean(0), P[-1].mean(0)
        n = len(P)
        N = np.zeros_like(P)                                  # one normal for every place, so the seam can't be seen
        for i in range(n - 1):
            for j in range(k):
                a, b, c, d = P[i, j], P[i, (j + 1) % k], P[i + 1, j], P[i + 1, (j + 1) % k]
                m = np.cross(d - a, c - b)
                for q in ((i, j), (i, (j + 1) % k), (i + 1, j), (i + 1, (j + 1) % k)):
                    N[q] += m
        N[0], N[-1] = N[0].sum(0), N[-1].sum(0)
        N /= np.maximum(np.linalg.norm(N, axis=-1, keepdims=True), 1e-12)
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=-1).mean(1))])
        self.v = np.concatenate([P, P[:, :1]], 1).reshape(-1, 3)
        self.n = np.concatenate([N, N[:, :1]], 1).reshape(-1, 3)
        self.u = np.tile(np.arange(k + 1) / k, n)
        self.w = np.repeat(run / run[-1], k + 1)              # 0..1 along the skin
        t = []
        for i in range(n - 1):
            for j in range(k):
                a = i * (k + 1) + j
                b, c, d = a + 1, a + k + 1, a + k + 2
                if i > 0:
                    t.append((a, b, d))
                if i < n - 2:
                    t.append((a, d, c))
        self.t = np.array(t)
        q = self.v[self.t]
        if np.einsum('ij,ij->i', q[:, 0], np.cross(q[:, 1], q[:, 2])).sum() < 0:      # outside is outside
            self.t = self.t[:, ::-1]
        g = np.cross(self.v[self.t[:, 1]] - self.v[self.t[:, 0]], self.v[self.t[:, 2]] - self.v[self.t[:, 0]])
        if np.einsum('ij,ij->i', g, self.n[self.t[:, 0]]).sum() < 0:
            self.n = -self.n

    def add(self, o, uv):
        """another closed body in the same skin; its picture is one spot of the sheet"""
        self.t = np.concatenate([self.t, o.t + len(self.v)])
        self.extra = np.concatenate([getattr(self, 'extra', np.zeros((0, 2))), np.stack([uv[0] + (uv[2] - uv[0]) * o.u, uv[1] + (uv[3] - uv[1]) * o.w], -1)])
        self.v, self.n = np.concatenate([self.v, o.v]), np.concatenate([self.n, o.n])

    def cut_ends(self):
        """both ends flat and open, as the butcher's knife left them: uv.x -1 shows what is inside"""
        k = round(1 / self.u[1])
        last = len(self.v) - (k + 1)
        for mid, ring, way in ((0, k + 1, -1), (last, last - (k + 1), 1)):
            hub = (self.t >= mid) & (self.t < mid + k + 1)
            mine = hub.any(1)
            fan = self.t[mine]
            at, new = np.unique(fan, return_inverse=True)
            self.t = np.concatenate([self.t[~mine], new.reshape(-1, 3) + len(self.v)])
            self.v = np.concatenate([self.v, self.v[at]])
            self.n = np.concatenate([self.n, np.tile([0, 0, way], (len(at), 1))])
            self.extra = np.concatenate([getattr(self, 'extra', np.zeros((0, 2))), np.tile([-1.0, 0.0], (len(at), 1))])

    def uv(self):
        """skin: the whole width, upper half of the sheet"""
        m = np.stack([(self.u * (S - 1) + .5) / S, (self.w * (S / 2 - 3) + 1.5) / S], -1)
        return np.concatenate([m, getattr(self, 'extra', np.zeros((0, 2)))])


glb = Glb()
mat = glb.material('Food')
notes = []


def write(name, body, skin, inside, spine, more=''):
    sheet = np.zeros((S, S, 3))
    sheet[:S // 2] = skin
    p = inside.shape[0]
    sheet[S // 2:S // 2 + p, :p] = inside
    body.v = np.round(body.v * BIG, 6)
    spine = (spine[0] * BIG, spine[1] * BIG, [np.asarray(s) * BIG for s in spine[2]])
    glb.add(name, body.v, body.n, body.uv(), body.t, mat)
    picture(os.path.join(OUT, name.lower() + '.png'), body.touch(sheet) if hasattr(body, 'touch') else sheet)
    q = body.v[body.t]
    vol = np.einsum('ij,ij->i', q[:, 0], np.cross(q[:, 1], q[:, 2])).sum() / 6
    notes.append('\t%s = {from = %.4f, to = %.4f, volume = %.3e, spine = [%s]%s},' % (
        name.lower(), spine[0], spine[1], vol, ', '.join('Vector3(%.4f, %.4f, %.4f)' % tuple(s) for s in spine[2]), more))
    print('%-9s %4d triangles, %3.0f cm3, %s to %s' % (name, len(body.t), vol * 1e6, (body.v.min(0) * 1000).round(), (body.v.max(0) * 1000).round()))


wob = lambda a, *w: sum(k * np.sin(a * n + f) for n, k, f in w)
turn = lambda k: np.arange(k) / k * 2 * np.pi


# ------------------------------------------------------------ carrot: along Z, the thick end at +Z
def carrot():
    K, L0, L1 = 16, -.100, .066
    zs = np.array([0, .004, .018, .050, .10, .17, .25, .33, .41, .49, .57, .65, .73, .81, .88, .94, .975, .995, 1.0])
    R = lambda t: .0018 + .0186 * np.clip(t, 0, 1) ** .62
    end = lambda t: np.sqrt(np.clip(1 - ((t - .93) / .072).clip(0, 1) ** 2, .02, 1)) * np.sqrt(np.clip(t / .02, .0, 1))
    mid = lambda t: np.array([.0040 * np.sin(t * 5.2 + .4), 0, 0])
    rings, spine = [], []
    low = lambda t: R(t) * (1 + .03 * np.sin(t * 31) + .025 * np.sin(t * 13 + 1))
    for t in zs:
        r = low(t) * end(t) * (1 + wob(turn(K), (2, .025, t * 4), (3, .018, 1 + t * 7), (5, .012, t * 11)))
        c = mid(t) + [0, low(t) * 1.0 + .0004 + .0035 * (1 - t) ** 3, L0 + (L1 - L0) * t]
        rings.append((c, [1, 0, 0], [0, 1, 0], r))
    b = Body(rings, K)
    top = mid(1) + [0, low(1), 0]
    for x, y, h, k in ((-.005, .003, .017, .0042), (.004, .005, .013, .0040), (.001, -.004, .020, .0044), (.007, -.002, .010, .0034), (-.004, -.005, .011, .0034)):
        a, z = top + [x * .7, y * .7, L1 - .006], top + [x * 1.5, y * 1.5, L1 + h]
        d = (z - a) / np.linalg.norm(z - a)
        e = np.cross([0, 1, 0], d)
        e /= np.linalg.norm(e)
        b.add(Body([(a + (z - a) * q, e, np.cross(d, e), np.full(5, k * m)) for q, m in ((0, .1), (.02, 1), (.55, .82), (.97, .74), (1, .1))], 5), (.52, .52, .72, .72))
    ts = np.linspace(0, 1, 16)
    spine = (L0, L1, [np.append((mid(t) + [0, low(t) + .0004 + .0035 * (1 - t) ** 3, 0])[:2], max(low(t), .003)) for t in ts])
    # skin: the outer band of nine real slices, laid around the carrot; creases from old wood
    c = raw('food_carrot-cut')
    D = discs('food_carrot-cut')
    skin = np.zeros((256, 512, 3))
    for i in range(256):
        f = i / 256 * 9
        for d, w in ((D[int(f) % 9], 1 - f % 1), (D[(int(f) + 1) % 9], f % 1)):
            a = np.linspace(0, 2 * np.pi, 512, endpoint=False) + int(f) * 1.7
            r = np.interp(a % (2 * np.pi), np.arange(257) / 256 * 2 * np.pi, np.append(d[2], d[2][0])) * (.80 + .10 * abs((f % 1) - .5))
            skin[i] += pick(c, d[0] + np.cos(a) * r, d[1] + np.sin(a) * r) * step(0, 1, w)
    lines = []                                                     # creases run around it: the grain of old wood, lying down, coarse and fine
    for n, crop, soft in (('wood_grey-raw', (.1, .1, .6, .35), 26), ('bark_dead-trunk', None, 30)):
        g = lum(read(folder(n), crop, 512))
        g = g.T if n == 'wood_grey-raw' else g
        lines.append((g / ndimage.gaussian_filter(g, soft))[:256])
    skin = skin * np.clip(.25 + .75 * lines[0], .45, 1.25)[..., None] * np.clip(.65 + .35 * lines[1], .6, 1.15)[..., None]
    skin = grade(skin, 1.18, 1.0, (1.02, .90, .72))
    v = np.linspace(0, 1, 256)[:, None, None]
    skin = mix(skin, skin * [.62, .55, .5], step(.10, .0, v) * .8)                                    # the thin end is dirty
    skin = mix(skin, skin * [.60, .74, .42], step(.90, .97, v))                                        # greenish shoulder
    skin = size(skin, S, S // 2)
    inside = grade(round_disc(raw('food_carrot-cut'), D[0], 96), 1.12, 1.12, (1.03, .96, .82))
    stalk = grade(read(folder('leaves_ivy'), (.09, .13, .24, .28), 64), .95, .95, (1.0, 1., .72))
    b.touch = lambda s: _patch(s, stalk, 130, 130, 60)
    write('Carrot', b, skin, inside, spine)


def _patch(sheet, c, x, y, n):
    sheet[y:y + n, x:x + n] = size(c, n, n)
    return sheet


# ------------------------------------------------------------ onion: upright on its root, neck up
SK1 = ([60, 120, 200, 300, 400, 480, 540], [55, 30, 18, 20, 45, 85, 150])


def onion():
    K, H = 20, .088
    prof = [(0, .0), (.0005, .0060), (.0020, .0135), (.0060, .0235), (.0130, .0318), (.0220, .0365), (.0320, .0383), (.0420, .0368), (.0510, .0320), (.0585, .0245),
            (.0640, .0165), (.0690, .0100), (.0750, .0062), (.0810, .0050), (.0860, .0056), (H, .0040), (H, 0)]
    ys, rs = np.array(prof).T
    mid = lambda y: np.array([.0035 * step(.055, .088, y) ** 2 * 1.6, 0, .0020 * step(.06, .088, y)])
    rings = []
    for y, r in prof:
        a = turn(K)
        w = 1 + step(.004, .02, y) * step(.075, .05, y) * wob(a, (5, .014, .6), (3, .016, 2), (2, .02, .4)) + step(.066, .075, y) * wob(a, (4, .16, y * 60), (7, .10, 1))
        rings.append((mid(y) + [0, y, 0], [1, 0, 0], [0, 0, 1], r * w))
    b = Body(rings, K)
    t = np.linspace(0, H, 16)
    spine = (0, H, [np.array([mid(y)[0], mid(y)[2], max(np.interp(y, ys, rs), .0035)]) for y in t])
    # skin: four stretches of real onion paper between its natural edges, veins from pole to pole
    c = read(folder('food_onion'), None, 1024)
    k = 512 / 500
    Yt = np.linspace(66, 535, 256)
    line = lambda pts, x0: np.interp(Yt, *np.array(pts, float).T) * k + x0
    parts = [
        (line([(60, 62), (120, 38), (200, 26), (300, 28), (400, 52), (480, 95), (540, 160)], 0), line([(60, 226), (120, 244), (180, 250), (220, 242), (260, 232), (320, 224), (380, 230), (480, 256), (540, 264)], 0)),
        (line([(60, 264), (120, 280), (200, 280), (260, 264), (320, 254), (380, 258), (430, 268), (480, 282), (540, 290)], 0), line([(60, 330), (110, 336), (170, 366), (200, 398), (300, 404), (400, 396), (450, 384), (500, 360), (540, 325)], 0)),
        (line([(60, 262), (100, 244), (160, 222), (240, 206), (320, 172), (400, 150), (460, 147), (540, 150)], 420), line([(60, 300), (100, 330), (160, 400), (240, 392), (300, 376), (400, 350), (460, 300), (500, 275), (540, 222)], 420)),
        (line([(60, 60), (160, 40), (240, 25), (320, 20), (400, 30), (460, 45), (540, 60)], 420), line([(60, 205), (100, 204), (160, 182), (240, 166), (320, 132), (400, 119), (540, 120)], 420))]
    W = 512
    skin, sum_ = np.zeros((256, W, 3)), np.zeros((256, W, 1))
    for i, (l, r) in enumerate(parts):
        for x in range(-24, W // 4 + 24):
            q = np.clip((x + 24) / (W / 4 + 48), 0, 1)
            w = step(0, 48, x + 24) * step(W / 4 + 24, W / 4 - 24, x)
            X = l + (r - l) * q
            col = pick(c, X, Yt * k + 420)
            skin[:, (i * W // 4 + x) % W] += col * w
            sum_[:, (i * W // 4 + x) % W] += w
    skin = (skin / np.maximum(sum_, 1e-3))[::-1]                       # the scan stands on its neck
    lo = ndimage.gaussian_filter(skin, (40, 40, 0), mode=('nearest', 'wrap', 'nearest'))
    skin = np.clip(skin - lo * .55 + lo.mean((0, 1)) * .55, 0, 1)
    skin = np.clip((skin - skin.mean((0, 1))) * 1.9 + skin.mean((0, 1)), 0, 1)
    skin = grade(skin, .92, 1.0, (1.0, .80, .80))                   # a red-brown onion
    v = np.linspace(0, 1, 256)[:, None, None]
    root = grade(read(folder('food_onion'), (.845, .875, .925, .965), 256), .6, .85, (1.05, .95, .8))
    rr = np.concatenate([root, root[:, ::-1]], 1)
    skin = mix(skin, rr, step(.085, .045, v))
    skin = mix(skin, skin * [1.05, .92, .70] * 1.05, step(.76, .86, v))
    skin = mix(skin, skin * .55, step(.90, 1., v))
    skin = size(skin, S, S // 2)
    # inside: seven coats, thick ones outside; the grain is real onion paper, seen along the coat
    n = 128
    Y, X = np.meshgrid(np.linspace(-1.06, 1.06, n * 3), np.linspace(-1.06, 1.06, n * 3), indexing='ij')
    s, a = np.hypot(X, Y), np.arctan2(Y, X)
    s = s * (1 + .012 * np.sin(a * 3 + .5) + .010 * np.sin(a * 5 + 2) * s)
    edge = np.array([.0, .13, .25, .375, .505, .645, .795, .955, 1.2])
    grain = lum(size(read(folder('food_onion'), (.66, .52, .80, .80), 512), 512, 512))
    grain = grain / ndimage.gaussian_filter(grain, 40)
    gr = ndimage.map_coordinates(grain, [(s * 420) % 511, ((a / np.pi + 1) * 700) % 511], order=1)
    i = np.clip(np.searchsorted(edge, s.ravel(), side='right').reshape(s.shape) - 1, 0, 7)
    e0, e1 = edge[i], edge[np.minimum(i + 1, 8)]
    q = (s - e0) / (e1 - e0)
    flesh = mix(hexc('#d9dba0'), hexc('#f3ead9'), step(.15, .6, s)[..., None])
    c = flesh * (1 - .10 * step(.55, 1, q) - .03 * step(.3, 0, q))[..., None]                         # each coat is a little darker towards its outer side
    c = mix(c, hexc('#b96a86'), (np.exp(-((1 - q) * (e1 - e0) / .016) ** 2) * step(.12, .5, s) * .85)[..., None])
    c = mix(c, hexc('#8f8f5c'), (np.exp(-((1 - q) * (e1 - e0) / .012) ** 2) * step(.5, .1, s) * .6)[..., None])
    c = mix(c, hexc('#fffaf0'), (np.exp(-(q * (e1 - e0) / .020) ** 2) * .55 * (i > 0))[..., None])
    c = c * np.clip(.45 + .55 * gr, .75, 1.12)[..., None]
    paper = grade(read(folder('food_onion'), (.66, .52, .80, .80), 64), 1.1, .9, (1.1, .8, .75)).mean((0, 1))
    c = mix(c, paper, step(.955, .972, s)[..., None])
    write('Onion', b, skin, size(c, n, n), spine)


# ------------------------------------------------------------ mushroom: a brown forest mushroom, upright
def mushroom():
    K = 18
    prof = [(0, 0), (.0004, .0085), (.004, .0128), (.012, .0136), (.022, .0118), (.031, .0106), (.0345, .0112),       # stem
            (.0352, .0165), (.0330, .0235), (.0298, .0290),                                                              # under the cap: the gills
            (.0300, .0318), (.0345, .0330), (.0420, .0310), (.0495, .0255), (.0555, .0175), (.0588, .0085), (.0597, 0)]
    bend = lambda y: np.array([.0030 * step(.0, .036, y), 0, .0015 * step(0, .036, y)])
    rings = []
    for i, (y, r) in enumerate(prof):
        a = turn(K)
        cap = i >= 7
        w = 1 + (wob(a, (2, .03, .7), (3, .025, 2), (5, .012, .2)) if cap else wob(a, (2, .05, y * 40), (3, .03, 1)))
        dy = wob(a, (2, .0012, 1.3), (3, .0009, .2)) * (r / .033) if cap and i < 14 else 0 * a
        c = bend(y) + [0, y, 0]
        rings.append((c, [1, 0, 0], [0, 0, 1], r * w))
        rings[-1] = rings[-1] + (dy,)
    b = _wavy(rings, K)
    # skin along the line: stem 0..35 %, gills to 50 %, cap the rest
    pale = lambda s, n: grade(size(read(folder('food_flour'), None, 512), n, n), s, 1., (1.0, .93, .80))
    fibre = lum(read(folder('wood_beam-rough'), None, 512))
    fibre = fibre / ndimage.gaussian_filter(fibre, 30)
    run = np.concatenate([[0], np.cumsum([np.hypot(prof[i + 1][0] - prof[i][0], prof[i + 1][1] - prof[i][1]) for i in range(len(prof) - 1)])])
    run /= run[-1]
    a0, a1 = run[6], run[10]
    v = np.linspace(0, 1, 512)[:, None, None]
    stem = pale(1.1, 512) * np.clip(.35 + .65 * fibre, .5, 1.15)[..., None] * .92
    stem = mix(stem, stem * [.55, .45, .35], step(.13, .0, v) * .9)
    u = np.arange(512)[None, :, None] / 512
    gill = mix(hexc('#5d3b2b'), hexc('#c39a7b'), (.5 + .5 * np.cos(u * 2 * np.pi * 46)) ** 1.0) * np.clip(.4 + .6 * fibre.T, .6, 1.2)[..., None]
    hide = read(folder('leather_wrinkled'), (.45, .1, .95, .6), 512)
    hide = np.concatenate([hide, hide[:, ::-1]], 1)[:, ::2]
    spots = lum(read(folder('bark_pale-rough'), None, 512))
    spots = spots / ndimage.gaussian_filter(spots, 40)
    cap = grade(hide, .80, 1.12, (1.02, .90, .80)) * np.clip(.55 + .45 * spots, .6, 1.15)[..., None]
    cap = mix(mix(cap, hexc('#d9b48c'), .32), cap * .80, step(a1 + .02, 1., v))                          # paler at the rim, dark on top
    skin = mix(mix(stem, gill, step(a0 - .004, a0 + .004, v)), cap, step(a1 - .015, a1 + .01, v))
    skin = size(skin, S, S // 2)
    # the middle: x = distance from the axis 0..36 mm, y = height 62..-2 mm
    n = 96
    Hh, Rr = np.meshgrid(np.linspace(.062, -.002, n * 3), np.linspace(0, .036, n * 3), indexing='ij')
    path = np.array([(r, y) for y, r in prof])
    from matplotlib.path import Path
    inside = Path(np.concatenate([path, [[0, .0597]]])).contains_points(np.stack([Rr.ravel(), Hh.ravel()], -1)).reshape(Rr.shape)
    dist = ndimage.distance_transform_edt(inside, sampling=(.064 / (n * 3), .036 / (n * 3)))
    flour = size(read(folder('food_flour-close'), None, 512), n * 3, n * 3)
    flour = flour / ndimage.gaussian_filter(flour, (30, 30, 0))
    c = np.ones((n * 3, n * 3, 3)) * hexc('#efe2cb') * np.clip(flour, .8, 1.15)
    c = c * np.clip(.62 + .38 * np.repeat(size(fibre[..., None].repeat(3, -1) * .7, n * 3, n * 3)[:, :, :1], 3, -1) / .7, .8, 1.08)
    c = mix(c, hexc('#cdb190'), (step(.0035, .0010, dist) * .65)[..., None])                               # a darker line under the skin
    # gills hang under the flesh of the cap
    under = np.interp(Rr, [.0112, .0165, .0235, .0290, .0318], [.0345, .0352, .0330, .0298, .0300])
    g = step(.0118, .0128, Rr) * step(.0318, .0305, Rr) * step(.0062, .0054, Hh - under - (.0318 - Rr) * .06)
    stripe = .5 + .5 * np.cos(Rr / .0021 * 2 * np.pi)
    c = mix(c, mix(hexc('#5b3a2c'), hexc('#a67a5e'), stripe[..., None]), g[..., None])
    c = mix(c, hexc('#d8c1a0'), (np.exp(-(Rr / .0022) ** 2) * step(.034, .028, Hh) * .5)[..., None])       # the looser middle of the stem
    c = mix(c, hexc('#7a5236'), (step(.0011, .0004, dist) * step(.031, .034, Hh))[..., None])
    write('Mushroom', b, skin, size(c, n, n), (0, .0597, [np.array([bend(y)[0], bend(y)[2], .036]) for y in np.linspace(0, .0597, 16)]), ', profile = true')


def _wavy(rings, k):
    b = Body([r[:4] for r in rings], k)
    v = b.v.reshape(len(rings), k + 1, 3)
    for i, r in enumerate(rings):
        v[i, :, 1] += np.append(r[4], r[4][0]) if i < len(rings) - 1 else 0
    b.v = v.reshape(-1, 3)
    return b


# ------------------------------------------------------------ meat: a small roast of beef, boned, along Z, with a thin edge of fat along one side
def meat():
    K, L = 24, .135
    ts = [0, .0, .014, .06, .14, .24, .36, .48, .60, .72, .82, .90, .955, .986, 1, 1]
    sh = [0, .80, .87, .93, .99, 1.04, 1.07, 1.08, 1.06, 1.02, .95, .87, .79, .74, .68, 0]      # thick in the middle, slimmer at one end
    R = .041
    mid = lambda t: np.array([.005 * np.sin(t * 4), R * .86, 0])
    edge = lambda t: .05 * np.sin(t * 5 + 1) + .03 * np.sin(t * 13)
    side = .62                                                                # where the fat lies: along one upper edge
    def cap(a, t):
        """1 where the fat lies: a narrow band, not a blanket"""
        return step(-.05, .05, np.cos(a - side) - .955 + edge(t) * .5)
    rings = []
    for t, s in zip(ts, sh):
        a = turn(K)
        r = R * s * (1 + wob(a, (2, .05, t * 2), (3, .045, 1 + t * 2), (5, .016, t * 5)))
        r = r * (1 + .025 * cap(a, t))
        flat = np.where(np.sin(a) < 0, np.minimum(1, .84 / np.maximum(-np.sin(a), .01)), 1)      # it lies on a flat side
        rings.append((mid(t) + [0, 0, (t - .5) * L], [1.14, 0, 0], [0, .90, 0], r * flat))
    b = Body(rings, K)
    b.cut_ends()
    low = b.v[:, 1].min()
    b.v[:, 1] -= low
    hide = read(folder('leather_cracked'))                                    # old cow leather: dark red with a net of fine pale cracks, as beef is marbled
    wood = read(folder('wood_oiled-dark'))                                    # its long fibres are the grain of the meat
    even = lambda q, k: q - ndimage.gaussian_filter(q, k, mode='wrap')
    veins, soft = even(lum(hide), 14), ndimage.gaussian_filter(lum(hide), 26, mode='wrap')
    fibre = even(lum(wood), 9)
    pick1 = lambda q, x, y: ndimage.map_coordinates(q, [y % 1024, x % 1024], order=1, mode='grid-wrap')

    def beef(tone, vein):
        flesh = mix(hexc('#3d0a0b'), hexc('#84241e'), step(-1.6, 1.6, tone)[..., None])
        return mix(flesh, mix(hexc('#b0604a'), hexc('#dcb48a'), step(.5, 1, vein)[..., None]), (vein * .85)[..., None])
    # the cut face
    n = 512
    Y, X = np.meshgrid(np.linspace(-1.06, 1.06, n), np.linspace(-1.06, 1.06, n), indexing='ij')
    s, a = np.hypot(X, Y), np.arctan2(Y, X)
    x, y = 690 + X * 135 + 14 * np.sin(Y * 2.4 + .6), 600 + Y * 135
    v = pick1(veins, x, y) / veins.std()
    tone = (pick1(soft, x, y) - soft.mean()) / soft.std() * .7 + pick1(even(lum(hide), 5), x, y) / veins.std() * .5
    seam = np.exp(-((X * .8 + Y * .35 - .12 - .22 * np.sin(Y * 2.6)) / .022) ** 2) * step(-.75, -.45, Y) * step(-1.2, 1.4, ndimage.gaussian_filter(v, 5) * 4)       # one crooked line where two muscles meet
    vein = np.clip(np.maximum(step(.7, 2.6, ndimage.gaussian_filter(v, 1.6)), seam * .8), 0, 1)
    inside = beef(tone, vein) * [.80, .70, .70]
    rim = 1.10 - .25 * step(.90, .985, np.cos(a - side))                      # a thin edge of fat on one side, nothing on the others
    lard = step(-.012, .012, s - rim)
    inside = mix(inside, inside * .62, step(.86, .97, s)[..., None] * (1 - lard)[..., None])                          # the outside has gone darker
    inside = mix(inside, mix(hexc('#c08a5e'), hexc('#e2c797'), step(-2, 2, v)[..., None]), lard[..., None])
    # the outside: the grain runs along it
    H, W = 256, 512
    T, U = np.meshgrid((np.arange(H) + .5) / H, np.arange(W) / W, indexing='ij')
    A = U * 2 * np.pi
    turned = 24 * np.sin(T * 5 + 2 * np.sin(A))
    grain = pick1(fibre, T * 420 + 100, U * 1024 + turned) / fibre.std()      # the wood's grain lies along its x
    v = pick1(veins, U * 1024 + 30 * np.sin(T * 6), T * 300 + 300) / veins.std()
    skin = beef(grain * .75 + (pick1(soft, U * 1024, T * 500) - soft.mean()) / soft.std() * .5, step(2.0, 4.2, ndimage.gaussian_filter(v, (1.6, .8), mode='wrap')) * .8) * .84
    band = cap(A, T + .012 * np.sin(A * 23) + .02 * np.tanh(grain))
    tallow = mix(hexc('#b98a5c'), hexc('#dcc090'), step(-2.2, 2.2, v + grain * .5)[..., None])
    skin = mix(skin, tallow, band[..., None] * .95)
    line = np.exp(-((band - .45) / .25) ** 2)
    skin = mix(skin, skin * hexc('#a8503c'), (line * .5)[..., None])
    e = [np.append((mid(t) - [0, low, 0])[:2], R * np.interp(t, ts[1:-1], sh[1:-1])) for t in np.linspace(0, 1, 16)]
    write('Meat', b, size(skin, S, S // 2), size(inside, 128, 128), (-L / 2, L / 2, e), ', wide = Vector2(1.14, 0.90)')


# ------------------------------------------------------------ walnut, as before, now from a scan
def walnut():
    N1 = Noise(5)

    def f(p):
        q = p - [0, 1.65, 0]
        r = np.linalg.norm(q * [1, .96, 1.04], axis=-1)
        return (r - 1.56 - .42 * (N1.fbm(p + 9, 1.05, 2) - .5) - .16 * np.exp(-(q[..., 0] / .22) ** 2)) * .72
    v, t = mesh(f, (-2.4, -.6, -2.4), (2.4, 4, 2.4), .08, 150)
    v[:, 1] -= v[:, 1].min()
    n = normals_of(f, v)
    m, t, uv = unwrap(v, t, 2, 64)
    v, n = v[m], n[m]
    hide = Scan(folder('leather_cracked'), .75, 1.35, (1.12, .96, .74), 128)
    img = bake(64, uv, t, dict(p=v, n=n, ao=occlusion(f, v, n, .8)), lambda at: hide.on(at['p'], at['n'], 3.2) * (.45 + .55 * at['ao'])[:, None])
    glb.add('Walnut', v * .01, n, uv, t, mat)
    picture(os.path.join(OUT, 'food.png'), img)


carrot()
onion()
mushroom()
meat()
walnut()
glb.save(os.path.join(OUT, 'food.glb'))
with open(os.path.join(OUT, 'shapes.gd'), 'w') as f:
    f.write('class_name FoodShapes\n## Made by tools/art/make_food.py. Where the middle of each food runs and how wide it is there: the shader paints cut faces with it.\n\nconst ALL := {\n%s\n}\n' % '\n'.join(notes))
