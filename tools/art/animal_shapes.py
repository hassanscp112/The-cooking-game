"""The bodies of the whole animals, each one distance function shared out among its parts as a butcher would. tools/art/animals.py makes the game's files.
Centimetres: Y up, -Z the neck, zero is where the spit's bar goes through. No animal has a head.

An animal of its own: a class with its tables, or one that takes over another's and changes what is different. `K` makes all of it larger or smaller.
What every animal has to keep (learned on the first sheep, which looked like somebody lying there): legs folded under the body, a flat neck, no joint and
no rib square to the backbone, one round bone in a cut, an odd number of ribs, no skin colour anywhere. Look at it from both ends and from above."""
import os
import sys

import numpy as np
from scipy import interpolate

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdfkit import Noise, cone, ellipsoid, hexc, smax, smin, step  # noqa

L3 = lambda q: np.asarray(q)[..., None]
mix = lambda a, b, t: np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t
V = lambda *a: np.array(a, float)
N1, N2 = Noise(5), Noise(17)


def mirrored(p):
    return p * [-1, 1, 1]


def tube(p, pts, k=2.):
    """a limb: round cones one after the other, (x, y, z, radius)"""
    d = None
    for a, b in zip(pts[:-1], pts[1:]):
        c = cone(p, a[:3], b[:3], a[3], b[3])
        d = c if d is None else smin(d, c, k)
    return d


