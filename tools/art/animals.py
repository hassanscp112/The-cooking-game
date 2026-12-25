"""Whole animals for the turning spit: one distance function for the body, shared out among its parts as a butcher would. Every part is a
closed skin of its own and becomes an ordinary food when it comes off.
    python3 tools/art/animals.py SCANS_DIR game/animals [sheep ...]
Centimetres while modelling: Y up is the back, -Z the neck, zero is where the spit's bar goes through. No animal has a head.
The ribs of a side are odd in number, a leg has one round bone: in no cut there may be a cross."""
import json
import os
import sys

import numpy as np
from scipy import interpolate, ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdfkit import Glb, Noise, bake, cone, ellipsoid, hexc, normals_of, occlusion, picture, smax, smin, step, unwrap  # noqa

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
    name = 'sheep'
    # along the body: z, half its width, how far up, how far down, height of its middle
    BODY = [(-38.5, 2.4, 2.8, 3.2, -.6), (-37, 4.6, 5.0, 6.4, -1.4), (-34, 7.0, 7.0, 10.0, -2.2), (-29, 9.6, 8.2, 12.6, -2.6), (-20, 11.8, 8.8, 14.0, -2.6), (-10, 12.6, 9.0, 13.4, -2.3),
            (0, 12.2, 8.8, 11.4, -1.6), (8, 10.4, 8.2, 8.8, -.6), (16, 9.4, 7.8, 7.4, .2), (24, 10.2, 8.0, 7.6, .4), (31, 9.6, 7.6, 7.4, .3), (37, 6.2, 5.4, 5.6, .4), (40, 3.0, 3.0, 3.0, .6)]
    NECK = [(0, .8, -32, 6.0), (0, 1.6, -39, 4.7), (0, 2.0, -43.5, 4.2), (0, 2.0, -45.0, 3.8)]
    LEG = [(6.2, -.6, 30, 8.0), (7.4, -2.4, 38, 7.3), (8.0, -3.8, 46, 5.4), (7.0, -3.4, 52, 3.5), (5.6, -2.4, 58, 2.5), (4.4, -1.6, 65, 2.1)]
    HOCK = (4.2, -1.4, 66.5, 2.75)
    BLADE = ((9.7, -1.6, -20.5), (4.3, 8.4, 9.2))
    ARM = [(10.4, -6.0, -25, 5.2), (9.6, -8.6, -33, 4.3), (7.8, -7.4, -41, 2.9), (6.0, -5.4, -48, 2.2), (4.6, -3.6, -56, 1.9)]
    KNEE = (4.5, -3.4, -57.5, 2.45)
    CORDS = [(-53.0, [(5.1, -4.3, 2.0), (-5.1, -4.3, 2.0)]), (61.0, [(5.1, -2.05, 2.35), (-5.1, -2.05, 2.35)])]      # where the shanks are tied to the bar: along it, and what lies in the loop there
    CUTS = dict(neck=-35.5, ribs=6.0, saddle=25.0)           # where one part ends and the next begins
    WALL = 2.6                                               # how thick the ribs are
    RIBS = 7
    PAD = True

    def body(s, p):
        z = p[..., 2]
        if not hasattr(s, 'line'):
            t = np.array(s.BODY, float)
            s.line = interpolate.PchipInterpolator(t[:, 0], t[:, 1:])
        w, u, d, m = np.moveaxis(s.line(np.clip(z, s.BODY[0][0], s.BODY[-1][0])), -1, 0)
        x, y = p[..., 0], p[..., 1] - m
        h = np.where(y > 0, u, d)
        w = w * (1 - .16 * step(2, 13, -y))                  # a keel: narrower down at the breast
        kx, ky = x / w, y / h
        k0 = np.sqrt(kx ** 2 + ky ** 2) + 1e-9
        k1 = np.sqrt((x / w ** 2) ** 2 + (y / h ** 2) ** 2) + 1e-9
        f = k0 * (k0 - 1) / k1
        f = np.maximum(f, np.maximum(s.BODY[0][0] - z, z - s.BODY[-1][0]))
        back = step(1.5, 5, y) * step(-40, -30, z) * step(38, 30, z)
        f = f + back * (.75 * np.exp(-(x / 1.3) ** 2) - .35 * np.exp(-((np.abs(x) - 4.2) / 2.2) ** 2))       # the furrow along the back, a muscle on both sides of it
        side = step(5.5, 1, y) * step(-12.5, -8, y) * step(-37, -31, z) * step(5, 0, z)
        f = f + side * .22 * np.cos((z + .32 * y + 2) * 2 * np.pi / (39. / s.RIBS))
        return f

    def leg(s, p):
        d = tube(p, s.LEG, 3.5)
        d = smin(d, ellipsoid(p, (7.6, 1.2, 35), (6.2, 6.6, 9.5)), 3)
        d = smin(d, ellipsoid(p, (6.0, -4.6, 34), (5.2, 5.2, 9.0)), 3)
        q = p - V(7.6, -1, 40)                               # the furrows between the big muscles
        a = np.arctan2(q[..., 1], q[..., 0])
        for a0, deep in ((.15, .55), (2.25, .40), (-1.75, .50)):
            g = (a - a0 - .035 * q[..., 2] + np.pi) % (2 * np.pi) - np.pi
            d = d + deep * np.exp(-(g / .22) ** 2) * step(26, 34, p[..., 2]) * step(52, 44, p[..., 2])
        return smin(d, smin(ellipsoid(p, V(*s.HOCK[:3]) + V(.9, .5, 0), (1.7, 1.9, 2.0)), ellipsoid(p, V(*s.HOCK[:3]) - V(.9, .4, -.4), (1.6, 1.9, 1.9)), .7), 1.2)

    def arm(s, p):
        d = smin(ellipsoid(p, *s.BLADE), tube(p, s.ARM, 2.5), 3)
        d = d + .40 * np.exp(-((p[..., 2] + 21.5 - .35 * (p[..., 1] + 1)) / 1.1) ** 2) * step(8, 5, p[..., 1]) * step(-8, -3, p[..., 1])         # the ridge of the blade bone
        return smin(d, smin(ellipsoid(p, V(*s.KNEE[:3]) + V(.7, .4, 0), (1.5, 1.7, 1.8)), ellipsoid(p, V(*s.KNEE[:3]) - V(.8, .3, .3), (1.4, 1.6, 1.7)), .6), 1.)

    def tail(s, p):
        # the broad fat tail of an Iraqi sheep: one shield, thick in the middle, its tip curls to one side
        z = p[..., 2]
        t = np.clip((z - 27) / 27, 0, 1)
        w = np.interp(t, [0, .15, .4, .62, .82, .94, 1], [4.0, 7.4, 9.6, 9.0, 6.0, 3.0, 1.2])
        h = np.interp(t, [0, .15, .45, .75, 1], [2.2, 3.6, 4.2, 3.4, 1.4])
        x = p[..., 0] - 2.2 * step(.70, 1., t)
        y = p[..., 1] - (7.2 + 1.2 * np.sin(t * 2.6) - 2.2 * step(.6, 1, t)) + .018 * x ** 2
        k0 = np.sqrt((x / w) ** 2 + (y / h) ** 2) + 1e-9
        k1 = np.sqrt((x / w ** 2) ** 2 + (y / h ** 2) ** 2) + 1e-9
        d = k0 * (k0 - 1) / k1
        d = d + .16 * np.cos(x * 1.15 + .5 * np.sin(z * .3)) * step(0, 2, y) * step(1, .7, np.abs(x) / w)
        d = smax(d, np.maximum(27 - z, z - 53), 1.5)
        tip = cone(p, (2.2, 6.3, 51), (4.6, 5.6, 53.6), 1.5, .8)
        return smin(d, tip, 1.5)

    # -------------------------------------------------------- what it looks like
    def fat(s, part, p, n):
        """how much fat lies there, and where the bare bone is"""
        x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
        if part == 'tail':
            return np.full(len(p), 3.), np.zeros(len(p))
        f = -.55 + 1.15 * step(-3, 5, y) + .30 * step(22, 32, z) * step(-6, 2, y)
        bone = np.zeros(len(p))
        if part == 'leg':
            f = f - .5 * step(44, 54, z) + .25 * step(4, 8, x) * step(48, 40, z)
            bone = step(59.5, 61.5, z + .5 * np.sin(np.arctan2(p[:, 1] + 1.5, p[:, 0] - 4.4) * 3))
        if part == 'shoulder':
            f = f + .15 - .4 * step(-32, -42, z)
            bone = step(-51.0, -53.0, z + .5 * np.sin(np.arctan2(p[:, 1] + 3.8, p[:, 0] - 4.6) * 3))
        if part == 'ribs':
            f = f + .22 * np.cos((z + .32 * y + 2) * 2 * np.pi / (39. / s.RIBS)) * step(3, -2, y)          # the meat lies between the ribs
            within = step(.1, .5, -(n[:, 0] * np.sign(p[:, 0]) * x / 12 + n[:, 1] * (y + 2) / 12) / np.maximum(np.hypot(x, y + 2) / 12, .05))
            f = f * (1 - within) + within * (.02 + .75 * np.cos((z + .32 * y + 2) * 2 * np.pi / (39. / s.RIBS)))      # and from within one sees every rib
        return f, bone

    PLAN = dict(
        neck=dict(at=(0, .2, -35.5), z=(0, 0, -1), lo=(-9, -14, -51), hi=(9, 9, -34), tris=260, joint=(0, 0, -35.5), out=(0, 0, -1), bone=[(0, 1, -36), (0, 2, -47)]),
        shoulder=dict(at=(9.4, -2.5, -14), z=(-3.2, -2.6, -40), lo=(1, -16, -62), hi=(17, 10, -8), tris=440, joint=(7.4, -2, -21), out=(1, 0, 0), bone=[(9.6, -6, -26), (4.6, -3.6, -58)]),
        ribs=dict(at=(6, -3, -14.75), z=(0, 0, 1), lo=(-1, -19, -37), hi=(15, 9, 8), tris=520, axis=1, wide=(.17, 1.), joint=(1.5, 4.5, -14.75), out=(1, 0, 0)),
        saddle=dict(at=(0, 0, 6), z=(0, 0, 1), lo=(-13, -13, 4), hi=(13, 11, 27), tris=300, wide=(1.1, .9), joint=(0, 0, 6), out=(0, 0, 1), bone=[(0, 3.4, 6.5), (0, 3.4, 24.5)]),
        leg=dict(at=(6.2, -1.0, 25), z=(-1.7, -.6, 41), lo=(-1, -14, 24), hi=(18, 11, 71), tris=520, joint=(5.2, 0, 25), out=(.05, 0, 1), bone=[(6.2, -1, 26), (4.4, -1.6, 66)]),
        tail=dict(at=(0, 7.4, 27), z=(.5, -.3, 27), lo=(-12, 0, 25), hi=(13, 14, 57), tris=300, joint=(0, 7, 28), out=(0, .25, 1)),
    )

    def room(s, part, p):
        return (np.abs(s.body(p) + s.wall(p)) < .5) & (part == 'ribs')

    def wall(s, p):
        return s.WALL + 2.2 * step(2, 6.5, p[..., 1])        # thick beside the backbone

    # -------------------------------------------------------- who gets what
    def parts(s):
        c = s.CUTS
        near = lambda p: p * [1, 1, 1]
        hull = s.body

        def rump(p):
            return smax(hull(p), c['saddle'] - p[..., 2], .7)

        def pad(p):
            return smax(s.tail(p), -(smin(hull(p), np.minimum(s.leg(p), s.leg(mirrored(p))), 2.) + 1.2), .3)

        def leg(p):
            d = smin(rump(p), s.leg(p), 3.0)
            d = smax(d, c['saddle'] - p[..., 2], .7)
            d = smax(d, -p[..., 0] + .02, .7)
            return smax(d, -(s.tail(p) - .01), .3) if s.PAD else d

        def shoulder(p):
            return smax(s.arm(p), -(hull(p) + 1.4), .3)

        def neck(p):
            d = smin(hull(p), tube(p, s.NECK, 3.), 3.)
            d = smax(d, p[..., 2] - c['neck'], .7)
            return smax(d, -np.minimum(s.arm(p), s.arm(mirrored(p))) , .3)

        def saddle(p):
            d = smax(hull(p), np.maximum(c['ribs'] - p[..., 2], p[..., 2] - c['saddle']), .7)
            return smax(d, -s.tail(p), .3) if s.PAD else d

        def ribs(p):
            d = smax(hull(p), np.maximum(c['neck'] - p[..., 2], p[..., 2] - c['ribs']), .7)
            d = smax(d, -p[..., 0] + .02, .7)
            d = smax(d, -(hull(p) + s.wall(p)), .5)
            return smax(d, -shoulder(p), .3)
        out = dict(neck=(neck, False), shoulder=(shoulder, True), ribs=(ribs, True), saddle=(saddle, False), leg=(leg, True))
        if s.PAD:
            out['tail'] = (pad, False)
        return out

    def whole(s, p):
        """all of it in one piece, for a quick look"""
        q = np.where(p[..., :1] < 0, mirrored(p), p)         # both sides are the same but for the tail
        d = smin(s.body(q), tube(q, s.NECK, 3.), 3.)
        d = np.minimum(smin(d, s.leg(q), 3.), s.arm(q))
        return np.minimum(d, s.tail(p)) if s.PAD else d


