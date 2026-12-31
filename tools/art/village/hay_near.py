"""Everything in and round the hay barn that a player gets close to: the cart, nests, the hens' ladder, tools, harness, ropes, sacks, a meal, eggs, and the loose stalks.
    python hay_near.py [OUT.glb] [--quick]        -> game/village/hay/near.glb, hung up by hay.gd
Made of the household set (tools/shops/household) and wearing its pictures (game/shops/tiles.png), but lit by sky and sun like the village (game/village/hay/near.gdshader):
the barn has no walls. The frame is the barn's own, see house_hay.py, which keeps posts, roof, boards and the big hay.
Meshes: Near (from close by), Mid (from about 20 m, and the near one of weak phones), Loose and Loose_Weak (stalks thinner than two dots, without ink, in the village's own paint).
UV2: three tiles, first + 64 * second + 4096 * third. COLOR: sky it sees, light of the lantern, how much of the second tile and of the third."""
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
SHOPS = os.path.join(HERE, '..', '..', 'shops')
OUT = os.path.join(HERE, '..', '..', '..', 'game', 'village', 'hay', 'near.glb')
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'place'), os.path.join(HERE, '..')]
import hay_look  # noqa: E402,F401  the camp's forest from a file, else this takes a minute
import house_hay as hay  # noqa: E402
import shapes  # noqa: E402
import sky  # noqa: E402
import thin  # noqa: E402
from sdfkit import Glb  # noqa: E402

sys.path.append(SHOPS)
import make  # noqa: E402
from hand import TAU, UP, Bag, Noise, fine, place, step, unit, v3  # noqa: E402
from household import cloth, crocks, field, furniture, lights  # noqa: E402
from tiles import METRES, NAMES  # noqa: E402

X, Z, TIE = hay.X, hay.Z, hay.TIE


# ------------------------------------------------------------ the cart
def cart(b):
    c, y0 = Bag(301), hay.BED_HIGH
    B = furniture.beam
    g = np.random.default_rng(3)
    for sx in (-.50, .50):                                         # two long timbers carry it
        B(c, [(sx, y0 - .10, -1.98), (sx, y0 - .092, 0), (sx, y0 - .10, 1.80)], .12, .16, tile='wood', edge=.012)
    for z in (-1.85, -.62, .45, 1.66):                             # sleepers across them, the floor lies on these
        B(c, [(-.70, y0 + .010, z), (.70, y0 + .010, z)], .09, .055, tile='grey', edge=.006)
    n = 7
    for k in range(n):
        x = (k + .5) / n * 1.36 - .68
        B(c, [(x, y0 + .053, -2.0 - .05 * g.random()), (x, y0 + .053 - .006 * g.random(), 0), (x, y0 + .053, 1.80 + .06 * g.random())], 1.36 / n - .012, .032, tile='grey', edge=.005)
    for z, r, spokes in ((-1.35, .66, 11), (1.15, .52, 9)):
        c.tube([(-.80, r, z), (.80, r, z)], .052, 16, 'dark')
        low = r + .035
        B(c, [(-.60, (low + y0 - .18) / 2, z), (.60, (low + y0 - .18) / 2, z)], .15, y0 - .18 - low, tile='wood', edge=.010)
        for sx in (-.34, .34):                                     # iron hoops keep the axle under its block
            c.lathe([(.056, -.022), (.062, -.018), (.062, .018), (.056, .022)], 18, (sx, r, z), 'iron', .01, axis=(1, 0, 0))
        for sg in (-1, 1):
            field.wheel(c, (sg * .86, r, z), r, (sg, 0, 0), spokes, int(z * 10) + sg, .3 + z + sg, wide=.075)
    for sg in (-1, 1):                                             # the racks
        lo = lambda z: v3(sg * .71, y0 + .06, z)
        hi = lambda z: v3(sg * 1.06, y0 + .80, z)
        B(c, [lo(-1.95), lo(0), lo(1.75)], .065, .09, tile='wood', edge=.009)
        rail = c.bend([hi(-2.18) + UP * .05, hi(-1.), hi(.6), hi(1.98) + UP * .07], 5)
        field.stick(c, rail, np.interp(np.linspace(0, 1, len(rail)), [0, .5, 1], [.036, .044, .034]), 14, 'grey', 1, .03)
        for i, z in enumerate(np.linspace(-1.80, 1.58, 13)):
            a, e = lo(z + .01 * g.normal()), hi(z + .015 * g.normal())
            d = unit(e - a)
            field.stick(c, [a - d * .02, (a + e) / 2 + v3(0, 0, .006 * g.normal()), e + d * .075], [.018, .021, .013], 11, 'grey', 4, .04)
        for z in (-1.3, 1.1):                                      # stakes hold them from below
            B(c, [(sg * .50, y0 - .135, z), (sg * .74, y0 - .125, z), (sg * .86, y0 + .10, z + .01), (sg * .985, y0 + .56, z + .01)], .06, .045, up=(0, 0, 1), tile='wood', edge=.007)
    for sg, z in ((-1, -2.02), (1, 1.80)):                         # a high ladder at each end
        field.ladder(c, (0, y0 + .03, z), (0, y0 + 1.60, z + sg * .32), 11 + sg, .98, 5, (0, 0, sg))
    for sg in (-1, 1):                                             # the shafts lie on the floor, worn where the horse goes between them
        p = c.bend([(sg * .34, .56, 1.15), (sg * .40, .53, 1.9), (sg * .47, .27, 2.9), (sg * .43, .045, 3.95)], 5)
        field.stick(c, p, np.interp(np.linspace(0, 1, len(p)), [0, .3, 1], [.045, .046, .031]), 14, 'grey', 1, .03)
        for q in (.62, .80):
            i = int(q * (len(p) - 1))
            c.lathe([(.040, -.017), (.046, -.014), (.046, .014), (.040, .017)], 18, p[i], 'iron', .02, axis=unit(p[i + 1] - p[i]))
    field.stick(c, [(-.46, .515, 1.98), (0, .52, 1.99), (.46, .515, 1.98)], [.024, .030, .024], 12, 'grey', 4, .03)
    for sg in (-1, 1):                                             # and pins through its ends
        field.wedge(c, (sg * .44, .52, 1.98), (0, 1, 0), (.10, .018, .012))
    for sg, z, dz, turn in ((1, -1.35, .60, 1), (-1, -1.35, -.60, -1), (1, -1.35, -.60, -1), (-1, -1.35, .60, 1)):      # wooden chocks under the big wheels, or it rolls down to the lane
        chock(c, (sg * .86, .0, z + dz * .60), turn, 5 + sg)
    for line in hay.load_ropes():                                  # ropes over the load, tied to the rails
        field.rope(c, line, .013, 5, 4, (False, False))
        for e in (line[0], line[-1]):
            a = np.linspace(0, 2.6 * TAU, 26)
            field.rope(c, np.stack([e[0] + np.cos(a) * .056, e[1] + .03 + np.sin(a) * .056, e[2] - .035 + a / TAU * .027], 1), .012, 6, 2, (False, True))
            field.rope(c, [e + v3(.055 * np.sign(e[0]), 0, .04), e + v3(.075 * np.sign(e[0]), -.12, .05), e + v3(.06 * np.sign(e[0]), -.30, .045)], .012, 7, 4, (False, True))
    field.fork(c, (.42, 3.95, .15), (.30, 2.86, .02), 1, face=(0, .1, 1))      # stuck in on top, as one stops for the day
    b.take(c, place(hay.CART, 0))


