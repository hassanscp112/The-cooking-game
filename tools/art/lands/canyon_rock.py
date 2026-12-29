"""The rock of the red canyon. One stack of layers (LAYERS) makes everything: hard ones stand as cliffs, soft ones lie back as slopes, and the same stack is the
picture that colours them (layers.png), so every ledge has its stripe and the stripes go through the whole land, from wall to wall.

How far a place lies inside the rock is one number (`inside`, metres from the canyon's floor). A layer at height y begins where that is more than `back(y)`.
From that come the closed walls near by (`slab`), the pillars, and the heights of the far land (`high`)."""
import glob
import hashlib
import os
import pickle
import subprocess
import sys
import time

import numpy as np
from scipy import ndimage

import landkit as kit
from landkit import NEAR, at, curve, line_far, noise, step, table, unit

BRICK, RED, ORANGE, OCHRE = (.350, .222, .178), (.412, .260, .200), (.480, .335, .235), (.495, .395, .280)      # as they look in a light of 1, the noon sun is about 1.6
ROSE, CREAM, MAROON, GREEN = (.455, .328, .290), (.590, .520, .440), (.240, .158, .150), (.385, .405, .345)
# from the river up: how thick (m), how hard (0 crumbles to a slope, 1 stands as a cliff), colour
LAYERS = [(1.7, .10, BRICK), (.35, .70, OCHRE), (1.25, .10, MAROON), (1.7, .12, BRICK), (1.3, .90, CREAM), (3.4, .15, RED), (7.4, 1., ORANGE), (2.3, .05, MAROON), (.55, .6, CREAM), (4.3, .10, ROSE), (.75, .2, GREEN), (2.4, .10, ROSE),
          (3.1, .95, ORANGE), (1.6, .05, MAROON), (9.2, 1., RED), (1.5, .9, CREAM), (5.4, .08, BRICK), (.45, .5, CREAM), (3.0, .10, BRICK), (2.1, .9, OCHRE), (4.4, .12, ROSE),
          (1.0, .8, CREAM), (2.9, .06, MAROON), (8.2, 1., RED), (1.8, .3, OCHRE)]
RIM = sum(t for t, *_ in LAYERS)                              # up to here the canyon is cut; what stands higher are the table hills far behind
LAYERS += [(9., .10, ROSE), (2.6, .9, CREAM), (8., .12, BRICK), (13., 1., ORANGE), (4.6, .05, MAROON), (1.6, .8, CREAM), (9.5, .10, RED), (1.2, .4, GREEN), (5., .1, ROSE), (11., 1., RED), (3., .4, OCHRE)]
LOW, FINE, MANY = -16., .125, 1536                            # the picture: its lowest height, metres a dot, dots
SOFT, HARD = .74, .05                                         # how far a slope and a cliff go back with every metre
BENCH = 210.                                                  # how wide the flat land over the rim is before the table hills begin


def _stack():
    y = LOW + (np.arange(MANY) + .5) * FINE
    hard, colour, back = np.zeros(MANY), np.zeros((MANY, 3)), np.zeros(MANY)
    g = np.random.default_rng(12)
    under = [(-LOW, .3, BRICK)]
    at_, last, rows = LOW, 0., under + LAYERS
    for i, (t, h, c) in enumerate(rows):
        m = (y >= at_) & (y < at_ + t)
        hard[m], colour[m] = h, c
        ledge = .35 + .85 * h + .035 * t * h if h > .55 else 0.
        back[m] = last + (y[m] - at_) * (SOFT + (HARD - SOFT) * h) - (.50 * h if h > .55 and i > 1 else 0)
        last = last + t * (SOFT + (HARD - SOFT) * h) + ledge
        if at_ < RIM <= at_ + t + 1e-6:
            last += BENCH
        at_ += t
    colour[y >= at_], hard[y >= at_], back[y >= at_] = OCHRE, .3, last + 400
    back -= np.interp(0, y, back)
    thin = ndimage.gaussian_filter1d(g.standard_normal(MANY), 1.1) + 1.4 * ndimage.gaussian_filter1d(g.standard_normal(MANY), 4)      # fine sheets inside each layer
    thin /= thin.std()
    colour = colour * (1 + .085 * np.clip(thin, -2, 2) * (.7 + .6 * hard))[:, None]
    back = back - .10 * np.clip(thin, -2, 2) * hard
    return y, hard, colour, back