class Sheep:
    """It lies the way a quzi lies on its rice: narrow and deep, all four legs folded under the body, the fat tail hanging down behind. Nothing may
    stretch out behind it, no groove may run along its back and its neck ends flat: from its ends the first sheep looked like somebody lying there."""
    name = 'sheep'
    # along the body: z, half its width, how far up, how far down, height of its middle
    BODY = [(-39.5, 2.6, 3.0, 3.4, .6), (-37, 4.6, 4.8, 6.4, .2), (-33, 6.6, 6.6, 9.6, -.4), (-28, 8.2, 7.8, 12.4, -1.0), (-20, 9.3, 8.6, 13.6, -1.4), (-10, 9.8, 9.0, 13.2, -1.4),
            (0, 9.7, 8.9, 11.6, -1.0), (8, 9.2, 8.5, 9.6, -.5), (16, 8.9, 8.2, 8.6, -.1), (24, 8.8, 8.0, 8.2, 0), (31, 7.8, 7.0, 7.6, -.3), (36, 5.4, 4.8, 5.8, -.8), (38.5, 2.6, 2.6, 3.2, -1.0)]
    NECK = [(0, 1.0, -31, 6.2), (0, 1.8, -38, 4.9), (0, 2.0, -44, 4.3), (0, 2.0, -52, 4.2)]
    NECK_END = -46.5                                         # cut straight, with the round bone in its middle
    LEG = [(5.2, -1.0, 31, 5.6), (6.9, -3.8, 24, 5.3), (8.7, -7.2, 16, 4.3), (9.7, -9.8, 9, 2.9), (9.3, -11.6, 1, 2.0), (8.6, -12.6, -6, 1.6)]
    HOCK = (8.4, -12.8, -7.5, 2.15)
    BLADE = ((7.9, .2, -20.5), (3.4, 7.6, 6.6))
    ARM = [(8.7, -4.8, -22, 4.3), (8.9, -9.0, -25, 3.5), (8.0, -11.8, -31, 2.4), (6.8, -13.0, -38, 1.8), (6.2, -13.4, -43, 1.5)]
    KNEE = (6.1, -13.5, -44.5, 2.05)
    CORDS = [(-43.0, [(0, 2.0, 4.6)]), (46.5, [])]           # what keeps it from sliding along the bar: a cord round the neck and one round the bar behind the tail. Along it, and what lies in the loop there
    CUTS = dict(neck=-35.5, ribs=6.0, saddle=25.0)           # where one part ends and the next begins
    ROOT = 1.0                                               # how deep the tail sits in the body
    WALL = 2.6                                               # how thick the ribs are
    RIBS = 9
    K = 1.                                                   # all of it so much larger, or three numbers: wider, higher, longer
    HIPS = None                                              # the bones that stand out where the hind legs begin: where the right one is, and how large
    PINS = None                                              # and those beside the tail: a rump without them is two round cheeks
    LEAN = 0.                                                # so much less fat than a sheep
    ROUND = 0.                                               # and less again on the round of the hind leg, where the meat lies open
    TAIL_FAT = 3.
    FLESH, TALLOW = ('#74352b', '#a05a48'), ('#d9ccb2', '#fbf5e6')      # dark and light of the meat, and of the fat on it
    SEAM = 2.4                                               # so far the shade reaches into a fold
    ROOM = .62                                               # the empty chest is no black hole

    def along(s, p):
        """the joints between neck, ribs, loin and legs lie at a slant to the backbone as well: a joint square to it would make a cross"""
        return p[..., 2] + .5 * (np.abs(p[..., 0]) - 3)

    def rib(s, p):
        """1 on a rib, -1 between two of them. They leave the backbone at a slant, never square to it, and run down and a little back"""
        y = p[..., 1]
        return np.cos((p[..., 2] - .62 * (9.5 - np.abs(p[..., 0])) * step(3, 8, y) + .30 * y - .012 * (y - 6) ** 2 + 3) * 2 * np.pi / (41. / s.RIBS))

    def knob(s, p):
        """the backbone stands out in knobs, one after the other from the neck to the tail"""
        z = p[..., 2]
        return .5 + .5 * np.cos(z * 2 * np.pi / 3.9 + .5 * np.sin(z * .37))

    def body(s, p):
        z = p[..., 2]
        if not hasattr(s, 'line'):
            t = np.array(s.BODY, float)
            s.line = interpolate.PchipInterpolator(t[:, 0], t[:, 1:])
        w, u, d, m = np.moveaxis(s.line(np.clip(z, s.BODY[0][0], s.BODY[-1][0])), -1, 0)
        x, y = p[..., 0], p[..., 1] - m
        h = np.where(y > 0, u, d)
        w = w * (1 - .34 * step(2, 13, -y)) * (1 - .16 * step(3, 9, y))      # a keel: narrower down at the breast, and a roof above
        kx, ky = x / w, y / h
        k0 = np.sqrt(kx ** 2 + ky ** 2) + 1e-9
        k1 = np.sqrt((x / w ** 2) ** 2 + (y / h ** 2) ** 2) + 1e-9
        f = k0 * (k0 - 1) / k1
        f = np.maximum(f, np.maximum(s.BODY[0][0] - z, z - s.BODY[-1][0]))
        back = step(1.5, 5, y) * step(-41, -36, z) * step(37, 32, z)
        f = f - back * (.55 + .75 * s.knob(p)) * np.exp(-(x / 1.15) ** 2) + back * .45 * np.exp(-((np.abs(x) - 2.6) / 1.0) ** 2)      # the backbone, and beside it where the long muscles begin
        if s.HIPS:
            for m_ in (1, -1):
                f = smin(f, ellipsoid(p * [m_, 1, 1], *s.HIPS), 3.)
        side = step(8.8, 6, y) * step(-13, -9, y) * step(-36, -31, z) * step(7, 3, z)
        return f - side * .60 * s.rib(p)

    def leg(s, p):
        d = tube(p, s.LEG, 3.)
        d = smin(d, ellipsoid(p, (5.2, 1.6, 27), (4.2, 5.2, 9.5)), 3)
        d = smin(d, ellipsoid(p, (7.8, -6.2, 21), (3.4, 4.8, 7.0)), 2.5)
        q = p - V(8.0, -2, 26)                               # the furrows between the big muscles, they run down to the shank
        a = np.arctan2(q[..., 1], q[..., 2])
        r = np.hypot(q[..., 1], q[..., 2])
        for a0, deep in ((2.55, .55), (-2.70, .60), (1.50, .45), (-1.75, .45)):
            g = (a - a0 - .03 * r + np.pi) % (2 * np.pi) - np.pi
            d = d + deep * np.exp(-(g * r / 1.1) ** 2) * step(1.5, 4.5, r) * step(15, 10, r)
        if s.PINS:
            d = smin(d, ellipsoid(p, *s.PINS), 3.)
        return smin(d, smin(ellipsoid(p, V(*s.HOCK[:3]) + V(.6, .3, 0), (1.35, 1.5, 1.6)), ellipsoid(p, V(*s.HOCK[:3]) - V(.6, .3, .2), (1.25, 1.4, 1.5)), .6), .9)

    def arm(s, p):
        d = smin(ellipsoid(p, *s.BLADE), tube(p, s.ARM, 2.5), 2.5)
        d = d - .55 * np.exp(-((p[..., 2] + 20.5 - .45 * (p[..., 1] + 1)) / .9) ** 2) * step(7, 5, p[..., 1]) * step(-7, -3, p[..., 1])         # the ridge of the blade bone
        return smin(d, smin(ellipsoid(p, V(*s.KNEE[:3]) + V(.5, .3, 0), (1.3, 1.45, 1.55)), ellipsoid(p, V(*s.KNEE[:3]) - V(.6, .2, .2), (1.2, 1.35, 1.45)), .6), .9)

    def tail(s, p):
        # the fat tail of an Iraqi sheep: a flat shield that hangs down behind, its thin tip curls to one side
        y, z = p[..., 1], p[..., 2]
        t = np.clip((7.5 - y) / 17, 0, 1)
        w = np.interp(t, [0, .10, .35, .60, .80, .93, 1], [4.6, 6.4, 7.6, 7.0, 4.8, 2.4, 1.0])
        h = np.interp(t, [0, .15, .45, .75, 1], [2.2, 3.0, 3.2, 2.5, 1.1])
        x = p[..., 0] - 2.4 * step(.66, 1., t)
        c = z - (35.2 + 3.9 * np.sin(np.clip(t * 1.5, 0, 1) * np.pi / 2)) + .040 * x ** 2
        k0 = np.sqrt((x / w) ** 2 + (c / h) ** 2) + 1e-9
        k1 = np.sqrt((x / w ** 2) ** 2 + (c / h ** 2) ** 2) + 1e-9
        d = k0 * (k0 - 1) / k1
        d = d + .14 * np.sin(y * 1.5 + .22 * x ** 2 * .3) * step(0, 1.5, c)      # soft folds across
        d = smax(d, np.maximum(y - 7.5, -9.3 - y), 1.2)
        return smin(d, cone(p, (2.3, -8.0, 39.0), (4.6, -10.6, 39.4), 1.3, .6), 1.4)

    # -------------------------------------------------------- what it looks like
    def fat(s, part, p, n):
        """how much fat lies there, and where the bare bone is"""
        x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
        if part == 'tail':
            return np.full(len(p), s.TAIL_FAT), np.zeros(len(p))
        bone = np.zeros(len(p))
        f = np.full(len(p), .15)
        if part in ('ribs', 'saddle', 'neck'):
            up = step(3.5, 6.5, y)
            q = p / 100
            sway, much = (N2.fbm(q, 11., 3) - .5) * 5, np.clip(.35 + (N1.fbm(q + 9, 9., 3) - .5) * 5, 0, 1.15)      # never two straight stripes
            f = f + .5 * up * np.exp(-((x + sway - 6.0) / 1.5) ** 2) - (.20 + .26 * much) * up * np.exp(-((x + sway - 3.8) / (1.4 + .9 * much)) ** 2) - 1.0 * step(5, 7, y) * np.exp(-(x / .9) ** 2) * (1 - s.knob(p)) ** 2 * step(-34, -31, z)      # streaks of the long muscle on both sides of the backbone, and dark between its knobs
        if part == 'saddle':
            f = f - .55 * step(-2, -7, y)                    # the flank is thin and red
        if part == 'leg':
            f = f + .25 * step(-5, 1, y) - 1.0 * step(18, 8, z) - .75 * step(.35, .95, np.sin(np.arctan2(y + 2, z - 25) * 3 + .9 + (N2.fbm(p / 100, 9., 3) - .5) * 5)) * step(1, 6, np.hypot(y + 2, z - 25))
            bone = step(s.HOCK[2] + 3.9, s.HOCK[2] + 2.3, z + .5 * np.sin(np.arctan2(p[:, 1] + 12.4, x - 8.7) * 3))
            f = f - s.ROUND * step(26, 34, z + .5 * y)
            if s.PINS:                                        # fat runs past them in one slanted field, never two pale dots beside a tail: those are eyes
                f = f + 1.1 * step(30, 34, z) * np.exp(-((x - 6.6 + .45 * (y - 1)) / 1.3) ** 2) * step(-9, -5, y)
        if part == 'shoulder':
            f = f + .25 * step(0, 5, y) - .9 * step(-24, -30, z) - .8 * np.exp(-((z + 24.6 - .45 * (y + 1)) / 1.6) ** 2) * step(-6, -2, y)
            bone = np.maximum(step(s.KNEE[2] + 3.9, s.KNEE[2] + 2.5, z + .5 * np.sin(np.arctan2(p[:, 1] + 13.3, x - 6.3) * 3)), .8 * np.exp(-((z + 20.5 - .45 * (y + 1)) / .7) ** 2) * step(6, 4, y) * step(-5, -2, y))
        if part == 'ribs':
            k = s.rib(p)
            low = step(8.6, 6.2, y)
            low = low * (1 - step(3.6, 1.8, x) * step(5, 6.5, y))      # they fade out before they reach the backbone
            f = f + low * (1.0 * k - .16)                    # every rib pale, the meat between them dark
            within = step(.1, .5, -(n[:, 0] * np.sign(p[:, 0]) * x / 10 + n[:, 1] * (y + 2) / 12) / np.maximum(np.hypot(x / 10, (y + 2) / 12), .05))
            f = f * (1 - within) + within * (.02 + .75 * k)  # and from within one sees them too
            bone = bone * (1 - within)
        return f - s.LEAN * (1 - bone), bone

    def raw(s, part, p, n):
        """where the butcher cut it: 1 there, and how far that is from the bone in units of the whole cut"""
        if part != 'neck':
            return None
        return step(-.55, -.85, n[:, 2]) * step(s.NECK_END + 1., s.NECK_END + .35, p[:, 2]), np.hypot(p[:, 0], p[:, 1] - s.NECK[-1][1] - .6)

    PLAN = dict(
        neck=dict(at=(0, .4, -35.5), z=(0, .0, -1), lo=(-9, -14, -48), hi=(9, 10, -32), tris=300, joint=(0, 0, -35.5), out=(0, 0, -1), bone=[(0, 2, -36), (0, 2.4, -45)]),
        shoulder=dict(at=(7.6, -.2, -15), z=(-.6, -13.2, -30), lo=(1, -18, -49), hi=(16, 11, -10), tris=460, joint=(6.8, -1, -20.5), out=(1, 0, 0), bone=[(8.4, -5.5, -22), (6.2, -13.3, -43)]),
        ribs=dict(at=(5, -3, -14.75), z=(0, 0, 1), lo=(-1, -18, -41), hi=(13, 11, 9), tris=640, axis=1, wide=(.20, 1.), joint=(1.5, 5.0, -14.75), out=(1, 0, 0)),
        saddle=dict(at=(0, 0, 6), z=(0, 0, 1), lo=(-13, -13, 0), hi=(13, 11, 28), tris=340, wide=(1.05, .95), joint=(0, 0, 6), out=(0, 0, 1), bone=[(0, 4.4, 6.5), (0, 4.2, 24.5)]),
        leg=dict(at=(6.4, .4, 36), z=(2.4, -12.4, -43), lo=(-1, -17, -11), hi=(16, 11, 40), tris=600, joint=(5.2, 0, 25), out=(.2, 0, 1), bone=[(6.6, -.6, 30), (8.6, -12.5, -6)]),
        tail=dict(at=(0, 7.0, 36.5), z=(0, -17, 3.4), lo=(-10, -13, 31), hi=(10, 9, 45), tris=280, joint=(0, 4, 36), out=(0, .1, 1)),
    )

    def room(s, part, p):
        return (np.abs(s.body(p) + s.wall(p)) < .5) & (part == 'ribs')

    def wall(s, p):
        return s.WALL + 2.2 * step(2, 6.5, p[..., 1])        # thick beside the backbone

    # -------------------------------------------------------- who gets what
    def parts(s):
        c = s.CUTS
        hull = s.body

        def rump(p):
            return np.maximum(smax(hull(p), c['saddle'] - s.along(p), .25), -p[..., 0])

        def pad(p):
            return smax(s.tail(p), -(smin(hull(p), np.minimum(s.leg(p), s.leg(mirrored(p))), 2.) + s.ROOT), .3)

        def limb(p):                                         # the leg where it lies along the flank: it doesn't reach into the body
            return smax(s.leg(p), -(hull(p) + 1.2), .4)

        def leg(p):
            behind = np.maximum(smax(s.leg(p), c['saddle'] - s.along(p), .25), -p[..., 0])
            d = smin(np.minimum(rump(p), behind), limb(p), .8)
            return smax(d, -(s.tail(p) - .01), .3)

        def shoulder(p):
            return smax(s.arm(p), -(hull(p) + 1.4), .3)

        def neck(p):
            d = smin(hull(p), tube(p, s.NECK, 3.), 2.5)
            d = smax(smax(d, s.along(p) - c['neck'], .25), s.NECK_END - p[..., 2], .25)
            return smax(d, -np.minimum(s.arm(p), s.arm(mirrored(p))), .3)

        def saddle(p):
            d = smax(hull(p), np.maximum(c['ribs'] - s.along(p), s.along(p) - c['saddle']), .25)
            return smax(d, -np.minimum(limb(p), limb(mirrored(p))), .3)

        def ribs(p):
            d = smax(hull(p), np.maximum(c['neck'] - s.along(p), s.along(p) - c['ribs']), .25)
            d = np.maximum(d, -p[..., 0])
            d = smax(d, -(hull(p) + s.wall(p)), .5)
            return smax(d, -np.minimum(shoulder(p), limb(p)), .3)
        return dict(neck=(neck, False), shoulder=(shoulder, True), ribs=(ribs, True), saddle=(saddle, False), leg=(leg, True), tail=(pad, False))

    def whole(s, p):
        """all of it in one piece, for a quick look"""
        q = np.where(p[..., :1] < 0, mirrored(p), p)         # both sides are the same but for the tail
        d = smax(smin(s.body(q), tube(q, s.NECK, 3.), 2.5), s.NECK_END - p[..., 2], .25)
        d = np.minimum(np.minimum(d, s.leg(q)), s.arm(q))
        return np.minimum(d, s.tail(p))


