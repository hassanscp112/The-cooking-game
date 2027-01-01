"""Paints the far land one sees from the village, all around: python horizon.py OUT.png. Mountains, the capital on its rock, a lake with the bigger village,
the sea with the town. look/sky.gdshader lays it behind everything. Red: how far away it is. Green: which way a slope faces, 0 left, 1 right. Blue: a light
that burns at night. Alpha: there or not. The directions are the true ones on the map of the world, world.json."""
import json
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
W, H, LOW, HIGH = 2048, 125, -4., 18.                          # from where to where it reaches up, in degrees, as BAND in the shader says
EYE = np.array([103., 53.])
world = json.load(open(os.path.join(HERE, 'world.json')))
im = np.zeros((H, W, 4))
AZ = (np.arange(W) + .5) / W * 360                               # 0: east, 90: south
UP = HIGH - (np.arange(H) + .5) / H * (HIGH - LOW)
g = np.random.default_rng(8)


def seen(name):
    """degrees round, metres away"""
    d = np.array(world['places'][name]['at'], float) - EYE
    return np.degrees(np.arctan2(d[1], d[0])) % 360, np.hypot(*d)


def wave(seed, *waves):
    """a line of soft bumps that closes after one round: [how many, how high] ..."""
    r = np.random.default_rng(seed)
    a = np.radians(AZ)
    return sum(h * np.sin(np.round(n * k) * a + r.random() * 6.28) / k for n, h in waves for k in (1., 1.7, 2.9))


def off(a, b):
    return (a - b + 180) % 360 - 180


def fill(top, far, facing=.5, low=LOW):
    for x in range(W):
        rows = (UP < top[x]) & (UP >= low)
        im[rows, x] = [far, facing if np.isscalar(facing) else facing[x], 0, 1]


def wooded(top, far, seed):
    """a hill with a wood on it: round and pointed crowns against the sky, each lit from its own side, and meadows between the groves"""
    r = np.random.default_rng(seed)
    fill(top, far + .10)
    px = (HIGH - LOW) / H
    for row in range(9):                                           # from the crest down, one row of crowns before the other
        for x in np.arange(0, W, 3.1):
            m = int(x + r.random() * 3) % W
            grove = np.sin(m * .021 + seed + row * .5) + .7 * np.sin(m * .0537 + row * .9)
            if grove < -.15:
                continue
            y = int((HIGH - (top[m] - row * .52)) / (HIGH - LOW) * H)
            tall, wide = int(r.integers(2, 5)), int(r.integers(1, 3))
            pointed = r.random() < .45
            for j in range(-1, tall + 1):
                half = wide * (1 - (j / (tall + 1)) if pointed else (1 - max(j, 0) ** 2 / (tall + 1) ** 2))
                for i in range(-int(round(half)), int(round(half)) + 1):
                    if 0 <= y - j < H:
                        im[y - j, (m + i) % W] = [far - .10 * (j < 1), .30 if i < 0 else .75, 0, 1]


def _smooth(q):
    return q * q * q * (q * (q * 6 - 15) + 10)


def _gradients(p, seed):
    """noise on a plane, and its slope"""
    i = np.floor(p).astype(int)
    f = p - i
    r = np.random.default_rng(seed)
    turn = r.random(4096) * 2 * np.pi
    at_ = lambda a, b: turn[((a * 73856093) ^ (b * 19349663)) & 4095]
    u, v = _smooth(f[..., 0]), _smooth(f[..., 1])
    c = [[np.cos(at_(i[..., 0] + a, i[..., 1] + b)) * (f[..., 0] - a) + np.sin(at_(i[..., 0] + a, i[..., 1] + b)) * (f[..., 1] - b) for b in (0, 1)] for a in (0, 1)]
    return ((c[0][0] * (1 - u) + c[1][0] * u) * (1 - v) + (c[0][1] * (1 - u) + c[1][1] * u) * v) * 1.5


def massif(p, seed):
    """metres of mountain at places in kilometres: sharp ridges with spurs, and valleys that water has cut between them"""
    q = p + .35 * np.stack([_gradients(p * .55, seed + 1), _gradients(p * .55 + 9, seed + 2)], -1)
    h, much, w = 0., 1., 1.
    for k in range(6):
        n = (1 - np.abs(_gradients(q * .42 * 2.03 ** k + 17 * k, seed + 3 + k)) * 1.55) ** 2 * w
        h = h + n * much
        w = np.clip(n * 1.5, 0, 1)
        much *= .40
    return h