def chock(b, at, way, seed=0):
    """a wedge sawn from a log, its slope to the wheel. way: +1: the wheel is on its -z side"""
    q = Bag(seed + 60)
    w, l, h = .075, .24, .17
    line = [(-l * .42, 0), (l * .5, 0), (l * .5, h * .72), (l * .40, h), (l * .30, h * 1.0), (-l * .02, h * .42), (-l * .42, .015)]
    m = np.eye(4)
    m[:3, :3] = np.stack([v3(0, 0, way), UP, v3(-way, 0, 0)], 1)
    m[:3, 3] = np.asarray(at, float) + UP * .012
    furniture.cut(q, line, w * 2, m, 'wood', .008, grain=0)
    b.take(q)


# ------------------------------------------------------------ the hens' corner
def egg(b, at, tile, turn=0., tip=0., s=1.):
    q = Bag(9)
    t = np.linspace(0, math.pi, 10)
    q.lathe([(max(.0225 * math.sin(a) * (1 + .10 * math.cos(a)), .0004), .029 * (1 - math.cos(a))) for a in t], 16, (0, 0, 0), tile, 0)
    b.take(q, place(np.asarray(at, float), turn, math.pi / 2 - .15 + tip) @ np.diag([s, s, s, 1.]))


def nest(b, m, r, seed, eggs=()):
    """hay pressed into a hollow by whoever sits there"""
    field.hay(b, m, r, r * .96, .11, seed, 90, dent=(0., 0., r * .62, .10))
    for k, (x, z) in enumerate(eggs):
        egg(b, np.asarray(m) + v3(x, .030, z), 'horn' if (k + seed) % 2 else 'end', 1.7 * k + seed, .1 * k)