class Goat(Sheep):
    """Lean and dark, hardly any fat, long thin legs, a long neck, the hip bones stand out, and a short tail that points up"""
    name = 'goat'
    K = V(.86, .90, .90)
    BODY = [(-39.5, 2.4, 2.8, 3.2, .8), (-37, 4.0, 4.6, 6.0, .4), (-33, 5.9, 6.4, 9.4, -.2), (-28, 7.4, 7.6, 12.4, -.8), (-20, 8.6, 8.4, 13.8, -1.2), (-10, 9.2, 8.7, 13.4, -1.2),
            (0, 9.0, 8.5, 10.8, -.7), (8, 8.0, 8.2, 8.2, -.1), (16, 7.6, 8.1, 7.0, .4), (24, 8.0, 8.0, 7.2, .3), (31, 7.0, 6.8, 7.0, 0), (36, 4.6, 4.6, 5.4, -.4), (38.5, 2.2, 2.6, 3.0, -.6)]
    NECK = [(0, 1.4, -31, 5.6), (0, 2.4, -39, 4.2), (0, 2.8, -46, 3.6), (0, 3.0, -56, 3.5)]
    NECK_END = -50.5
    LEG = [(4.9, -.8, 31, 5.0), (6.6, -3.8, 24, 4.6), (8.4, -7.4, 15.5, 3.6), (9.4, -10.2, 8, 2.35), (9.0, -12.2, -1, 1.65), (8.2, -13.2, -9.5, 1.35)]
    HOCK = (8.0, -13.4, -11, 1.95)
    BLADE = ((7.0, .4, -20.5), (3.0, 7.4, 6.2))
    ARM = [(7.9, -4.8, -22, 3.7), (8.2, -9.4, -25, 2.9), (7.3, -12.4, -32, 2.0), (6.2, -13.6, -40, 1.5), (5.6, -14.0, -46, 1.3)]
    KNEE = (5.5, -14.1, -47.6, 1.8)
    HIPS = ((5.0, 5.9, 24.5), (1.6, 1.5, 3.4))
    PINS = ((3.3, 3.2, 36.6), (1.0, 1.3, 1.5))
    LEAN, ROUND, TAIL_FAT = .62, .5, -.45
    ROOT = .8
    FLESH, TALLOW = ('#66291f', '#924a3a'), ('#d8cfba', '#f8f1e2')
    CORDS = [(-46.5, [(0, 2.9, 3.9)]), (44.5, [])]
    PLAN = dict(Sheep.PLAN,
        neck=dict(at=(0, .6, -35.5), z=(0, .0, -1), lo=(-9, -14, -53), hi=(9, 11, -32), tris=300, joint=(0, 0, -35.5), out=(0, 0, -1), bone=[(0, 2.2, -36), (0, 3.6, -49)]),
        shoulder=dict(at=(7.0, -.2, -15), z=(-.7, -13.8, -33), lo=(0, -19, -53), hi=(16, 11, -10), tris=440, joint=(6.0, -1, -20.5), out=(1, 0, 0), bone=[(7.6, -5.5, -22), (5.6, -14.0, -46)]),
        leg=dict(at=(6.0, .4, 36), z=(2.2, -13.0, -46), lo=(-1, -18, -15), hi=(16, 11, 40), tris=580, joint=(5.0, 0, 25), out=(.2, 0, 1), bone=[(6.2, -.6, 30), (8.2, -13.1, -9)]),
        tail=dict(at=(0, 5.0, 35.0), z=(0, 5.5, 6.6), lo=(-6, 1, 31), hi=(6, 15, 47), tris=140, joint=(0, 5.4, 35.4), out=(0, .6, .8), cell=.35))

    def tail(s, p):
        # a flat pointed leaf, it stands up at a slant, a ridge along its middle
        a, b = V(0, 4.2, 33.6), V(0, 12.6, 42.4)
        w = (b - a) / np.linalg.norm(b - a)
        t = np.clip((p - a) @ w / np.linalg.norm(b - a), 0, 1)
        q = p - a - L3(t * np.linalg.norm(b - a)) * w
        wide = np.interp(t, [0, .3, .5, .75, 1], [3.2, 3.6, 3.3, 2.0, .2])
        x, r = q[..., 0], np.linalg.norm(q[..., 1:], axis=-1)
        return (np.sqrt((x / np.maximum(wide, .1)) ** 2 + (r / np.maximum(.34 * wide, .1)) ** 2 + 1e-9) - 1) * .4 * np.maximum(wide, .3) - .12