def mountains(lo, hi, near, away, high, far, seed):
    """real mountains, looked at from here: for every direction one walks outwards and keeps what stands above everything before it. high(az): degrees they may reach"""
    az = np.arange(W)[(off(AZ, lo) >= 0) & (off(AZ, lo) <= (hi - lo))] if hi - lo < 180 else np.arange(W)
    a = np.radians(AZ[az])
    r = np.linspace(near, away, 520)
    p = np.stack([np.cos(a)[:, None] * r, np.sin(a)[:, None] * r], -1)
    side = np.minimum(np.clip(off(AZ[az], lo) / 14, 0, 1), np.clip(-off(AZ[az], hi) / 14, 0, 1))
    env = np.sin(np.pi * np.clip((r - near) / (away - near), 0, 1)) ** .7
    m = lambda q: massif(q, seed)
    h = m(p)
    top = high(AZ[az]) * _smooth(side)
    k = np.tan(np.radians(top)) * ((near + away) / 2) / 1.35
    z = h * env * k[:, None]
    e = np.degrees(np.arctan2(z, r))
    best = np.maximum.accumulate(e, 1)
    d = .012
    dz = [(m(p + np.array(o) * d) - h) / d * env * k[:, None] for o in ((1, 0), (0, 1))]
    # its slope to the left and right of whoever looks, and towards them
    across = -np.sin(a)[:, None] * dz[0] + np.cos(a)[:, None] * dz[1]
    along = np.cos(a)[:, None] * dz[0] + np.sin(a)[:, None] * dz[1]
    n = 1 / np.sqrt(1 + across ** 2 + along ** 2)
    lit = np.clip(.5 - .62 * across * n + .10 * (along * n - .4), .04, .96)       # which way it faces: 0 left, 1 right
    for j, x in enumerate(az):
        rows = np.flatnonzero((UP < best[j, -1]) & (UP > LOW) & (UP > 0.))
        if len(rows):
            i = np.minimum(np.searchsorted(best[j], UP[rows]), len(r) - 1)
            im[rows, x] = np.stack([far + .16 * (r[i] - near) / (away - near), np.round(lit[j, i] * 7) / 7, 0 * r[i], 0 * r[i] + 1], 1)


def dots(a, y, w, h, far, facing=.5, light=0.):
    """a box: its middle round and its foot, how wide and high, in dots of the picture"""
    x = int(round((a % 360) / 360 * W - w / 2))
    y0 = int(round((HIGH - y) / (HIGH - LOW) * H))
    for i in range(int(w)):
        im[max(y0 - int(h), 0):y0, (x + i) % W] = [far, facing, light, 1]


def hood(a, y, w, h, far, lean=0):
    """a pointed roof that hangs down over the wall, its tip a little to one side"""
    y0 = int(round((HIGH - y) / (HIGH - LOW) * H))
    for j in range(int(h)):
        k = (1 - j / h) ** .8
        half = w / 2 * k
        m = (a % 360) / 360 * W + lean * (j / h) ** 2
        for x in range(int(round(m - half)), max(int(round(m + half)), int(round(m - half)) + 1)):
            im[y0 - 1 - j, x % W] = [far, .15 if x < m else .85, 0, 1]


# far mountains from the north round to the east, and further ones behind them
mountains(214, 372, 7.5, 13., lambda a: 7.4 + 3.2 * np.exp(-(off(a, 300) / 24) ** 2) + 2.2 * np.exp(-(off(a, 336) / 9) ** 2), .84, 31)
mountains(222, 352, 3.8, 7.6, lambda a: 4.4 + 9.6 * np.exp(-(off(a, 283) / 17) ** 2) + 2.6 * np.exp(-(off(a, 318) / 10) ** 2), .66, 47)
# the sea in the south-east: a straight line
sea = np.where((AZ > 34) & (AZ < 112), .1, -9.)
fill(sea, .97)
fill(np.where(np.abs(off(AZ, 100)) < 16, .5 + .6 * np.cos(np.radians(off(AZ, 100) * 5.6)), -9) + wave(5, (90, .06)), .90)      # a long island

