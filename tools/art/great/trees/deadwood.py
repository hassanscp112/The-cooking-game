"""What is left of trees in the great world's first forest: stumps, fallen trunks, one of them with its plate of roots, a limb on the ground, a standing dead oak.
   python3 deadwood.py [NAMES]          only shapes: bark comes from beech.py and oak.py, the earth and the rings from here (word: under)
All are grown standing, like any tree, and laid down at the end. Their bark is that of the kind before the line in their name."""
import sys
import numpy as np
from PIL import Image
import beech, bark, oak
from beech import Age, OUT
from wood import *

FOOT = [(-.6, 2.05), (0, 1.43), (.25, 1.27), (.5, 1.15), (1.3, 1.), (3, .95)]
turn = lambda a: np.array([np.cos(a), 0, np.sin(a)])


def flat_noise(seed, x, z, size):
    """noise over the ground plan: x and z as carve's `away` gets them, or two rows of places"""
    x, z = np.broadcast_arrays(x, z)
    return Room(seed)(np.stack([x.ravel(), np.zeros(x.size), z.ravel()], 1), size).reshape(x.shape)


def crook(s, k, d, long, r0, r1, g, up=.2, part=.35, bend=.35):
    """a crooked bough from node k on, r0 thick there and r1 at its end"""
    p, pts, side = s.p[k].copy(), [s.p[k].copy()], 1 if g.random() < .5 else -1
    c = unit(np.cross(d, UP + g.normal(0, .3, 3)))
    n = max(2, int(round(long / part)))
    for i in range(n):
        side = -side
        e = unit(d + c * side * bend * g.uniform(.5, 1.3) + UP * up * (i / n) + g.normal(0, .08, 3))
        p = p + e * long / n
        pts.append(p)
    ids = s.line(smooth_way(pts, .09)[1:], k)
    s.rr += list(np.linspace(r0, r1, len(ids)))
    return ids


# ---------------------------------------------------------------- stumps

def stump(high, lean=(0, 0)):
    def grow(seed):
        s = Skeleton()
        way = smooth_way([np.array([0, -.6, 0]), np.array([0, 0, 0]), np.array([lean[0] * .4, high * .5, lean[1] * .4]), np.array([lean[0], high + .35, lean[1]])], .08)
        n = len(s.line(way))
        s.finish(0, n)
        t = np.interp(way[:, 1], *np.array(FOOT).T) * beech.THICK
        s.power, s.r = 0, t
        return s, way, t, n, []
    return grow


def axe(seed, high, thick, fall, notch=.30, back=.07):
    """felled with an axe: a notch on the side it was to fall to, a flatter cut from behind, and between the two a low ridge where the last wood tore"""
    k = thick / .46

    def away(x, y, z):
        q = x * np.cos(fall) + z * np.sin(fall) - .36 * thick
        o = -x * np.sin(fall) + z * np.cos(fall)
        at = (q + .05 * k * flat_noise(seed + 2, x, z, .35 * k)) / (.16 * k)
        blows = .012 * k * (np.abs(at % 1 - .5) - .25) + .006 * k * (Room(seed + 3)(np.stack([np.floor(at).ravel() * 7.7, np.floor(o / (.24 * k) + .5 * (np.floor(at) % 2)).ravel() * 5.3, at.ravel() * 0], 1), 1.).reshape(at.shape))
        tore = np.exp(-(q / (.045 * k)) ** 2) * np.clip(.01 + .06 * np.abs(flat_noise(seed, x, z, .07 * k)), 0, .05) * k
        top = high - np.where(q > 0, q * notch, -q * back) + blows + tore
        return (y - top) * .9
    face = lambda p, n: (np.abs(away(*p.T)) < .030) & (n[:, 1] > .45)
    return dict(away=away, face=face, swell=lambda much, v, room: much * step(.0, .06, -away(*v.T)), skin=True,
                after=lambda p, n, sky: (p, n, sky * (.55 + .45 * step(0, .45, p[:, 1]))))


