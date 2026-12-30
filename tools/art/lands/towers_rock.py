"""Limestone towers as real volumes: domes that stand close together and grow into each other, sides that have fallen off and stand bare, gullies the rain has cut from top to bottom,
ledges where bushes hold on, a notch where the river gnaws, a hole right through one hill and a hollow one can walk through under another. Out of the volume come few triangles
(desert_rock.py), and for every corner how much sky it sees and at which of eight hours the sun reaches it."""
import numpy as np

import towers_shape as shape
from desert_rock import Volume, axis, lighter
from landkit import line_far, noise, smax, smin, step, unit

DRAFT = 1.


def _dome(x, y, z, d):
    cx, cz, R, H, sq, turn, lean, s = d
    a = np.radians(turn)
    u, w = x - cx - lean[0] * y, z - cz - lean[1] * y
    p, q = (u * np.cos(a) + w * np.sin(a)) / R, (-u * np.sin(a) + w * np.cos(a)) / (R * sq)
    t = np.maximum(y, 0) / H
    rho = np.sqrt(p * p + q * q) + 1e-6
    g = rho ** 2.3 + t ** s - 1
    # how fast it grows with every metre: so that the number is about metres from the skin
    gr = 2.3 * rho ** 1.3 * np.sqrt((p / R) ** 2 + (q / (R * sq)) ** 2) / rho
    gy = s * t ** (s - 1) / H
    return g / np.maximum(np.sqrt(gr * gr + gy * gy), .55 / R)


class Tower:
    """fine: how small the things are that count, 1 for far away, 3 for where one stands before it"""

    def __init__(self, name, told, fine=2):
        self.name, self.told, self.fine, self.s = name, told, fine, told['seed']
        d = np.array([[*q[:4]] for q in told['domes']])
        self.big = d[:, 2].max() / 42.
        self.lo = np.array([(d[:, 0] - d[:, 2] - 9).min(), (d[:, 1] - d[:, 2] - 9).min()])
        self.hi = np.array([(d[:, 0] + d[:, 2] + 9).max(), (d[:, 1] + d[:, 2] + 9).max()])
        self.high = d[:, 3].max() + 9

    def __call__(self, p):
        s, k = self.s, self.big ** .5
        three = lambda sx, sy, q=p: np.stack([q[..., 0] * sx, q[..., 1] * sy, q[..., 2] * sx], -1)
        warp = three(1, .55)
        x = p[..., 0] + 12.5 * k * noise(warp, 58 * k, s, 4, .55)      # no tower is round: it bulges here and falls in there
        z = p[..., 2] + 12.5 * k * noise(warp, 58 * k, s + 1, 4, .55)
        top = noise(p[..., [0, 2]], 40 * k, s + 2, 4, .55)
        crest = .5 if self.name == 'moon' else 1.
        y = p[..., 1] * (1 + .16 * top * crest) + 9. * crest * k * (.42 - noise(p[..., [0, 2]], 26 * k, s + 3, 3, .5, kind='crest'))      # and its top is a crest with steps, not a cap
        f = None
        for d in self.told['domes']:
            e = _dome(x, y, z, d)
            f = e if f is None else smin(f, e, 7. * k)
        near = f < 16                                          # further out there is nothing but air
        if not near.any():
            return f
        out = f.copy()
        q = p[near]
        x, y, z, f = x[near], y[near], z[near], f[near]
        cx, cz, R, H = self.told['domes'][0][:4]
        t = np.clip(q[:, 1] / H, 0, 1)
        xz = q[:, [0, 2]]
        three = lambda sx, sy: np.stack([q[:, 0] * sx, q[:, 1] * sy, q[:, 2] * sx], 1)
        bare = np.zeros(len(f))
        for i, (turn, dist, lean) in enumerate(self.told['cuts']):      # a side that has fallen: nearly upright, never quite flat
            a = np.radians(turn)
            n = np.array([np.cos(a), np.sin(a)])
            u = (xz - [cx, cz]) @ n
            v = (xz - [cx, cz]) @ np.array([-n[1], n[0]])
            w = u - dist + lean * q[:, 1] - 3.4 * k * noise(np.stack([v, q[:, 1] * .45], -1), 27 * k, s + 60 + i, 3) + 9 * k * step(.72, 1., t) ** 2 - .010 / k * np.abs(v) ** 1.6
            bare = np.maximum(bare, step(-7, 1, w - f))
            f = smax(f, w, 4. * k)
        gully = noise(three(1, .10), 25 * k, s + 5, 3, .5, kind='lump')      # what the rain has cut from top to bottom, round ribs between
        f = f - 3.6 * k * (gully - .12) * (1 - .35 * bare)
        f = f - 1.7 * k * noise(three(1, .55), 13 * k, s + 8, 3, .5)
        # ledges: flat lumps, each ends before the next begins, so that no line runs round a tower
        dip = np.stack([q[:, 0] * .34, q[:, 1] + .20 * q[:, 0] - .12 * q[:, 2], q[:, 2] * .34], 1)      # the beds lie aslant: they never meet a gully squarely
        led = noise(dip, 8.5 * k, s + 11, 2) * step(.1, .35, noise(three(1, .6), 30 * k, s + 12, 2) + .25)
        f = f - 1.9 * k * led * step(-.12, .12, gully)
        if self.fine >= 2:
            pipe = noise(three(1, .13), 5.2, s + 21, 2, .5, kind='lump')
            f = f - .95 * (pipe - .1) * (.4 + .6 * bare)
        if self.fine >= 3:
            f = f - .42 * noise(three(1, .7), 2.9, s + 31, 3)
            f = f - .30 * (noise(three(1, .22), 1.7, s + 32, 2, .5, kind='lump') - .1)
        if self.name in ('hollow', 'painted'):                 # the river gnaws at its foot
            f = f + 1.5 * np.exp(-((q[:, 1] - 1.0 - .6 * noise(xz, 14, s + 40, 2)) / .9) ** 2)
        if self.name == 'moon':
            f = smax(f, -moon_hole(q), 2.6)
        out[near] = f
        if self.name == 'hollow':
            out = smax(out, -hollow(p), .7)
        return out