# ------------------------------------------------------------ pictures
SCANS, OUT = (sys.argv + ['', ''])[1:3]
lum = lambda c: c @ [.3, .59, .11]
even = lambda q, k: q - ndimage.gaussian_filter(q, k, mode='wrap')


def grain_of(name, k):
    from scans import read
    q = even(lum(read(os.path.join(SCANS, name))), k)
    return q / q.std()


class Skin:
    """what the outside of a dressed animal looks like at every place of its body: dark red meat under a cream white skin of fat, bone where a leg ends.
    White and dark red side by side, hardly anything in between: fat that lets the meat shine through looks pink, and a pink animal is a pig"""
    def __init__(s):
        s.fibre, s.veins, s.fold = grain_of('wood_oiled-dark', 9), grain_of('leather_cracked', 14), grain_of('leather_wrinkled', 20)

    def tri(s, q, p, n, k):
        """a scan laid on from three sides, k: its pixels in a centimetre"""
        at = lambda a, b: ndimage.map_coordinates(q, [(b * k) % 1024, (a * k) % 1024], order=1, mode='grid-wrap')
        w = np.abs(n) ** 4
        w = w / w.sum(-1, keepdims=True)
        return at(p[:, 2], p[:, 1]) * w[:, 0] + at(p[:, 2] + 300, p[:, 0] + 90) * w[:, 1] + at(p[:, 0] + 500, p[:, 1] + 40) * w[:, 2]

    def __call__(s, p, n, dark, fat, bone):
        """fat: how much of it there is, about -1 to 1. bone: 1 where it is bare"""
        g, v, w = s.tri(s.fibre, p, n, 16), s.tri(s.veins, p, n, 14), s.tri(s.fold, p, n, 13)
        q = p / 100
        flesh = mix(hexc('#74352b'), hexc('#a05a48'), L3(step(-1.7, 1.7, g * .8 + (N1.fbm(q, 22.) - .5) * 4)))
        f = fat + (N2.fbm(q + 3, 9., 3) - .5) * 1.9 + .20 * np.tanh(g * 1.2) + .05 * np.tanh(v)      # wide fields with frayed edges, no small spots: those look like stains
        sheet, thin = step(-.62, -.20, f), step(-1.5, -.6, f + .7 * np.tanh(g * 1.4)) * .30      # and where it thins out it lies in streaks along the meat
        tallow = mix(hexc('#d9ccb2'), hexc('#fbf5e6'), L3(step(-1.6, 1.6, v * .7 + w * .5)))
        c = mix(flesh, tallow, L3(np.maximum(sheet, thin)))
        ivory = mix(hexc('#b39a75'), hexc('#e3d3b0'), L3(step(-1.5, 1.5, w * .6 + v * .5)))
        c = mix(c, ivory, L3(bone))
        c = c * (1 - .35 * L3(np.exp(-((bone - .5) / .3) ** 2) * (bone > .02) * (bone < .98)))
        return c * L3(.52 + .48 * dark)