def rotten(seed, high, thick, hole=.60):
    """many years old: the heart is gone, the rim crumbled to points"""
    def away(x, y, z):
        r, a = np.hypot(x, z), np.arctan2(z, x)
        u, w = np.cos(a), np.sin(a)
        rim = high * (.60 + .40 * np.clip(flat_noise(seed, u * .5, w * .5, .42), -.75, .8) + .12 * flat_noise(seed + 1, u, w, .12)) + .06 * flat_noise(seed + 2, x, z, .06)
        r1 = thick * 1.15 * (hole + .12 * flat_noise(seed + 3, u * .5, w * .5, .3) + .04 * flat_noise(seed + 4, x, z, .07)) * np.interp(y, [0, high * .5, high], [.72, .92, 1.1])
        floor = .13 + .06 * flat_noise(seed + 5, x, z, .22)
        return np.maximum((y - rim) * .6, np.minimum(r1 - r, y - floor))
    return dict(away=away, skin=True, raw=lambda p, n, _: step(.07, .0, np.abs(away(*p.T))), swell=lambda much, v, room: much * step(.0, .06, -away(*v.T)) + .012 * room(v * [1, .4, 1], .12),
                after=lambda p, n, sky: (p, n, sky * np.where(np.hypot(p[:, 0], p[:, 2]) < thick * hole, .30 + .45 * step(.05, high, p[:, 1]), .6 + .4 * step(0, .4, p[:, 1]))))


def points(seed, x, z, high, thick, fall):
    """how high torn wood stands at a place of the trunk: a slope with long splinters, longer on one side"""
    q = (x * np.cos(fall) + z * np.sin(fall)) / thick
    fine = np.abs(flat_noise(seed, x, z, .055)) * .9 + np.abs(flat_noise(seed + 1, x, z, .12))
    slab = step(.05, .30, flat_noise(seed + 2, x, z, .30) - .25 * q)      # whole boards stand, others went with the trunk
    return high - .30 * q - .28 + slab * (.38 + .22 * np.clip(-q, 0, 1.2)) + fine * (.10 + .24 * slab)


def torn(seed, high, thick, fall):
    """a storm broke it"""
    away = lambda x, y, z: (y - points(seed, x, z, high, thick, fall)) * .42
    return dict(away=away, skin=True, raw=lambda p, n, _: np.maximum(step(.05, .0, np.abs(away(*p.T))), step(high - .42, high - .12, p[:, 1] + .2 * Room(3)(p * [1, .3, 1], .2))), swell=lambda much, v, room: much * step(.0, .08, -away(*v.T)),
                after=lambda p, n, sky: (p, n, sky * (.6 + .4 * step(0, .5, p[:, 1]))))


# ---------------------------------------------------------------- on the ground

def lay(long, high, thick):
    """what grew up now points east, its west side up. high: metres from the ground to the trunk's middle, at places along it. The origin is in the middle of it"""
    def after(p, n, sky):
        y = p[:, 1]
        q = np.stack([y - long / 2, -p[:, 0] + np.interp(y, *np.array(high).T), p[:, 2]], 1)
        m = np.stack([n[:, 1], -n[:, 0], n[:, 2]], 1)
        sky = sky / (.62 + .38 * step(-.9, .5, n[:, 1])) * (.50 + .50 * step(-.8, .4, m[:, 1])) * (.35 + .65 * step(-.05, thick * 1.5, q[:, 1]))
        return q, m, sky
    return after


def worn(seed, long, most):
    """the bark comes off in sheets, sooner on top where the sun dries it, and up where it was thin"""
    return lambda p, n, _: step(-.06, .06, Room(seed)(p * [1, .38, 1], 1.1) * .8 + .25 * Room(seed + 1)(p * [1, .5, 1], .35) - .20 * n[:, 0] + np.interp(p[:, 1], [0, long * .3, long], [-.75, most - .35, most]))