# ------------------------------------------------------------ the hole that goes right through
def moon_hole(p):
    """negative in the hole: round above, its floor is what has fallen down from the roof"""
    c = np.array([shape.MOON[0], shape.MOON[2], shape.MOON[1]])
    a = unit(shape.THROUGH)
    side = unit(np.array([-a[2], 0, a[0]]))
    up = np.cross(side, a)
    up = up * np.sign(up[1])
    v = p - c
    l, h, u = v @ a, v @ side, v @ up
    r = 1 + .0035 * np.abs(l) ** 1.35                          # wider towards both ends
    n = noise(p, 11, 371, 3)
    f = (np.sqrt((h / (19. * r)) ** 2 + (u / (18. * r)) ** 2) - 1) * 18. + 2.6 * n + 1.2 * (noise(np.stack([h, u * .2, l], -1), 5, 373, 2, kind='lump') - .1)
    fallen = 9.5 + .16 * h - .26 * np.abs(l) + 2.0 * noise(np.stack([h, l], -1), 9, 372, 3)      # how far the floor lies under the middle
    return smax(f, -(u + fallen), 3.)


# ------------------------------------------------------------ the way under the rock
WINDOWS = [(6.0, 6.5, 6.2), (18.5, 7.5, 6.9), (31.5, 5.0, 5.4), (42.5, 8.5, 7.2), (56.5, 6.0, 5.8), (68.5, 9.0, 6.8), (82.0, 6.0, 6.0)]      # openings to the river: metres along it, half of them wide, high
FLOOR = 2.7                                                   # how high the way lies there


def hollow(p):
    line = shape.curve(shape.HOLLOW, 1.)
    xz, y = p[..., [0, 2]], p[..., 1] - FLOOR
    f = np.full(y.shape, 9.)
    m = (np.abs(p[..., 0] + 106) < 20) & (p[..., 2] > 50) & (p[..., 2] < 176) & (y < 14)
    if not m.any():
        return f
    d, s, side = line_far(xz[m], line)
    q, y = p[m], y[m]
    d = d * side                                              # to the river (+) or into the rock (-)
    d = -d if line[-1, 1] > line[0, 1] else d
    n = noise(q, 9, 381, 3)
    high = 7.6 + 1.5 * noise(np.stack([s, 0 * s], -1), 24, 382, 2)
    room = (np.sqrt(((d + .2) / 5.0) ** 2 + (np.maximum(y, 0) / high) ** 2.6) - 1) * 4.6 + 1.0 * n
    room = np.where((s < .5) | (s > 91.5), room + 0 * n, room)
    out = room
    for at_, wide, tall in WINDOWS:
        a = (s - at_ - .9 * noise(np.stack([y, d], -1), 6, 383, 2)) / (wide / 2 + .0)
        b = (np.maximum(y - .35, 0) + np.maximum(.35 - y, 0) * 1.0) / tall
        w = (np.sqrt(np.abs(a) ** 2.6 + b ** 2.2) - 1) * wide * .42 + .55 * n
        w = np.maximum(w, -d - 1.)                             # only on the river's side
        out = smin(out, w, 1.1)
    out = smax(out, -(y + .55), .35)                           # its floor
    f[m] = out
    return f


def volumes(towers, far):
    out = {}
    for n, t in {**towers, **far}.items():
        away = n.startswith('far')
        T = Tower(n, t, 1 if away else 2 if n != 'hollow' else 3)
        c = DRAFT
        if away:
            r = np.hypot(*t['domes'][0][:2])
            e = np.interp(r, [250, 600, 1700], [3.6, 5., 9.]) * c ** .5
            ax = axis((T.lo[0], e), (T.hi[0], e)), axis((-12, e), (T.high, e)), axis((T.lo[1], e), (T.hi[1], e))
        elif n == 'hollow':
            f = .5 * c
            ax = (axis((T.lo[0], 3.4), (-150, 2.6 * c), (-117, .7 * c), (-113.5, f), (-93, f), (T.hi[0], 2.)), axis((-6, 1.2), (1.2, f), (12.5, f), (18, 1.1 * c), (40, 1.7 * c), (T.high, 2.6 * c)),
                  axis((T.lo[1], 3.), (30, 2. * c), (58, f), (167, f), (190, 2. * c), (T.hi[1], 3.)))
        else:
            e = {'painted': 1.35, 'moon': 1.35, 'west': 1.5}.get(n, 1.8) * c
            ax = axis((T.lo[0], e), (T.hi[0], e)), axis((-8, e), (T.high, e * 1.1)), axis((T.lo[1], e), (T.hi[1], e))
        V = Volume(T, *ax)
        out[n] = V, V.skin()
    return out