def disc(n=256, k=1.06):
    y, x = np.meshgrid(np.linspace(-k, k, n), np.linspace(-k, k, n), indexing='ij')
    return x, y, np.hypot(x, y)


def flesh_in(sk, X, Y, scale=230, lift=0.):
    at = lambda q, a, b: ndimage.map_coordinates(q, [b % 1024, a % 1024], order=1, mode='grid-wrap')
    v = at(sk.veins, 300 + X * scale, 420 + Y * scale)
    g = at(sk.fold, 90 + X * scale, 700 + Y * scale)
    c = mix(hexc('#8a4037'), hexc('#bb6c5a'), L3(step(-1.7, 1.7, g * .7 + v * .35 + lift)))
    fat = mix(hexc('#c99f78'), hexc('#ead3aa'), L3(step(-1.5, 1.5, v)))
    return c, fat, v


def bone_in(c, d, r):
    """one round bone: d how far from its middle, r its radius. A pale ring, dark marrow"""
    c = mix(c, hexc('#74332a'), L3(step(r * 1.45, r * 1.05, d) * .5))
    c = mix(c, hexc('#e2cfa6'), L3(step(r * 1.08, r * .96, d)))
    c = mix(c, hexc('#9c5a3c'), L3(step(r * .62, r * .50, d)))
    return mix(c, hexc('#7a3226'), L3(step(r * .40, r * .1, d) * .7))