class Calf(Sheep):
    """Large and angular: a level back, broad hips with their bones standing out, a deep chest, long legs with thick joints. Only a short flat stump of a tail"""
    name = 'calf'
    K = V(1.20, 1.18, 1.14)
    BODY = [(-39.5, 3.0, 3.4, 4.0, .4), (-37, 5.2, 5.2, 7.4, 0), (-33, 7.0, 6.9, 10.4, -.4), (-28, 8.5, 7.9, 12.8, -.9), (-20, 9.4, 8.5, 13.8, -1.2), (-10, 9.9, 8.7, 13.4, -1.2),
            (0, 9.9, 8.6, 12.0, -.9), (8, 9.5, 8.4, 10.2, -.5), (16, 9.5, 8.5, 9.0, -.2), (24, 9.9, 8.7, 8.6, 0), (31, 9.3, 8.3, 8.2, -.1), (36, 6.8, 6.6, 6.6, -.4), (39, 3.0, 3.4, 3.6, -.6)]
    NECK = [(0, .8, -31, 7.0), (0, 1.4, -38, 5.9), (0, 1.6, -44, 5.3), (0, 1.6, -52, 5.2)]
    LEG = [(5.6, -.6, 31, 6.3), (7.4, -3.6, 24, 5.8), (9.0, -7.2, 16, 4.5), (10.0, -10.0, 8, 3.0), (9.6, -11.9, -1, 2.15), (8.8, -12.9, -9, 1.75)]
    HOCK = (8.6, -13.0, -10.8, 2.55)
    ARM = [(8.7, -4.8, -22, 4.5), (9.0, -9.2, -25, 3.7), (8.0, -12.0, -31, 2.6), (6.8, -13.2, -38, 1.95), (6.2, -13.5, -42.5, 1.7)]
    KNEE = (6.1, -13.6, -44.2, 2.4)
    HIPS = ((6.6, 6.2, 24.5), (1.9, 1.7, 3.8))
    PINS = ((4.4, 3.4, 38.2), (1.3, 1.6, 1.8))
    RIBS = 11
    LEAN, ROUND, TAIL_FAT = .50, .5, -.35
    ROOT = .7
    FLESH, TALLOW = ('#6e2b22', '#9a4d3c'), ('#d8c694', '#f3e6bf')
    CORDS = [(-43.0, [(0, 1.6, 5.7)]), (45.0, [])]
    PLAN = dict(Sheep.PLAN,
        neck=dict(Sheep.PLAN['neck'], bone=[(0, 1.6, -36), (0, 2.0, -45)]),
        leg=dict(at=(6.8, .4, 36.5), z=(2.2, -12.8, -46), lo=(-1, -18, -15), hi=(17, 11, 41), tris=600, joint=(5.6, 0, 25), out=(.2, 0, 1), bone=[(6.8, -.6, 30), (8.8, -12.8, -9)]),
        tail=dict(at=(0, 6.6, 34.0), z=(0, -3.0, 8.6), lo=(-7, -2, 31), hi=(7, 12, 46), tris=140, joint=(0, 6.2, 36.4), out=(0, .2, 1), cell=.4))

    def tail(s, p):
        # the backbone goes on a hand's breadth behind the rump: a wedge, cut off flat
        z = p[..., 2]
        t = np.clip((z - 34) / 9, 0, 1)
        y = p[..., 1] - (6.6 - 3.4 * t ** 1.5)
        w, h = 3.4 - 1.7 * t, 2.2 - .7 * t + .22 * np.cos(z * 2 * np.pi / 2.9)
        d = (np.sqrt((p[..., 0] / w) ** 2 + (y / h) ** 2 + 1e-9) - 1) * h * .8
        return smax(d, np.maximum(z - 42.6, 33 - z), .5)


