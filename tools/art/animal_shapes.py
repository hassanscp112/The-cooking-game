"""The bodies of the whole animals, each one distance function shared out among its parts as a butcher would. tools/art/animals.py makes the game's files.
Centimetres: Y up, -Z the neck, zero is where the spit's bar goes through. No animal has a head.

An animal of its own: a class with its tables, or one that takes over another's and changes what is different. `K` makes all of it larger or smaller.
What every animal has to keep (learned on the first sheep, which looked like somebody lying there): legs folded under the body, a flat neck, no joint and
no rib square to the backbone, one round bone in a cut, an odd number of ribs, no skin colour anywhere. Look at it from both ends and from above."""
import os
import sys

import numpy as np
from scipy import interpolate, ndimage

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
    BODY = [(-39.5, 3.4, 3.6, 5.6, .4), (-37, 5.6, 5.4, 9.6, 0), (-33, 7.6, 7.0, 12.2, -.4), (-28, 9.0, 8.0, 13.9, -.9), (-20, 10.0, 8.7, 14.8, -1.2), (-10, 10.5, 9.1, 14.6, -1.2),
            (0, 10.5, 9.1, 13.8, -1.0), (8, 10.0, 8.8, 12.6, -.6), (16, 9.6, 8.5, 11.4, -.3), (24, 9.3, 8.3, 10.4, -.1), (31, 8.2, 7.4, 9.0, -.3), (36, 5.8, 5.2, 6.4, -.8), (38.5, 2.8, 2.8, 3.4, -1.0)]
    NECK = [(0, 1.0, -31, 6.8), (0, 1.8, -38, 5.4), (0, 2.0, -44, 4.7), (0, 2.0, -52, 4.6)]
    NECK_END = -45.0                                         # cut straight, with the round bone in its middle
    LEG = [(4.7, -1.2, 31, 6.2), (6.4, -4.6, 24.5, 5.9), (8.5, -8.0, 17, 5.0), (8.9, -10.6, 10, 3.3), (8.2, -12.2, 3, 2.25), (7.4, -12.8, -3, 1.8)]
    # the shoulder blade: a flat fan, narrow at the elbow and broad above, there cut off straight. (height, foremost, hindmost) at the elbow and at
    # the cut, and how thick it lies on the body: at its rims, and more in its middle. As one round thing with a round end it was indecent, alone in a hand
    BLADE = ((-11.0, -25.5, -15.5), (6.2, -31.0, -9.5), (.45, 1.5))
    ARM = [(8.7, -4.8, -20.5, 4.9), (8.9, -9.4, -21, 4.1), (7.9, -12.4, -26, 2.8), (6.8, -13.6, -31, 2.05), (6.2, -13.9, -34.5, 1.75)]
    CORDS = [(-42.0, [(0, 2.0, 5.0)]), (46.5, [])]           # what keeps it from sliding along the bar: a cord round the neck and one round the bar behind the tail. Along it, and what lies in the loop there
    CUTS = dict(neck=-35.5, ribs=6.0, saddle=25.0)           # where one part ends and the next begins
    ROOT = 1.0                                               # how deep the tail sits in the body
    WALL = 2.9                                               # how thick the ribs are
    RIBS = 9
    K = V(1.10, 1.20, .90)                                   # all of it so much larger, or three numbers: wider, higher, longer. Deep and short: long and low, with four short legs, it was a crocodile
    HIPS = None                                              # the bones that stand out where the hind legs begin: where the right one is, and how large
    RUMP = None                                              # where the broad end of the backbone lies between the hind legs: it fills the furrow there. Two round halves with a furrow are somebody's behind
    LEAN = 0.                                                # so much less fat than a sheep
    ROUND = 0.                                               # and less again on the round of the hind leg, where the meat lies open
    TAIL_FAT = 3.
    TAIL_IN = True                                           # its root sits in the rump. Else it only lies on it, on one side: the other side is the same turned round
    FLESH, TALLOW = ('#5e1f19', '#8a392d'), ('#d9ccb2', '#fbf5e6')      # dark and light of the meat, and of the fat on it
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

    def body(s, p, plain=False):
        """plain: without the backbone and the ribs, for what lies on them"""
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
        if plain:
            return f
        back = step(1.5, 5, y) * step(-41, -36, z) * step(37, 32, z)
        f = f - back * (.40 + .38 * s.knob(p)) * np.exp(-(x / 1.15) ** 2) + back * .45 * np.exp(-((np.abs(x) - 2.6) / 1.0) ** 2)      # the backbone, and beside it where the long muscles begin
        if s.HIPS:
            for m_ in (1, -1):
                f = smin(f, ellipsoid(p * [m_, 1, 1], *s.HIPS), 3.)
        if s.RUMP:
            f = smin(f, tube(p, s.RUMP, 2.) + .30 * step(4, 7, p[..., 1]) * (.5 - s.knob(p)), 4.)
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
        return s.sawn(d, p, s.LEG)

    BONE_OUT = 3.4                                           # so far the bare bone looks out of the meat of a shank

    def shank(s, p, pts):
        """the end of a shank: how far beyond its meat, how far from the middle of its bone, and how thick that is"""
        a, b = V(*pts[-1]), V(*pts[-2])
        u = (a - b)[:3] / np.linalg.norm((a - b)[:3])
        t = (p - a[:3]) @ u
        return t, np.linalg.norm(p - a[:3] - t[..., None] * u, axis=-1), max(.62 * a[3], .92), u

    def sawn(s, d, p, pts):
        """the meat ends all round, a thinner bare bone looks out of it and is sawn off flat: never one smooth thing with a round pale tip"""
        t, q, r, _ = s.shank(p, pts)
        near = np.maximum(-t - 6, q - 6)                     # only here
        end = smax(d, t - .5, .7)
        bone = smax(np.maximum(q - r * (1 + .10 * step(1.6, 3.2, t)), -t - 2.5), t - s.BONE_OUT, .25)
        return np.where(near < 0, smin(end, bone, .45), np.minimum(d, np.maximum(near, 1.)))

    def arm(s, p):
        return smin(s.sawn(tube(p, s.ARM, 2.5), p, s.ARM), s.blade(p), 1.6)

    def fan(s, p):
        """how far outside of the outline of the blade, seen from the side: straight lines, round only where two of them meet"""
        (y0, f0, b0), (y1, f1, b1), _ = s.BLADE
        y, z = p[..., 1], p[..., 2]
        t = (y - y0) / (y1 - y0)
        kf, kb = (f1 - f0) / (y1 - y0), (b1 - b0) / (y1 - y0)
        front, back = (f0 + (f1 - f0) * t - z) / np.hypot(1, kf), (z - b0 - (b1 - b0) * t) / np.hypot(1, kb)
        top = (y + .16 * (z - f1) - y1) / np.hypot(1, .16)   # the cut above runs down a little to the back: a line square to the backbone makes a cross with it
        return smax(smax(smax(front, back, 1.2), top, .5), y0 - y, 1.5)

    def flat(s, part):
        """where a part was cut off straight though nobody lies against all of that face: a point of it, and the way it looks"""
        return (V(0, s.BLADE[1][0], s.BLADE[1][1]), V(0, 1, .16)) if part == 'shoulder' else None

    def flesh(s, part, p, n):
        """where a part is cut flesh whatever lies beside it, or None. Of a shoulder it is its inner side: its rims cross the ribs and would be flesh and
        skin by turns, a row of teeth. They are skin, and fat() paints them"""
        if part == 'tail' and not s.TAIL_IN:                 # only its root
            return (p[..., 2] < 35.5) & (n[..., 2] < -.4)
        if part != 'shoulder':
            return None
        e = .2
        g = np.stack([s.body(p + e * V(*(np.arange(3) == i)), True) - s.body(p - e * V(*(np.arange(3) == i)), True) for i in range(3)], -1)
        return (s.body(p, True) < -.7) & (np.einsum('ij,ij->i', g, n) < -.5 * np.linalg.norm(g, axis=-1))

    def ridge(s, p):
        """1 on the ridge of the blade bone, it runs from the elbow up to the cut"""
        (y0, f0, b0), (y1, f1, b1), _ = s.BLADE
        t = (p[..., 1] - y0) / (y1 - y0)
        return np.exp(-((p[..., 2] - (.45 * f0 + .55 * b0) * (1 - t) - (.60 * f1 + .40 * b1) * t) / .75) ** 2) * step(.28, .5, t)

    def blade(s, p):
        e = s.fan(p)
        rim, more = s.BLADE[2]
        t = np.clip((p[..., 1] - s.BLADE[0][0]) / (s.BLADE[1][0] - s.BLADE[0][0]), 0, 1)
        out = rim + more * step(0, -4.5, e) * (1.25 - .5 * t) + .42 * s.ridge(p) * step(0, -2, e)
        return smax(smax(e, s.body(p, True) - out, .5), (3.6 - p[..., 0] - .35 * (p[..., 1] - 4)) * .9, .6)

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
        d = d + .34 * np.sin(y * 1.5 + .066 * x ** 2) * step(-.5, 1.5, c)      # soft folds across: smooth it is a pillow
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
            f = f - .10 * step(-5, 1, y) - 1.0 * step(18, 8, z) - .75 * step(.35, .95, np.sin(np.arctan2(y + 2, z - 25) * 3 + .9 + (N2.fbm(p / 100, 9., 3) - .5) * 5)) * step(1, 6, np.hypot(y + 2, z - 25))
            bone = s.bare(p, s.LEG)
            f = f - s.ROUND * step(26, 34, z + .5 * y)
            if s.RUMP:                                        # the backbone goes on to the tail, one pale line: single spots on its rim made toes of them on a leg that lies alone. No pale field on either side of it: two of them are eyes, or worse
                f = f - .25 * step(24, 27, z) * step(-6, 0, y) + (.75 + .5 * s.knob(p)) * np.exp(-(x / 1.0) ** 2) * step(24, 26, z) * step(36, 33, z) * step(2, 4, y)
        if part == 'shoulder':
            a = np.arctan2(z + 20, y + 16)                    # the muscles of the blade spread out from the elbow like the ribs of a fan, fat between them
            stripe = np.sin(a * 10 + (N2.fbm(p / 100, 11., 3) - .5) * 13)      # bent and broken: straight ones side by side are bacon
            f = f + .15 * step(0, 5, y) - .7 * step(-25, -31, z) - .46 * step(-.6, .8, stripe) - .45 * (N1.fbm(p / 100 + 4, 7., 2) - .35) + .35 * np.exp(-((s.fan(p) + .9) / .8) ** 2) * step(-6, -2, y)      # and a rim of fat along its cut
            f = np.where(s.fan(p) > -1.2, np.maximum(f, 1.5 * step(-.1, -.7, s.body(p, True)) - .75), f)      # and all round where it was cut from the ribs
            bone = np.maximum(s.bare(p, s.ARM), .55 * s.ridge(p) * step(6, 4, y))
        if part == 'ribs':
            k = s.rib(p)
            low = step(8.6, 6.2, y)
            low = low * (1 - step(3.6, 1.8, x) * step(5, 6.5, y))      # they fade out before they reach the backbone
            f = f + low * (1.15 * k - .60)                   # every rib pale, the meat between them dark and wider than they are: white stripes with a little red between them are bacon
            within = step(.1, .5, -(n[:, 0] * np.sign(p[:, 0]) * x / 10 + n[:, 1] * (y + 2) / 12) / np.maximum(np.hypot(x / 10, (y + 2) / 12), .05))
            f = f * (1 - within) + within * (-.52 + .75 * k)  # and from within one sees them too
            bone = bone * (1 - within)
        return f - np.maximum(s.LEAN, s.RED.get(part, 0.)) * (1 - bone), bone

    RED = dict(shoulder=.62, leg=.50, neck=.34, ribs=.45)              # single in a hand they have to be meat at first sight: dark red with streaks of fat

    def bare(s, p, pts):
        """1 where the bone looks out of the end of a shank, the meat ends there in a ragged line"""
        t, _, _, u = s.shank(p, pts)
        q = p - V(*pts[-1][:3])
        return step(.15, .75, t + .35 * np.sin(np.arctan2(q[:, 1], q[:, 0]) * 3 + 1))

    def raw(s, part, p, n):
        """where the butcher cut it: 1 there, and how far that is from the bone in units of the whole cut"""
        if part in ('leg', 'shoulder'):                      # the sawn end of its bone
            t, q, r, u = s.shank(p * V(1, 1, 1), s.LEG if part == 'leg' else s.ARM)
            return step(.55, .85, n @ u) * step(s.BONE_OUT - .5, s.BONE_OUT - .2, t), q, r * .98, 9.
        if part != 'neck':
            return None
        z0, d = s.NECK_END, np.hypot(p[:, 0], p[:, 1] - s.NECK[-1][1] - .6)
        deep = smin(s.body(p), tube(p, s.NECK, 3.), 2.5)
        return step(-.55, -.85, n[:, 2]) * step(z0 + 1., z0 + .35, p[:, 2]), d, 1.15, d - deep - .55 - .35 * np.sin(np.arctan2(p[:, 0], p[:, 1]) * 2 + .7)      # the rim of fat is thin and uneven: a broad white one round red round white is an eye

    PLAN = dict(
        neck=dict(at=(0, .4, -35.5), z=(0, .0, -1), lo=(-9, -14, -48), hi=(9, 10, -32), tris=300, joint=(0, 0, -35.5), out=(0, 0, -1), bone=[(0, 2, -36), (0, 2.4, -45)]),
        shoulder=dict(at=(7.4, 1.0, -16), z=(-.8, -15.0, -19.5), lo=(1, -18, -49), hi=(16, 11, -6), tris=480, joint=(6.8, -1, -20.5), out=(1, 0, 0), bone=[(8.4, -5.5, -22), (6.2, -13.9, -34)]),
        ribs=dict(at=(5, -3, -14.75), z=(0, 0, 1), lo=(-1, -18, -41), hi=(13, 11, 9), tris=640, axis=1, wide=(.20, 1.), joint=(1.5, 5.0, -14.75), out=(1, 0, 0)),
        saddle=dict(at=(0, 0, 6), z=(0, 0, 1), lo=(-13, -15, 0), hi=(13, 11, 28), tris=340, wide=(1.05, .95), joint=(0, 0, 6), out=(0, 0, 1), bone=[(0, 4.4, 6.5), (0, 4.2, 24.5)]),
        leg=dict(at=(6.4, .4, 36), z=(2.4, -12.4, -43), lo=(-1, -17, -11), hi=(16, 11, 40), tris=600, joint=(5.2, 0, 25), out=(.2, 0, 1), bone=[(6.6, -.6, 30), (7.4, -12.8, -3)]),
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
            d = s.leg(p)
            return smax(np.maximum(d, (d - hull(p)) * .7), -(hull(p) + 1.2), .4)      # nor lies it just under the skin of the belly: that skin would be too thin to be there

        def leg(p):
            behind = np.maximum(smax(s.leg(p), c['saddle'] - s.along(p), .25), -p[..., 0])
            d = smin(np.minimum(rump(p), behind), limb(p), .8)
            return smax(d, -(s.tail(p) - .01), .3) if s.TAIL_IN else d

        def shoulder(p):
            h = hull(p)
            d = s.sawn(tube(p, s.ARM, 2.5), p, s.ARM)
            d = smax(np.maximum(d, (d - h) * .7), -(h + 1.4), .3)
            b = smax(s.blade(p), -(s.body(p, True) + 1.25 + 1.2 * step(1.5, 6, p[..., 1])), .3)      # deeper beside the backbone, the ribs are thick there: so the cut face above is broad
            return smin(d, b, 1.2)

        def chest(p):                                        # with the root of the neck on it: without, the ribs begin lower than the neck ends
            return smin(hull(p), tube(p, s.NECK, 3.), 2.5)

        def neck(p):
            d = chest(p)
            d = smax(smax(d, s.along(p) - c['neck'], .25), s.NECK_END - p[..., 2], .25)
            return smax(d, -np.minimum(shoulder(p), shoulder(mirrored(p))), .3)      # not all of the arm: what of it lies deep in the body is neck, or there is a hole

        def saddle(p):
            d = smax(hull(p), np.maximum(c['ribs'] - s.along(p), s.along(p) - c['saddle']), .25)
            return smax(d, -np.minimum(limb(p), limb(mirrored(p))), .3)

        def ribs(p):
            d = smax(chest(p), np.maximum(c['neck'] - s.along(p), s.along(p) - c['ribs']), .25)
            d = np.maximum(d, -p[..., 0])
            d = smax(d, -(chest(p) + s.wall(p)), .5)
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
    K = V(.96, 1.06, .82)
    BODY = [(-39.5, 3.0, 3.4, 5.0, .6), (-37, 4.8, 5.2, 8.6, .2), (-33, 6.7, 6.8, 11.4, -.2), (-28, 8.1, 7.8, 13.6, -.7), (-20, 9.1, 8.5, 14.6, -1.0), (-10, 9.7, 8.8, 14.4, -1.0),
            (0, 9.5, 8.7, 12.8, -.7), (8, 8.6, 8.4, 10.8, -.2), (16, 8.1, 8.3, 9.4, .2), (24, 8.3, 8.1, 9.0, .2), (31, 7.3, 7.0, 8.0, 0), (36, 4.9, 4.8, 5.8, -.4), (38.5, 2.3, 2.7, 3.1, -.6)]
    NECK = [(0, 1.4, -31, 6.0), (0, 2.4, -39, 4.6), (0, 2.8, -46, 4.0), (0, 3.0, -56, 3.9)]
    NECK_END = -48.5
    LEG = [(4.3, -1.0, 31, 5.3), (6.0, -4.4, 24.5, 5.0), (8.2, -8.0, 16.5, 4.1), (8.6, -10.8, 9, 2.6), (7.9, -12.6, 1, 1.8), (7.0, -13.2, -6, 1.45)]
    BLADE = ((-11.2, -25.0, -16.0), (6.2, -30.5, -10.5), (.4, 1.2))
    ARM = [(7.9, -4.8, -20.5, 4.0), (8.1, -9.6, -21, 3.2), (7.2, -12.8, -27, 2.2), (6.1, -14.0, -33, 1.65), (5.5, -14.3, -37.5, 1.4)]
    HIPS = ((5.0, 5.9, 24.5), (1.6, 1.5, 3.4))
    RUMP = [(0, 4.6, 22, 3.2), (0, 4.4, 31, 3.6), (0, 2.6, 36.0, 3.4), (0, -4.0, 36.4, 3.2)]
    LEAN, ROUND, TAIL_FAT = .62, .5, -.45
    ROOT = .8
    FLESH, TALLOW = ('#571b15', '#823327'), ('#d8cfba', '#f8f1e2')
    CORDS = [(-45.0, [(0, 2.9, 4.3)]), (44.5, [])]
    PLAN = dict(Sheep.PLAN,
        neck=dict(at=(0, .6, -35.5), z=(0, .0, -1), lo=(-9, -14, -53), hi=(9, 11, -32), tris=300, joint=(0, 0, -35.5), out=(0, 0, -1), bone=[(0, 2.2, -36), (0, 3.2, -47)]),
        shoulder=dict(at=(6.8, 1.0, -16), z=(-.8, -15.4, -22), lo=(0, -19, -53), hi=(16, 11, -7), tris=460, joint=(6.0, -1, -20.5), out=(1, 0, 0), bone=[(7.6, -5.5, -22), (5.5, -14.3, -37)]),
        leg=dict(at=(6.0, .4, 36), z=(2.2, -13.0, -46), lo=(-1, -18, -15), hi=(16, 11, 43), tris=580, joint=(5.0, 0, 25), out=(.2, 0, 1), bone=[(6.2, -.6, 30), (7.0, -13.2, -6)]),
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
    K = V(1.28, 1.40, 1.00)
    BODY = [(-39.5, 3.6, 3.8, 6.0, .3), (-37, 6.0, 5.6, 10.0, -.1), (-33, 7.9, 7.2, 12.6, -.4), (-28, 9.2, 8.1, 14.0, -.9), (-20, 10.0, 8.6, 14.8, -1.1), (-10, 10.5, 8.8, 14.6, -1.1),
            (0, 10.5, 8.7, 13.8, -.9), (8, 10.1, 8.5, 12.6, -.5), (16, 9.9, 8.6, 11.4, -.2), (24, 10.1, 8.8, 10.4, 0), (31, 9.5, 8.4, 9.4, -.1), (36, 7.0, 6.7, 7.2, -.4), (39, 3.1, 3.5, 3.8, -.6)]
    NECK = [(0, .8, -31, 7.6), (0, 1.4, -38, 6.4), (0, 1.6, -44, 5.7), (0, 1.6, -52, 5.6)]
    LEG = [(4.9, -.8, 31, 6.5), (6.7, -4.4, 24.5, 6.0), (8.8, -8.0, 17, 5.0), (9.2, -10.8, 9.5, 3.4), (8.5, -12.5, 2, 2.4), (7.6, -13.1, -5, 1.95)]
    ARM = [(8.7, -4.8, -20.5, 4.9), (9.0, -9.6, -21, 4.1), (8.0, -12.6, -26.5, 2.9), (6.8, -13.8, -32, 2.2), (6.2, -14.1, -36, 1.95)]
    HIPS = ((6.6, 6.2, 24.5), (1.9, 1.7, 3.8))
    RUMP = [(0, 4.6, 22, 3.6), (0, 4.6, 31, 4.2), (0, 2.8, 37.0, 4.2), (0, -4.0, 37.6, 3.8)]
    RIBS = 11
    LEAN, ROUND, TAIL_FAT = .50, .5, -.35
    ROOT = .7
    FLESH, TALLOW = ('#631f19', '#8e372c'), ('#d8c694', '#f3e6bf')
    TAIL_IN = False
    CORDS = [(-42.0, [(0, 1.6, 6.1)]), (45.0, [])]
    PLAN = dict(Sheep.PLAN,
        neck=dict(Sheep.PLAN['neck'], bone=[(0, 1.6, -36), (0, 2.0, -45)]),
        leg=dict(at=(6.8, .4, 36.5), z=(2.2, -12.8, -46), lo=(-1, -18, -15), hi=(17, 11, 45), tris=600, joint=(5.6, 0, 25), out=(.2, 0, 1), bone=[(6.8, -.6, 30), (7.6, -13.1, -5)]),
        tail=dict(at=(0, 6.6, 36.0), z=(7.0, -16.0, 1.5), lo=(-6, -13, 28), hi=(12, 12, 46), tris=220, joint=(0, 6.2, 36.4), out=(0, .2, 1), cell=.4))

    def tail(s, p):
        # long and thin, it hangs down beside the bar and lies on one half of the rump, every bone of it a knob: a short stump in the middle was indecent
        if not hasattr(s, 'way'):
            s.way = []
            for x, y, r in ((.3, 5.6, 2.3), (1.4, 5.0, 2.2), (3.2, 3.2, 1.95), (4.8, .7, 1.75), (6.0, -2.8, 1.5), (6.7, -6.4, 1.2), (6.8, -9.6, .8)):
                z = np.arange(44, 24, -.1)
                q = np.stack([np.full(len(z), x), np.full(len(z), y), z], -1)
                on = np.minimum(s.body(q), s.leg(q)) < 0
                s.way.append((x, y, z[on.argmax()] + (.62 if len(s.way) else -1.2) * r, r))
        d, far, at = None, np.zeros(p.shape[:-1]), 0.
        for a, b in zip(s.way[:-1], s.way[1:]):
            a_, b_ = V(*a[:3]), V(*b[:3])
            long = np.linalg.norm(b_ - a_)
            t = np.clip((p - a_) @ (b_ - a_) / long ** 2, 0, 1)
            c = np.linalg.norm(p - a_ - t[..., None] * (b_ - a_), axis=-1) - (a[3] + (b[3] - a[3]) * t)
            far = at + t * long if d is None else np.where(c < d, at + t * long, far)
            d = c if d is None else smin(d, c, .5)
            at += long
        return d + .17 * np.cos(far * 2 * np.pi / 2.7)


class Hen:
    """Plucked and tied the way one puts it on a spit: on its back, breast up, the wings folded against its sides, the legs laid back and side by side.
    Its shanks reach out behind, by them one carries it. Over the breastbone runs one ridge, never a furrow"""
    name = 'hen'
    K = 1.
    BREAST = [((0, .6, -2.2), (6.0, 5.6, 8.6)), ((0, -1.0, 3.0), (5.2, 4.5, 7.4))]
    KEEL = [(0, 5.0, -8.0, 1.5), (0, 5.4, -3.5, 1.3), (0, 4.2, 3.0, .9)]
    # the skin of its neck is folded under in a broad flat flap with creases. A round red cut with a ring in it, at the end of a round pale body, was indecent
    FLAP = ((0, -1.3, -9.0), (4.5, 1.7, 3.5))
    NECK_END = -11.9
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
        x, z = p[..., 0], p[..., 2]
        d = smin(d, ellipsoid(p, *s.FLAP) + .26 * np.cos(x * 2.3 + .9 * np.sin(x * .7 + 1)) * step(s.FLAP[0][2], s.FLAP[0][2] - 2., z), 1.3)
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
    FLAP = ((0, -1.1, -9.8), (4.9, 1.7, 3.6))
    NECK_END = -12.9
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


class Turkey(Hen):
    """The largest bird: a high full breast over a deep body, thick thighs, and strong shanks that one carries it by. Twice as heavy as a duck"""
    name = 'turkey'
    K = V(1.44, 1.46, 1.40)
    BREAST = [((0, .9, -3.0), (6.5, 6.0, 8.4)), ((0, -1.0, 3.2), (5.3, 4.7, 7.6))]
    KEEL = [(0, 5.6, -8.2, 1.9), (0, 6.2, -4.0, 1.7), (0, 4.7, 3.2, 1.0)]
    FLAP = ((0, -1.1, -9.4), (4.9, 2.0, 3.3))
    LEG = [(4.9, -.9, 5.8, 2.7), (5.9, 1.2, .6, 2.9), (5.5, 3.0, 1.7, 2.6), (4.4, 3.9, 6.2, 2.2), (2.7, 3.9, 10.6, 1.20), (1.35, 3.6, 13.8, .78), (1.0, 3.4, 17.8, .74)]
    HOCK = (1.7, 3.65, 12.6, 1.18)
    WING = [(5.1, 1.2, -7.4, 1.8), (7.1, -.6, -1.4, 1.20), (7.5, -1.4, -.4, 1.1), (7.2, -2.7, -5.2, 1.0), (6.0, -3.4, -7.6, .75), (4.5, -4.1, -4.8, .5)]
    END = 16.9
    FLESH, TALLOW = ('#c69a68', '#dcbb86'), ('#d9bd84', '#f0e2b8')
    CORDS = [(12.9, [(1.6, 3.6, 1.05), (-1.6, 3.6, 1.05)]), (-13.8, [])]
    PLAN = dict(
        breast=dict(Hen.PLAN['breast'], hi=(9, 10, 14), tris=520, cell=.33),
        leg=dict(Hen.PLAN['leg'], lo=(-.2, -6, -5), hi=(11, 9, 19), tris=320, cell=.26, bone=[(5.6, 2.4, 1.6), (1.3, 3.5, 16)]),
        wing=dict(Hen.PLAN['wing'], at=(5.8, -.6, -9.8), lo=(2, -8, -12), hi=(11, 6, 3), tris=240, cell=.26))


def flat(p, line, thick):
    """a fin: a flat sheet in the middle plane. `line`: its rim as (z, y), `thick`: half of it, a number for every place"""
    z, y = p[..., 2], p[..., 1]
    q = np.array(line, float)
    d = np.full(z.shape, 1e9)
    inside = np.zeros(z.shape, bool)
    for a, b in zip(q, np.roll(q, -1, 0)):
        e = b - a
        t = np.clip(((z - a[0]) * e[0] + (y - a[1]) * e[1]) / (e @ e), 0, 1)
        d = np.minimum(d, np.hypot(z - a[0] - t * e[0], y - a[1] - t * e[1]))
        cross = (a[1] > y) != (b[1] > y)
        inside ^= cross & (z < a[0] + (y - a[1]) / (e[1] if abs(e[1]) > 1e-9 else 1e-9) * e[0])
    d = np.where(inside, -d, d)
    return smax(d, np.abs(p[..., 0]) - thick, .5)


class Mangar:
    """The giant of the Tigris, as long as a cook is tall. It has no head, as no fish here has: a clean cut in front. One long body, a fin on its back,
    a small one below and the tail. The pair behind the cut and the pair below are left off: beside a round cut they looked like eyes.
    Seen from above a joint square to its back would be a cross, so its joints are arrows, as the flakes in a fish are"""
    name = 'mangar'
    K = 1.
    FRONT = -64.
    BODY = [(-66, 7.9, 12.2, 11.8, .2), (-58, 8.9, 13.6, 13.0, .1), (-46, 9.8, 14.9, 14.2, 0), (-32, 9.9, 15.2, 14.4, 0), (-18, 9.2, 14.3, 13.4, 0), (-4, 7.9, 12.4, 11.4, .1), (10, 6.2, 9.9, 9.1, .2),
            (24, 4.5, 7.4, 6.8, .2), (36, 3.1, 5.6, 5.2, .1), (45, 2.2, 5.0, 4.7, 0), (52, 1.5, 5.4, 5.2, 0)]
    TAIL = [(42, 3.2), (49, 6.6), (58, 12.4), (68, 17.6), (72.5, 18.6), (70, 12.5), (65.5, 6.0), (63.5, .6), (64.6, -5.4), (68.4, -12.2), (71.0, -18.0), (66.5, -17.0), (57, -11.8), (49, -6.2), (42, -3.2)]
    BACK = [(-34, 11), (-32, 16.5), (-28.5, 24.2), (-25, 26.0), (-21.5, 22.6), (-18, 21.4), (-14, 19.0), (-9.5, 17.8), (-4, 14.8), (-1, 10)]
    BELOW = [(17, -4), (19.5, -9.6), (25, -15.4), (27.6, -14.8), (28.4, -11.2), (31.5, -7.8), (33, -3)]
    CUTS = dict(front=-37., middle=-8., loin=21.)            # where one part ends and the next begins
    CORDS = [(-65.6, []), (54.5, [(0, 0, 5.6)])]
    RIBS = 0
    SEAM = 1.6
    ROOM = 0.
    FLESH, TALLOW = ('#c98f7e', '#dcb4a0'), ('#e6cdb8', '#f3e3d2')
    SCALE = 2.9                                              # centimetres
    ALIVE = 1300, 512                                        # triangles, and dots of its picture
    SHEETS = dict(front=(0, 0, 256), middle=(256, 0, 256), loin=(512, 0, 256), tail=(768, 0, 256))
    PLAN = dict(
        front=dict(at=(0, 0, -37), z=(0, 0, -1), lo=(-12, -17, -66), hi=(12, 19, -34), tris=340, wide=(.66, 1.), joint=(0, 0, -37), out=(0, 0, -1), bone=[(0, 1.4, -38), (0, 1.4, -62)]),
        middle=dict(at=(0, 0, -37), z=(0, 0, 1), lo=(-12, -17, -43), hi=(12, 28, -5), tris=420, wide=(.66, 1.), joint=(0, 0, -8), out=(0, 0, -1), bone=[(0, 1.4, -36), (0, 1.4, -9)]),
        loin=dict(at=(0, 0, -8), z=(0, 0, 1), lo=(-10, -16, -14), hi=(10, 20, 24), tris=300, wide=(.66, 1.), joint=(0, 0, 21), out=(0, 0, 1), bone=[(0, 1.2, -7), (0, 1.0, 20)], cell=.45),
        tail=dict(at=(0, 0, 21), z=(0, 0, 1), lo=(-6, -20, 18), hi=(6, 20, 75), tris=420, wide=(.5, 1.), joint=(0, 0, 21), out=(0, 0, 1), bone=[(0, .9, 22), (0, .5, 44)], cell=.4, most=.17))

    def along(s, p):
        return p[..., 2] + .55 * (np.abs(p[..., 0]) - 3)

    def size(s, z):
        if not hasattr(s, 'line'):
            t = np.array(s.BODY, float)
            s.line = interpolate.PchipInterpolator(t[:, 0], t[:, 1:])
        return np.moveaxis(s.line(np.clip(z, s.BODY[0][0], s.BODY[-1][0])), -1, 0)

    def body(s, p):
        w, u, d, m = s.size(p[..., 2])
        x, y = p[..., 0], p[..., 1] - m
        h = np.where(y > 0, u, d)
        kx, ky = np.abs(x) / w, np.abs(y) / h
        e = 2.25                                             # a little fuller than an ellipse, and its back and belly are ridges
        k = (kx ** e + ky ** e) ** (1 / e) + 1e-9
        f = (k - 1) * np.minimum(w, h) * np.clip(.62 + .55 * ky / np.maximum(kx + ky, 1e-9), .6, 1.15)
        f = f + .22 * np.exp(-((y - .06 * h) / .7) ** 2) * (np.abs(x) > w * .5)      # the furrow along its side
        return smax(np.maximum(f, p[..., 2] - s.BODY[-1][0]), s.FRONT - p[..., 2], .35)

    def fins(s, p):
        z, y = p[..., 2], p[..., 1]
        rays = .10 * np.cos((np.arctan2(y, np.maximum(z - 38, 1)) * 34))
        tail = flat(p, s.TAIL, 1.05 - .55 * step(48, 70, z) + rays)
        back = flat(p, s.BACK, .85 - .40 * step(13, 25, y) + .10 * np.cos((z - .28 * y) * 2 * np.pi / 2.2))
        below = flat(p, s.BELOW, .75 - .35 * step(-6, -15, y) + .08 * np.cos((z + .4 * y) * 2 * np.pi / 1.9))
        return tail, back, below

    def whole(s, p):
        d = s.body(p)
        for f, k in zip(s.fins(p), (1.6, 1.0, .9)):
            d = smin(d, f, k)
        return d

    def parts(s):
        a = s.CUTS

        def cut(lo, hi):
            def f(p):
                q = s.along(p)
                d = s.whole(p)
                if lo is not None:
                    d = smax(d, lo - q, .2)
                if hi is not None:
                    d = smax(d, q - hi, .2)
                return d
            return f
        return dict(front=(cut(None, a['front']), False), middle=(cut(a['front'], a['middle']), False), loin=(cut(a['middle'], a['loin']), False), tail=(cut(a['loin'], None), False))

    def room(s, part, p):
        return np.zeros(len(p), bool)

    def fat(s, part, p, n):
        return np.zeros(len(p)), np.zeros(len(p))

    def raw(s, part, p, n):
        if part != 'front':
            return None
        w, u, d, m = s.size(p[:, 2])
        return step(-.55, -.85, n[:, 2]) * step(s.FRONT + .8, s.FRONT + .3, p[:, 2]), np.hypot(p[:, 0] / w, (p[:, 1] - m) / u)

    def scales(s, p):
        """large scales, their free edge towards the tail. 0 at the root of one .. 1 at its edge, and a number for each"""
        w, u, d, m = s.size(p[:, 2])
        a = np.arctan2(np.abs(p[:, 0]) / w, (p[:, 1] - m) / np.where(p[:, 1] > m, u, d))      # 0 the back, pi the belly
        dx, dy, r = s.SCALE * .62, s.SCALE, s.SCALE * .82
        x, y = p[:, 2] + 70, a * 13.4
        i0 = np.floor(x / dx)
        best, edge, who = np.full(len(p), 1e9), np.ones(len(p)), np.zeros(len(p))
        for di in (-2, -1, 0, 1):                             # the one further in front lies on top
            i = i0 + di
            off = (i % 2) * .5
            j0 = np.floor(y / dy - off)
            for dj in (0, 1):
                j = j0 + dj
                h = np.sin(i * 12.9898 + j * 78.233 + np.sign(p[:, 0]) * 3.1) * 43758.5453
                h = h - np.floor(h)
                e = np.hypot((x - i * dx - (h - .5) * .25) / r, (y - (j + off) * dy) / (r * .80))
                on = (e < 1) & (x > i * dx - dx * 1.2) & (i < best)
                best[on], edge[on], who[on] = i[on], e[on], h[on]
        return edge, who, a / np.pi

    def coat(s, sk, part, p, n, dark):
        """old bronze: dark along its back, golden at its sides, pale below, and moss on what has stood still for years"""
        e, who, v = s.scales(p)
        q = p / 100
        g, w = sk.tri(sk.fold, p, n, 11), sk.tri(sk.veins, p, n, 9)
        c = mix(hexc('#2b2b1b'), hexc('#8f6d33'), L3(step(.12, .42, v)))
        c = mix(c, hexc('#c7b283'), L3(step(.52, .86, v)))
        c = c * L3(.74 + .44 * who) * L3(1.18 - .34 * e)
        c = mix(c, c * .40, L3(step(.84, .97, e) * (.55 + .45 * step(.9, .5, v))))
        c = mix(c, c * 1.5 + .05, L3(np.exp(-((e - .58) / .14) ** 2) * .50))      # they shine a little before their edge
        moss = step(.60, .74, N1.fbm(q + 5, 11., 3) + .16 * (1 - v)) * step(.50, .28, v)
        c = mix(c, hexc('#4d5a2c') * L3(.7 + .3 * who), L3(moss * .55))
        c = mix(c, c * .62, L3(np.exp(-((v - .475 - .006 * np.sin(p[:, 2] * .5)) / .012) ** 2) * .8))      # the line along its side
        scar = np.exp(-((p[:, 1] - 6.4 - .45 * (p[:, 2] + 26)) / .42) ** 2) * step(-33, -31.5, p[:, 2]) * step(-19, -21, p[:, 2]) * (p[:, 0] > 0)      # somebody nearly had it once. It stays above the line
        c = mix(c, hexc('#d9c9a4'), L3(scar * .8))
        t, b, u = s.fins(p)
        out = s.body(p)
        fin = step(.5, 1.6, out)
        far = np.where(t < 1.5, np.arctan2(p[:, 1], np.maximum(p[:, 2] - 38, 1)) * 30, np.where(b < 1.5, (p[:, 2] - .28 * p[:, 1]) * 2 * np.pi / 2.2, (p[:, 2] + .4 * p[:, 1]) * 2 * np.pi / 1.9))
        ray = (.5 + .5 * np.cos(far)) ** 1.5
        f = mix(hexc('#4a301b'), hexc('#935a2c'), L3(ray)) * L3(1.15 - .5 * step(6, 16, out))
        c = mix(c, f, L3(fin))
        c = c * L3(np.clip(1 + .10 * np.tanh(g) + .07 * np.tanh(w), .75, 1.25)) * L3(.55 + .45 * dark)
        on, d = s.raw(part, p, n) if part == 'front' else (None, None)
        if on is not None:
            c = mix(c, steak_at(p[:, 0] / 9.4, (p[:, 1] - .2) / 13.4, w), L3(on))
        return c

    def inside(s, kind, sk, info):
        y, x = np.meshgrid(np.linspace(-1.06, 1.06, 256), np.linspace(-1.06, 1.06, 256), indexing='ij')
        return steak_at(x, y, ndimage.map_coordinates(sk.veins, [(y * 190 + 400) % 1024, (x * 190 + 300) % 1024], order=1, mode='grid-wrap'))


def steak_at(x, y, w):
    """a slice of a big fish, -1 to 1 both ways: flakes in wavy coats, one round bone, a thin slit where the belly was emptied. One dark side of the
    slit only, and nothing that goes across it"""
    r, a = np.hypot(x, y), np.arctan2(x, y - .10)
    d = np.hypot(x * .92, (y - .10) * .80)
    c = mix(hexc('#c98f7e'), hexc('#e0bba6'), L3(step(-1.6, 1.6, w)))
    ring = d * 7.2 + .24 * np.sin(a * 5 + 1) + .13 * np.sin(a * 9)
    seam = step(.80, .97, np.abs((ring % 1) - .5) * 2) * step(.15, .28, d)
    c = mix(c, hexc('#f2ddcd'), L3(seam * .62))
    c = mix(c, hexc('#b5695c'), L3(step(.80, 1.0, d) * step(1.02, .94, r) * .30))
    wide = .045 * step(-1.0, -.75, y) + .018
    off = np.abs(x + .03 * np.sin(y * 7))
    c = mix(c, hexc('#c9b2a6'), L3(step(wide + .07, wide + .02, off) * step(-.10, -.18, y) * .7))
    c = mix(c, hexc('#7a3d35'), L3(step(wide + .02, wide - .01, off) * step(-.14, -.22, y) * .85))
    bone = np.hypot(x * .80, y - .10)
    c = mix(c, hexc('#e4d2b8'), L3(step(.115, .095, bone)))
    c = mix(c, hexc('#a8705f'), L3(step(.045, .028, bone) * .6))
    return mix(c, hexc('#6f5a30'), L3(step(.955, .99, r)))


class Sized:
    """the same animal in its true size: everything animals.py asks an animal for, in centimetres of the game"""
    def __init__(s, a):
        s.a, s.k = a, np.ones(3) * a.K
        k, most = s.k, float(np.min(s.k))
        for n in ('name', 'RIBS', 'FLESH', 'TALLOW', 'SEAM', 'ROOM'):
            setattr(s, n, getattr(a, n))
        s.TAIL_IN = getattr(a, 'TAIL_IN', True)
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
        s.SHEETS = getattr(a, 'SHEETS', None)
        s.inside = getattr(a, 'inside', None)
        s.ALIVE = getattr(a, 'ALIVE', None)
        if hasattr(a, 'coat'):
            s.coat = lambda sk, part, p, n, dark: a.coat(sk, part, p / s.k, s._way(n), dark)

    def parts(s):
        return {n: (s.shrunk(f), two) for n, (f, two) in s.a.parts().items()}

    def along(s, p):
        return s.a.along(p / s.k) * s.k[2]

    def flat(s, part):
        q = s.a.flat(part) if hasattr(s.a, 'flat') else None
        return q and (q[0] * s.k, q[1] / s.k / np.linalg.norm(q[1] / s.k))

    def flesh(s, part, p, n):
        return s.a.flesh(part, p / s.k, s._way(n)) if hasattr(s.a, 'flesh') else None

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


ALL = {c.name: c for c in (Sheep, Goat, Calf, Hen, Duck, Turkey, Mangar)}
