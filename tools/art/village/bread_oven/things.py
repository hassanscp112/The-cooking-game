"""Bread that has just come out of the oven, and what a baker needs: a table, tools in a tub, the oven's door, wood, flour, a trough of dough, a bench. One day of work, left lying where the
hand let go of it. Everything stands, lies or leans on something. Nothing here may draw a cross: three cuts side by side in a loaf, never two across, no batten on the door."""
import numpy as np

from carve import V, Noise, Scan, Thing, bent, box, egg, grey, mix, rod, smax, smin, step, unit, upright

N, M = Noise(61), Noise(83)
noise = lambda p, k, o=3: (N.fbm(p, k, o) - .5) * 2


# ------------------------------------------------------------ bread, in its own frame: it lies on y = 0, its long side along x
def slashes(p, at, lean, long, wide=.016, deep=.012, top=.12):
    """cuts side by side: how deep the skin has opened"""
    d = np.full(p.shape[:-1], 9.)
    for k in at:
        x = p[..., 0] - k - lean * p[..., 2]
        d = np.minimum(d, np.maximum(np.abs(x + .010 * np.sin(p[..., 2] * 30)) - wide * np.clip(1 - (p[..., 2] / long) ** 2, 0, 1), np.abs(p[..., 2]) - long))
    return d


def loaf(p):
    e = ((np.abs(p[..., 0]) / .21) ** 2.3 + (np.abs(p[..., 2]) / .094) ** 2.2 + (np.abs(p[..., 1] - .040) / np.where(p[..., 1] > .04, .098, .075)) ** 2.2) ** (1 / 2.25)
    d = (e - 1) * .088 - .006 * noise(p, 12.) - .002 * noise(p, 60., 2)
    c = slashes(p, (-.105, -.005, .095), .75, .070)
    d = d + .016 * step(.012, -.010, c) - .008 * np.exp(-((c - .012) / .010) ** 2)      # the crust stands up beside each cut
    return np.maximum(d, -p[..., 1])


def loaf_cut(p):
    return step(.006, -.006, slashes(p, (-.105, -.005, .095), .75, .070)) * (p[..., 1] > .07)


def round_(p):
    r = np.hypot(p[..., 0], p[..., 2])
    e = ((r / .150) ** 2.3 + (np.abs(p[..., 1] - .045) / np.where(p[..., 1] > .045, .092, .075)) ** 2.2) ** (1 / 2.25)
    d = (e - 1) * .09 - .007 * noise(p + 3., 10.) - .002 * noise(p, 60., 2)
    c = moon(p)
    d = d + .016 * step(.011, -.009, c) - .010 * np.exp(-((c - .012) / .010) ** 2)
    return np.maximum(d, -p[..., 1])


def moon(p):
    """one long cut like the new moon"""
    r = np.hypot(p[..., 0] + .075, p[..., 2])
    return np.maximum(np.abs(r - .115) - .011, np.maximum(np.abs(p[..., 2]) - .092, -.02 - p[..., 0]))


def samoon(p):
    """the boat-shaped bread of Baghdad: pointed at both ends, open along its back"""
    x = np.abs(p[..., 0])
    half = .078 * np.clip(1 - (x / .168) ** 1.75, .0, 1) + .003
    e = np.sqrt((p[..., 2] / half) ** 2 + ((p[..., 1] - .018) / (np.where(p[..., 1] > .018, .046, .026) * (.35 + .65 * np.clip(1 - (x / .17) ** 2.4, 0, 1)))) ** 2)
    d = smax((e - 1) * .040, x - .164, .01) - .004 * noise(p, 14.)
    d = d + .010 * np.exp(-(p[..., 2] / .012) ** 2) * step(.115, .06, x) * (p[..., 1] > .03)
    return np.maximum(d, -p[..., 1])


def flat(p):
    """a flat bread, pressed down with the finger tips in rings"""
    r, a = np.hypot(p[..., 0], p[..., 2]), np.arctan2(p[..., 2], p[..., 0])
    edge = .165 + .008 * np.sin(3 * a + 1) + .004 * np.sin(5 * a)
    d = smax(np.abs(p[..., 1] - .016 - .012 * step(.10, .15, r)) - .013 - .007 * step(edge - .055, edge - .02, r), r - edge, .022)
    for q, n in ((.045, 5), (.092, 9)):
        b = np.round(a / (2 * np.pi) * n + q * 9) - q * 9
        c = np.stack([q * np.cos(b * 2 * np.pi / n), 0 * a, q * np.sin(b * 2 * np.pi / n)], -1)
        d = d + .009 * np.exp(-((p - c)[..., [0, 2]] ** 2).sum(-1) / .013 ** 2) * (p[..., 1] > .014)
    return np.maximum(d - .003 * noise(p, 20.), -p[..., 1])


def dough(p):
    """tomorrow's bread, risen: two soft halves that have grown into one"""
    x = np.abs(p[..., 0] - .01) - .19
    e = ((np.abs(x) / .215) ** 2.3 + (np.abs(p[..., 2]) / .165) ** 2.4 + (np.maximum(p[..., 1], 0) / .115) ** 2.2) ** (1 / 2.3)
    return np.maximum((e - 1) * .10 - .004 * noise(p, 7.), -.02 - p[..., 1])