def inside(kind, sk, info):
    X, Y, s = disc()
    c, fat, v = flesh_in(sk, X, Y)
    if kind == 'tail':
        c = mix(fat, hexc('#d8b98c'), L3(step(.4, 1.8, np.abs(v)) * .5))
        return mix(c, hexc('#b98a63'), L3(step(.93, 1.0, s) * .5))
    if kind == 'ribs':
        # X: through the wall, Y: from the neck to the loin
        t, k = info['thick'], info['long']                   # centimetres from the middle to the edge of the picture
        line = np.exp(-((X - .30 - .10 * np.sin(Y * 7)) / .10) ** 2) * .8
        c = mix(c, fat, L3(np.clip(step(.62, .80, X + .05 * v) + line * step(-.6, .6, v), 0, 1) * .9))
        for i in range(info['ribs']):
            z = ((i + .5) / info['ribs'] * 2 - 1) * info['span']
            c = bone_in(c, np.hypot((X + .16) * t, (Y - z) * k), .78)
        return c
    b = dict(leg=(.10, -.06, .150), shoulder=(-.04, .05, .165), neck=(0, .10, .21), saddle=(0, .34, .17))[kind]
    # muscles lie side by side with thin lines of fat between them. The lines bend and end before they meet
    def seam(x0, y0, x1, y1, bend, w=.030):
        d = np.array([x1 - x0, y1 - y0])
        long = np.hypot(*d)
        d = d / long
        t = ((X - x0) * d[0] + (Y - y0) * d[1]) / long
        o = -(X - x0) * d[1] + (Y - y0) * d[0] - bend * np.sin(np.clip(t, 0, 1) * np.pi) + .018 * np.sin(t * 17)
        return np.exp(-(o / w) ** 2) * step(-.02, .10, t) * step(1.02, .90, t)
    lines = dict(leg=[(-.12, .12, -.62, .74, .10), (.34, .02, .92, .20, -.12), (-.06, -.28, -.36, -.92, .12)],
                 shoulder=[(-.24, .10, -.86, .34, .10), (.18, .02, .84, -.34, .12), (.02, .30, .20, .94, -.08)],
                 neck=[(-.30, .10, -.90, .22, .12), (.30, .12, .88, .34, -.12), (.02, -.24, .06, -.92, .06)],
                 saddle=[(-.26, .22, -.92, .06, -.20), (.26, .22, .92, .06, .20), (.0, .58, .02, .98, .02)])[kind]
    m = np.maximum.reduce([seam(*q) for q in lines])
    c = mix(c, fat, L3(np.clip(m * 1.1, 0, 1) * (.75 + .25 * np.tanh(v))))
    c = mix(c, fat, L3(step(1.9, 2.9, v) * .4))
    c = mix(c, fat, L3(step(.90, .97, s + .02 * v + .02 * np.sin(np.arctan2(Y, X) * 3 + 1)) * .9))
    return bone_in(c, np.hypot(X - b[0], Y - b[1]), b[2])