def nests(b):
    x, w = 5.55, .46
    B = furniture.beam
    z0 = -.72 + .18
    for k in range(4):                                              # walls between them: two boards each
        z = z0 + k * w
        B(b, [(x - .225, .52, z), (x + .20, .52, z)], .030, .30, tile='grey', edge=.006)
        B(b, [(x - .205, .775, z), (x + .20, .795, z)], .028, .20, tile='grey', edge=.006)
    for k in range(3):                                              # floor
        B(b, [(x - .15 + .15 * k, .355, z0 - .03), (x - .15 + .15 * k, .355, z0 + 3 * w + .03)], .142, .034, tile='wood', edge=.005)
    for k in range(4):                                              # the back
        y = .43 + .14 * k
        B(b, [(x + .222, y, z0 - .03), (x + .222, y, z0 + 3 * w + .03)], .024, .132, tile='wood', edge=.005)
    B(b, [(x - .228, .435, z0 - .04), (x - .232, .425, z0 + 1.5 * w), (x - .228, .435, z0 + 3 * w + .04)], .030, .115, tile='warm', edge=.009, dents=9)      # the sill, worn by feet
    B(b, [(x - .50, .345, z0 - .05), (x - .50, .35, z0 + 3 * w + .05)], .045, .035, tile='grey', edge=.012)      # and a bar to land on
    for z in (z0 + .1, z0 + 3 * w - .1):
        B(b, [(x - .52, .335, z), (x + .1, .325, z)], .04, .035, tile='grey', edge=.006)
    for k in range(3):                                              # each has a roof of its own: hens want to be alone for it
        z = z0 + (k + .5) * w
        for i, (dx, dy, wide) in enumerate(((.12, .012, .27), (-.14, .0, .29))):
            m = v3(x + dx + .02, .945 + dx * .36 + dy + .012 * (k % 2), z)
            d = unit(v3(1, .36, 0))
            B(b, [m - v3(0, 0, w / 2 + .012), m + v3(0, 0, w / 2 + .012)], wide, .022, up=np.cross(v3(0, 0, 1), d), tile=('wood', 'dark', 'wood')[k], edge=.006)
            for s in (-1, 1):
                for e in (-.07, .07):
                    field.nail(b, m + v3(0, 0, s * (w / 2 - .006)) + d * e + np.cross(v3(0, 0, 1), d) * .010, np.cross(v3(0, 0, 1), d))
    for sx in (-.19, .19):
        for z in (z0 + .02, z0 + 3 * w - .02):
            field.stick(b, [(x + sx, -.02, z), (x + sx, .20, z + .006), (x + sx, .345, z)], [.040, .036, .036], 13, 'bark', 3, .05)
    for k, eggs in enumerate((((-.05, .02), (.035, -.04), (.02, .05)), ((-.03, -.03), (.035, .02)), ())):
        nest(b, (x - .02, .372, z0 + (k + .5) * w), .205, k + 1, eggs)


def roost(b):
    """a broad ladder leans on the last posts: whoever comes first in the evening gets the highest bar"""
    for z in (.68, 2.32):
        furniture.beam(b, [(4.52, .0, z), (5.20, .905, z + .01), (5.88, 1.83, z)], .075, .085, up=(0, 0, 1), tile='grey', edge=.010)
    for z in (.60, 2.40):                                          # on two stakes rammed into the ground
        field.stick(b, [(5.99, -.10, z), (5.965, .9, z + .012), (5.955, 1.98, z)], [.046, .043, .036], 14, 'bark', 14, .05)
        o, k = v3(5.93, 1.80, z + (.04 if z < 1 else -.04)), np.linspace(0, 3 * TAU, 36)
        field.rope(b, np.stack([o[0] + np.cos(k) * .088, o[1] + (k / TAU - 1.5) * .02 + .02 * np.cos(k), o[2] + np.sin(k) * .095], 1), .0075, 21, 1, (False, True))
    for i, (x, y, z) in enumerate(hay.PERCH):
        p = [(x, y - .012, z - .93), (x + .004, y - .022, z - .4), (x, y - .030, z), (x - .004, y - .020, z + .45), (x, y - .012, z + .93)]
        q = Bag(400 + i)
        field.stick(q, p, [.026, .029, .030, .028, .025], 14, 'bark', 4, .05)
        q.soil(lambda v, f, k: (.95 * step(.1, .7, f[:, 1]) * (np.abs(v[:, 2] - z) < .72), None), 'warm')      # claws have worn the bark off
        b.take(q)
        for sz in (.68, 2.32):                                      # tied on
            a = np.linspace(0, 3 * TAU, 36)
            o = v3(x + .012, y - .026, sz)
            u, w = unit(v3(1.34, 1.80, 0)), unit(v3(-1.80, 1.34, 0))
            field.rope(b, np.stack([o + u * (math.cos(t) * .046) + w * (math.sin(t) * .062 - .02) + v3(0, 0, (t / TAU - 1.5) * .021) for t in a]), .0075, i, 1, (False, True))