# ------------------------------------------------------------ wood
def plank(p, half, r=.012, wavy=.004, seed=0.):
    return box(p, (0, 0, 0), half, r) - wavy * noise(p + seed, 6.) - .0015 * noise(p * V(1., 6., 6.) + seed, 14., 2)


def table(p):
    """a slab that was once a tree: its long edge is still the tree's. It stands on two stumps"""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    e = .30 + .030 * np.sin(x * 4.1 + 1) + .018 * np.sin(x * 9.3)
    top = smax(smax(np.abs(y - .765) - .040, np.abs(x) - .93 - .02 * np.sin(z * 9), .015), np.maximum(z - e - .25 * (y - .765), -.28 - z), .02) - .004 * noise(p * V(.4, 1, 1), 9.)
    legs = np.minimum(*(np.hypot(x - k + .03 * np.sin(y * 3), z + .01) - .165 - .035 * step(.25, 0, y) - .012 * np.sin(np.arctan2(z, x - k) * 5 + k * 9) for k in (-.58, .60)))
    return np.minimum(top, np.maximum(legs, np.maximum(y - .74, -.05 - y)))


def bench(p):
    """half a trunk on two stones' height of wood, polished by those who sit there"""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    r = np.hypot(y - .46, z / 1.25)
    d = smax(smax(r - .165 - .008 * np.sin(np.arctan2(y - .46, z) * 7), y - .455 + .012 * np.cos(x * 3), .02), np.abs(x) - .78 - .02 * np.sin(z * 14), .015) - .003 * noise(p * V(.4, 1, 1), 9.)
    legs = np.minimum(*(np.hypot((x - k) / .8, z) - .135 - .03 * step(.2, 0, y) for k in (-.50, .48)))
    return np.minimum(d, np.maximum(legs, np.maximum(y - .38, -.05 - y)))


def log(p):
    """a quarter of a trunk, split with the axe. Along z"""
    a = np.maximum(p[..., 0] * .80 + p[..., 1] * .60, 0) * 0
    d = smax(np.hypot(p[..., 0] + .045, p[..., 1] + .045) - .125, np.maximum(-p[..., 0] - .050, -p[..., 1] - .048), .010)
    return smax(d, np.abs(p[..., 2]) - .20, .008) - .004 * noise(p * V(1, 1, .3), 16.) + a


def branch(p):
    """a round one, too thin to split. Along z"""
    r = np.hypot(p[..., 0] - .012 * np.sin(p[..., 2] * 7), p[..., 1])
    return smax(r - .050 - .004 * np.sin(np.arctan2(p[..., 1], p[..., 0]) * 5), np.abs(p[..., 2]) - .21, .008) - .003 * noise(p, 14.)


def tub(p):
    """half a barrel that stands before the wall and holds the tools"""
    r, a, y = np.hypot(p[..., 0], p[..., 2]), np.arctan2(p[..., 2], p[..., 0]), p[..., 1]
    k = np.abs((a / (2 * np.pi) * 13) % 1 - .5)
    R = .195 + .05 * y
    d = np.abs(r - R) - .017 + .005 * step(.46, .5, k)
    d = smax(d, y - .46 - .012 * np.sin(np.floor(a / (2 * np.pi) * 13) * 4.), .008)
    d = np.minimum(d, np.maximum(r - R, y - .30))                    # sand in it: so the handles stand
    for h in (.10, .36):
        d = np.minimum(d, np.maximum(np.abs(r - .195 - .05 * h - .017) - .006, np.abs(y - h) - .022))
    return np.maximum(d, -.02 - y)


def peel(p):
    """the long shovel for bread. It stands on its handle, its blade up; a place where the hand goes"""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    h = np.hypot(x - .006 * np.sin(y * 3), z) - .019 - .003 * np.sin(y * 9) * .3
    h = np.maximum(h, np.maximum(-y, y - 1.72))
    e = (np.abs(x / .165) ** 2.8 + np.abs((y - 1.92) / .245) ** 2.8) ** (1 / 2.8)
    b = smax((e - 1) * .16, np.abs(z) - .012 + .006 * step(1.80, 2.15, y), .008)
    neck = rod(p, (0, 1.58, 0), (0, 1.76, 0), .022, .034)
    neck = np.maximum(neck, np.abs(z) - .020)
    return smin(smin(h, b, .02), neck, .02)


def poker(p):
    """an iron rod with a hook to draw the embers, and a wooden grip below"""
    pts = [V(0, 0, 0), V(.004, 1.0, 0), V(0, 1.55, 0), V(.015, 1.66, 0), V(.07, 1.71, 0), V(.115, 1.66, 0)]
    d = bent(p, pts, [.014, .014, .014, .015, .014, .010], .012)
    return np.minimum(d, np.maximum(np.hypot(p[..., 0], p[..., 2]) - .024, np.abs(p[..., 1] - .32) - .32))