def with_roots(long, stubs):
    """the whole tree went over and tore its roots out of the ground with the earth between them"""
    def grow(seed):
        g = np.random.default_rng(seed)
        z = beech.THICK / .47
        s = Skeleton()
        s.rr = []
        way = smooth_way([np.array(q, float) for q in [(0, .05, 0), (0, .5, 0), (.03, long * .25, .10), (-.05, long * .5, .05), (.02, long * .75, -.18), (.06, long, -.10)]], .14)
        n = len(s.line(way))
        t = np.interp(way[:, 1], [.05, .12, .35, .5, 1.3, 4, long * .6, long], [.35, .75, 1.20, 1.15, 1., .92, .76, .50]) * beech.THICK
        s.rr += list(t)
        k0 = 1                                                 # never 0: what leaves the very first node counts as the trunk itself
        m = 12
        gaps = g.uniform(.35, 1.7, m)                          # never evenly round, or it is a wheel
        at = np.cumsum(gaps) / gaps.sum() * 2 * np.pi
        for i, a in enumerate(at):
            big = g.choice([.50, .72, .95, 1.15, 1.35], p=[.2, .25, .2, .2, .15]) * g.uniform(.9, 1.1)
            far = 1.85 * big * z
            ids = crook(s, k0, unit(turn(a) - UP * g.uniform(.14, .40)), far, .175 * big ** .7 * z, .036 * z, g, up=-.35, part=.36, bend=.42)
            for q in (.42, .68):
                if g.random() < .95:
                    j = ids[int(len(ids) * q)]
                    b = a + g.choice([-1, 1]) * g.uniform(.5, .9)
                    sub = crook(s, j, unit(turn(b) - UP * g.uniform(.1, .7)), far * g.uniform(.28, .60), s.rr[j] * .74, .012, g, up=-.2, part=.2, bend=.35)
                    if g.random() < .6:
                        crook(s, sub[len(sub) // 2], unit(turn(b + g.normal(0, .8)) - UP * .4), .3 * z, .016, .006, g, up=0, part=.12, bend=.4)
        for _ in range(9):                                     # those that went straight down
            a, r = g.random() * 2 * np.pi, g.uniform(.15, .8) * z
            j = int(np.argmin(np.linalg.norm(np.array(s.p) - (turn(a) * r - UP * .1), axis=1)))
            crook(s, j, unit(-UP + turn(a) * .5), g.uniform(.35, .75) * z, min(s.rr[j] * .7, .07), .014, g, up=0, part=.16, bend=.35)
        for _ in range(34):                                    # thin ones hang from the rim. Down will be +x
            a, r = g.random() * 2 * np.pi, g.uniform(.8, 1.45) * z
            j = int(np.argmin(np.linalg.norm(np.array(s.p) - (turn(a) * r - UP * .25), axis=1)))
            if j >= n:
                crook(s, j, unit(turn(a) * .5 + np.array([.9, -.5, 0])), g.uniform(.18, .48), .013, .005, g, up=0, part=.13, bend=.62)
        limbs(s, way, stubs, g)
        s.finish(0, n)
        s.power, s.r = 0, np.array(s.rr)
        s.body = []
        for i in range(70):
            a, r = i * 2.39996, 1.05 * z * ((i + .5) / 70) ** .55 * (1 + .20 * np.sin(i * 2.39996 * 2 + 1.) + .16 * np.sin(i * 2.39996 * 3 + 4.) + .08 * np.sin(i * 2.39996 * 7))
            c = turn(a) * r - UP * (g.uniform(-.10, .07) + .05 * (1 - r / z))
            d = turn(g.random() * 6.3) * .14
            k = g.uniform(.11, .20) * z
            s.body.append((np.array([c - d, c + d]), np.array([k, k * .85]), .10))
        return s, way, t, n, [(way[-1], .9)] + s.ends
    return grow


def limbs(s, way, stubs, g):
    """(how high, which way: 0 up when it lies, + and - to the sides, how long, how thick)"""
    s.ends = []
    for y, side, long, r in stubs:
        k = int(np.argmin(np.abs(way[:, 1] - y)))
        d = unit(-np.array([np.cos(side), 0, np.sin(side)]) + UP * 1.05)
        ids = crook(s, k, d, long, r, r * .62, g, up=.25, part=.5, bend=.30)
        s.ends.append((s.p[ids[-1]], .32))
        if long > 1.5:
            j = ids[int(len(ids) * .55)]
            sub = crook(s, j, unit(d + np.cross(d, UP) * g.choice([-1, 1]) * .9), long * .42, r * .5, r * .28, g, up=.2, part=.3, bend=.3)
            s.ends.append((s.p[sub[-1]], .2))


def torn_off(long, stubs, profile):
    """broke off its stump: points at the thick end, the crown gone at the other"""
    def grow(seed):
        g = np.random.default_rng(seed)
        s = Skeleton()
        s.rr = []
        way = smooth_way([np.array(q, float) for q in [(0, -.5, 0), (.02, long * .2, -.06), (.05, long * .45, .10), (-.03, long * .7, .16), (.05, long, -.05)]], .14)
        n = len(s.line(way))
        t = np.interp(way[:, 1], np.array([0, .3, .6, 1.]) * long, profile) * beech.THICK
        s.rr += list(t)
        limbs(s, way, stubs, g)
        s.finish(0, n)
        s.power, s.r = 0, np.array(s.rr)
        return s, way, t, n, [(way[-1], .8)] + s.ends
    return grow


def bough(seed):
    """a limb that came down in a storm, its twigs long gone"""
    g = np.random.default_rng(seed)
    s = Skeleton()
    s.rr = []
    way = smooth_way([np.array(q, float) for q in [(0, -.3, 0), (-.02, .7, .03), (-.05, 1.5, -.14), (-.10, 2.4, .04), (-.05, 3.3, -.10), (-.02, 4.1, .06)]], .10)
    n = len(s.line(way))
    t = np.interp(way[:, 1], [-.3, .3, 2, 4.1], [1., 1., .74, .34]) * beech.THICK
    s.rr += list(t)
    for y, side, long in ((1.25, 1.25, 1.9), (2.1, -1.35, 1.7), (2.75, 1.05, 1.3), (3.35, -1.1, 1.1)):
        k = int(np.argmin(np.abs(way[:, 1] - y)))
        d = unit(-np.array([np.cos(side) * .5, 0, np.sin(side)]) + UP * .9)
        ids = crook(s, k, d, long, s.rr[k] * .62, .018, g, up=.3, part=.42, bend=.20)
        for q in (.35, .6, .8):
            b = crook(s, ids[int(len(ids) * q)], unit(d + np.array([-.25, .2, g.choice([-1, 1]) * .9])), long * g.uniform(.25, .42), .018, .006, g, up=.2, part=.22, bend=.22)
    for i in range(n, len(s.p)):                               # it rests on its branches, they don't go into the ground
        low = np.interp(s.p[i][1], [-1, 2, 4.1], [.12, .12, .09]) - .03 - 1.1 * s.rr[i]
        s.p[i] = np.array([min(s.p[i][0], low), *s.p[i][1:]])
    s.finish(0, n)
    s.power, s.r = 0, np.array(s.rr)
    return s, way, t, n, []


def stag(seed):
    """a dead oak keeps its heavy limbs for thirty years, broken and without bark, like antlers"""
    g = np.random.default_rng(seed)
    s = Skeleton()
    s.rr = []
    way = smooth_way([np.array(q, float) for q in [(0, -.6, 0), (.02, 1.2, 0), (.14, 4, .08), (.05, 7, .26), (-.16, 9.6, .20), (-.02, beech.BARE, .42)]], .30)
    n = len(s.line(way))
    t = np.interp(way[:, 1], [-.6, 0, .5, 1.3, 4, 8, 11, 13], [2., 1.4, 1.14, 1., .93, .84, .70, .58]) * beech.THICK
    s.rr += list(t)
    s.ends = []
    for y, a, up, long, r in ((5.4, 2.3, 1.2, 1.1, .13), (6.6, .3, 1.25, 5.2, .23), (8.7, 1.8, 1.45, 4.9, .21), (10.6, .8, 1.9, 3.6, .17)):
        k = int(np.argmin(np.abs(way[:, 1] - y)))
        ids = crook(s, k, unit(turn(a) + UP * up), long, r, r * .50, g, up=.55, part=.95, bend=.26)
        s.ends.append((s.p[ids[-1]], .32))
        for q in (.34, .58, .80) if long > 2 else ():
            j = ids[int(len(ids) * q)]
            t_ = a + (1 if q == .58 else -1) * (1 if y < 8 else -1) * g.uniform(.7, 1.0)
            sub = crook(s, j, unit(turn(t_) + UP * 1.2), long * {.34: .50, .58: .13, .80: .07}[q] * g.uniform(.8, 1.2), s.rr[j] * .66, s.rr[j] * .34, g, up=.5, part=.60, bend=.26)
            if q < .6:
                crook(s, sub[len(sub) // 2], unit(turn(t_ + g.choice([-1, 1]) * .8) + UP * 1.1), long * .17, s.rr[j] * .34, .03, g, up=.4, part=.3, bend=.25)
    s.finish(0, n)
    s.power, s.r = 0, np.array(s.rr)
    return s, way, t, n, [(way[-1], 1.3)] + s.ends


def one(seed, thick, grow, more, levels, grid, bare=1., roots=True, round_=None, tall=None):
    return Age(seed, (tall or bare + 1,) * 2, (bare, bare), (1, 1), thick, (0, 1), -1, (1, 2), 1., (1, 1), grid=grid, fat=.030, levels=levels, roots=roots, grow=grow, round_=round_, more=more)


L1, L2 = 14.5, 12.
AGES = dict(
    oak_dead=one(401, .48, stag, dict(away=lambda x, y, z: np.minimum((y - points(402, x, z - .42, 11.75, .30, 1.)) * .42, .40 - np.hypot(x, z - .42))), ((11000, 9), (1300, 9), (230, 9)), .042, 12.6, round_=oak.ROUND, tall=14),
    oak_stump=one(411, .46, stump(.62, (.02, .03)), axe(411, .60, .46, 2.2), ((4200, 9), (560, 9), (110, 9)), .022, round_=oak.ROUND),
    oak_stump_small=one(415, .17, stump(.40, (.03, -.02)), axe(415, .34, .17, .7, .55, .28), ((1500, 9), (260, 9), (60, 9)), .012, round_=oak.ROUND),
    oak_stump_old=one(423, .55, stump(.75), rotten(423, .62, .55), ((5200, 9), (700, 9), (130, 9)), .026, round_=oak.ROUND),
    beech_stump_old=one(431, .42, stump(.55), rotten(431, .44, .42, .48), ((4200, 9), (600, 9), (110, 9)), .022),
    beech_stump_torn=one(437, .42, stump(2.4, (.05, .08)), torn(437, 1.55, .42, 1.1), ((6500, 9), (900, 9), (160, 9)), .024),
    oak_fallen=one(443, .44, with_roots(L1, [(7.6, 1.0, 1.1, .13), (9.2, -.75, 2.6, .17), (11.1, .55, 2.2, .15), (12.9, -1.15, 1.7, .11), (10.2, 2.5, .40, .12)]),
                   dict(skin=True, trunk=-9., earth=lambda p: step(.30, .1, p[:, 1]), raw=worn(7, L1, .12), after=lay(L1, [(-1, .92), (0, .90), (L1, .17)], .44),
                        swell=lambda much, v, room: np.where(v[:, 1] < .3, (.050 * room(v, .30) + .030 * room(v, .11)) * step(1.30, .85, np.hypot(v[:, 0], v[:, 2])), much)), ((15000, .0), (2200, .022), (430, .05)), .030, 99., False, oak.ROUND),
    beech_fallen=one(457, .40, torn_off(L2, [(6.4, -.9, 1.3, .12), (8.1, .8, 2.3, .14), (9.9, -.5, 1.9, .12), (7.2, 2.4, .35, .10)], [1.02, .88, .70, .40]),
                     dict(skin=True, trunk=-9., away=lambda x, y, z: (points(461, x, z, .0, .40, 4.2) * -1 - y) * .42, raw=lambda p, n, _: np.maximum(worn(9, L2, .20)(p, n, _), step(.55, .15, p[:, 1] + .25 * Room(5)(p * [1, .3, 1], .2))),
                          after=lay(L2, [(-1, .33), (0, .33), (L2 * .6, .22), (L2, .11)], .40)), ((9500, .0), (1300, .03), (300, .06)), .028, 99., False),
    oak_limb=one(463, .125, bough, dict(skin=True, trunk=-9., away=lambda x, y, z: (points(467, x, z, .05, .125, 2.) * -.45 - y) * .5, raw=lambda p, n, _: np.maximum(worn(11, 4.1, .25)(p, n, _), step(.16, .02, p[:, 1])), after=lay(4.1, [(-1, .12), (2, .12), (4.1, .09)], .12)), ((3600, .0), (640, .012), (170, .03)), .016, 99., False, oak.ROUND))


def under(path):
    """two small pictures: the earth that hangs between roots, and the rings of a cut. The rings' picture is 1.2 m wide, the heart in its middle"""
    import glob
    im = Image.open(glob.glob('/mnt/project-files/cc0/scans*/farm_soil/*olour.jpg')[0]).convert('RGB').resize((512, 512), Image.LANCZOS)
    a = np.asarray(im, float) / 255
    a = np.clip((a / a.mean((0, 1)) - 1) * 1.5 + 1, .2, 2.2) * np.array([.345, .262, .185])
    Image.fromarray((np.clip(a, 0, 1) * 255).astype('u1')).save(path + '/under_earth.png')
    n = 512
    y, x = (np.mgrid[:n, :n] + .5) / n * 1.2 - .6
    r, w = np.hypot(x, y), np.arctan2(y, x)
    u, v = np.cos(w), np.sin(w)
    q = r * (1 + .07 * flat_noise(1, u * .5, v * .5, .5)) + .006 * flat_noise(2, x, y, .12)
    g = np.random.default_rng(3)
    edge = np.cumsum(g.uniform(.012, .040, 60))
    k = np.searchsorted(edge, q)
    t = (q - np.r_[0, edge][k]) / np.diff(np.r_[0, edge, 9])[k]
    ring = 1 - .42 * np.exp(-((1 - t) / .28) ** 2) + g.normal(0, .08, 99)[k]
    heart = step(.33, .29, q + .02 * flat_noise(4, x, y, .2))
    crack = np.zeros_like(r)
    for i in range(9):
        b = i / 9 * 6.283 + g.normal(0, .25)
        d = np.abs((w - b - .25 * flat_noise(20 + i, r, r * 0, .2) + np.pi) % (2 * np.pi) - np.pi) * r
        far = g.uniform(.15, .46)
        crack = np.maximum(crack, step(.006, .002, d - .004 * step(far, .05, np.abs(r - far * .5))) * (r < far) * (r > .02))
    c = (np.array([.47, .41, .32]) * (1 - heart[..., None]) + np.array([.37, .29, .205]) * heart[..., None]) * ring[..., None] * (1 + .22 * flat_noise(5, x, y, .16))[..., None]
    c *= 1 - .72 * crack[..., None]
    moss = np.clip(.5 + .55 * flat_noise(6, x, y, .22) + .25 * flat_noise(7, x, y, .05) + .35 * crack + .5 * step(.36, .55, r), 0, 1)
    Image.fromarray((np.clip(np.dstack([c, moss]), 0, 1) * 255).astype('u1'), 'RGBA').save(path + '/under_rings.png')


if __name__ == '__main__':
    only = [x for x in sys.argv[1:] if x in AGES]
    if only or len(sys.argv) < 2 or 'shapes' in sys.argv:
        beech.make(AGES, only)
    if 'under' in sys.argv or len(sys.argv) < 2:
        under(OUT)