# ------------------------------------------------------------ parts
AROUND, ALONG = 16, 8                                        # the net of places that brown, the same numbers as in animal.gd


def closed(f, lo, hi, cell, tris):
    """a closed skin with about so many triangles. Blender takes them away more evenly than sdfkit.mesh does where a body was cut flat"""
    import bpy
    from skimage import measure
    lo, hi = V(*lo) - cell * V(.37, .41, .43), V(*hi)          # never a flat cut right on the net: that leaves slivers
    n = np.ceil((hi - lo) / cell).astype(int) + 1
    ax = [lo[i] + np.arange(n[i]) * cell for i in range(3)]
    v, t, _, _ = measure.marching_cubes(f(np.stack(np.meshgrid(*ax, indexing='ij'), -1)).astype(np.float32), 0., spacing=(cell,) * 3)
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    k, who = connected_components(coo_matrix((np.ones(len(t) * 2), (t[:, [0, 1]].ravel(), t[:, [1, 2]].ravel())), shape=(len(v),) * 2), directed=False)
    if k > 1:                                                # crumbs beside it
        t = t[who[t[:, 0]] == np.bincount(who).argmax()]
    me = bpy.data.meshes.new('m')
    me.from_pydata((v + lo).tolist(), [], t.tolist())
    me.update()
    ob = bpy.data.objects.new('m', me)
    bpy.context.collection.objects.link(ob)
    d = ob.modifiers.new('d', 'DECIMATE')
    d.ratio = tris / len(t)
    d.use_collapse_triangulate = True
    e = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    v = np.array([x.co[:] for x in e.vertices])
    t = np.array([x.vertices[:] for x in e.polygons])
    bpy.data.objects.remove(ob)
    for _ in range(3):                                       # settle back on the true surface
        v = v - normals_of(f, v) * np.clip(f(v), -.4, .4)[:, None]
    edge = np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), axis=1)
    many = np.unique(edge, axis=0, return_counts=True)[1]
    if (many != 2).any():
        print('  NOT CLOSED: %d edges' % (many != 2).sum())
    return v, t


def frame(z, up=(0, 1, 0)):
    z = V(*z) / np.linalg.norm(z)
    x = np.cross(up, z)
    x /= np.linalg.norm(x)
    return np.stack([x, np.cross(z, x), z], 1)               # its columns are the part's own axes


