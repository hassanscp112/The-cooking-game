"""What all foods are made with: real scans, closed bodies built from rings, and the sheet with skin and inside. Used by make_food.py and
soup_foods.py; it takes SCANS_DIR and OUT_DIR from the command line."""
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


# ------------------------------------------------------------ beef, cut across its grain
def curve(X, Y, points, wide):
    """1 on a soft crooked line through these points, thinner towards both ends, so it never quite reaches anything"""
    q = np.array(points, float)
    t = np.linspace(0, len(q) - 1, 90)
    line = np.stack([ndimage.map_coordinates(q[:, k], [t], order=3, mode='nearest') for k in range(2)], -1)
    d = np.hypot(X[..., None] - line[:, 0], Y[..., None] - line[:, 1])
    i = d.argmin(-1)
    f = i / (len(line) - 1)
    w = wide * np.clip(np.minimum(f, 1 - f) * 5, .12, 1) ** .7
    return step(1.25, .55, d.min(-1) / w)


def beef_cut(X, Y, seams, seed, streaks=16):
    """a cut through beef: bundles of brown red meat, each a bit different, thin seams of fat between them, and in the meat a few short streaks.
    No dots: with dots it looked like cut fruit. No two seams may meet or cross.   seams: [points, how wide]"""
    r = np.random.default_rng(seed)
    hide, wood = lum(read(folder('leather_cracked'))), lum(read(folder('leather_wrinkled')))
    get = lambda q, x, y: ndimage.map_coordinates(q, [y % q.shape[0], x % q.shape[1]], order=1, mode='grid-wrap')
    rough = lambda q, k, f=1.2: (lambda e: e / e.std())(ndimage.gaussian_filter(q, f, mode='wrap') - ndimage.gaussian_filter(q, k, mode='wrap'))
    bent = rough(hide, 50, 9)
    x, y = X + .020 * get(bent, X * 200 + 300, Y * 200 + 300), Y + .020 * get(bent, X * 200 + 800, Y * 200 + 100)
    lines = [np.asarray(q, float) for q, _ in seams]
    # the bundles: which side of every seam a place lies on, softly
    tone = np.zeros(X.shape)
    for q, _ in seams:
        a, b = np.asarray(q[0], float), np.asarray(q[-1], float)
        n = np.array([-(b - a)[1], (b - a)[0]]) / np.linalg.norm(b - a)
        off = (x - np.interp(.5, [0, 1], [a[0], b[0]])) * n[0] + (y - (a[1] + b[1]) / 2) * n[1]
        tone += r.choice([-1, 1]) * .55 * np.tanh(off / .10)
    soft = ndimage.gaussian_filter(hide, 40, mode='wrap')
    tone += (get(soft, 500 + X * 260, 420 + Y * 260) - soft.mean()) / soft.std() * .35
    # its grain, seen from the end: small bundles of fibres, darker between them
    grain = get(rough(wood, 10), X * 230 + 690, Y * 230 + 640)      # beside the fold in that scan
    c = mix(hexc('#451610'), hexc('#7d2c20'), L3_(step(-1.6, 1.6, tone + .42 * grain)))
    fat = np.zeros(X.shape)
    for q, w in seams:
        fat = np.maximum(fat, curve(x, y, q, w))
    # short streaks, all lying about the same way, away from the seams and from each other
    mine = np.concatenate([np.stack([np.interp(np.linspace(0, len(q) - 1, 30), range(len(q)), q[:, k]) for k in range(2)], -1) for q in lines])
    done = 0
    for _ in range(4000):
        if done == streaks:
            break
        m = r.uniform(-.92, .92, 2)
        long = r.uniform(.12, .28)
        if np.hypot(*m) > .84 or np.hypot(*(mine - m).T).min() < long * .5 + .05:
            continue
        w = .75 + .5 * np.sin(m[0] * 2.2 + m[1] * 1.4 + seed) + r.normal() * .12
        way = np.array([np.cos(w), np.sin(w)])
        side = np.array([-way[1], way[0]]) * long * r.uniform(-.25, .25)
        line = [m - way * long / 2, m + side, m + way * long / 2]
        fat = np.maximum(fat, curve(x, y, line, r.uniform(.010, .016)) * r.uniform(.25, .55))
        mine = np.concatenate([mine, np.array(line)])
        done += 1
    c = mix(c, mix(hexc('#a8583f'), hexc('#d3ac80'), L3_(step(.4, 1, fat))), L3_(fat * .9))
    return c, tone, grain


L3_ = lambda q: np.asarray(q)[..., None]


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

    def cut_ends(self, ends=(0, 1)):
        """both ends flat and open, as the butcher's knife left them: uv.x -1 shows what is inside"""
        k = round(1 / self.u[1])
        last = len(self.v) - (k + 1)
        for e in ends:
            mid, way = ((0, -1), (last, 1))[e]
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


def _patch(sheet, c, x, y, n):
    sheet[y:y + n, x:x + n] = size(c, n, n)
    return sheet


even = lambda q, k: q - ndimage.gaussian_filter(q, k, mode='wrap')


def quilt(c, box, w, h, patch=110, seed=1, on=None, scale=1.0):
    """a skin without seams from one clean part of a scan: many soft-edged patches of it, laid at random; it closes around its width.
    box: left top right bottom, 0..1. on: a mask of what may be used"""
    r = np.random.default_rng(seed)
    n = c.shape[0]
    x0, y0, x1, y1 = [int(q * n) for q in box]
    out, much = np.zeros((h, w, 3)), np.zeros((h, w, 1))
    half = patch // 2
    Y, X = np.mgrid[-half:half, -half:half]
    soft = np.clip(1.15 - np.hypot(X, Y) / half, 0, 1)[..., None] ** 1.5
    step_ = patch * .42
    for gy in np.arange(-half, h + half, step_):
        for gx in np.arange(0, w, step_):
            cy, cx = int(gy + r.uniform(-.3, .3) * step_), int(gx + r.uniform(-.3, .3) * step_)
            for _ in range(60):
                a = r.uniform(0, 2 * np.pi)
                px, py = r.uniform(x0 + half, max(x1 - half, x0 + half + 1)), r.uniform(y0 + half, max(y1 - half, y0 + half + 1))
                u, v = px + (X * np.cos(a) - Y * np.sin(a)) * scale, py + (X * np.sin(a) + Y * np.cos(a)) * scale
                if on is None or ndimage.map_coordinates(on, [v, u], order=0, mode='constant')[np.hypot(X, Y) < half].min() > .5:
                    break
            p = pick(c, u, v)
            wgt = soft * r.uniform(.6, 1.4)
            yy = cy + Y[:, 0]
            ok = (yy >= 0) & (yy < h)
            xx = (cx + X[0]) % w
            wgt = wgt ** 3                                         # the strongest wins: a mean of many would be mush
            out[np.ix_(yy[ok], xx)] += (p * wgt)[ok]
            much[np.ix_(yy[ok], xx)] += wgt[ok]
    return out / np.maximum(much, 1e-9)


def raster(k=1.06, n=512):
    """places in a cut disc: x, y, distance from the middle, angle"""
    y, x = np.meshgrid(np.linspace(-k, k, n), np.linspace(-k, k, n), indexing='ij')
    return x, y, np.hypot(x, y), np.arctan2(y, x)


def around(h=256, w=512):
    """places on the skin: along it 0..1, and the angle"""
    t, u = np.meshgrid((np.arange(h) + .5) / h, np.arange(w) / w, indexing='ij')
    return t, u * 2 * np.pi