class Hen:
    """Plucked and tied the way one puts it on a spit: on its back, breast up, the wings folded against its sides, the legs laid back and side by side.
    Its shanks reach out behind, by them one carries it. Over the breastbone runs one ridge, never a furrow"""
    name = 'hen'
    K = 1.
    BREAST = [((0, .6, -2.2), (6.0, 5.6, 8.6)), ((0, -1.0, 3.0), (5.2, 4.5, 7.4))]
    KEEL = [(0, 5.0, -8.0, 1.5), (0, 5.4, -3.5, 1.3), (0, 4.2, 3.0, .9)]
    NECK = [(0, -.2, -8, 2.8), (0, -.4, -14, 1.9)]
    NECK_END = -11.6
    LEG = [(4.7, -.9, 5.6, 2.5), (5.5, 1.2, .8, 2.6), (5.2, 2.9, 1.8, 2.3), (4.2, 3.7, 6.0, 2.0), (2.6, 3.7, 10.2, 1.15), (1.35, 3.5, 13.6, .74), (1.0, 3.3, 17.6, .66)]
    HOCK = (1.7, 3.55, 12.4, 1.12)
    WING = [(4.7, 1.0, -7.2, 1.7), (6.5, -.6, -1.6, 1.15), (6.9, -1.3, -.6, 1.1), (6.7, -2.5, -5.0, 1.0), (5.6, -3.2, -7.2, .75), (4.2, -3.9, -4.6, .5)]
    RUMP = ((0, -1.6, 10.2), (1.7, 1.0, 2.2))
    CUTS = {}
    RIBS = 0
    SEAM = 1.3
    ROOM = 0.
    FLESH, TALLOW = ('#d3a266', '#e6c386'), ('#dfc07c', '#f6e6b2')
    BARE = ('#b98a3c', '#dcb25c')                            # its shanks
    END = 16.6                                               # cut off flat there
    TIE = 14.7                                               # the cord round both
    CORDS = [(12.9, [(1.6, 3.5, 1.0), (-1.6, 3.5, 1.0)]), (-13.6, [])]
    PLAN = dict(
        breast=dict(at=(0, 0, -12), z=(0, 0, 1), lo=(-9, -8, -13), hi=(9, 9, 14), tris=420, wide=(1.08, .96), bone=[(0, -3.2, -11), (0, -3.0, 7)], cell=.3),
        leg=dict(at=(5.2, .8, 1), z=(-3.6, 2.6, 16), lo=(-.2, -6, -4), hi=(10, 8, 19), tris=260, joint=(4.6, .4, 3.2), out=(1, .1, .1), bone=[(5.3, 2.4, 1.6), (1.3, 3.4, 16)], cell=.22),
        wing=dict(at=(5.4, -.6, -9.4), z=(1.0, -1.6, 9), lo=(2, -7, -11), hi=(10, 5, 3), tris=200, joint=(4.9, .6, -6.4), out=(1, 0, 0), cell=.22),
    )

    def along(s, p):
        return p[..., 2]

    def body(s, p):
        d = smin(ellipsoid(p, *s.BREAST[0]), ellipsoid(p, *s.BREAST[1]), 2.2)
        d = smin(d, tube(p, s.KEEL, 1.5), 3.2)
        d = smin(d, tube(p, s.NECK, 1.), 2.2)
        d = smin(d, ellipsoid(p, *s.RUMP), 1.4)
        return smax(d, s.NECK_END - p[..., 2], .2)

    def leg(s, p):
        d = smin(tube(p, s.LEG, 1.1), ellipsoid(p, s.HOCK[:3], V(1, 1, 1.25) * s.HOCK[3]), .5)
        d = d - .16 * step(.75, .55, np.abs(p[..., 2] - s.TIE)) * (.6 + .4 * np.cos((p[..., 2] - s.TIE) * 2 * np.pi / .43))
        return smax(d, p[..., 2] - s.END, .12)

    def wing(s, p):
        return tube(p, s.WING, .8)

    def fat(s, part, p, n):
        x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
        bone = np.zeros(len(p))
        f = np.full(len(p), .30)
        if part == 'leg':
            bone = step(s.HOCK[2] - .5, s.HOCK[2] + .5, z)
        return f, bone

    def raw(s, part, p, n):
        if part == 'breast':
            return step(-.6, -.9, n[:, 2]) * step(s.NECK_END + .5, s.NECK_END + .15, p[:, 2]), 1.9 * np.hypot(p[:, 0], p[:, 1] + .3)
        if part == 'leg':
            return step(.6, .9, n[:, 2]) * step(s.END - .3, s.END - .1, p[:, 2]), 3.4 * np.hypot(np.abs(p[:, 0]) - s.LEG[-1][0] - .06, p[:, 1] - s.LEG[-1][1])
        return None

    def cord(s, part, p):
        """1 where the string lies that ties its legs, and which of its turns is in the light"""
        z = p[:, 2] - s.TIE
        return (np.abs(z) < .62) * float(part == 'leg'), .5 + .5 * np.cos(z * 2 * np.pi / .43)

    def room(s, part, p):
        return np.zeros(len(p), bool)

    def parts(s):
        def legs(p):
            return np.minimum(s.leg(p), s.leg(mirrored(p)))

        def wings(p):
            return np.minimum(s.wing(p), s.wing(mirrored(p)))

        def leg(p):                                          # it takes the skin over its thigh along
            return np.maximum(smax(s.leg(p), -(s.body(p) + 1.5), .3), .02 - p[..., 0])

        def wing(p):
            return smax(smax(s.wing(p), -(s.body(p) + .9), .2), -(s.leg(p) - .01), .15)

        def breast(p):
            return smax(s.body(p), -np.minimum(np.minimum(leg(p), leg(mirrored(p))), np.minimum(wing(p), wing(mirrored(p)))), .15)
        return dict(breast=(breast, False), leg=(leg, True), wing=(wing, True))

    def whole(s, p):
        q = np.where(p[..., :1] < 0, mirrored(p), p)
        return np.minimum(np.minimum(s.body(q), s.leg(q)), s.wing(q))