def water(b, m):
    """a hollowed stone. What is in it is as still as the hens leave it"""
    no = Noise(66, 16)
    m = np.asarray(m, float)
    prof = [(.245, -.06), (.275, .0), (.290, .06), (.285, .115), (.262, .142), (.232, .146), (.205, .135), (.180, .10), (.12, .070), (.001, .062)]
    b, all_ = Bag(67), b
    b.lathe(prof, 26, m, ('fieldstone', 'moss'), .0, .3, shape=lambda A, H: 1 + .16 * no(np.stack([np.cos(A), H * 3, np.sin(A)], -1), .7) + .05 * no(np.stack([np.cos(A) + 4, H * 4, np.sin(A)], -1), .22))
    field.keep(b, b)
    b.lathe([(.203, .112), (.001, .112)], 26, m, cloth.has('water'), 0, .3)
    all_.take(b)


# ------------------------------------------------------------ what people left here
def tools(b):
    # by the front post between cart and right bay
    q = v3(X[2], 0, Z)
    field.fork(b, q + v3(.50, .0, .12), q + v3(.215, 1.62, .02), 5, face=(1, .2, .3))
    field.rake(b, q + v3(.34, .0, -.72), q + v3(.20, 1.80, -.12), 6, face=(.95, .1, -.3))
    p = q + v3(.0, 1.90, .150)
    field.peg(b, p, (0, 0, 1), .13, .014, 4)
    cloth.hood(b, p + v3(0, .028, .085), 'indigo', 0., 1., 3, trim='leather', lining='indigo')
    # the scythe on the last post, its horn with the whetstone beside it
    q = v3(X[3], 0, Z)
    a = q + v3(.0, 1.98, .150)
    field.peg(b, a, (0, 0, 1), .15, .015, 5)
    field.scythe(b, a + v3(.02, .40, .070), a + v3(-.02, -1.16, .085), 7, face=(0, 0, 1))
    m = q + v3(-.155, 1.30, .02)
    field.peg(b, m, (-1, 0, 0), .10, .012, 6)
    field.horn(b, m + v3(-.055, -.02, 0), 2, (-1, 0, 0))
    # a rope over a peg on the cart's side of the left post, the horse's collar and bridle on the one behind it
    q = v3(X[1], 0, Z)
    m = q + v3(.150, 1.72, 0)
    field.peg(b, m, (1, 0, 0), .15, .015, 6)
    field.hank(b, m + v3(.075, .035, 0), .48, 5, .011, 3, (1, 0, 0))
    q = v3(X[1], 0, -Z)
    m = q + v3(.150, 1.78, .0)
    field.peg(b, m, (1, 0, 0), .24, .018, 7)
    field.collar(b, m + v3(.12, -.02, 0), 4, (1, 0, 0))
    q = v3(X[2], 0, -Z)
    m = q + v3(-.150, 1.80, 0)
    field.peg(b, m, (-1, 0, 0), .14, .014, 8)
    field.bridle(b, m + v3(-.075, .0, 0), 3, (-1, 0, 0))
    field.ladder(b, (-3.35, 0, 3.42), (-3.35, 3.05, 2.80), 12, .44, 9, (0, 0, 1))
    field.hay_knife(b, (-4.72, 1.62, 1.18), .4, 1)


def meal(b):
    """somebody was called away: a stool, bread under a cloth, a jug"""
    m = v3(4.55, 0, -.40)
    furniture.stool(b, m, .5, .42, .36, 5, kind='round', stop=False)
    crocks.pitcher(b, m + v3(.31, 0, .16), .085, .25, 2.4, seed=4)
    loaf(b, m + v3(.015, .423, .01), .7)
    crocks.cup(b, m + v3(-.105, .422, .085), .034, .07, seed=2)


def loaf(b, at, turn):
    """baked today, scored three times side by side, one end torn off"""
    q, no = Bag(31), Noise(31, 16)
    t = np.linspace(-1, 1, 19)
    a = np.linspace(0, TAU, 25)
    L, W, H = .125, .066, .072
    rows = []
    for s in t:
        f = max(1 - abs(s) ** 2.6, .02) ** .5
        c = np.stack([0 * a + s * L, np.maximum(np.sin(a) * H * f, -.018) + .018, np.cos(a) * W * f], 1)
        cut_ = sum(math.exp(-((s - k) / .055) ** 2) for k in (-.42, 0., .42))
        c[:, 1] -= .010 * cut_ * step(.55, .95, np.sin(a)) * f
        rows.append(c * [1, 1 + .06 * no(v3(s * 2, 0, 3)), 1 + .06 * no(v3(s * 2, 5, 3))])
    P = np.array(rows)
    q.grid(P, np.stack(np.meshgrid(a / TAU * .5, t * L * 2), -1), ('leather', 'flour'), q.group(), flip=True)
    q.soil(lambda p, f, k: (np.max([.75 * np.exp(-((p[:, 0] / L - s) / .06) ** 2) * step(.6, .95, f[:, 1]) for s in (-.42, 0., .42)], 0) + .30 * no(p, .02) * step(.2, .8, f[:, 1]), None), 'flour')
    b.take(q, place(at, turn))