# the capital: a town of hoods up a rock that looks like a pot turned over, and in its middle the chimney that never goes out
a, d = seen('capital')
x = off(AZ, a)
fill(np.where(np.abs(x) < 11.5, 4.5 * np.clip(1 - np.abs(x / 11.5) ** 3.2, 0, 1) ** .7 + wave(7, (260, .10)) - .6, -9), .55, np.where(x < 1.2, .2, .8))
c = np.random.default_rng(12)
for ring, (y, half, n) in enumerate(((1.2, 9.6, 15), (2.5, 8.0, 13), (3.7, 5.6, 10))):
    for i in range(n):
        q = -half + 2 * half * (i + .5 * c.random()) / (n - .5)
        w, h = int(c.integers(4, 7)), int(c.integers(3, 7))
        dots(a + q, y, w - 1, h, .50, .3 + .4 * (q > 0))
        hood(a + q, y + h * 22 / H, w + 1, int(c.integers(5, 9)), .44 - .04 * ring, int(c.integers(-1, 2)))
        if c.random() < .75:
            dots(a + q, y + 1.3 * 22 / H, 1, 1, .5, .5, 1.)
    if ring < 2:
        for q in np.arange(-half - .5, half + .6, 360 / W):          # a wall round each step of it
            dots(a + q, y - .1, 1, 4 + (int(q * W / 360) % 4 < 2), .60, .3 + .4 * (q > 0))
dots(a + .3, 3.8, 9, 19, .48, .2), dots(a + .75, 3.8, 4, 19, .48, .8)      # the great chimney, wider at its foot
dots(a + .3, 3.8, 15, 7, .48, .3)
dots(a + .35, 7.05, 11, 2, .42, .3)
for q, y in ((-.2, 4.5), (.6, 5.2), (.1, 5.9)):
    dots(a + q, y, 1, 2, .5, .5, 1.)
for i in range(46):                                              # its smoke, blown to the south
    t = i / 45
    m, y, s = a + .4 + 10.5 * t ** 1.25, 7.5 + 4.6 * t ** .55 + .25 * np.sin(i * 1.3), 2.5 + 9 * t
    yy = int(round((HIGH - y) / (HIGH - LOW) * H))
    xx = (m % 360) / 360 * W
    for j in range(-int(s), int(s) + 1):
        for k in range(-int(s * .5), int(s * .5) + 1):
            if (j / s) ** 2 + (k / max(s * .5, 1)) ** 2 < 1 - .55 * t * (.5 + .5 * np.sin(j * 1.9 + k * 2.3 + i)) and 0 <= yy + k < H and im[yy + k, int(xx + j) % W, 3] == 0:
                im[yy + k, int(xx + j) % W] = [.80 + .15 * t, .5, 0, 1]

# hills in front of all that, lower where the road to the bigger places goes and where the sea lies open
gap = lambda m, w: np.exp(-(off(AZ, m) / w) ** 2)
t = 1.5 + wave(31, (7, .7), (23, .22)) + 2.4 * gap(262, 46) + 1.2 * gap(180, 40) - 2.3 * gap(66, 26) - 1.6 * gap(24, 10)
wooded(t, .52, 61)
a, d = seen('larger village')                                   # it lies at a lake
fill(np.where(np.abs(off(AZ, a)) < 9, -.75 - .02 * np.abs(off(AZ, a)) ** 2 * .3, -9), .99)
for i in range(11):
    q = -4.6 + .92 * i + .3 * c.random()
    w = int(c.integers(4, 7))
    dots(a + q, -.62, w - 1, 2, .42), hood(a + q, -.62 + 2 * 22 / H, w + 1, int(c.integers(4, 7)), .36, int(c.integers(-1, 2)))
    if i % 2:
        dots(a + q, -.5, 1, 1, .4, .5, 1.)
a, d = seen('town')                                              # towers at the mouth of the river
for i in range(13):
    q = -3.4 + .55 * i + .2 * c.random()
    h = int(c.integers(3, 9))
    dots(a + q, -.1, 3, h, .74, .3 + .4 * (i % 2)), hood(a + q, -.1 + h * 22 / H, 4, 4, .68)
    if i % 3 == 0:
        dots(a + q, .2, 1, 1, .7, .5, 1.)
t = .1 + wave(41, (11, .5), (37, .16), (120, .06)) + 1.5 * gap(250, 50) + .9 * gap(180, 60) - 1.1 * gap(24, 13) - 1.3 * gap(66, 26)
wooded(t, .30, 67)

out = (np.clip(im, 0, 1) * 255 + .5).astype(np.uint8)
Image.fromarray(out, 'RGBA').save(sys.argv[1], optimize=True)
if len(sys.argv) > 2:                                            # a look at it as at noon
    air = np.array([137, 149, 127.])
    rgb = air * (.60 + .34 * im[..., :1]) * (1 + .3 * (im[..., 1:2] * 2 - 1) * (1 - im[..., :1]))
    rgb = np.where(im[..., 2:3] > .5, [255, 170, 90], rgb)
    sky = air * np.linspace(1.05, 1., H)[:, None, None]
    Image.fromarray(np.clip(np.where(im[..., 3:] > .5, rgb, sky), 0, 255).astype(np.uint8)).resize((W * 2, H * 2), 0).save(sys.argv[2])