def swab(p):
    """a stick with a wet rag: with it one wipes the ash off the oven's floor"""
    d = np.maximum(np.hypot(p[..., 0], p[..., 2]) - .017, np.maximum(-p[..., 1], p[..., 1] - 1.45))
    a, y = np.arctan2(p[..., 2], p[..., 0]), p[..., 1]
    r = .030 + .045 * step(1.50, 1.36, y) * step(1.02, 1.14, y) + .014 * np.sin(a * 5 + y * 9) * step(1.45, 1.2, y)
    return smin(d, smax(np.hypot(p[..., 0], p[..., 2]) - r, np.maximum(y - 1.55, 1.04 + .03 * np.sin(a * 4) - y), .02), .01)


def door(p):
    """one thick board of oak, cut to the shape of the mouth, a bent branch as its handle. Black where it looked into the fire"""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    e = np.where(y > .15, np.hypot(x, y - .15) - .45, np.abs(x) - .45)
    d = smax(smax(e, np.abs(z) - .030, .012), -y, .012) - .004 * noise(p * V(1, .3, 1), 9.)
    return np.minimum(d, bent(p, [V(-.15, .30, .02), V(-.13, .33, .085), V(.0, .35, .11), V(.14, .335, .085), V(.16, .30, .02)], [.022, .020, .019, .020, .024]))