def stores(b):
    q = Bag(71)
    crocks.sack(q, (4.45, 0, 3.15), .26, .58, 'lentils', 4, (.03, .02), .06, n=30)
    crocks.shut_sack(q, (4.99, 0, 3.30), .24, .66, 3, (-.10, .05), 30)
    field.keep(q, q)
    b.take(q)
    g = np.random.default_rng(3)
    for k in range(150):                                            # it has run out, and the hens know
        a, r = g.normal() * .75 + 1.9, .27 + .44 * g.random() ** 1.3
        s = g.uniform(.0045, .0070)
        b.lathe([(.0002, -s * .5), (s, 0), (.0002, s * .55)], 6, (4.45 + math.cos(a) * r, s * .5 + .003, 3.15 + math.sin(a) * r), 'lentils', .1, axis=unit(v3(g.normal() * .4, 1, g.normal() * .4)))
    cloth.bucket(b, (2.62, 0, 2.55), .155, .29, 'grey', .8, 3, full='water', handle='down')
    m = v3(3.10, 0, 3.32)
    crocks.basket(b, m, .24, .19, handle=.24, turn=.5, floor=.05)
    field.hay(b, m + UP * .075, .20, .20, .055, 9, 70, dent=(0, 0, .12, .03))
    for j, (x, z) in enumerate(((-.05, .02), (.055, -.04), (.02, .075), (-.02, -.08), (.105, .035), (-.10, -.04))):      # collected this morning
        egg(b, m + v3(x, .108 + .006 * (j % 2), z), 'horn' if j % 2 else 'end', j * 1.3, .1 * (j % 3))


def swallows(b):
    """have built on a tie. One sees only their tails"""
    no = Noise(81, 16)
    for z, sg, n in ((-1.1, 1, 2), (.9, -1, 1)):
        m = v3(X[2] - .155, TIE + .02, z)
        b.lathe([(.001, -.150), (.045, -.142), (.082, -.105), (.104, -.050), (.112, .005), (.108, .022), (.096, .020), (.088, -.010), (.05, -.04), (.001, -.045)], 20, m, ('mud', 'straw'), .0, z,
                shape=lambda A, H: 1 + .22 * no(np.stack([np.cos(A) * 2, H * 14, np.sin(A) * 2], -1), .5))
        for k in range(14):                                         # they build with stalks in the mud
            a = k / 14 * TAU
            o = v3(math.cos(a), 0, math.sin(a))
            field.stalk(b, m + o * .10 + UP * (.01 - .10 * ((k * 5) % 7) / 7), o * .4 + v3(-o[2], -.6, o[0]), .07, .0020, .3, 'straw', False, o)
        for j in range(n):
            o = unit(v3(-.8, .42, (j - (n - 1) / 2) * 1.1))
            s = unit(np.cross(o, UP))
            q = m + UP * .02 + o * .02
            b.tube([q - o * .05, q, q + o * .055, q + o * .10], [.022, .026, .020, .010], 12, 'coal')
            for e in (-1, 1):                                       # two long feathers, forked
                b.tube([q + o * .05, q + o * .13 + s * .018 * e, q + o * .22 + s * .048 * e], [.012, .0095, .0015], 8, 'coal', flat=.3, up=np.cross(o, s))


# ------------------------------------------------------------ loose stalks
def shed(b, g, tris, many, long=(.10, .30), out=.35):
    """stalks that lie on a skin of hay and stick out of it: tris (n,3,3) of that skin"""
    e = np.cross(tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0])
    a = np.linalg.norm(e, axis=1)
    n = e / np.maximum(a, 1e-9)[:, None]
    ok = (n[:, 1] > -.35) & (tris[:, :, 1].mean(1) > .02)
    for i in g.choice(len(tris), many, p=a * ok / (a * ok).sum()):
        r = np.sort(g.random(2))
        q = tris[i][0] * r[0] + tris[i][1] * (r[1] - r[0]) + tris[i][2] * (1 - r[1])
        t = g.normal(size=3)
        down = -UP * (1.1 if n[i][1] < .5 else 0)                    # on a wall of hay they hang
        o = unit(t - (t @ n[i]) * n[i] + down)
        free = g.random()
        if free < out:
            o = unit(o + n[i] * g.uniform(.25, .9))
        field.stalk(b, q + n[i] * .006, o, g.uniform(*long), g.uniform(.0022, .0040), g.normal() * .5, 'straw', g.random() < .03, n[i])