def build(a, glb, mat, sk, only=None):
    fs = a.parts()
    plan = a.PLAN
    done = {'kind': a.name, 'parts': []}
    every = []                                               # (name, side, function in the body's space)
    for name, (f, two) in fs.items():
        for side in ((1, -1) if two else (1,)):
            every.append((name, side, f if side > 0 else (lambda p, f=f: f(mirrored(p)))))
    for name, (f, two) in fs.items():
        if only and name not in only:
            continue
        q = plan[name]
        B, o = frame(q['z']), V(*q['at'])
        v, t = closed(f, q['lo'], q['hi'], q.get('cell', .5), q['tris'])
        n = normals_of(f, v)
        others = [(i, g) for i, (m, sd, g) in enumerate(every) if not (m == name and sd == 1)]
        # triangles that look at a neighbour are cut flesh
        mid = v[t].mean(1)
        gap = np.array([g(mid) for _, g in others])
        way = np.stack([normals_of(g, mid) for _, g in others])[gap.argmin(0), np.arange(len(mid))]
        up_ = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
        up_ *= np.sign(np.einsum('ij,ij->i', up_, n[t[:, 0]]))[:, None]
        up_ /= np.maximum(np.linalg.norm(up_, axis=1, keepdims=True), 1e-9)
        cut = (gap.min(0) < .30) & (np.einsum('ij,ij->i', way, up_) < -.45)
        cut |= (a.whole(mid) < -1.9) & ~a.room(name, mid)     # deep in the body, but not the wall of its empty chest
        m, idx, uv = unwrap(v, t[~cut], 4, 256)
        P, N = v[m], n[m]
        U = np.stack([uv[:, 0], uv[:, 1] * .5], -1)
        if cut.any():
            e, at = np.unique(t[cut], return_inverse=True)
            g = np.cross(v[t[cut][:, 1]] - v[t[cut][:, 0]], v[t[cut][:, 2]] - v[t[cut][:, 0]])
            en = np.zeros((len(e), 3))
            for k in range(3):
                np.add.at(en, at.reshape(-1, 3)[:, k], g)
            en /= np.maximum(np.linalg.norm(en, axis=1, keepdims=True), 1e-9)
            if (np.einsum('ij,ij->i', en, n[e]) < 0).mean() > .5:
                en = -en
            idx = np.concatenate([idx, at.reshape(-1, 3) + len(P)])
            P, N, U = np.concatenate([P, v[e]]), np.concatenate([N, en]), np.concatenate([U, np.tile([-1., 0.], (len(e), 1))])
        tri = P[idx]
        if np.einsum('ij,ij->i', tri[:, 0], np.cross(tri[:, 1], tri[:, 2])).sum() < 0:
            idx = idx[:, ::-1]
        # picture
        whole = a.whole
        def paint(x):
            q_, k = x['p'], x['n'] / np.maximum(np.linalg.norm(x['n'], axis=-1, keepdims=True), 1e-9)
            c = sk(q_, k, x['o'], *a.fat(name, q_, k))
            return c
        on = U[:, 0] > -.5
        occ = np.ones(len(P))
        occ[on] = occlusion(whole, P[on], N[on], 2.4)
        if name == 'ribs':                                   # the empty chest is no black hole
            occ = np.maximum(occ, .62)
        skin = bake((256, 256), uv, idx[(U[idx][:, :, 0] > -.5).all(1)], dict(p=P, n=N, o=occ), paint)
        # its own space, metres
        own = lambda p: (p - o) @ B
        P1, N1_ = np.round(own(P) / 100, 6), N @ B
        # the line down its middle: from slices
        ax = q.get('axis', 2)
        lo, hi = P1[:, ax].min(), P1[:, ax].max()
        other = [k for k in range(3) if k != ax]
        spine, g0 = [], np.stack(np.meshgrid(np.linspace(-.2, .2, 81), np.linspace(-.25, .25, 101), indexing='ij'), -1)
        for h in np.linspace(lo, hi, 16):
            h = np.clip(h, lo + (hi - lo) * .03, hi - (hi - lo) * .03)
            c3 = np.zeros(g0.shape[:2] + (3,))
            c3[..., other[0]], c3[..., other[1]], c3[..., ax] = g0[..., 0], g0[..., 1], h
            hit = f(c3 * 100 @ B.T + o) < 0
            w = g0[hit]
            spine.append([*w.mean(0), 0] if len(w) else spine[-1])
            wide = V(*q.get('wide', (1, 1)))
            spine[-1][2] = float(np.percentile(np.linalg.norm((w - w.mean(0)) / wide, axis=1), 97) * 1.03) if len(w) else spine[-1][2]
        spine = np.array(spine)
        if ax == 1:                                          # a wall: the middle of its thickness, not of its curve
            spine[:, 1] = spine[:, 1].mean()
            spine[:, 2] = spine[:, 2].max()
            spine[:, 0] = ndimage.gaussian_filter1d(spine[:, 0], 1.0, mode='nearest')
        info = dict(thick=spine[:, 2].max() * 100 * q.get('wide', (1, 1))[0], long=spine[:, 2].max() * 100, ribs=a.RIBS, span=.93)
        inner = inside(name, sk, info)
        sheet = np.zeros((512, 256, 3))
        sheet[:256] = skin
        sheet[256:, :128] = np.asarray(ndimage.zoom(inner, (1, .5, 1), order=1))
        picture(os.path.join(OUT, '%s_%s.png' % (a.name, name)), sheet)
        # where it browns
        cells = net(P1, N1_, idx, spine, (lo, hi), ax, q.get('wide', (1, 1)), lambda p: p * 100 @ B.T + o, others)
        for side in ((1, -1) if two else (1,)):
            M = np.diag([side, 1., 1.])
            v2, n2, t2, B2, o2 = P1, N1_, idx, B, o
            me = name + ('_b' if side < 0 else '')
            if side < 0:                                     # the other side: the same, seen in a mirror that lies in its own space
                v2, n2, t2 = P1 * [-1, 1, 1], N1_ * [-1, 1, 1], idx[:, ::-1]
                B2, o2 = M @ B @ np.diag([-1., 1, 1]), M @ o
            glb.add('%s_%s' % (a.name.title(), me), v2, n2, U, t2, mat)
            z = v2[t2]
            vol = np.einsum('ij,ij->i', z[:, 0], np.cross(z[:, 1], z[:, 2])).sum() / 6
            flip = lambda w: [round(float(w[0] * side), 4), round(float(w[1]), 4), round(float(w[2]), 4)]
            sp = spine * [side, 1, 1]
            order = [i for i, (m_, sd, _) in enumerate(every)]
            seen = [every[i][:2] for i in cells[2]] if False else None
            cover = [-1 if i < 0 else next(j for j, (m_, sd, _) in enumerate(every) if m_ == every[i][0] and sd == (every[i][1] * side if fs[every[i][0]][1] else 1)) for i in cells[2]]
            ang = [((AROUND // 2 - 1 - i) % AROUND) if side < 0 else i for i in range(AROUND)]       # in the mirror the places run the other way round
            pick = [j * AROUND + ang[i] for j in range(ALONG) for i in range(AROUND)]
            joint, out = own(V(*q['joint'])) / 100, V(*q['out']) @ B
            d = dict(name=me, model='%s_%s' % (a.name.title(), me), paint='%s_%s.png' % (a.name, name), axis=ax, wide=list(map(float, q.get('wide', (1, 1)))),
                     ends=[round(float(lo), 4), round(float(hi), 4)], volume=float('%.4g' % vol), spine=np.round(sp, 4).tolist(),
                     at=np.round(o2 / 100, 4).tolist(), basis=np.round(B2.T.reshape(-1), 5).tolist(), joint=flip(joint), out=flip(out),
                     spot=np.round(cells[0][pick] * [side, 1, 1], 4).tolist(), face=np.round(cells[1][pick] * [side, 1, 1], 3).tolist(), cover=[cover[k] for k in pick])
            if 'bone' in q:
                d['bone'] = [flip(own(V(*w)) / 100) for w in q['bone']]
            done['parts'].append(d)
            print('%-11s %4d triangles, %4d points, %5.0f cm3, %s to %s' % (me, len(t2), len(v2), vol * 1e6, (v2.min(0) * 100).round(1), (v2.max(0) * 100).round(1)))
    with open(os.path.join(OUT, a.name + '.json'), 'w') as f:
        json.dump(done, f, separators=(',', ':'))
    print(a.name, 'weighs %.1f kg' % sum(p['volume'] * 1050 for p in done['parts']))


def net(P, N, t, spine, ends, ax, wide, world, others):
    """so many places round it and along it: where each is, which way it looks, and which neighbour hides it"""
    g = np.random.default_rng(3)
    e = P[t]
    area = np.linalg.norm(np.cross(e[:, 1] - e[:, 0], e[:, 2] - e[:, 0]), axis=1)
    k = g.choice(len(t), 9000, p=area / area.sum())
    b = np.sqrt(g.random(9000))[:, None]
    c = g.random(9000)[:, None]
    bar = np.concatenate([1 - b, b * (1 - c), b * c], 1)
    p = np.einsum('ij,ijk->ik', bar, e[k])
    n = np.cross(e[k][:, 1] - e[k][:, 0], e[k][:, 2] - e[k][:, 0])
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    if (np.einsum('ij,ij->i', n, N[t[k][:, 0]]) < 0).mean() > .5:
        n = -n
    s = np.clip((p[:, ax] - ends[0]) / (ends[1] - ends[0]), 0, 1)
    other = [i for i in range(3) if i != ax]
    mid = np.stack([np.interp(s, np.linspace(0, 1, 16), spine[:, i]) for i in range(2)], -1)
    q = (p[:, other] - mid) / wide
    u = (np.arctan2(q[:, 1], q[:, 0]) / (2 * np.pi)) % 1
    i, j = (u * AROUND).astype(int) % AROUND, np.minimum((s * ALONG).astype(int), ALONG - 1)
    near = np.array([g_(world(p)) for _, g_ in others])
    who = np.where(near.min(0) < .5, np.array([w for w, _ in others])[near.argmin(0)], -1)
    spot, face, cover = np.zeros((ALONG * AROUND, 3)), np.zeros((ALONG * AROUND, 3)), np.full(ALONG * AROUND, -1)
    for c in range(ALONG * AROUND):
        m = (j == c // AROUND) & (i == c % AROUND)
        if not m.any():
            d = np.abs((u * AROUND - (c % AROUND + .5) + AROUND / 2) % AROUND - AROUND / 2) + 2 * np.abs(s * ALONG - (c // AROUND + .5))
            m = d <= np.sort(d)[8]
        free = who[m] < 0
        if free.mean() > .35:                                # some of it lies open: that is what browns
            m = m & (who < 0)
        else:
            cover[c] = np.bincount(who[m][~free]).argmax()
        spot[c] = p[m].mean(0)
        w = n[m].mean(0)
        face[c] = w / max(np.linalg.norm(w), 1e-9)
    return spot, face, cover


def cords(a, glb, mat):
    """what holds it on the bar: a cord round both shanks and the bar, three times side by side. Loops that lie next to each other and never cross"""
    from scipy.spatial import ConvexHull
    from solids import Part
    part = Part()
    r, sides = .46, 5
    for z, inside in a.CORDS:
        an = np.linspace(0, 2 * np.pi, 24, endpoint=False)
        q = np.concatenate([np.stack([x + np.cos(an) * (w + r), y + np.sin(an) * (w + r)], -1) for x, y, w in inside + [(0, 0, 1.7)]])
        q = q[ConvexHull(q).vertices]
        d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.roll(q, -1, 0) - q, axis=1))])
        n = 16
        s = np.linspace(0, d[-1], n + 1)[:-1]
        c = np.stack([np.interp(s, d, np.append(q[:, i], q[0, i])) for i in range(2)], -1)
        t = np.roll(c, -1, 0) - np.roll(c, 1, 0)
        out = np.stack([t[:, 1], -t[:, 0]], -1) / np.linalg.norm(t, axis=1, keepdims=True)
        for turn in range(3):
            P, U = np.zeros((n + 1, sides + 1, 3)), np.zeros((n + 1, sides + 1, 2))
            for i in range(n + 1):
                for k in range(sides + 1):
                    w = 2 * np.pi * (k % sides) / sides
                    P[i, k, :2] = c[i % n] + out[i % n] * np.cos(w) * r
                    P[i, k, 2] = z + (turn - 1) * 1.02 + np.sin(w) * r
                    U[i, k] = k / sides * .05 + .1 + .2 * turn, i / n * .9 + .05
            part.grid(P / 100, U, np.ones(P.shape[:2] + (4,)), flip=True)
    v, n_, u, t = np.concatenate(part.v), np.concatenate(part.n), np.concatenate(part.u), np.concatenate(part.t)
    glb.add('%s_Cords' % a.name.title(), v, n_, u, t, mat)
    print('cords %d triangles' % len(t))


def look(f, at, path, lo, hi, paint=None, w=640, h=300, wide=70.):
    """a quick picture of a distance function: at = the way one looks from"""
    at = V(*at) / np.linalg.norm(at)
    right = np.cross([0, 1, 0] if abs(at[1]) < .95 else [0, 0, 1], at)
    right /= np.linalg.norm(right)
    up = np.cross(at, right)
    mid = (V(*lo) + V(*hi)) / 2
    X, Y = np.meshgrid(np.linspace(-wide, wide, w), np.linspace(wide * h / w, -wide * h / w, h))
    P = mid + X[..., None] * right + Y[..., None] * up + at * 90
    t = np.zeros((h, w))
    on = np.ones((h, w), bool)
    for _ in range(60):
        d = f(P[on] - at * t[on][:, None])
        q = t[on] + np.where(d > .03, d * .85, 0)
        t[on] = q
        k = on.copy()
        k[on] = (d > .03) & (q < 180)
        on = k
    Q = P - at * t[..., None]
    hit = (t < 175)
    n = np.zeros(P.shape)
    n[hit] = normals_of(f, Q[hit], .1)
    c = np.zeros(P.shape) + .12
    base = V(.75, .62, .52) if paint is None else paint(Q[hit], n[hit])
    sun = V(-.4, .8, .5) / np.linalg.norm(V(-.4, .8, .5))
    lamp = right * .5 + at * .7 + up * .3
    c[hit] = base * (.25 + .55 * np.clip(n[hit] @ sun, 0, 1) + .35 * np.clip(n[hit] @ lamp, 0, 1))[:, None]
    picture(path, c)


if __name__ == '__main__' and len(sys.argv) > 3 and sys.argv[3] == 'look':
    s = Sheep()
    lo, hi = (-22, -20, -60), (22, 20, 70)
    out = sys.argv[4]
    look(s.whole, (1, .25, .0), out + '_side.png', lo, hi)
    look(s.whole, (1, .02, 0), out + '_x.png', lo, hi)
    look(lambda p: s.whole(p[..., [2, 1, 0]] * [-1, 1, 1]), (0, 1, .02), out + '_top.png', (-60, -20, -22), (70, 20, 22))
    look(s.whole, (.7, .5, .7), out + '_rear.png', lo, hi)
    look(s.whole, (.6, .4, -.8), out + '_front.png', lo, hi)
    sys.exit()

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    skin = Skin()
    for a in (Sheep(),):
        if len(sys.argv) > 3 and a.name not in sys.argv[3:]:
            continue
        glb = Glb()
        build(a, glb, glb.material('Animal'), skin)
        cords(a, glb, glb.material('Cords'))
        glb.save(os.path.join(OUT, a.name + '.glb'))