Y, HARDNESS, COLOUR, BACK = _stack()
CUT = float(np.interp(RIM - .3, Y, BACK))                      # how far from the floor's edge the rim is
_up = np.maximum.accumulate(BACK + np.arange(MANY) * 1e-5)


def picture():
    """layers.png: colour, and how hard each is"""
    a = np.concatenate([COLOUR, HARDNESS[:, None]], 1)[::-1]
    return (np.clip(np.repeat(a[:, None], 4, 1), 0, 1) * 255 + .5).astype(np.uint8)


# the layers lie a little askew, sway, and are torn once: beyond that line everything has sunk (the same numbers in game/lands/canyon/layers.gdshaderinc)
TORN, SUNK = np.array([.62, .785, 58.]), 4.4


def sways(x, z):
    return .014 * x + .020 * z + 1.3 * np.sin(x / 97 + z / 143) + .8 * np.sin(z / 61 - x / 170)


def askew(x, z):
    return sways(x, z) + SUNK * ((x * TORN[0] + z * TORN[1]) > TORN[2])


# ------------------------------------------------------------ where the canyons run
MAIN = curve([(80, 2300), (20, 1500), (90, 1050), (-40, 700), (30, 470), (40, 330), (14, 250), (-20, 180), (-8, 118), (22, 66), (16, 14), (-10, -34), (-6, -80), (26, -128), (40, -190), (10, -262),
              (-46, -370), (20, -540), (-70, -780), (30, -1080), (-60, -1500), (60, -2300)], 2.)
_z = MAIN[:, 1]
WIDE = np.interp(-_z, [-330, -250, -190, -130, -82, -40, -12, 14, 34, 62, 92, 130, 180, 240, 300], [17, 15, 13, 21, 29, 21, 10, 5.0, 4.4, 5.2, 13, 25, 29, 25, 24])
STEEP = np.interp(-_z, [-30, 4, 26, 66, 100], [1, .34, .20, .24, 1])      # at the gate the walls stand almost upright
SIDES = [([(-8, 92), (-52, 84), (-92, 100), (-126, 90)], 7.),      # an alley with no way out, on the left of the open place
         ([(30, -168), (86, -176), (140, -150), (230, -190), (380, -160), (620, -260), (900, -200)], 8.),
         ([(-40, -360), (-150, -330), (-280, -380), (-480, -330), (-800, -420)], 10.),
         ([(20, -540), (160, -520), (330, -600), (560, -560), (900, -700), (1300, -640)], 14.),
         ([(-70, -780), (-240, -800), (-420, -720), (-700, -800), (-1200, -760)], 14.),
         ([(30, -1080), (260, -1120), (500, -1000), (900, -1120)], 16.), ([(-60, -1500), (-400, -1420), (-900, -1500)], 18.),
         ([(30, 470), (180, 440), (330, 520), (620, 470)], 9.), ([(-40, 700), (-260, 640), (-500, 720)], 10.), ([(90, 1050), (400, 1000), (800, 1100)], 14.)]
LINES = [(MAIN, WIDE, STEEP)] + [(curve(p, 4.), np.interp(np.linspace(0, 1, len(curve(p, 4.))), [0, .25, 1], [w, w, w * .55]), None) for p, w in SIDES]
ALONG = [np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(l, axis=0), axis=1))]) for l, *_ in LINES]