def lantern(b):
    """over the way in, a good way from the hay. By day its flame is not there, see near.gdshader"""
    m = v3(*hay.LANTERN)
    field.rope(b, [m + UP * .10, m - UP * .16, m - UP * .34], .008, 3, 1, (False, True))
    lights.hang(b, m - UP * .34, 'cage', 1.15, 4, 1.)


def loose(b, big, low, load, much=1.):
    g = np.random.default_rng(21)
    shed(b, g, big, int(2300 * much)), shed(b, g, low, int(1100 * much)), shed(b, g, load, int(1400 * much), (.12, .36), .45)
    m = low.mean(1) - [hay.BED[0], 0, hay.BED[1] - .15]                # where the sleeper's hill goes over into the rest
    ring = low[np.abs(np.hypot(m[:, 0], m[:, 2] * .72) - .72) < .20]
    shed(b, g, ring, int(420 * much), (.12, .30), .6)
    F = hay.on_floor
    at, take = 0, int(1500 * much)
    while at < take:                                                # on the floor, thick where it fell from the cart and from the steps
        x, z = g.uniform(-7, 7), g.uniform(-4.9, 5.0)
        y, k = F(x, z)
        if k > .30 + .55 * g.random():
            t = g.random() * TAU
            field.stalk(b, (x, y + .006 + .01 * g.random(), z), (math.cos(t), .03, math.sin(t)), g.uniform(.08, .26), g.uniform(.0020, .0036), g.normal() * .4, 'straw', g.random() < .05, UP)
            at += 1
    for x, z, w in ((X[1], 1.9, .55), (X[1], -.6, .45), (X[2], -2.4, .55)):      # on the ties, where the fork threw it
        for j in range(int(150 * much)):
            o = v3(x + g.uniform(-.13, .13), TIE + .145, z + g.uniform(-w, w))
            s = np.sign(o[0] - x)
            field.stalk(b, o, v3(s * g.uniform(.1, 1.), g.uniform(-.1, .3), g.normal() * .7), g.uniform(.14, .36), .003, g.normal() * .5, 'straw', False, UP)
            if j % 3 == 0:
                field.stalk(b, o + v3(s * .13 - (o[0] - x), .0, 0), v3(s * .25, -1, g.normal() * .3), g.uniform(.12, .38), .003, g.normal() * .4, 'straw', False, (s, 0, 0))


# ------------------------------------------------------------ out
def skin(b, over, lamps, off, rays, goal, plain=False):
    p, u, t, bl, s = b.all()
    p, u, bl, t, s = fine(p, u, bl, t, s, .60)
    f = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    # who is smooth with whom shares a way out
    k = np.concatenate([np.round(p.reshape(-1, 3) * 1000).astype(np.int64), np.repeat(s, 3)[:, None]], 1)
    back = np.unique(k, axis=0, return_inverse=True)[1].reshape(-1)
    sm = np.zeros((back.max() + 1, 3))
    np.add.at(sm, back, np.repeat(f, 3, 0))
    flat = np.repeat(unit(f), 3, 0)
    n = np.where((np.repeat(s, 3) > 0)[:, None], unit(sm)[back], flat)
    n = np.where((np.sum(n * flat, 1) < .3)[:, None], flat, n)
    v = p.reshape(-1, 3)
    c = np.zeros((len(v), 4))
    c[:, 0] = np.clip(.30 + .70 * np.minimum(over.seen(v + [0, 0, 0], n, rays) * 1.12, 1), 0, 1)
    for q, f_ in lamps:
        d = q - v
        r2 = (d ** 2).sum(1)
        l = np.sqrt(r2)
        c[:, 1] += f_ * np.clip((n * d).sum(1) / np.maximum(l, .05) * .75 + .25, 0, 1) * step(1., .55, l / (7.5 * f_ ** .5)) / (1 + r2 / 1.6)
    c[:, 2:] = bl.reshape(-1, 2)
    tile = np.repeat(t[:, 0] + 64 * t[:, 1] + 4096 * t[:, 2], 3)
    U = u.reshape(-1, 2) / METRES
    k = np.concatenate([np.round(v * 2000), np.round(U * 512), tile[:, None], np.round(c * 40), np.round(n * 12)], 1).astype(np.int64)
    _, first, one = np.unique(k, axis=0, return_index=True, return_inverse=True)
    v, U, c, tile, n, tri = v[first], U[first], np.clip(c[first], 0, 1), tile[first].astype(float), n[first], one.reshape(-1, 3)
    kinds = np.isin(t[:, 0], [NAMES.index(q) for q in ('wool', 'rope')]) | np.isin(s, list(getattr(b, 'fine', ())))
    a = np.concatenate([c * [.35, .25, .30, .30], n * .03], 1)
    w = np.stack([tile, 0 * tile], 1)
    if plain:                                                          # what plainly() made is plain enough, only cloth, sacks and pots give way
        done = np.isin(s, list(b.fine))
        parts = [tri[done], make.rougher(v, U, c, w, tri[~done], goal - done.sum())[0]]
    else:                                                              # gently first: in one go it would eat shafts and rungs. What is round keeps its curves
        parts = [np.asarray(thin.thinner(v, U * .1, a, tri[kinds], off * .45, crumbs=False)).reshape(-1, 3), np.asarray(thin.fairly(v, U * .5, a, tri[~kinds], off)).reshape(-1, 3)]
        few = [len(q) for q in parts]
        parts[1] = make.rougher(v, U, c, w, parts[1], goal - few[0])[0]
        print('round: %d, the rest: %d, then %d' % (*few, len(parts[1])))
    tri, v, U, c, n, tile = thin.used(np.concatenate(parts), v, U, c, n, tile)
    return v, n, U, tri, c, np.stack([tile, 0 * tile], 1)


