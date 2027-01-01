"""The popular meats: game/meats/art gets meats.glb, a sheet and a `_deep` picture for each, and meats.json for game/meats/part.gd.
    python tools/art/meats.py SCANS_DIR OUT_DIR [NAME ...]        names: only these are made anew, the others stay as they are
Nothing here is pork, nothing has a head. No cut may show a cross or two pale dots side by side: one bone in a slice, or an odd row of them."""
import json
import os
import sys

import time
from multiprocessing import Pool

from meats_kit import *  # noqa
from meats_kit import BIG, DEEP, FAR, L3, M, N1, N2, N3, SCANS, V, Meat, build, ell2, mix, onto, path, save, tube, wob  # noqa
from sdfkit import Glb, box, cone, ellipsoid, hexc, smax, smin, step  # noqa


def sawn(s, c, p, n, o, axis):
    """the flat end of a bone: a pale ring, and the marrow in it"""
    flat = step(.80, .93, np.abs(n[:, axis] if isinstance(axis, int) else n @ axis)) * o['bone']
    ring = s.depth_in(p)                                   # as if it went on past the saw
    m = mix(hexc(s.inner[0]), hexc(s.inner[1]), L3(np.clip(.5 + .2 * o['fine'] + wob(p, 1.4, .6), 0, 1)))
    c = mix(c, m, L3(flat * step(s.marrow - .03, s.marrow + .04, ring)))
    return c * L3(1 - .10 * flat * step(.08, .0, np.abs(ring - s.marrow)))


class Tomahawk(Meat):
    """A rib steak on its long bone. It lies flat: what looks up is a cut face, with the eye, the cap around it and the fat between them"""
    name = 'tomahawk'
    lo, hi = (-6.6, -.8, -10.4), (6.6, 4.4, 12.6)
    grain = (.10, 1, .16)
    lean, white = ('#43110c', '#7c2b1f'), ('#c89c74', '#ead0a6')
    marbled, period, rosy = .95, 1.05, .62
    slice_y = (-.9, 1.6, -4.5, 3.1)
    RIB = path([(-4.1, 1.45, -8.4, .85), (-4.5, 1.45, -4.6, 1.00), (-3.9, 1.5, -.6, 1.02), (-2.1, 1.55, 3.6, 1.00), (.2, 1.55, 7.4, 1.02), (2.9, 1.5, 11.0, 1.16)], 12)
    marrow = .24

    def eye(s, p):
        x, z = p[..., 0] + .10 * np.sin(p[..., 2] * 1.3), p[..., 2]
        return ell2(x, z, (-.9, -4.5), (3.25, 3.45))

    def whole(s, p):
        x, z = p[..., 0], p[..., 2]
        a = np.arctan2(z + 4.8, x - .1)
        return ell2(x, z, (.15, -4.85), (4.95, 4.65)) + .16 * np.sin(a * 3 + 1.1) + .07 * np.sin(a * 7)

    def rib(s, p):
        """flat, twice as wide as it is thick, and sawn off straight"""
        q = p * V(1, 1.85, 1) - V(0, 1.55 * .85, 0)
        d = tube(q, s.RIB, .9) * .72
        d = d - .07 * (N1.fbm(p * V(1, 1, .35) + 50, .8, 2) - .5)
        z = p[..., 2] * .80 + .60 * p[..., 0]
        return smax(d, z - 9.6, .06)

    def depth_in(s, p):
        q = p * V(1, 1.85, 1) - V(0, 1.55 * .85, 0)
        return -tube(q, s.RIB, .9) * .72

    def bare(s, p):
        return s.whole(p)

    def f(s, p):
        y = p[..., 1]
        slab = smax(s.whole(p), np.abs(y - 1.62 - .10 * np.sin(p[..., 0] * .6 + p[..., 2] * .5)) - 1.55, .42) + wob(p, .5, .10)
        return smin(slab, s.rib(p), .22)

    def bone(s, p):
        return s.rib(p) + .03

    def fat(s, p):
        x, z = p[..., 0], p[..., 2]
        a = np.arctan2(z + 4.8, x - .1)
        away = step(-2.6, -.4, x + .30 * (z + 4.8))                       # the side away from the bone
        w = s.whole(p)
        rind = -(w + (.34 + .26 * np.sin(a * 2 + .6) + .14 * np.sin(a * 5 + 2)) * away)      # > 0 inside the meat, < 0 in the rim of fat
        rind = np.where(away > .02, rind, FAR) * 1.
        e = s.eye(p)
        thick = (.10 + .30 * np.exp(-((a - .95) / .34) ** 2) + .13 * np.exp(-((a + .9) / .30) ** 2)) * step(-2.5, -1.2, x + .25 * (z + 4.5))
        seam = np.abs(e + .05 * np.sin(a * 6)) - thick
        near = np.maximum(s.rib(p) - .17 - .08 * np.sin(z * 1.4), z + .2)        # a little beside the bone, where the meat begins
        return np.minimum(np.minimum(rind, np.where(thick > .02, seam, FAR)), near)

    def tone(s, p):
        e = step(-.1, .1, s.eye(p))
        return np.clip(.60 - .24 * e + wob(p, .35, .35), 0, 1)

    def paint(s, c, p, n, o):
        rim = step(.55, .25, np.abs(n[:, 1])) * (1 - o['bone']) * step(-3.4, -2.2, p[:, 0] + .2 * p[:, 2])
        red = step(.56, .66, N1.fbm(p * V(.5, 1.6, .5) + 9, .9, 2)) * .5               # a little lean shows through
        c = mix(c, mix(o['wht'] * V(.97, .93, .88), hexc('#7a3324'), L3(red)), L3(rim * .9))
        return sawn(s, c, p, n, o, V(.60, 0, .80))