def inside(p, near=False):
    """p (.., 2). How many metres inside the rock (under 0: on a canyon's floor), how steep the walls are there, and places along and away from the canyon for grooves"""
    p = np.asarray(p, float)
    bent = p + 9 * np.stack([noise(p, 60, 91, 2), noise(p, 60, 92, 2)], -1)
    ds, ss, os_, qs = [], [], [], []
    for i, (l, w, q) in enumerate(LINES):
        if near and i > 2:
            continue
        d, s, side = line_far(bent, l)
        w_ = np.interp(s, ALONG[i], w)
        o = side * d
        narrow = np.interp(s, ALONG[i], q) if q is not None else np.ones_like(d)
        e = d - w_
        a = np.stack([s, o * .34], -1)
        big = noise(a, 50, 100 + i, 1, .5, kind='lump') - .06      # round bulks of rock with sharp gullies between them
        mid = noise(a * [1, .7], 19, 120 + i, 2, .5, kind='lump') - .10
        k = (.25 + .75 * step(-3, 14, e)) * step(.15, .8, narrow)
        e = e + (17. * big + 8.5 * mid) * k + 1.5 * (noise(a, 11, 140 + i, 2)) * (1 - k)
        ds.append(e), ss.append(s + i * 400.), os_.append(o), qs.append(narrow)
    ds = np.stack(ds)
    k = 2.6
    w = np.exp(-(ds - ds.min(0)) / k)
    out = ds.min(0) - k * np.log(w.sum(0))
    j = ds.argmin(0)[None]
    lone = noise(bent, 36, 160, 2, .5, kind='lump') - .22       # where the gullies meet behind a bulk, it stands alone and lower
    out = out + 17. * lone * step(3, 14, out) * step(CUT + 34, CUT + 6, out) * step(.3, .9, (np.stack(qs) * w).sum(0) / w.sum(0))
    take = lambda x: np.take_along_axis(np.stack(x), j, 0)[0]
    return out, (np.stack(qs) * w).sum(0) / w.sum(0), take(ss), take(os_)


# ------------------------------------------------------------ pillars: what is left of a wall when the gullies behind it have met
# middle (x, z), half as long, half as wide, turned, how steep, up to which height
PILLARS = [(-26, 70, 21., 13.5, .55, .33, 32.2), (-7, 54, 12., 8.5, .9, .33, 17.1), (52, 98, 21., 13.5, -.5, .33, 32.2), (38, 118, 12., 8.5, -.2, .33, 17.1),
           (66, -160, 22., 14., .25, .33, 34.5), (6, -172, 13., 8.5, 1.2, .33, 17.1), (-16, -230, 21., 13.5, .4, .33, 32.2)]


def _pillar(i, p):
    x, z, a, b, t, *_ = PILLARS[i]
    c, s = np.cos(t), np.sin(t)
    q = (p - [x, z]) @ np.array([[c, -s], [s, c]])
    r = np.sqrt((q[..., 0] / a) ** 2 + (q[..., 1] / b) ** 2)
    rim_ = q / np.maximum(r, 1e-3)[..., None] + [i * 77., 0]          # its grooves run from the middle outwards, so nothing pointed can stand on it
    long = 1 + .26 * noise(rim_, 13, 200, 1) + .24 * (noise(rim_, 7.5, 201, 2, .5, kind='lump') - .25)
    return (1 - r / long) * b * np.where(r > 1, 1.2, 1)


ROUND = np.arange(-34, 34.01, .4)                              # a small table round each pillar
_tongues = []


def pillars(p):
    """the same number for them: how far inside, for each. Narrow tongues are taken away: on the flat top they were a head, and the grooves under them a cloak"""
    p = np.asarray(p, float)
    if not _tongues:
        y, x = np.mgrid[-7:8, -7:8]
        for i, (x0, z0, *_) in enumerate(PILLARS):
            d = _pillar(i, np.stack(np.meshgrid(ROUND, ROUND), -1) + [x0, z0])
            _tongues.append(ndimage.gaussian_filter(ndimage.grey_opening(d, footprint=x * x + y * y <= 49) - d, 1.))
    out = []
    for i, (x0, z0, *_) in enumerate(PILLARS):
        q = (p - [x0, z0] - ROUND[0]) / .4
        out.append(_pillar(i, p) + ndimage.map_coordinates(_tongues[i], [q[..., 1], q[..., 0]], order=1))
    return out


def high(p, near=False):
    """how high the rock stands at places (.., 2): for the far land and for the shade. Also how far inside they are"""
    e, q, *_ = inside(p, near)
    e = e + blunt(p) if near else e
    t = askew(p[..., 0], p[..., 1])
    k = CUT
    h = np.interp(np.where(e < k * q, e / q, e - k * q + k), _up, Y) - t
    even = np.maximum(np.interp(np.maximum(e - k * q + k, k), _up, Y), RIM) - SUNK - sways(p[..., 0], p[..., 1])      # the flat land knows nothing of the tear
    h = np.where(e > k * q, even, np.minimum(h, even))
    h = np.where(e < 0, -50, h)
    if near:
        for j, ((x, z, a, b, r, steep, top), d) in enumerate(zip(PILLARS, pillars(p))):
            i = d > 0
            h[i] = np.maximum(h[i], np.minimum(np.interp(d[i] / steep, _up, Y), top) - t[i])
    return h, e, q