class Duck(Hen):
    """Longer, flatter and broader than a chicken, with short legs far behind, long wings, and a lot of fat under a pale skin"""
    name = 'duck'
    K = V(1.10, 1.0, 1.16)
    BREAST = [((0, .1, -1.6), (6.4, 5.0, 9.6)), ((0, -.9, 4.0), (5.6, 4.3, 7.4))]
    KEEL = [(0, 3.7, -8.0, 1.7), (0, 4.1, -3.0, 1.6), (0, 3.3, 4.0, 1.2)]
    NECK = [(0, 0, -8, 3.0), (0, 0, -15, 2.2)]
    NECK_END = -12.6
    LEG = [(5.0, -.9, 7.6, 2.3), (5.9, .7, 4.0, 2.2), (5.5, 2.1, 5.0, 1.9), (4.4, 2.8, 8.4, 1.6), (2.8, 3.0, 11.6, 1.0), (1.5, 2.9, 14.2, .76), (1.05, 2.8, 18.6, .70)]
    END, TIE = 17.2, 15.3
    HOCK = (1.9, 2.95, 13.0, 1.15)
    WING = [(5.0, .8, -8.0, 1.7), (7.0, -.6, .4, 1.15), (7.3, -1.2, 1.6, 1.1), (7.1, -2.3, -4.0, 1.0), (6.0, -3.0, -7.4, .8), (4.6, -3.7, -4.0, .5)]
    RUMP = ((0, -1.0, 11.4), (2.4, 1.1, 2.6))
    FLESH, TALLOW = ('#c7a56c', '#dcc088'), ('#dcc896', '#f5e8c2')
    BARE = ('#b9762c', '#d99a47')
    CORDS = [(13.6, [(1.8, 2.9, 1.05), (-1.8, 2.9, 1.05)]), (-14.6, [])]
    PLAN = dict(Hen.PLAN,
        breast=dict(Hen.PLAN['breast'], at=(0, 0, -13), lo=(-9, -8, -14), hi=(9, 9, 16)),
        leg=dict(Hen.PLAN['leg'], at=(5.4, .4, 4), z=(-3.6, 2.4, 13), joint=(4.9, .4, 6.0), bone=[(5.6, 1.8, 5), (1.4, 2.8, 16.4)]),
        wing=dict(Hen.PLAN['wing'], at=(5.8, -.6, -10.0), z=(1.0, -1.6, 11.5), lo=(2, -7, -12), hi=(11, 5, 5), joint=(5.3, .5, -7.2)))