class ShortRibs(Meat):
    """Three ribs side by side, thick dark meat on them with short seams of fat. Cut between the bones, or straight through them"""
    name = 'short_ribs'
    lo, hi = (-7.2, -.6, -7.2), (7.2, 7., 7.2)
    lean, white = ('#45130d', '#7e2e21'), ('#c6986e', '#e8cda2')
    marbled, period, tris = 1.0, .95, 820
    deep_cell, marrow = .17, .26

    def ribs(s, p, cut=True):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        d = None
        for k, x0 in enumerate((-3.95, .05, 4.0)):
            bow = x0 + .22 * np.sin(z * .28 + k * 1.3)
            q = np.stack([(x - bow) / 1.35, y - 1.0 - .16 * np.cos(z * .25 + k), np.zeros(x.shape)], -1)
            r = np.hypot(q[..., 0], q[..., 1]) - (.82 + .03 * np.sin(z * .9 + k * 2.1))
            if cut:
                r = smax(r * 1.05, np.abs(z - .1 * np.sin(k * 3.)) - (6.45 - .12 * k), .08)
            d = r if d is None else np.minimum(d, r)
        return d

    def depth_in(s, p):
        return -s.ribs(p, False)

    def paint(s, c, p, n, o):
        return sawn(s, c, p, n, o, 2)

    def top(s, p):
        x, z = p[..., 0], p[..., 2]
        return 5.0 + .26 * np.sin(x * .42 + 1.) + .18 * np.sin(z * .55 + x * .2) - .016 * x * x - .006 * z * z

    def f(s, p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        side = box(p, (0, 3.2, 0), (5.95, 6., 5.75), .9) + .16 * np.sin(z * .8 + y * .7) + .12 * np.sin(x * .7 + y * .9)
        d = smax(side, y - s.top(p), .9)
        d = smax(d, .42 + .10 * np.sin(x * 1.55) - y, .35)
        return smin(d, s.ribs(p), .25) + wob(p, .45, .10)

    def bone(s, p):
        return s.ribs(p) + .03

    def fat(s, p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        cap = (s.top(p) - .20 + .55 * step(-1.5, 2.6, z + .5 * np.sin(x * .8)) - .8 * (N2.fbm(np.stack([x * 1.3 + .3 * z, z * .30, 0 * x], -1) + 30, .8, 2) - .5)) - y      # thin, and the front half is bare meat: under a whole cover, with a seam from side to side, it was pork belly to the eye
        low = np.abs(y - 2.22 - .16 * np.sin(x * .9 + .4) - .10 * np.sin(z * .7)) - (.07 + .05 * np.sin(x * 1.1 + z * .5))
        low = np.maximum(low, np.abs(x - 2.3) - 2.4)
        mid = np.abs(y - 3.55 - .28 * np.sin(x * .55 + 1.7) - .18 * np.sin(z * .6 + 1.)) - (.08 + .06 * np.sin(x * .7 + z * .8 + 1.))
        mid = np.maximum(mid, np.abs(x + 2.2) - 2.2)
        under = y - .62 - .10 * np.sin(x * 2.2)                            # the skin that lies on the inside of the ribs
        return np.minimum(np.minimum(cap, low), np.minimum(mid, under))

    def tone(s, p):
        x, y = p[..., 0], p[..., 1]
        up = step(3.3, 3.8, y - .28 * np.sin(x * .55 + 1.7))
        return np.clip(.62 - .26 * up + wob(p, .35, .4), 0, 1)


class Brisket(Meat):
    """The breast of beef: thick at one end and flat at the other, under one cover of fat, with a seam of fat between its two muscles"""
    name = 'brisket'
    lo, hi = (-6.6, -.6, -10.2), (6.6, 7.0, 10.2)
    lean, white = ('#45120d', '#7a2a1e'), ('#c89c72', '#ead0a6')
    marbled, period, tris = .55, 1.5, 760
    deep_cell, bundle = .19, .34

    def high(s, p):
        x, z = p[..., 0], p[..., 2]
        return 3.1 + 2.5 * step(-5., 6.5, z) + .22 * np.sin(x * .6 + z * .3) + .15 * np.sin(z * .9 + 1.) - .030 * x * x

    def f(s, p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        w = 5.3 - .35 * step(2, 9, z) - .5 * step(-5, -9, z) + .24 * np.sin(z * .55 + 1.) + .12 * np.sin(z * 1.4)
        d = smax(smax(np.abs(x + .25 * np.sin(z * .4)) - w, np.abs(z) - 9.3 - .25 * np.sin(x * .7), 1.5), y - s.high(p), 1.3)
        return smax(d, .10 * np.sin(x * .8) + .08 * np.sin(z * .9) - y, .8) + wob(p, .4, .14)

    def fat(s, p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        cap = s.high(p) - .30 - .15 * np.sin(x * .7 + 1. + z * .2) - .09 * np.sin(z * .8 + x * .5) - y      # thin, as trimmed: under a thick one a slice looked like bacon
        seam = np.abs(y - 2.05 - .17 * (z - 1.) - .34 * x - .25 * np.sin(x * .6 + 2.)) - (.09 + .07 * np.sin(x * .55 + z * .35) + .05 * step(2, 7, z))
        seam = np.maximum(np.maximum(seam, -z - 2.5 + .6 * np.sin(x)), np.abs(x + .8) - 2.6)      # slanting and short: no stripe from side to side
        return np.minimum(cap, seam)

    def tone(s, p):
        up = step(-.15, .15, p[..., 1] - 2.05 - .17 * (p[..., 2] - 1.) - .34 * p[..., 0])
        return np.clip(.48 + .26 * up + wob(p, .3, .45), 0, 1)


class BeefShank(Meat):
    """A slice of the shin, the marrow bone in its middle. It lies flat"""
    name = 'beef_shank'
    lo, hi = (-6.4, -.6, -6.4), (6.4, 4.6, 6.4)
    grain = (.06, 1, .08)
    lean, white = ('#430f0b', '#782618'), ('#c9a27c', '#ead4ae')
    marbled, period, tris = .30, 1.9, 700
    marrow, inner = .46, ('#c09a78', '#e2c8a4')
    bundle = .26
    slice_y = (-2.6, 1.8, -1.4, 2.0)
    C = V(.55, .35)
    SEAMS = ((.45, .9), (2.55, 2.2), (-1.75, 4.1))             # which ways the fat runs between its three muscles: never two in one line, that would draw a cross

    def out(s, p):
        x, z = p[..., 0], p[..., 2]
        a = np.arctan2(z, x)
        return ell2(x, z, (0, 0), (5.3, 4.9)) + .22 * np.sin(a * 2 + 1.) + .17 * np.sin(a * 3 + .4) + .10 * np.sin(a * 7)

    def f(s, p):
        y = p[..., 1] - 1.9
        d = smax(s.out(p), np.abs(y - .10 * np.sin(p[..., 0] * .5)) - 1.75, .38)
        r = s.ring(p) - .0
        b = smax(r, np.abs(y) - 1.88, .12)
        return smin(d, b, .1) + wob(p, .5, .07)

    def ring(s, p):
        x, z = p[..., 0] - s.C[0], p[..., 2] - s.C[1]
        a = np.arctan2(z, x)
        return np.hypot(x, z * 1.08) - 1.52 - .07 * np.sin(a * 3 + 1.) - .05 * np.sin(a * 2)

    def bone(s, p):
        return s.ring(p)

    def fat(s, p):
        x, z = p[..., 0] - s.C[0], p[..., 2] - s.C[1]
        r, a, seam = np.hypot(x, z), np.arctan2(z, x), FAR
        for w, k in s.SEAMS:                                   # each begins a little way from the bone and ends before the rim
            b = w + .16 * np.sin(r * .95 + k) + .30 * (p[..., 1] - 1.9)      # leaning: else a knife that goes down along one lays a broad white band bare, like bacon
            off = np.abs(np.arctan2(np.sin(a - b), np.cos(a - b))) * np.maximum(r, .5)
            seam = np.minimum(seam, off - .17 * step(1.75, 2.9, r) * step(5.6, 3.4, r) * (1 + .3 * np.sin(r * 2.3 + k)) + .03)
        a = np.arctan2(p[..., 2], p[..., 0])
        rind = -(s.out(p) + .17 + .15 * np.sin(a * 2 + 2.) + .06 * np.sin(a * 9))
        return np.minimum(seam, rind)

    def tone(s, p):
        a = np.arctan2(p[..., 2] - s.C[1], p[..., 0] - s.C[0])
        k = np.where(a > 2.55, 2, np.where(a > .45, 0, np.where(a > -1.75, 1, 2)))
        return np.clip(np.array([.42, .64, .52])[k] + wob(p, .35, .35), 0, 1)

    def paint(s, c, p, n, o):
        """its flat bones show the marrow as well: the saw went through them"""
        d = -s.ring(p)
        flat = step(.55, .8, np.abs(n[:, 1]))
        m = mix(hexc(s.inner[0]), hexc(s.inner[1]), L3(np.clip(.5 + .3 * o['fine'] * .6 + wob(p, 1.1, .6), 0, 1)))
        c = mix(c, m, L3(flat * step(s.marrow - .04, s.marrow + .05, d)))
        return c * L3(1 - .15 * flat * step(.09, .0, np.abs(d - s.marrow)) - .25 * flat * step(.08, .0, np.abs(d)))


class Liver(Meat):
    """Calf's liver: smooth, dark and shining, thick at one side and thin at the other"""
    name = 'liver'
    lo, hi = (-7.4, -.6, -9.6), (7.4, 5.4, 9.6)
    lean, white, done = ('#330d0a', '#682215'), ('#6a2a1c', '#8a4230'), ('#3a2317', '#80593c')
    gold = ('#4a2c1a', '#7a5334')
    fibrous, bundle, gloss, tris = .12, .16, .55, 620
    deep_cell = .19

    def f(s, p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        d = ellipsoid(p, (-1.0, 1.2, -1.0), (5.0, 2.7, 7.0))
        d = smin(d, ellipsoid(p, (2.4, .9, 2.2), (4.0, 1.9, 5.8)), 2.2)
        d = smax(d, -ellipsoid(p, (5.9, 1.4, -2.8), (2.4, 3.2, 1.7)), .9)       # where its two lobes part
        return smax(d, .05 * np.sin(x * .9) + .05 * np.sin(z * .7) - y, .9) + wob(p, .3, .16)

    def tone(s, p):
        d = FAR
        for q in (path([(-2.2, 2.2, -5.5, .2), (-1.0, 1.9, -1.5, .3), (.6, 1.6, 3.0, .22), (1.6, 1.4, 5.6, .14)], 8), path([(-1.0, 1.9, -1.5, .22), (1.4, 1.5, -.2, .17), (3.6, 1.1, 1.6, .12)], 6)):
            d = np.minimum(d, tube(p, q, .1))
        return np.clip(.55 + wob(p, .5, .5), 0, 1) * (.55 + .45 * step(-.05, .12, d))


class LambRack(Meat):
    """Seven ribs of a lamb with the eye of the loin along them, the ends of the bones scraped clean. Between two ribs the knife takes off a chop"""
    name = 'lamb_rack'
    lo, hi = (-6.4, -.6, -7.2), (10.2, 6.2, 7.2)
    grain = (.05, .10, 1)
    lean, white = ('#4a140f', '#843226'), ('#cba27a', '#eed8b0')
    marbled, period, rosy, tris = .35, 1.6, .55, 1150
    cell, deep_cell, bundle, marrow = .15, .165, .22, .17
    Z = np.arange(7) * 1.78 - 5.34

    def ribs(s, p):
        d = None
        for k, z in enumerate(s.Z):
            lean_ = .35 + .05 * np.sin(k * 2.)
            e = .18 * np.sin(k * 2.7)
            r = path([(-3.9, 1.15, z - .25, .46), (-1.4, .95, z - .1, .42), (1.6, 1.35, z + .05, .40), (4.9, 1.45, z + lean_ * .6, .37), (7.5 + e, .85, z + lean_, .36), (9.1 + e, .42, z + lean_ * 1.3, .40)], 9)
            q = tube(p, r, .3)
            d = q if d is None else np.minimum(d, q)
        return d

    def eye(s, p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        w = 1 + .05 * np.sin(z * .6)
        return ell2(x, y, (-2.15, 2.9 + .08 * np.sin(z * .5)), (2.45 * w, 1.85 * w))

    def meat(s, p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        d = ell2(x, y, (-2.1, 2.75), (3.35, 2.55))
        q = np.stack([x, y, np.zeros(x.shape)], -1)
        flap = tube(q, [(-1., 2.3, 0, 1.75), (1.6, 1.85, 0, 1.15), (4.15 + 0., 1.55, 0, .62)], .8)
        flap = flap + .10 * np.sin(z * 3.53 + .6) * step(0, 3.5, x)
        return smin(d, flap, 1.0)

    def f(s, p):
        z = p[..., 2]
        d = smax(s.meat(p), np.abs(z) - 6.15 - .12 * np.sin(p[..., 0] + p[..., 1]), .55)
        d = smax(d, .32 - p[..., 1], .5)
        return smin(d, s.ribs(p), .16) + wob(p, .5, .08)

    def bone(s, p):
        return s.ribs(p) + .02

    def fat(s, p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        a = np.arctan2(y - 2.75, x + 2.1)
        cap = -(s.meat(p) + np.maximum(.42 + 1.5 * (N2.fbm(np.stack([x * .8, y * .8, z * .5], -1) + 30, .9, 2) - .5), .16) * step(-.3, .5, a) * step(3.05, 2.5, a))
        seam = np.maximum(np.abs(s.eye(p) - .02) - (.10 + .09 * np.sin(a * 2 + 1.)), -step(-.1, .1, x + 1.8) * 0 - (x + 1.9))
        return np.minimum(cap, seam)

    def tone(s, p):
        return np.clip(.62 - .25 * step(-.1, .1, s.eye(p)) + wob(p, .4, .4), 0, 1)


class LambShank(Meat):
    """The lower leg of a lamb: dark meat in thick strands, streaks of fat on it, and a good length of sawn bone to hold it by"""
    name = 'lamb_shank'
    lo, hi = (-4.8, -.6, -8.6), (4.8, 6.0, 12.6)
    grain = (0, -.05, 1)
    lean, white = ('#46120e', '#7e2e22'), ('#b98f6c', '#dfc49c')
    marbled, period, tris = .18, 2.2, 760
    marrow, bundle, deep_cell = .24, .24, .15
    BONE = path([(.1, 2.3, -7.6, .95), (.05, 2.3, -5.4, .86), (0, 2.2, -1, .78), (0, 1.9, 3.5, .74), (.05, 1.6, 8., .80), (.05, 1.5, 13., .92)], 11)
    # its muscles: each a strand of its own that runs out into a sinew
    STRANDS = [path([(-.6, 2.1, -6.2, 1.9), (-.9, 2.35, -3.2, 2.45), (-.7, 2.1, .6, 1.75), (-.3, 1.8, 4.4, .80), (-.1, 1.7, 6.6, .5)], 9),
               path([(1.5, 2.1, -5.4, 1.4), (1.9, 2.2, -2.6, 1.75), (1.4, 2.0, .4, 1.25), (.6, 1.8, 3.2, .66), (.3, 1.7, 5.4, .45)], 9),
               path([(.7, 3.6, -5.0, .95), (.9, 3.7, -2.4, 1.15), (.5, 3.0, .8, .95), (.2, 2.3, 4.2, .58), (.1, 2.0, 6.0, .4)], 9)]

    def strands(s, p):
        q = p * V(1, 1.12, 1) - V(0, .25, 0)
        return np.stack([tube(q, r, .7) for r in s.STRANDS])

    def leg(s, p):
        d = s.strands(p)
        e = smin(smin(d[0], d[1], .75), d[2], .55)
        return smax(e, -6.7 - p[..., 2] + .12 * np.sin(p[..., 0] * 1.3 + 1.), .55)

    def bare(s, p):
        return s.leg(p)

    def depth_in(s, p):
        return -tube(p, s.BONE, .7)

    def shaft(s, p):
        return smax(smax(-s.depth_in(p), p[..., 2] * .99 + .14 * p[..., 1] - 11.2, .09), -7.0 - p[..., 2], .2)

    def f(s, p):
        d = smin(s.leg(p), s.shaft(p), .25)
        return smax(d, .03 - p[..., 1], .5) + wob(p, .6, .09)

    def bone(s, p):
        return s.shaft(p) + .02

    def fat(s, p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        r, a, rind = np.hypot(x, y - 2.2), np.arctan2(y - 2.2, x), FAR
        for w, wide, mid, k in ((2.35, .50, -1.7, 0.), (1.20, .22, .2, 1.7), (.30, .34, -2.2, 3.1)):      # long streaks along it, never a patch with holes
            b = w + .13 * np.sin(z * .55 + k) + .05 * np.sin(z * 1.7 + k * 2)
            off = np.abs(np.arctan2(np.sin(a - b), np.cos(a - b))) * np.maximum(r, .5)
            rind = np.minimum(rind, off - wide * np.sqrt(np.clip(1 - ((z - mid) / 4.1) ** 2, 0, 1)) * (1 + .22 * np.sin(z * 1.3 + k)) + .06)
        rind = np.maximum(rind, -(s.leg(p) + .30 + .06 * np.sin(z * 1.1 + a * 2)))
        rind = np.where(s.leg(p) > .06, -1., rind)              # the bare bone is white
        d = s.strands(p)
        seam = np.maximum(np.abs(d[0] - d[2]) * .5 - .07 - .03 * np.sin(z * .9), np.minimum(d[0], d[2]) - d[1] + .25)       # one seam, beside the bone
        return np.minimum(rind, np.maximum(seam, .35 - s.shaft(p)))

    def tone(s, p):
        k = np.argmin(s.strands(p), 0)
        return np.clip(np.array([.40, .58, .68])[k] + wob(p * V(1, 1, .3), .7, .45), 0, 1)

    def paint(s, c, p, n, o):
        return sawn(s, c, p, n, o, 2)


class TurkeyLeg(Meat):
    """A turkey's leg, as long as a forearm: one holds it by the bone and bites"""
    name = 'turkey_drum'
    lo, hi = (-5.4, -.6, -9.6), (5.4, 7.4, 14.2)
    grain = (0, -.08, 1)
    lean, white, done = ('#43291e', '#704c38'), ('#c4a478', '#dcc69c'), ('#593e28', '#ac8a5e')
    gold, hide = ('#5e2e10', '#cc8a3c'), ('#a8825a', '#d6b88c')
    marbled, period, tris, skinned, pores = .10, 2.4, 780, 1., 1.
    marrow, bundle, gloss, deep_cell, fibrous = 9., .22, .22, .16, .55          # no ring in its bone: round, pale and red is not for us
    MEAT = path([(.5, 2.7, -5.6, 2.3), (.3, 3.0, -2.8, 3.05), (0, 2.7, .8, 2.45), (-.1, 2.1, 4.2, 1.5), (.0, 1.75, 7.0, 1.06), (.0, 1.65, 8.3, 1.00)], 11)
    BONE = path([(1.1, 2.2, -5.6, .78), (1.0, 2.1, -3.6, .66), (.55, 1.95, 1., .58), (0, 1.75, 7., .60), (.0, 1.55, 11.3, .66)], 11)

    def open(s, p, n):
        """where it sat on the thigh there is no skin: the dark meat shows from its thick end far up along one side, slanting, with a ragged edge"""
        return step(.12, -.12, s.edge(p))

    def edge(s, p):
        return .62 * (p[..., 2] + 2.7 - 1.75 * (.86 * p[..., 0] + .5 * (p[..., 1] - 2.6)) - 2.2) + wob(p, .8, 1.1) + .2 * np.sin(p[..., 1] * 2.1 + p[..., 0])

    def paint(s, c, p, n, o):
        e, op = s.edge(p), s.open(p, n) * (1 - o['bone'])
        c = mix(c, hexc('#dcc69c'), L3(step(.34, .14, np.abs(e - .16)) * .75 * (1 - o['bone'])))       # the thick edge of the skin
        c = mix(c, c * .62, L3(step(-.42, -.05, e) * op * .8))                                         # and the shadow it throws on the meat
        sin = step(.58, .66, N3.fbm(p * V(2.2, 2.2, .07) + 5, .9, 2)) * op * step(.75, .45, np.abs(n[:, 2]))      # sinews run into the joint: long lines, never spots, two of them look like eyes
        return mix(c, hexc('#d2bc9a'), L3(sin * .6))

    def bare(s, p):
        return s.leg(p)

    def leg(s, p):
        a = np.arctan2(p[..., 1] - 2.5, p[..., 0])
        z = p[..., 2]
        q = p * V(.94, 1.34, 1) - V(0, .62, 0)                     # broad and flat: cut through, it must be no round disc
        d = tube(q, s.MEAT, .9)
        d = smin(d, ellipsoid(p, (-1.5, 2.1, -4.0), (2.2, 1.7, 3.2)), .8)              # the meat beside the knee, it is no egg
        fold = .09 * np.sin(z * 2.6 + 1.3 * np.sin(a + 1.)) * step(3.5, 6.5, z) + .07 * np.sin(a * 2 + 1. + z * .5) * step(8, 2, z)
        ragged = z - 8.35 - .24 * np.sin(a * 3 + 1.)              # the edge of its skin
        return smax(d + fold, ragged, .30)

    def knuckle(s, p):
        d = tube(p, s.BONE, .6)
        for x in (-.62, .66):
            d = smin(d, ellipsoid(p, (x, 1.5, 11.9), (.74, .80, .95)), .35)
        return d

    def f(s, p):
        d = smin(s.leg(p), s.knuckle(p), .08)
        return smax(d, .03 - p[..., 1], .5) + wob(p, .6, .12)

    def bone(s, p):
        return s.knuckle(p) + .02

    def fat(s, p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        a = np.arctan2(y - 2.7, x)
        rind = np.maximum(-(s.leg(p) + .15 + .10 * np.sin(a * 2 + z * .4)), .1 - s.edge(p))      # no skin, no fat under it
        r = np.hypot(x, y - 2.6)
        seam = np.abs(a - .9 - .3 * np.sin(r * 1.1)) * np.maximum(r, .4) - .08
        return np.minimum(rind, np.maximum(seam, .9 - r))

    def tone(s, p):
        return np.clip(.5 + wob(p, .4, .6), 0, 1)


class Quail(Meat):
    """A quail, small enough for one: plucked, its legs tied, its ridge up. It is hollow, as a bird is"""
    name = 'quail'
    lo, hi = (-5.2, -.6, -7.4), (5.2, 6.4, 8.6)
    grain = (0, .1, 1)
    lean, white, done = ('#84604a', '#b08c6c'), ('#cfae7a', '#e8d0a0'), ('#7a5230', '#cfa874')
    gold, hide = ('#6a3612', '#d2944a'), ('#a98259', '#dabd92')
    marbled, tris, skinned, pores, bundle, gloss = 0., 900, 1., 1., .18, .24
    cell, deep_cell, marrow = .135, .15, 9.
    G = .47                                                    # half a hen, see animal_shapes.py

    def hen(s):
        from animal_shapes import Hen
        return Hen()

    def up(s, p):
        q = (p - V(0, 2.65, .6)) / s.G
        return np.where(q[..., :1] < 0, q * V(-1, 1, 1), q)

    def f(s, p):
        h, q = s.hen(), s.up(p)
        d = np.minimum(smin(h.body(q), h.leg(q), .5), 99)
        d = smin(d, h.wing(q), .4) * s.G
        return smax(smax(d, -s.room(p), .12), .0 - p[..., 1], .3)

    def room(s, p):
        """the hollow in it, closed on all sides"""
        return ellipsoid(p, (0, 2.05, .2), (1.75, 1.20, 3.3))

    def bone(s, p):
        q = p * V(1, 1, 1)
        q[..., 0] = np.abs(q[..., 0])
        keel = smax(np.abs(p[..., 0]) - .07, smax(ellipsoid(p, (0, 3.2, -.9), (1., 1.35, 3.2)), 2.9 - p[..., 1], .1), .05)
        leg = tube(s.up(p), [(5.3, 2.4, 1.6, .50), (2.6, 3.65, 10.2, .42), (1.3, 3.4, 16.6, .42)], .2) * s.G
        return np.minimum(keel, leg)

    def fat(s, p):
        h, q = s.hen(), s.up(p)
        d = np.minimum(np.minimum(h.body(q), h.leg(q)), h.wing(q)) * s.G
        return -(d + .12)

    def paint(s, c, p, n, o):
        in_ = step(.12, .05, s.room(p))
        c = mix(c, mix(hexc('#452a1d'), hexc('#6e4a35'), L3(o['tone'])), L3(in_))
        h, q = s.hen(), s.up(p)
        z = q[:, 2] - h.TIE
        cord = step(.75, .6, np.abs(z)) * (h.leg(q) < .3)
        c = mix(c, mix(hexc('#8a7450'), hexc('#cdb98c'), L3(.5 + .5 * np.cos(z * 2 * np.pi / .62))), L3(cord))
        return c


class ChickenFillet(Meat):
    """The breast of a chicken without skin and bone, the thin strip still on its underside"""
    name = 'chicken_fillet'
    lo, hi = (-5.6, -.6, -7.6), (5.6, 4.2, 9.6)
    grain = (-.16, 0, 1)
    lean, white, done = ('#b39270', '#dec8a6'), ('#d8bc8e', '#efdcb4'), ('#bfa57c', '#f1e6c8')
    gold = ('#a87a40', '#dcb87c')
    marbled, period, fibrous, bundle, tris, gloss = .30, 1.7, 1.3, .28, 620, .34

    def f(s, p):
        x, y, z = p[..., 0] + .035 * (p[..., 2] - 1.) ** 2 * .35, p[..., 1], p[..., 2]
        q = np.stack([x, y, z], -1)
        d = smin(ellipsoid(q, (1.0, 1.15, -2.2), (3.6, 1.85, 4.5)), ellipsoid(q, (-.3, 1.0, 2.2), (2.9, 1.35, 5.4)), 1.5)
        d = smin(d, ellipsoid(q, (-1.1, .7, 5.6), (1.5, .75, 3.0)), .9)
        d = smin(d, ellipsoid(q, (-2.2, .7, -.8), (1.35, .8, 4.2)), .22)             # the strip, seen from its side
        d = d + .07 * np.sin(x * 2.3 + z * .35) * step(.4, 1.6, y)                    # its strands
        return smax(d, .05 * np.sin(z * 1.1 + x) - y, .5) + wob(p, .45, .18)

    def fat(s, p):
        x, z = p[..., 0], p[..., 2]
        edge = -(s.f(p) + 1.3 * (N2.fbm(p * V(.9, .9, .4) + 30, 1.0, 2) - .52)) + 1.8 * step(.9, .2, x - 2.3 + .35 * np.abs(z + 1.5))      # a little fat left along one edge
        cord = np.hypot(x + 2.35 + .035 * (z - 1.) ** 2 * .35, (p[..., 1] - 1.28) * 1.4) - .10 - .05 * np.sin(z)                          # the white sinew in the strip
        return np.minimum(edge, np.maximum(cord, np.abs(z + 2.2) - 2.4))

    def paint(s, c, p, n, o):
        """its strands run from the thick end together into the tip"""
        z = p[:, 2]
        k = (p[:, 0] + .012 * (z - 1.) ** 2) / np.clip(1.15 - .075 * z, .3, 2.)
        t = N3.fbm(np.stack([k * 3.1, p[:, 1] * 2.2, z * .20], -1) + 7, 1.1, 2)
        u = N2.fbm(np.stack([k * 1.2, p[:, 1] * .9, z * .12], -1) + 3, 1.0, 2)
        c = c * L3(1 - .10 * step(.52, .40, t) * (1 - o['fat']))
        c = mix(c, hexc('#ead8b6'), L3(step(.58, .70, t) * .30 * (1 - o['fat'])))
        return c * mix(V(1, 1, 1), V(.92, .80, .72), L3(step(.44, .66, u) * .45 * (1 - o['fat'])))

    def tone(s, p):
        return np.clip(.60 + .16 * np.sin(p[..., 0] * 2.3 + p[..., 2] * .35 + 1.) + wob(p * V(1, 1, .4), .6, .5), 0, 1)


class ChickenWing(Meat):
    """A whole wing, folded as it grew, with its skin. Across it the knife takes one bone at a time"""
    name = 'hen_wing'
    lo, hi = (-6.6, -.5, -4.6), (7.4, 4.2, 6.6)
    grain = (.4, 0, 1)
    lean, white, done = ('#ae8a6a', '#d6bd98'), ('#cfae7a', '#ead2a2'), ('#a27c50', '#e6d2a8')
    gold, hide = ('#6e3a14', '#d69a48'), ('#a8906a', '#e0cea6')
    marbled, tris, skinned, pores, bundle, gloss = 0., 860, 1., 1., .18, .24
    cell, deep_cell, marrow = .125, .14, .7
    A = path([(-3.9, 1.75, 4.6, 1.15), (-3.6, 1.85, 3.1, 1.62), (-2.7, 1.55, .7, 1.25), (-1.5, 1.25, -1.6, .92)], 7)
    B = path([(-1.5, 1.2, -1.9, .92), (.2, 1.25, -.9, 1.12), (2.4, 1.15, 1.2, 1.02), (4.0, 1.0, 3.1, .80)], 7)
    C = path([(4.0, 1.0, 3.1, .80), (4.9, .85, 3.9, .62), (5.9, .55, 4.75, .13)], 5)

    def skin(s, p):
        q = p * V(1, 1.18, 1)
        a, b = tube(q, s.A, .4), tube(q, s.B, .4)
        b = b + .16 * np.exp(-((p[..., 0] - 1.6) / 1.4) ** 2) * np.exp(-((p[..., 1] - 2.0) / .6) ** 2)      # a shallow lane between its two thin bones
        d = smin(smin(a, b, .34), tube(q, s.C, .3), .30)
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        edge = 3.9 - .09 * (x + 3.5) - .75 * np.clip(1 - ((x - .2) / 3.8) ** 2, 0, 1)        # the web of skin that spans its bend: without it a wing looked like a bent leg
        inside = smax(-.929 * (x + 1.5) - .372 * (z + 1.9), .673 * (x + 1.5) - .740 * (z + 1.9), .2)
        web = smax(smax(np.abs(y - 1.05 - .07 * np.sin(x * 2.2 + z)) - .40 - .12 * np.exp(-((z - edge) / .4) ** 2), z - edge, .30), inside, .25)
        d = smin(d, web, .50)
        wr = np.sin(np.hypot(p[..., 0] + 1.5, p[..., 2] + 2.4) * 5.2 + .8 * np.sin(p[..., 0] * 2.)) * np.exp(-((p[..., 0] + 1.4) ** 2 + (p[..., 2] + 1.6) ** 2) / 2.4)
        d = d + .07 * wr                                                                    # its elbow is wrinkled
        torn = p[..., 2] - 4.9 - .22 * np.sin(p[..., 0] * 2.6 + 1.)                          # where it was cut off the body
        return smax(d, torn, .2)

    def open(s, p, n):
        return step(.5, .8, n[:, 2]) * step(4.2, 4.5, p[:, 2]) * step(-2., -2.6, p[:, 0])

    def f(s, p):
        return smax(s.skin(p), .02 - p[..., 1], .35) + wob(p, .8, .14)

    def bone(s, p):
        a = tube(p, [(-3.7, 1.5, 3.9, .34), (-3.5, 1.5, 3.3, .36), (-2.1, 1.2, -.6, .36), (-1.75, 1.15, -1.4, .48)], .3)
        return a                                               # only there: a cut through both arms would show two pale dots side by side

    def fat(s, p):
        return -(s.skin(p) + .13 + .05 * np.sin(p[..., 0] * 1.4 + p[..., 2]))

    def paint(s, c, p, n, o):
        e = step(4.2, 7.2, p[:, 0])                                                         # the tip is thin and darker
        c = c * mix(V(1, 1, 1), V(.84, .74, .62), L3(e * .8))
        return mix(c, c * V(.76, .62, .52), L3(s.open(p, n) * .9))                          # dull brown where it was cut off. Never red, and no bone to see there: that was a ring at the end of something pale


class Venison(Meat):
    """The long muscle from a deer's back: dark, lean, with a little of its silver skin left on"""
    name = 'venison'
    lo, hi = (-4.6, -.6, -10.6), (4.6, 5.4, 10.6)
    grain = (.04, 0, 1)
    lean, white, done = ('#2b0f0d', '#562219'), ('#8d7a70', '#b9a595'), ('#35201a', '#8a6650')
    gold = ('#6e5038', '#a88660')
    marbled, rosy, bundle, tris, gloss = 0., .70, .22, 600, .14
    deep_cell = .18

    def f(s, p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        k = 1 - .30 * step(3., 10., z) - .10 * step(-5, -10, z) + .03 * np.sin(z * .8)
        d = ell2(x + .25 * np.sin(z * .3), y, (0, 1.75), (3.15 * 1.0, 2.15)) + 2.2 * (1 - k)
        d = smax(d, np.abs(z) - 9.3 + .2 * np.sin(x + y), .9)
        return smax(d, .03 * np.sin(z) - y, .8) + .05 * np.sin(x * 2.1 + z * .25) + wob(p, .4, .12)

    def tone(s, p):
        return np.clip(.5 + .2 * np.sin(p[..., 0] * 1.1 + 1.) + wob(p * V(1, 1, .3), .6, .5), 0, 1)

    def paint(s, c, p, n, o):
        """silver skin: a thin sheet in long strips on its back, one sees the meat through it"""
        t = N3.fbm(np.stack([p[:, 0] * 1.5 + .35 * np.sin(p[:, 2] * .5), p[:, 1] * .8, p[:, 2] * .17], -1) + 12, .95, 2)
        t = step(.56, .64, t) * step(.15, .55, n[:, 1])
        return mix(c, mix(hexc('#8a6a5e'), hexc('#c2aa98'), L3(np.clip(.4 + .25 * o['fine'], 0, 1))), L3(t * .40))


class Camel(Meat):
    """Camel, a thick piece of the hump's fat on its one shoulder"""
    name = 'camel'
    lo, hi = (-6.8, -.6, -7.0), (6.8, 8.4, 7.0)
    grain = (1, 0, .2)
    lean, white, done = ('#4a1710', '#803426'), ('#d0aa78', '#f0dab0'), ('#45301f', '#86684a')
    marbled, period, bundle, tris = .15, 2.2, .40, 640
    deep_cell = .18

    def f(s, p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        d = box(p, (0, 3.5, 0), (5.4, 3.55, 5.5), 1.5) + .20 * np.sin(x * .6 + z * .5 + 1) + .17 * np.sin(y * .9 + z * .7) + .12 * np.sin(x * 1.3 - y * .8)
        d = smax(d, y - 7.3 + .05 * x * x * .6 + .03 * z * z, 1.2)
        return smax(d, .05 * np.sin(x) - y, .8) + wob(p, .35, .16)

    def line(s, p):
        x, z = p[..., 0], p[..., 2]
        return 7.7 - 3.9 * step(-1.2, 5.0, x + .30 * np.sin(z * .9 + 1.)) + .10 * np.sin(z * 1.3)

    def fat(s, p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        seam = np.maximum(np.abs(y - 2.2 - .35 * np.sin(x * .5 + 2.) - .22 * z * .6 + .28 * x) - (.09 + .05 * np.sin(x * .8 + z * .5)), np.abs(x + 1.6) - 2.3)
        return np.minimum(s.line(p) - y, seam)

    def tone(s, p):
        up = step(-.1, .1, p[..., 1] - 2.2 - .35 * np.sin(p[..., 0] * .5 + 2.) - .22 * p[..., 2] * .6 + .28 * p[..., 0])
        return np.clip(.48 + .22 * up + wob(p, .3, .4), 0, 1)


class Sausage(Meat):
    """Fresh sausage of beef and lamb, rolled up as it came out of the horn. Cut, every piece of it is a piece of its own"""
    name = 'sausage'
    lo, hi = (-8.2, -.5, -8.2), (8.2, 2.9, 8.2)
    grain = (0, 1, 0)
    lean, white, done = ('#571b11', '#8c3b26'), ('#a87a58', '#cfa880'), ('#54311d', '#a87a50')
    gold, hide = ('#6e3415', '#b5722f'), ('#63251a', '#97513a')
    marbled, minced, skinned, gloss, tris = 0., 1., 1., .40, 1500
    cell, deep_cell, fibrous = .135, .17, 0.
    slice_y = (4.1, 1.1, 0., 1.0)
    R, STEP, TURNS = 1.02, 2.34, 2.45

    def line(s):
        a = np.linspace(.35, s.TURNS, 74)
        r = .75 + s.STEP * (a - .0)
        return np.stack([np.cos(a * 2 * np.pi) * r, np.full(a.shape, s.R), np.sin(a * 2 * np.pi) * r], -1), a

    def near(s, p):
        """how far from its middle line, and where along it"""
        q, a = s.line()
        x = p.reshape(-1, 3)
        from scipy.spatial import cKDTree
        fine = np.linspace(0, len(q) - 1, 1400)
        from scipy.interpolate import CubicSpline
        f = CubicSpline(np.arange(len(q)), q)(fine)
        d, i = cKDTree(f).query(x)
        return d.reshape(p.shape[:-1]), (fine[i] / (len(q) - 1)).reshape(p.shape[:-1])

    def f(s, p):
        d, t = s.near(p)
        r = s.R * (1 + .035 * np.sin(t * 61) + .025 * np.sin(t * 143 + 1)) * np.clip(np.sqrt(np.clip(np.minimum(t, 1 - t) * 55 + .18, 0, 1)), .3, 1)
        return smax(d - r, .06 - p[..., 1], .12)

    def fat(s, p):
        return np.full(p.shape[:-1], FAR)

    def tone(s, p):
        return np.clip(.5 + wob(p, 1.2, .7), 0, 1)

    def paint(s, c, p, n, o):
        """through its thin skin one sees the white grains"""
        return mix(c, hexc('#c49a74'), L3(step(.60, .70, N3.fbm(p + 20, 2.4, 2)) * .42))


class Pastirma(Meat):
    """Beef dried in the wind under a crust of fenugreek, garlic and red pepper. It needs no fire: thin slices are best"""
    name = 'pastirma'
    lo, hi = (-5.0, -.5, -9.6), (5.0, 4.6, 9.6)
    grain = (.08, 0, 1)
    lean, white, done = ('#300907', '#641912'), ('#45200f', '#6e3a20'), ('#36150e', '#6f3524')
    gold, hide = ('#43200e', '#70391a'), ('#3c1b0f', '#6a3520')
    marbled, period, skinned, gloss, bundle, tris = .85, 1.3, 1., .05, .22, 600

    def f(s, p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        d = box(p * V(1, 1, 1), (.15 * np.sin(1.), 1.75, 0), (3.6, 1.75, 8.4), 1.25) + .16 * np.sin(z * .6 + 1) + .10 * np.sin(x * 1.1 + z * .9)
        return smax(d, .03 * np.sin(z * 2) - y, .5) + wob(p, .5, .16) + wob(p, 2.2, .10, N3)

    def fat(s, p):
        return -(s.f(p) + .24 + .07 * np.sin(p[..., 2] * 1.3 + p[..., 0]))

    def tone(s, p):
        d = step(0, 1.2, -s.f(p))                              # dried: darkest close to its edge
        return np.clip(.20 + .50 * d + wob(p, .4, .35), 0, 1)

    def paint(s, c, p, n, o):
        g = onto('ground_gravelly-earth-dark', p, n, 62., 8)
        return c * L3(1 + .13 * np.clip(g, -2, 2)) + L3(step(1.4, 2.2, g) * .05) * V(1., .74, .42)


ALL = [Tomahawk, ShortRibs, Brisket, BeefShank, Liver, LambRack, LambShank, TurkeyLeg, Quail, ChickenFillet, ChickenWing, Venison, Camel, Sausage, Pastirma]



def one(k):
    t = time.time()
    b = build(ALL[k]())
    print('%-14s %4d triangles, %4.0f cm3, %s cells, %.1f dots/cm, %.0f s' % (b['about']['name'], b['about']['tris'], b['about']['volume'] * 1e6, b['about']['deep_size'], b['about']['per'], time.time() - t), flush=True)
    return b


if __name__ == '__main__':
    SCANS[0], out = sys.argv[1:3]
    only = sys.argv[3:]
    os.makedirs(out, exist_ok=True)
    do = [k for k, m in enumerate(ALL) if not only or m.name in only]
    with Pool(4) as pool:
        for b in pool.imap_unordered(one, do):
            n = b['about']['name']
            save(os.path.join(out, n + '.png'), b['sheet'])
            save(os.path.join(out, n + '_deep.png'), b['deep'])
            np.savez_compressed(os.path.join('/tmp/w/meats_' + n + '.npz'), v=b['v'], n=b['n'], uv=b['uv'], t=b['t'])
            json.dump(b['about'], open('/tmp/w/meats_' + n + '.json', 'w'))
    glb, lines = Glb(2048), []
    mat = glb.material('Meat')
    for m in ALL:
        d = np.load('/tmp/w/meats_' + m.name + '.npz')
        glb.add(m.name.title().replace('_', ''), d['v'], d['n'], d['uv'], d['t'], mat)
        lines.append(json.load(open('/tmp/w/meats_' + m.name + '.json')))
    glb.save(os.path.join(out, 'meats.glb'))
    with open(os.path.join(out, 'meats.json'), 'w') as f:
        f.write('[\n' + ',\n'.join(json.dumps(q, separators=(',', ':')) for q in lines) + '\n]\n')