def stalks(b, over, rays):
    p, u, t, bl, s = b.fluff().all()
    m = np.repeat(p.mean(1), 3, 0)
    v = p.reshape(-1, 3)
    c = np.zeros((len(v), 4))
    see = over.seen(v + [0, .03, 0], [0, 1., 0], rays)
    c[:, 0] = np.clip(np.repeat(bl[..., 0], 1, 1).reshape(-1) * 2 * (.40 + .60 * np.minimum(see * 1.12, 1)) * .92, 0, 1)
    U = u.reshape(-1, 2) / METRES
    k = np.concatenate([np.round(v * 2000), np.round(U * 512), np.round(c * 60)], 1).astype(np.int64)
    _, first, one = np.unique(k, axis=0, return_index=True, return_inverse=True)
    w = np.tile(np.array(shapes.wears('hay'), float), (len(first), 1))
    return v[first], np.zeros((len(first), 3)) + [0, 1, 0], U[first], one.reshape(-1, 3), c[first], w


def all_of_it():
    b = Bag(5)
    cart(b), nests(b), roost(b), water(b, (3.05, 0, 1.75)), tools(b), meal(b), stores(b), swallows(b), lantern(b)
    return b


def plainly():
    """the same things made with few corners from the start, for weak phones and for whoever stands in the lane. Thinning the good ones ate the shafts and the stool's legs. -> Bag, whose round() parts are done and stay as they are"""
    def bar(b, path, wide, thick, up=UP, tile='wood', **k):
        P = np.asarray(path, float)
        d = unit(np.gradient(P, axis=0)) if len(P) > 2 else np.repeat(unit(P[1:] - P[:1]), len(P), 0)
        y = unit(np.asarray(up, float) - d * np.sum(np.asarray(up, float) * d, 1)[:, None])
        x = np.cross(d, y)
        w, t = (np.interp(np.linspace(0, 1, len(P)), np.linspace(0, 1, np.size(v)), np.ravel(v))[:, None] / 2 for v in (wide, thick))
        C = np.stack([P + x * w * a + y * t * c for a, c in ((-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1))], 1)
        run, L = np.array([0, 2 * w[0, 0], 2 * t[0, 0], 2 * w[0, 0], 2 * t[0, 0]]).cumsum(), np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
        for i in range(4):
            g = b.group()
            b.round([g])
            b.grid(C[:, i:i + 2], np.stack(np.meshgrid(run[i:i + 2], L), -1) + b.r.random(2), tile, g, flip=True)
        g = b.group()
        b.round([g])
        for e, j in ((0, [[0, 1, 2], [0, 2, 3]]), (-1, [[2, 1, 0], [3, 2, 0]])):
            b.tris(C[e][np.array(j)], np.array([[0, 0], [w[0, 0], 0], [w[0, 0], t[0, 0]], [0, t[0, 0]]])[np.array(j)] * 2, 'end', g)
    def pole(b, pts, rad, n=12, tile='grey', seg=6, wob=.03, butt=(True, True), flat=1., up=None):
        P = np.asarray(pts, float)
        q = Bag(3)
        q.tube(P, np.broadcast_to(np.asarray(rad, float), (len(P),)), 6 if np.max(rad) > .012 else 4, tile, wob=0)
        keep(b, q)
        b.take(q)
    def round_(self, prof, n, *a, **k):
        return lathe(self, prof, max(8, min(n, 12)) if len(prof) > 2 else max(6, n // 3), *a, **k)
    def wheel(b, at, r=.55, axis=(1, 0, 0), spokes=11, seed=0, turn=0., axle=True, wide=.062, dish=.035, tyre=True):
        q = Bag(seed + 111)
        n = .105 * (r / .55) ** .5
        lathe(q, [(.001, -.15), (n * .8, -.148), (n * 1.1, -.02), (n * .7, .105), (n * .42, .15), (n * .4, .21), (.001, .214)], 9, (0, 0, 0), 'wood', 0)
        for i in range(spokes):
            t = TAU * i / spokes + turn
            d = v3(math.cos(t), 0, math.sin(t))
            bar(q, [d * n * .9, d * (r - .07) + UP * dish * .8], .030, .036, UP, 'grey' if i % 4 else 'wood')
        t = np.linspace(0, TAU, 23)
        w = wide / 2
        c = [(r - .085, -w), (r, -w), (r, w), (r - .085, w), (r - .085, -w)]
        for i, tile in enumerate(('wood', 'iron', 'wood', 'wood')):
            g = q.group()
            q.grid(np.stack([np.stack([np.array([c[i][0], c[i + 1][0]]) * math.cos(s), np.array([c[i][1], c[i + 1][1]]) + dish * .8, np.array([c[i][0], c[i + 1][0]]) * math.sin(s)], 1) for s in t]), np.stack(np.meshgrid([0, .08], t * r), -1), tile, g)
        y = unit(np.asarray(axis, float))
        x = unit(np.cross(y, UP))
        m = np.eye(4)
        m[:3, :3], m[:3, 3] = np.stack([x, y, np.cross(x, y)], 1), np.asarray(at, float)
        keep(q, q)
        b.take(q, m)
        return m
    none = lambda *a, **k: None
    lathe, keep = Bag.lathe, field.keep
    was = [(field, 'keep', none), (furniture, 'beam', bar), (field, 'stick', pole), (field, 'wheel', wheel), (field, 'bridle', none), (field, 'hay_knife', none), (field, 'nail', none), (field, 'wedge', none), (Bag, 'lathe', round_)]
    old = [getattr(m, k) for m, k, _ in was]
    more = globals()['swallows'], list(field.ROPE)
    try:
        for m, k, f in was:
            setattr(m, k, f)
        globals()['swallows'], field.ROPE[:] = none, (4, .8)
        return all_of_it()
    finally:
        for (m, k, _), f in zip(was, old):
            setattr(m, k, f)
        globals()['swallows'], field.ROPE[:] = more


if __name__ == '__main__':
    quick = '--quick' in sys.argv
    out = next((a for a in sys.argv[1:] if a.endswith('.glb')), OUT)
    sky.at.height = lambda q, feet=True: np.zeros(len(np.atleast_2d(q)))
    p = hay.barn()
    field.ROPE[:] = 6, 4.
    b = all_of_it()
    T = lambda k: np.concatenate(k).reshape(-1, 3, 3)
    ground = np.array([[[-20, -.2, -20], [-20, -.2, 20], [20, -.2, 20]], [[-20, -.2, -20], [20, -.2, 20], [20, -.2, -20]]], float)
    tris = np.concatenate([np.concatenate(s.v).reshape(-1, 3, 3) for k, s in p.of.items() if k[0] not in '@~' and s.v] + [ground] + b.p)
    over = sky.Sky(tris.reshape(-1, 3))
    rays = 12 if quick else 48
    g = Glb(2048)
    mat = g.material('Near')
    for name in ('Near', 'Mid'):
        v, n, u, t, c, w = skin(b, over, p.lamps, .004, rays, 84000) if name == 'Near' else skin(plainly(), over, p.lamps, 0, rays, 21000, True)
        q, *a = thin.used(t, v, n, u, c, w)
        g.add(name, a[0], a[1], a[2], q, mat, colours=a[3], uv2=a[4])
        print('%-10s %6d triangles %6d corners' % (name, len(q), len(a[0])))
    own = b.loose
    for name, much in (('Loose', .62), ('Loose_Weak', .09)):
        b.loose = Bag(8)
        if name == 'Loose':
            b.loose.take(own)
        loose(b, *hay.skins(p), much)
        v, n, u, t, c, w = stalks(b, over, rays // 2)
        g.add(name, v, n, u, t, mat, colours=c, uv2=w)
        print('%-10s %6d triangles %6d corners' % (name, len(t), len(v)))
    g.save(out)