# ------------------------------------------------------------ the rest
def sack(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    a = np.arctan2(z, x)
    r = np.hypot(x - .05 * step(.3, .62, y), z * 1.12)
    R = np.interp(y, [-.02, 0, .08, .22, .36, .44, .475, .52, .57], [.15, .185, .225, .235, .19, .10, .062, .095, .115])
    fold = .012 * np.sin(a * 6 + 2 * np.sin(y * 7)) * step(.22, .46, y) + .010 * np.sin(a * 3 + y * 8)
    d = (r - R - fold) * .8
    d = smax(d, y - .565 - .015 * np.sin(a * 3), .012)
    return np.maximum(d, -y) - .004 * noise(p, 11.)


def basket(p):
    r, a, y = np.hypot(p[..., 0], p[..., 2] * 1.15), np.arctan2(p[..., 2], p[..., 0]), p[..., 1]
    R = .23 + .22 * y - .15 * y * y
    row = np.sin(y * 2 * np.pi / .042 + np.pi * (np.floor(a / (2 * np.pi) * 22) % 2))      # woven: over one rod and under the next
    w = np.abs(r - R) - .013 - .006 * row * np.abs(np.cos(a * 11)) ** .5
    w = np.maximum(w, np.maximum(y - .27, -y))
    rim = np.hypot(r - R, y - .275) - .021 - .004 * np.sin(a * 24)
    return np.minimum(np.minimum(w, rim), np.maximum(r - R, y - .10))


def trough(p):
    """hollowed out of one piece, for the dough. Two ears to carry it"""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    out = smax(box(p, (0, .11, 0), (.52, .11, .22 - .0), .05) + .30 * np.maximum(.10 - y, 0) * .5, np.abs(z) - .15 - .32 * y, .02)
    ear = box(p, (0, .165, 0), (.60, .022, .07), .015)
    inn = np.maximum(np.maximum(np.abs(x) - .46, np.abs(z) - .10 - .36 * y), .04 - y)
    return smax(smin(out, ear, .02), -inn, .012) - .003 * noise(p * V(.4, 1, 1), 9.)


def linen(p, half=(.46, .20), drop=.17, high=.812, at=.30):
    """a cloth on the table under the bread. In front it hangs down over the edge"""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    w = .006 * np.sin(x * 21 + 2 * np.sin(z * 9)) + .004 * np.sin(z * 31 + x * 5)
    X = x + .30
    at = .335 + .030 * np.sin(X * 4.1 + 1) + .018 * np.sin(X * 9.3) - .02                # it lies against the edge of the table
    top = smax(smax(np.abs(y - high - .5 * w) - .0075, np.abs(x) - half[0] - .012 * np.sin(z * 13), .004), np.maximum(z - at - .02, -half[1] - z + .015 * np.sin(x * 11)), .004)
    k = high - drop - .02 * np.sin(x * 5 + 1)
    hang = smax(np.maximum(np.abs(z - at - .018 - .020 * np.sin(x * 23) * np.clip((high - y) / .12, 0, 1)) - .0075, np.abs(x) - half[0] - .01 * np.sin(y * 19)), np.maximum(y - high, k - y), .004)
    return smin(top, hang, .012)


def fleece(p):
    """a sheep's coat on the warm seat, its long side along x"""
    x, z = p[..., 0], p[..., 2]
    e = (np.abs(x / .42) ** 2.6 + np.abs(z / (.215 + .035 * np.cos(x * 9))) ** 2.6) ** (1 / 2.6)
    curl = .5 + .5 * np.sin(x * 58 + 5 * N(p, 9.)) * np.sin(z * 58 + 5 * M(p, 9.))
    y = p[..., 1] + .10 * step(.17, .27, z) * (z - .17) * 9 * 0
    return np.maximum(smax(np.abs(y) - .030 - .014 * curl, (e - 1) * .2, .03), -.012 - y)


def bucket(p):
    r, a, y = np.hypot(p[..., 0], p[..., 2]), np.arctan2(p[..., 2], p[..., 0]), p[..., 1]
    R = .125 + .11 * y
    k = np.abs((a / (2 * np.pi) * 11) % 1 - .5)
    d = np.maximum(np.abs(r - R) - .012 + .004 * step(.46, .5, k), np.maximum(y - .27, -y))
    d = np.minimum(d, np.maximum(r - R, y - .22))
    for h in (.06, .21):
        d = np.minimum(d, np.maximum(np.abs(r - .125 - .11 * h - .012) - .005, np.abs(y - h) - .014))
    b = np.stack([p[..., 0], y - .262, p[..., 2]], -1)                 # its handle has fallen to one side
    e = np.hypot(np.hypot(b[..., 0], b[..., 2] / .98) - .160, b[..., 1] + .10 * np.maximum(b[..., 2], 0)) - .007
    return np.minimum(d, np.maximum(e, -b[..., 2] - .01))


def sheaf(p):
    """ears of wheat bound together, hung up with their heads down: whoever sees it from the road knows what is made here"""
    y, a = -p[..., 1], np.arctan2(p[..., 2], p[..., 0])
    r = np.hypot(p[..., 0], p[..., 2])
    R = np.interp(y, [0, .04, .20, .26, .32, .55, .72, .80], [.035, .075, .038, .030, .042, .115, .125, .05])
    f = .010 * np.sin(a * 13 + y * 6) + .008 * np.sin(a * 7 - y * 15) * step(.4, .5, y) + .010 * np.sin(y * 75 + 9 * np.sin(a * 6)) * step(.46, .54, y)
    d = smax((r - R - f) * .7, np.maximum(-y, y - .80 - .03 * np.sin(a * 6)), .01)
    return smin(d, np.maximum(np.abs(r - .034) - .010, np.abs(y - .25) - .020), .004)


def embers(p):
    """what the fire has left: a heap of glowing pieces at the back on the left"""
    q = p * V(1, 1.7, 1)
    lump = .032 * noise(p, 10., 2) + .020 * noise(p, 24., 2)
    r = np.hypot(p[..., 0] / .50, p[..., 2] / .40)
    return np.maximum((q[..., 1] - .15 * np.clip(1 - r ** 2, -1, 1)) * .55 - lump, -.03 - p[..., 1])


# ------------------------------------------------------------ their colours
def make(src):
    S = lambda n, *a, **k: Scan(src + '/' + n, *a, size=512, **k)
    crust, flour_ = S('food_bread-crust', .55, 1., (1., 1., 1.), crop=(.32, .36, .62, .66)), S('food_flour-close', .8, .86, (1.02, .98, .90))
    oak, old, pale, bark, end = S('wood_beam-rough', .85, .84, (1.10, .94, .76)), S('wood_oiled-worn-table', .55, 1.25, (1.05, .98, .88)), S('wood_grey-raw', .5, .95, (1.12, .98, .80)), S('bark_dark-rough', .6, .80, (1.05, .96, .86)), S('wood_end-grain-cracked', .62, .72, (1.05, .94, .78), crop=(.15, .15, .85, .85))
    iron, cloth, jute, wick, wool, straw = S('iron_worn-dark', .3, .50, (1.05, .98, .90)), S('cloth_canopy-coarse', .7, .56, (1.04, .96, .82)), S('cloth_burlap-dense', .7, .56, (1., .95, .84)), S('wicker_dark', .75, 1.5, (1.12, .98, .76)), S('fur_curly', .5, .50, (1.02, .97, .87)), S('reed_thatch', .5, 1.12, (1.12, 1.0, .74))
    coal = S('ground_burned', .3, .55, (1., .96, .92))
    lit = lambda c, a, low=.36: c * (low + (1 - low) * a)[..., None]
    G = V(.50, .325, .165), V(.235, .130, .068), V(.68, .52, .32)      # golden, dark, and pale where the crust has opened

    def bread(cut=None, dark=.5, flour=.0, dome_=.13):
        def go(p, n, a):
            s = grey(crust.on(p, n, .30))
            s = (s / s.mean() - 1)
            t = dark + .55 * noise(p, 7.) + .75 * s + .35 * step(.03, dome_, p[..., 1]) - .55 * step(.035, .0, p[..., 1])
            c = mix(G[0], G[1], np.clip(t, 0, 1))
            c = mix(c, G[2], step(.05, .012, p[..., 1]) * .35)
            if cut is not None:
                k = cut(p)
                c = mix(c, G[2] * (1 + .22 * s + .10 * noise(p, 30.))[..., None], k * .85)
            c = mix(c, V(.70, .64, .54), .75 * flour * step(.42, .80, N.fbm(p, 26., 3) * .6 + N.fbm(p, 9., 2) * .4) * step(.2, .9, n[..., 1]) * (1 - (cut(p) if cut is not None else 0)))
            c = np.where((n[..., 1] < -.6)[..., None], G[1] * .8, c)
            return lit(c * (1 + .16 * s)[..., None], a, .45)
        return go

    def wood(scan, axis, scale=1., dirt=.0, ends=None, f=1.):
        """the grain runs along the axis"""
        o = [i for i in range(3) if i != axis]
        def go(p, n, a):
            b = np.abs(n[..., o[0]]) > np.abs(n[..., o[1]])
            u = np.where(b, p[..., o[1]], p[..., o[0]] + .37)
            c = scan.at(u / scale, p[..., axis] / scale * .8 + .5 * b)
            if ends is not None:
                e = ends.at(p[..., o[0]] / .30 + .5, p[..., o[1]] / .30 + .5)
                c = np.where((np.abs(n[..., axis]) > .75)[..., None], e, c)
            c = c * f * (1 + .10 * noise(p, 5.))[..., None]
            return lit(mix(c, c * V(.55, .50, .44), dirt * step(.12, .0, p[..., 1])), a)
        return go

    def iron_(p, n):
        return iron.on(p, n, .4)

    def table_(p, n, a):
        top = p[..., 1] > .722
        c = wood(old, 0, .9)(p, n, a) * V(.90, .98, .96)
        c = mix(c, flour_.on(p, n, .5), step(.48, .70, N.fbm(p, 5., 4)) * step(.8, .97, n[..., 1]) * .60 * top)
        an = np.arctan2(p[..., 2], np.abs(p[..., 0]) - .59)
        b = lit(bark.at(an / 6.28 * 2, p[..., 1] * 1.1), a)
        b = mix(b, b * V(.6, .55, .5), step(.2, 0, p[..., 1]))
        edge = top & (n[..., 2] > .55)
        return np.where((~top | edge)[..., None], b, c)

    def bench_(p, n, a):
        r = np.hypot(p[..., 1] - .46, p[..., 2])
        c = wood(oak, 0, .8, 0, end)(p, n, a) * V(1.12, 1.02, .92)
        b = lit(bark.on(p[..., [1, 0, 2]], n[..., [1, 0, 2]], .7), a)
        return np.where(((n[..., 1] < .5) & (np.abs(n[..., 0]) < .7) & (r > .1))[..., None], b, c)

    def log_(p, n, a):
        c = wood(pale, 2, .7, 0, end)(p, n, a) * V(1.06, .95, .82)
        an = np.arctan2(p[..., 1] + .045, p[..., 0] + .045)
        out = (np.hypot(p[..., 0] + .045, p[..., 1] + .045) > .112) & (np.abs(n[..., 2]) < .7)
        return np.where(out[..., None], lit(bark.at(an * .35, p[..., 2] * 1.2), a), c)

    def branch_(p, n, a):
        an = np.arctan2(p[..., 1], p[..., 0])
        return np.where((np.abs(n[..., 2]) > .7)[..., None], lit(end.at(p[..., 0] / .13 + .5, p[..., 1] / .13 + .5), a), lit(bark.at(an / 6.28, p[..., 2] * 1.4), a))

    def tub_(p, n, a, hoops=((.10, .022), (.36, .022)), inn=.30, y1=.05, r0=.195, fill=None):
        r, an, y = np.hypot(p[..., 0], p[..., 2]), np.arctan2(p[..., 2], p[..., 0]), p[..., 1]
        i = np.floor(an / (2 * np.pi) * 13)
        c = oak.at(an * .23 + i * .19, y * .8 + i * .31) * (.80 + .35 * np.abs(np.sin(i * 5.1)))[..., None]
        for h, w in hoops:
            c = np.where(((np.abs(y - h) < w) & (r > r0 + y1 * y + .012))[..., None], iron_(p, n), c)
        c = np.where(((n[..., 1] > .8) & (y < inn + .02) & (r < r0 + .01))[..., None], V(.42, .36, .27) * (1 + .3 * noise(p, 20.))[..., None] if fill is None else fill, c)
        return lit(c, a)

    def peel_(p, n, a):
        c = wood(pale, 1, .8)(p, n, a) * V(1.10, 1.0, .84)
        c = mix(c, c * V(.45, .38, .33), step(2.02, 2.17, p[..., 1] + .05 * noise(p, 14.)) * .8)          # its edge has been in the fire often
        return mix(c, V(.80, .76, .68), step(.50, .72, N.fbm(p, 9., 3)) * step(1.72, 1.80, p[..., 1]) * step(2.1, 1.98, p[..., 1]) * .5)

    def poker_(p, n, a):
        return np.where((p[..., 1] < .645)[..., None], wood(pale, 1, .5)(p, n, a), lit(iron_(p, n) * .8, a))

    def swab_(p, n, a):
        rag = (np.hypot(p[..., 0], p[..., 2]) > .022) & (p[..., 1] > 1.0)
        return np.where(rag[..., None], lit(mix(jute.on(p, n, .3) * .75, coal.on(p, n, .3), step(1.40, 1.05, p[..., 1]) * .7), a), wood(pale, 1, .5)(p, n, a))

    def door_(p, n, a):
        c = wood(oak, 1, .9)(p, n, a) * V(1.05, .98, .88)
        e = np.where(p[..., 1] > .15, .45 - np.hypot(p[..., 0], p[..., 1] - .15), .45 - np.abs(p[..., 0]))
        burnt = np.maximum(step(.055, .0, e + .03 * noise(p, 9.)), step(-.01, -.028, p[..., 2]))
        c = mix(c, coal.on(p, n, .5) * .5, burnt * .85)
        return np.where(((p[..., 2] > .042))[..., None], wood(pale, 0, .5)(p, n, a) * V(1.05, .95, .8), c)

    def sack_(p, n, a):
        c = jute.at(np.arctan2(p[..., 2], p[..., 0]) * .9, p[..., 1] * 3.4)
        c = mix(c, flour_.on(p, n, .4), step(.50, .70, N.fbm(p, 6., 4)) * .55 + step(.555, .57, p[..., 1]) * .3)
        c = np.where((np.abs(p[..., 1] - .475) < .012)[..., None], jute.on(p, n, .2) * V(.6, .5, .42), c)
        return lit(mix(c, c * .6, step(.08, 0, p[..., 1])), a, .30)

    def basket_(p, n, a):
        return lit(wick.at(np.arctan2(p[..., 2], p[..., 0]) * 1.2, p[..., 1] * 2.5), a, .22)

    def trough_(p, n, a):
        c = wood(old, 0, .8)(p, n, a) * V(.86, .96, .94)
        return mix(c, flour_.on(p, n, .5), step(.45, .66, N.fbm(p, 7., 4)) * step(.04, .16, p[..., 1]) * .45)

    def dough_(p, n, a):
        c = flour_.on(p, n, .5) * V(1.0, .93, .78)
        return c * .74 * (1 + .06 * noise(p, 6.))[..., None]

    def linen_(p, n, a):
        c = cloth.on(p, n, .45)
        edge = np.abs(np.abs(p[..., 0]) - .40)
        c = np.where((edge < .014)[..., None], c * V(.78, .34, .24), c)                                       # one woven stripe at each end
        c = np.where((np.abs(edge - .026) < .005)[..., None], c * V(.80, .40, .30), c)
        return lit(c, a, .55)

    fleece_ = lambda p, n, a: lit(wool.on(p, n, .35), a, .40)
    def bucket_(p, n, a):
        return tub_(p, n, a, ((.06, .014), (.21, .014)), .22, .11, .125, V(.10, .13, .14)) if True else None

    def sheaf_(p, n, a):
        y, an = -p[..., 1], np.arctan2(p[..., 2], p[..., 0])
        c = straw.at(an * .8, y * 2.) * mix(V(1., 1., 1.), V(1.10, .92, .62), step(.42, .56, y))
        return lit(np.where((np.abs(y - .25) < .021)[..., None], cloth.on(p, n, .2) * V(.72, .26, .18), c * 1.25), a, .62)

    def embers_(p, n, a):
        return lit(coal.on(p, n, .5), a, .2)

    T = Thing
    A = dict(reach=.03, fine=.0012)
    loaf_ = T('Loaf', loaf, (-.24, -.012, -.12), (.24, .16, .12), .0065, 176, bread(loaf_cut, .42, .55), reach=.02, fine=.0012)
    ball = T('Round', round_, (-.18, -.012, -.18), (.18, .16, .18), .0065, 150, bread(lambda p: step(.004, -.006, moon(p)) * (p[..., 1] > .06), .62, .75), reach=.02, fine=.0012)
    sam = T('Samoon', samoon, (-.18, -.012, -.10), (.18, .08, .10), .005, 76, bread(lambda p: np.exp(-(p[..., 2] / .013) ** 2) * step(.115, .06, np.abs(p[..., 0])) * (p[..., 1] > .03), .22, .0, .06), reach=.02, fine=.0012)
    fl = T('Flat', flat, (-.19, -.008, -.19), (.19, .06, .19), .0055, 90, bread(None, .30, .15, .05), reach=.02, fine=.0012)
    low = lambda m: m[:, 1] < .004
    for k in (loaf_, ball, sam, fl):
        k.t = k.t[~low(k.v[k.t].mean(1))]
        k.dots = 1.5
    under = lambda m: m[:, 1] < -.03
    tab = T('Table', table, (-1.0, -.08, -.36), (1.0, .84, .42), .014, 300, table_, cut=under)
    ben = T('Bench', bench, (-.85, -.08, -.26), (.85, .52, .26), .012, 190, bench_, cut=under)
    lg = T('Log', log, (-.10, -.10, -.23), (.12, .12, .23), .009, 24, log_, dots=1.2, reach=.03)
    br = T('Branch', branch, (-.08, -.08, -.23), (.08, .08, .23), .008, 32, branch_, dots=1.2, reach=.03)
    tb = T('Tub', tub, (-.28, -.04, -.28), (.28, .50, .28), .010, 260, tub_, cut=lambda m: m[:, 1] < -.01)
    pl = T('Peel', peel, (-.20, -.02, -.05), (.20, 2.20, .05), .008, 280, peel_, **A)
    pk = T('Poker', poker, (-.05, -.02, -.05), (.17, 1.77, .05), .0065, 110, poker_, key='b', **A)
    sw = T('Swab', swab, (-.11, -.02, -.11), (.11, 1.6, .11), .009, 130, swab_, **A)
    do = T('Door', door, (-.50, -.03, -.07), (.50, .64, .16), .010, 180, door_, dots=1.1, reach=.04)
    sk = T('Sack', sack, (-.28, -.02, -.28), (.28, .62, .28), .011, 200, sack_, reach=.05, cut=lambda m: m[:, 1] < .005)
    bk = T('Basket', basket, (-.33, -.02, -.33), (.33, .33, .33), .0085, 330, basket_, reach=.04, cut=lambda m: m[:, 1] < .005)
    tr = T('Trough', trough, (-.64, -.02, -.28), (.64, .25, .28), .010, 220, trough_, reach=.05)
    dg = T('Dough', dough, (-.44, -.03, -.20), (.44, .20, .20), .010, 130, dough_, reach=.05, key='b', cut=lambda m: m[:, 1] < -.01)
    li = T('Linen', linen, (-.50, .58, -.25), (.50, .85, .42), .0055, 330, linen_, reach=.03, key='b')
    fe = T('Fleece', fleece, (-.48, -.03, -.29), (.48, .07, .29), .008, 200, fleece_, dots=1.2, reach=.03, cut=lambda m: m[:, 1] < -.008)
    bu = T('Bucket', bucket, (-.20, -.02, -.20), (.20, .31, .22), .0085, 250, bucket_, reach=.05, cut=lambda m: m[:, 1] < .003)
    sh = T('Sheaf', sheaf, (-.17, -.86, -.17), (.17, .02, .17), .008, 200, sheaf_, reach=.03)
    em = T('Embers', embers, (-.56, -.05, -.46), (.56, .26, .46), .016, 160, embers_, reach=.05, cut=lambda m: m[:, 1] < -.01)
    place(**dict(loaf_=loaf_, ball=ball, sam=sam, fl=fl, tab=tab, ben=ben, lg=lg, br=br, tb=tb, pl=pl, pk=pk, sw=sw, do=do, sk=sk, bk=bk, tr=tr, dg=dg, li=li, fe=fe, bu=bu, sh=sh, em=em))


# ------------------------------------------------------------ where it all is, in the oven's frame
SACKS = []
TUB, PAIL, BASKET = (-47., 2.20), (-63., 2.52), (52., 2.84)
TABLE = (78., 2.36)                                            # degrees round from the mouth, and how far from the middle
TROUGH = (117., 2.62)
BENCH = V(2.30, 0, 3.55), -119.                                  # for the knitter, in the light of the mouth


def polar(deg, r):
    a = np.radians(deg)
    return r * np.sin(a), r * np.cos(a), a


def on(frame, x, y, z):
    """a place on a thing that stands turned at (x, z)"""
    fx, fz, a = frame
    return fx + x * np.cos(a) + z * np.sin(a), y, fz - x * np.sin(a) + z * np.cos(a)


def hang(x):
    """just under the beam over the mouth"""
    from hood import tubes
    L = next(l for k, l, r in tubes() if k == 'beam')
    i = np.abs(L[:, 0] - x).argmin()
    return L[i, 1] - .06, L[i, 2]


def leans(foot, top, turn=0.):
    """the frame of a stick from here to there; turn: which way its blade looks"""
    R = upright(np.subtract(top, foot))
    c, s = np.cos(turn), np.sin(turn)
    return R @ np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def place(loaf_, ball, sam, fl, tab, ben, lg, br, tb, pl, pk, sw, do, sk, bk, tr, dg, li, fe, bu, sh, em):
    from masonry import FLOOR
    g = np.random.default_rng(12)
    # the table beside the oven: what has come out this morning
    t = polar(*TABLE)
    tab.put(t[0], 0, t[1], t[2])
    li.put(*on(t, .30, 0, 0), t[2])
    y = .822
    for x, z, k, turn, d in ((-.02, .02, loaf_, 1.35, 1.), (.20, .00, loaf_, 1.48, .93), (.42, .03, loaf_, 1.62, 1.04), (.63, .01, loaf_, 1.42, .97)):
        k.put(*on(t, x, y, z), t[2] + turn, dim=d)
    loaf_.put(*on(t, .31, y + .108, .01), t[2] + 1.62, dim=1.05, roll=.04)
    loaf_.put(*on(t, .525, y + .108, .02), t[2] + 1.40, dim=.95, roll=-.05)
    for x, z, h, turn, d in ((-.42, .10, 0, .3, 1.), (-.44, .11, .030, 1.4, .92), (-.41, .09, .060, 2.2, 1.06), (-.43, .10, .090, .9, .98)):       # flat ones in a pile
        fl.put(*on(t, x, .806 + h, z), t[2] + turn, dim=d)
    ball.put(*on(t, -.74, .806, .03), t[2] + 2.1)
    # on the shelf before the mouth, still too hot to carry
    for x, z, k, turn, d in ((-.80, 2.04, ball, .5, 1.), (.78, 1.99, ball, 2.4, .94)):
        k.put(x, .964, z, turn, dim=d)
    for x, z, turn, h in ((.60, 2.20, .35, 0), (.86, 2.21, .10, 0), (-.56, 2.20, -.25, 0)):
        sam.put(x, .964 + h, z, turn, dim=1 + .1 * g.normal())
    # and in the oven
    for x, z, k, turn in ((.34, 1.00, loaf_, 1.2), (.62, .62, ball, .7), (.10, .62, loaf_, .9), (.42, .22, ball, 2.), (.80, .16, loaf_, 1.7)):
        k.put(x, FLOOR + .002, z, turn, dim=.92)
    em.put(-.34, FLOOR, -.36, .3)
    for x, z, y, turn, tip, k in ((-.26, -.40, .15, .7, .4, lg), (-.44, -.46, .14, 2.3, .2, br), (-.34, -.52, .23, 1.5, 1.2, lg)):
        k.put(x, FLOOR + y, z, turn, tip, dim=.75)
    # the basket, for whoever carries bread round to the doors
    b = polar(*BASKET)
    bk.put(b[0], 0, b[1], .6)
    for x, z, h, turn, lean, k in ((-.05, -.10, .13, .2, .08, loaf_), (.02, .09, .13, .5, -.06, loaf_), (.0, -.01, .215, 1.3, .16, loaf_), (.12, .02, .16, 2.0, .62, sam)):
        k.put(b[0] + x, h, b[1] + z, turn, lean)
    # his tools stand in a tub full of sand and lean on the edge of the foot
    b = polar(*TUB)
    tb.put(b[0], 0, b[1], .4)
    edge = lambda deg, y_, off=0.: (lambda q: (q[0], y_, q[1]))(polar(deg, 1.955 + off))
    for k, foot, deg, turn in ((pl, (-.06, .05), -52., .55), (pl, (.07, .03), -40., .85), (pk, (.02, .10), -45.5, 2.4), (sw, (-.10, -.06), -58., 0.)):
        a = V(b[0] + foot[0], .24, b[1] + foot[1])
        top = V(*edge(deg, .97, .045))
        R = leans(a, a + (top - a) * 2.6, turn)
        k.places.append((R, a, 1., 1. if k is not pl else .94 + .1 * (deg > -45)))
    b = polar(*PAIL)
    bu.put(b[0], 0, b[1], 1.1)
    # the oven's door leans on the foot
    a = np.radians(35.)
    foot = V(np.sin(a) * 2.11, 0, np.cos(a) * 2.11)
    c, s = np.cos(a), np.sin(a)
    tilt = -.17
    Y = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    X = np.array([[1, 0, 0], [0, np.cos(tilt), -np.sin(tilt)], [0, np.sin(tilt), np.cos(tilt)]])
    do.put(*foot, R=Y @ X)
    # wood: in the store under the mouth, its cut ends to the front, and a pile behind for the winter
    for row in range(5):
        for k in range(7):
            x = -.42 + (k + .5 * (row % 2)) * .140 + .012 * g.normal()
            y = .072 + row * .112 + .006 * g.normal()
            if np.hypot(x, max(y - .12, 0)) > .425 or abs(x) > .44:
                continue
            for z in (1.34 + .05 * g.random(),):
                (br if g.random() < .3 else lg).put(x, y, z, 0., tip=g.choice([0, 1.57, 3.14, 4.71]) + .2 * g.normal(), dim=.80 + .35 * g.random())
    for z0, lay in ((-3.02, 0),):
        for row in range(6):
            n = 13 - (row % 2) - (row > 3) * 2 - (row > 4) * 3
            for k in range(n):
                x = -.02 - (n - 1) * .071 + k * .142 + .012 * g.normal()
                (br if g.random() < .25 else lg).put(x, .060 + row * .112 + .007 * g.normal(), z0 + .03 * g.normal(), .04 * g.normal(), tip=g.choice([0, 1.57, 3.14, 4.71]) + .25 * g.normal(), dim=.78 + .36 * g.random())
    # flour, and the trough in which tomorrow's dough rises, on two stumps' height
    q = polar(*TROUGH)
    ben.put(q[0], 0, q[1], q[2])
    tr.put(q[0], .452, q[1], q[2])
    dg.put(*on(q, .0, .50, 0), q[2])
    for deg, r, turn, d in ((139., 2.34, .4, 1.), (150., 2.52, 2.2, .93), (147., 2.10, 4.0, .97)):
        b = polar(deg, r)
        sk.put(b[0], 0, b[1], turn, dim=d)
        SACKS.append(b[:2])
    # the warm seat, and the bench in the light of the mouth
    a = np.radians(-100.)
    fe.put(2.17 * np.sin(a), .462, 2.17 * np.cos(a), a)
    ben.put(*BENCH[0], np.radians(BENCH[1]))
    sh.put(1.25, *hang(1.25), .4)