class Sized:
    """the same animal in its true size: everything animals.py asks an animal for, in centimetres of the game"""
    def __init__(s, a):
        s.a, s.k = a, np.ones(3) * a.K
        k, most = s.k, float(np.min(s.k))
        for n in ('name', 'RIBS', 'FLESH', 'TALLOW', 'SEAM', 'ROOM'):
            setattr(s, n, getattr(a, n))
        s.BARE = getattr(a, 'BARE', ('#b39a75', '#e3d3b0'))
        s.CUTS = {n: h * k[2] for n, h in a.CUTS.items()}
        s.CORDS = [(z * k[2], [(x * k[0], y * k[1], r * (k[0] + k[1]) / 2) for x, y, r in loop]) for z, loop in a.CORDS]
        s.PLAN = {}
        for n, q in a.PLAN.items():
            q = dict(q)
            for w in ('at', 'z', 'lo', 'hi', 'joint', 'out'):
                if w in q:
                    q[w] = V(*q[w]) * k
            if 'bone' in q:
                q['bone'] = [V(*b) * k for b in q['bone']]
            s.PLAN[n] = q
        s.shrunk = lambda f: (lambda p: f(p / k) * most)
        s.whole = s.shrunk(a.whole)

    def parts(s):
        return {n: (s.shrunk(f), two) for n, (f, two) in s.a.parts().items()}

    def along(s, p):
        return s.a.along(p / s.k) * s.k[2]

    def _way(s, n):
        n = n * s.k
        return n / np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-9)

    def fat(s, part, p, n):
        return s.a.fat(part, p / s.k, s._way(n))

    def raw(s, part, p, n):
        return s.a.raw(part, p / s.k, s._way(n))

    def room(s, part, p):
        return s.a.room(part, p / s.k)

    def cord(s, part, p):
        return s.a.cord(part, p / s.k) if hasattr(s.a, 'cord') else None


ALL = {c.name: c for c in (Sheep, Goat, Calf, Hen, Duck)}