def _peaks():
    """what has to go from `inside` near by: rock on which no block of 13 x 24 metres would find room. Left standing it ends as a point, or as a round lump
    on a neck, which looks like a head. What stays is long and flat like a table"""
    def go():
        import cv2
        e = inside(table(NEAR), True)[0].astype(np.float32)
        y, x = np.mgrid[-26:27, -26:27]
        fits = []
        for turn in (.4, 1.2, 2.0, 2.8):
            u, w = x * np.cos(turn) + y * np.sin(turn), y * np.cos(turn) - x * np.sin(turn)
            fits.append(cv2.morphologyEx(e, cv2.MORPH_OPEN, ((np.abs(u) <= 24) & (np.abs(w) <= 13)).astype(np.uint8), borderType=cv2.BORDER_REPLICATE))
        return ndimage.gaussian_filter(np.max(fits, 0).astype(float) - e, 1.)
    return once('peaks', 0, go)


_less = []


def blunt(p):
    if not _less:
        _less.append(_peaks())
    return at(_less[0], p, NEAR)


# ------------------------------------------------------------ closed walls
def _solid(y, c, p3):
    """over 0: rock. y: heights, c: what `_place` knows about the spot, p3: the places themselves (for lumps)"""
    ys = y + c['t']
    h, b = np.interp(ys, Y, HARDNESS), np.interp(ys, Y, BACK)
    rough = c['soft'] * (1 - h) + c['joint'] * h
    lumps = p3
    v = c['e'] - c['q'] * np.minimum(b, CUT) - np.maximum(b - CUT, 0) + (rough + lumps) * c['fine']
    v = np.minimum(v, (RIM - SUNK - .30 - .45 * np.maximum(c['e'] - CUT * c['q'] - 2.2, 0) - y - c['even']) * 1.5)      # the top dives under the ground that lies on it
    for d, steep, top in c['pillars']:
        v = np.maximum(v, np.minimum(d - steep * b + (rough + lumps) * .8, (top - ys) * .9))
    return v


def _place(p):
    e, q, s, o = inside(p, True)
    e = e + blunt(p)
    a = np.stack([s, o * .20], -1)
    c = dict(e=e, q=q, t=askew(p[..., 0], p[..., 1]), even=sways(p[..., 0], p[..., 1]))
    c['soft'] = .95 * (noise(a, 3.6, 41, 2, .5, kind='lump') - .1)      # rain has drawn grooves down the slopes
    c['joint'] = .85 * (noise(np.stack([s, o * .5], -1), 5.2, 43, 2, .45, kind='lump') - .1) + .5 * noise(p, 14, 44, 2)      # and the cliffs are split from top to bottom
    c['fine'] = .55 + .45 * step(.2, .8, q)
    c['pillars'] = [(d, r[5], r[6] + .5 * noise(p, 4, 75 + i, 2)) for i, (r, d) in enumerate(zip(PILLARS, pillars(p))) if (d > -3).any()]
    return c


def solid(p):
    p = np.asarray(p, float)
    return _solid(p[..., 1], _place(p[..., [0, 2]]), _lumps(p))


_lumps = lambda p: .85 * noise(np.asarray(p, float) * [1, .8, 1], 6.5, 51, 2, .5) + .16 * noise(p, 1.3, 53, 1)


def slab(z0, z1, cell, low=-1.5, over=.8):
    """all rock between z0 and z1: corners, how they face, how open they lie, triangles"""
    from skimage import measure
    x = np.arange(-250, 256, cell)
    z = np.arange(z0 - over, z1 + over + cell, cell)
    p2 = np.stack(np.meshgrid(x, z, indexing='ij'), -1)
    e, q, *_ = inside(p2, True)
    want = ((e > -7) & (e < CUT * q + 11)).any(1) | np.any([(d > -4).any(1) for d in pillars(p2)], 0)
    i = np.nonzero(want)[0]
    x = x[max(i[0] - 2, 0):i[-1] + 3]
    y = np.arange(low, RIM + 9, cell)
    p2 = np.stack(np.meshgrid(x, z, indexing='ij'), -1)
    c = _place(p2)
    c = {k: (v[:, None] if k != 'pillars' else [(d[:, None], s, t[:, None]) for d, s, t in v]) for k, v in c.items()}
    p3 = np.stack(np.meshgrid(x, y, z, indexing='ij'), -1)
    vol = _solid(y[None, :, None], c, 0.)
    n = np.abs(vol) < 3.                                       # lumps only where the skin is
    vol[n] = _solid(np.broadcast_to(y[None, :, None], vol.shape)[n], {k: (np.broadcast_to(v, vol.shape)[n] if k != 'pillars' else [(np.broadcast_to(d, vol.shape)[n], s, np.broadcast_to(t, vol.shape)[n]) for d, s, t in v]) for k, v in c.items()}, _lumps(p3[n]))
    v, t, *_ = measure.marching_cubes(-vol.astype(np.float32), 0., spacing=(cell,) * 3)
    v = v + [x[0], y[0], z[0]]
    t = t.astype(np.int64)
    e_ = cell * .6
    n = -unit(np.stack([solid(v + np.eye(3)[i] * e_) - solid(v - np.eye(3)[i] * e_) for i in range(3)], -1))
    w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    if (w * n[t].mean(1)).sum() < 0:
        t = t[:, ::-1]
    open_ = 0
    for d in (.5, 1.4, 3., 6.):
        open_ = open_ + np.clip((d + solid(v + n * d) * .8) / d, 0, 1) / 4
    return v, n, np.clip(1 - .95 * open_, 0, 1), t


def once(name, with_, make, code=True):
    """does not work out again what it has worked out before with the same numbers (and the same words in this file)"""
    what = hashlib.md5(((open(__file__).read() if code else '') + repr(with_)).encode()).hexdigest()
    f = '/tmp/canyon_%s_%s.pkl' % (name, what)
    if not os.path.exists(f):
        out = make()
        for old in glob.glob('/tmp/canyon_%s_*.pkl' % name):   # keeps only a few
            if os.path.getmtime(old) < time.time() - 7200:
                os.remove(old)
        pickle.dump(out, open(f, 'wb'))
    return pickle.load(open(f, 'rb'))


SPLIT = 27.                                                    # the lower and the upper half are pieces of their own


def _pieces(a):
    z0, z1, cell, offs = a
    import numba
    numba.set_num_threads(1)
    v, n, o, t = slab(z0, z1, cell)
    out = []
    mid = v[t].mean(1)
    line = float(np.interp(-(z0 + z1) / 2, -MAIN[:, 1], MAIN[:, 0]))
    for side in range(-6, 6):                                 # pieces about 45 m long, one border in the middle of the canyon
        a_, b_ = line + side * 45, line + side * 45 + 45
        for up in (0, 1):
            m = (mid[:, 0] > a_ - .8) & (mid[:, 0] < b_ + .8) & ((mid[:, 1] > SPLIT - .8) if up else (mid[:, 1] < SPLIT + .8))
            if m.sum() < 30:
                continue
            tt, vv, nn, oo = kit.thin.used(t[m], v, n, o[:, None])
            lods = []
            for off in offs:
                t2, v2, n2, o2 = kit.thin_more(vv, nn, oo, tt, off)
                lods.append((v2.astype(np.float32), n2.astype(np.float32), o2[:, 0].astype(np.float32), t2))
            out.append(('%d_%s%s' % (round(z0), 'abcdefghijkl'[side + 6], 'du'[up]), lods))
    return out


def walls(z_from, z_to, long, cell, offs):
    """every piece near by, in several finenesses. Remembers what it has carved for the same numbers"""
    def go():
        blunt(np.zeros((1, 2)))
        jobs = [(float(z), float(z + long), cell, offs) for z in np.arange(z_from, z_to - .1, long)]
        them = [subprocess.Popen([sys.executable, '-W', 'ignore', __file__, 'carve', repr(jobs[i::4])], stdout=subprocess.PIPE) for i in range(4)]
        out = []
        for one in them:
            told = one.communicate()[0]
            assert one.returncode == 0, 'carving stopped'
            out += pickle.loads(told)
        return out
    return once('walls', (z_from, z_to, long, cell, offs), go)


if __name__ == '__main__' and sys.argv[1:2] == ['carve']:
    sys.stdout.buffer.write(pickle.dumps([p for a in eval(sys.argv[2]) for p in _pieces(a)]))
