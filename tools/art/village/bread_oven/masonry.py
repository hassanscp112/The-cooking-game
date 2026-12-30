"""The oven itself: a round foot of field stones with a store for wood under its mouth, a dome of clay on it, an arch of cut stones that sits in the clay,
a shelf before the mouth, a warm seat along the back and a chimney over the mouth. One skin, inside and outside. Zero is on the ground in the middle, the mouth looks towards +z."""
import numpy as np

from carve import V, Noise, Rubble, Scan, Thing, box, egg, grey, mix, smax, smin, step, unit

N, M = Noise(17), Noise(43)
R0, TOP = 1.92, .93                                           # the foot: how wide, how high
FLOOR = .98                                                    # what one bakes on
MOUTH, SPRING = .47, .14                                       # half its width, and how high its straight sides are
STORE, STORE_UP = .50, .12
FRONT = 1.86                                                   # the face of the arch
DOME, DOME_AT = V(1.63, 1.42, 1.60), V(0, FLOOR - .02, -.08)
ROOM, ROOM_AT = V(1.22, .88, 1.20), V(0, FLOOR, -.08)
FLUE = 1.17                                                    # z of the chimney
CHIMNEY = 5.72                                                 # its top
SEAT = (-2.92, -1.30)                                          # the warm seat, from here to there round the foot
WALL = Rubble(2 * np.pi * R0, 1.25, .34, .20, 5)
UNDER = Rubble(2 * np.pi * 1.45, 2.4, .25, .15, 15, low=-.2)    # what the dome is built of, where its clay has come off
STACK = Rubble(2 * np.pi * .30, 6.0, .21, .125, 11, .010, .035, .024, low=1.4)
rng = np.random.default_rng(3)


class Arch:
    """cut stones round an opening: wedges that touch each other, the joints as thin as a finger"""

    def __init__(self, r, y0, thick, front, many, seed, own=.012, low=0.):
        g = np.random.default_rng(seed)
        self.r, self.y0, self.thick, self.front, self.low = r, y0, thick, front, low
        w = 1 + .22 * (g.random(many) - .5)
        w[many // 2] *= 1.18
        self.cuts = np.concatenate([[0], np.cumsum(w)]) / w.sum() * np.pi
        self.out, self.off, self.tone = g.random(many + 2) * own * 1.6, (g.random(many + 2) - .3) * own * 2, g.random(many + 2)
        self.out[many // 2] += .035                            # the one in the middle is the biggest

    def hole(self, p):
        """below 0 in the opening"""
        return np.hypot(p[..., 0], np.maximum(p[..., 1] - self.y0, 0)) - self.r

    def which(self, p):
        """stone, and metres to its nearest side joint"""
        x, y = p[..., 0], p[..., 1] - self.y0
        a = np.arctan2(np.maximum(y, 0), x)
        rad = np.maximum(np.hypot(x, np.maximum(y, 0)), .05)
        i = np.clip(np.searchsorted(self.cuts, a) - 1, 0, len(self.cuts) - 2)
        d = np.minimum(np.where(i > 0, (a - self.cuts[i]) * rad, 9), np.where(i < len(self.cuts) - 2, (self.cuts[i + 1] - a) * rad, 9))
        foot = y < 0
        i = np.where(foot, len(self.cuts) - 1 + (x > 0), i)
        d = np.where(foot, -y, np.where((i == 0) | (i == len(self.cuts) - 2), np.minimum(d, np.maximum(y, 0)), d))
        return i, d

    def stones(self, p, back):
        i, gap = self.which(p)
        d2 = self.hole(p)
        lump = .010 * (N.fbm(p + V(.3, 0, 0) * i[..., None], 7., 3) - .5) * 2
        d = smax(smax(-d2 - .004, d2 - self.thick - self.out[i], .03), p[..., 2] - self.front - self.off[i], .035)
        d = np.maximum(np.maximum(d, back - p[..., 2]), self.low - p[..., 1])
        return smax(d - lump, .0055 - gap, .022)


RING = Arch(MOUTH, FLOOR + SPRING, .27, FRONT, 11, 7, low=FLOOR - .1)
BELOW = Arch(STORE, STORE_UP, .17, 1.835, 9, 12, .008, low=-.3)


def around(p):
    return np.arctan2(p[..., 0], p[..., 2])


def plan(p, r=0.):
    """the foot from above: a circle whose front is cut flat, so that one can stand at the mouth"""
    return smax(np.hypot(p[..., 0], p[..., 2]) - (R0 + r - .05 * np.clip(p[..., 1], 0, 1)), p[..., 2] - 1.80 - r, .16)


def patch(p):
    """1 where the clay has come off the dome"""
    d = unit(p - DOME_AT)
    out = 0
    for at, r in ((V(.93, .24, .30), .24), (V(-.62, .16, -.80), .30)):
        k = np.linalg.norm(d - unit(at), axis=-1) + .16 * (N.fbm(p, 3.1, 3) - .5) * 2
        out = np.maximum(out, step(r + .015, r - .015, k))
    return out


def dome(p):
    q = p - DOME_AT
    lump = .030 * (N.fbm(p, 1.6, 3) - .5) * 2 + .007 * (M.fbm(p, 9., 2) - .5) * 2
    return egg(p, DOME_AT, DOME) - lump, np.arctan2(q[..., 0], q[..., 2]) * 1.45, q[..., 1]


def stack_plan(p):
    """how far from the skin of the chimney, without its stones: wide over the mouth, slim above"""
    y = p[..., 1]
    k = step(1.62, 2.72, y)
    a, b = .60 - .33 * k, .40 - .15 * k - .02 * step(2.7, 5.7, y)
    x, z = np.abs(p[..., 0]) / a, np.abs(p[..., 2] - FLUE - .06 * (1 - k)) / b
    return ((x ** 3 + z ** 3) ** (1 / 3.) - 1) * np.minimum(a, b)


def stack_s(p):
    return np.arctan2(p[..., 0], p[..., 2] - FLUE) * .30


def parts(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    an = around(p)
    s = an * R0
    foot = np.maximum(plan(p) - WALL.up(s, y) + .012, np.maximum(y - TOP, -.35 - y))
    n = 26                                                       # the flat stones on top of the wall
    j = (an / (2 * np.pi) * n + .23 * np.sin(np.floor(an / (2 * np.pi) * n))) % 1
    i = np.floor(an / (2 * np.pi) * n).astype(int) % n
    cope = smax(plan(p, .055 + .03 * (np.sin(i * 5.3) * .5)), np.abs(y - .935 - .004 * np.sin(i * 3.1)) - .046, .03) - .008 * (N.fbm(p, 6., 3) - .5) * 2
    cope = smax(cope, .006 - np.minimum(j, 1 - j) * 2 * np.pi * R0 / n, .02)
    cope = np.maximum(cope, 1.0 - np.hypot(x, z))
    d, ds, dy = dome(p)
    bare = patch(p)
    d = np.where(bare > 0, d + .034 * bare - bare * UNDER.up(ds, dy) * .8, d)
    d = np.maximum(d, .93 - y)
    ring = RING.stones(p, .95)
    low = BELOW.stones(p, 1.2)
    shelf = smax(smax(np.abs(x) - 1.02 + .10 * step(2.0, 2.33, z), z - 2.30 + .05 * (x / .98) ** 2, .10), 1.77 - z, .02)
    shelf = smax(shelf, np.abs(y - .908) - .058, .028) - .010 * (N.fbm(p, 4., 4) - .5) * 2
    corbel = np.minimum(*(smax(np.maximum(np.abs(x - k) - .085, np.abs(z - 1.90) - .24), np.maximum(y - .88, .60 - y + np.maximum(z - 1.80, 0) * .75), .03) for k in (-.76, .76))) - .008 * (N.fbm(p, 7., 3) - .5) * 2
    e = stack_plan(p)
    clay = step(2.42, 2.25, y + .12 * (N.fbm(p, 4., 3) - .5) * 2)     # its lower part is smeared over
    flue = e - np.where(clay < 1, (1 - clay) * STACK.up(stack_s(p), y), 0) - clay * .020 + .016 * (N.fbm(p, 3., 3) - .5)
    flue = np.maximum(flue, np.maximum(1.50 - y, y - CHIMNEY + .10))
    cap = smax(e - .075 - .012 * np.sin(stack_s(p) * 11), np.abs(y - CHIMNEY + .075) - .065, .035) - .012 * (N.fbm(p, 8., 3) - .5)
    seat = np.maximum(SEAT[0] - an, an - SEAT[1]) * 2.1
    bench = smax(smax(np.hypot(x, z) - 2.40 - .7 * WALL.up(an * 2.40 + 4., y), seat - .4 * WALL.up(y * 1. + np.hypot(x, z), y), .10), np.maximum(y - .36, -.35 - y), .02)
    lid = smax(smax(np.hypot(x, z) - 2.44, seat - .035, .12), np.abs(y - .405) - .050, .03) - .008 * (N.fbm(p, 5., 3) - .5) * 2
    q = np.abs(((an - SEAT[0]) / .27 + .16 * np.sin(np.floor((an - SEAT[0]) / .27) * 2.2)) % 1 - .5)
    lid = smax(lid, .006 - (.5 - q) * .27 * 2.2, .02)
    return dict(foot=foot, cope=cope, dome=d, ring=ring, low=low, shelf=shelf, corbel=corbel, flue=flue, cap=cap, bench=bench, lid=lid)


def room(p):
    """below 0 where one bakes, the mouth included"""
    d = egg(p, ROOM_AT, ROOM) - .02 * (N.fbm(p, 2.2, 3) - .5)
    d = smin(d, np.maximum(RING.hole(p), .85 - p[..., 2]), .05)
    return np.maximum(d, FLOOR - p[..., 1])


def store(p):
    """below 0 in the store for wood"""
    return np.maximum(np.maximum(BELOW.hole(p), .70 - p[..., 2]), .0 - p[..., 1])


def collar(p):
    """clay smeared round the chimney where it comes out of the straw, so that no rain gets in"""
    e = stack_plan(p)
    y = p[..., 1] - 5.02
    return smax(e - .16 + .11 * step(-.02, .26, y), np.maximum(y - .24, -.10 - y), .05) - .022 * (N.fbm(p, 5., 3) - .5) * 2


def upper(p):
    """dome, arch and chimney, hollow"""
    q = parts(p)
    d = smin(q['dome'], q['flue'], .13)
    d = smin(d, smax(RING.hole(p) - .33, np.maximum(p[..., 2] - FRONT + .055, .9 - p[..., 2]), .06), .16)     # the clay goes up to the stones of the arch and holds them
    d = np.maximum(d, .93 - p[..., 1])
    d = np.minimum(np.minimum(d, q['cap']), q['ring'])
    d = smax(np.maximum(d, .90 - p[..., 1]), -room(p), .012)
    return smax(d, -np.maximum(np.hypot(p[..., 0], p[..., 2] - FLUE) - .13, 5.2 - p[..., 1]), .02)


def lower(p):
    """the foot with its store for wood, and the warm seat"""
    q = parts(p)
    d = np.minimum(smin(q['foot'], q['cope'], .012), np.minimum(q['bench'], q['lid']))
    d = np.maximum(d, -np.maximum(np.maximum(np.abs(p[..., 0]) - .66, .6 - p[..., 2]), .925 - p[..., 1]))          # there the oven's own floor begins
    d = smax(np.minimum(d, q['low']), -store(p), .01)
    return np.maximum(d, -.07 - p[..., 1])


def board(p):
    q = parts(p)
    return smin(q['shelf'], q['corbel'], .02)


def paint(src):
    S = lambda n, *a, **k: Scan(src + '/' + n, *a, size=512, **k)
    stone, rough, joint = S('stone_blocks-worn', .45, .98, (1.03, 1., .95), crop=(.04, .28, .30, .42)), S('moss_rock-lichen', .30, 1.05, (1.05, 1., .90)), S('mortar_wall-smeared', .7, .92, (1.08, .97, .82))
    clay, moss = S('mortar_plaster-broken', .62, .74, (1.08, .93, .76)), S('moss_ground', .7, .52, (.95, 1., .66))
    ash = S('ash_fire-pit', .3, 1.0, (1., .97, .92), crop=(.28, .40, .72, .84))
    tint = np.array([[1.02, .98, .90], [.92, .93, .94], [1.10, .96, .78], [.84, .82, .80], [1.04, .92, .80], [.98, 1.0, .96], [.80, .84, .86], [1.12, 1.03, .90]])

    def stones(p, n, who, seed):
        g = np.random.default_rng(seed)
        t, f = tint[g.integers(0, len(tint), 999)], .74 + .40 * g.random(999)
        k = np.asarray(who) % 999
        off = g.random((999, 3))[k] * 3                             # each stone is cut out of another place of the scan
        c = np.where((k % 3 == 0)[..., None], rough.on(p + off, n, .9), stone.on(p + off, n, .8))
        return c * t[k] * f[k][..., None]

    def go(p, n, a):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        q = parts(p)
        an = around(p)
        names = ['foot', 'cope', 'dome', 'ring', 'low', 'shelf', 'corbel', 'flue', 'cap', 'bench', 'lid']
        D = np.stack([np.abs(q[k]) for k in names], -1)
        what = D.argmin(-1)
        near = lambda k: what == names.index(k)
        c = clay.on(p, n, 1.7)
        c = c * (.90 + .30 * (N.fbm(p, 1.1, 3) - .5) * 2)[..., None]
        hair = np.abs(M.fbm(p, 3.3, 5) - .5)                        # fine cracks from the heat
        crack = step(.008, .001, hair) * step(.50, .64, N.fbm(p + 5., 1.3, 2))
        c = c * (1 - .38 * crack)[..., None]
        c = mix(c, c * V(.70, .60, .50), step(1.35, .98, y + .15 * N.fbm(p, 3., 2)) * .6)
        bare = patch(p) * near('dome')
        _, ds, dy = dome(p)
        b = mix(stones(p, n, UNDER.which(ds, dy), 21), joint.on(p, n, 1.) * .8, UNDER.gap(ds, dy))
        c = mix(c, b * V(1.02, .92, .80), bare)
        st = near('flue') * step(2.25, 2.40, y + .12 * (N.fbm(p, 4., 3) - .5) * 2)
        c = mix(c, mix(stones(p, n, STACK.which(stack_s(p), y), 22), joint.on(p, n, .8) * .85, STACK.gap(stack_s(p), y)), st)
        f = mix(stones(p, n, WALL.which(an * R0, y), 23), joint.on(p, n, 1.1) * .80, WALL.gap(an * R0, y))
        c = np.where(near('foot')[..., None], f, c)
        r = np.hypot(x, z)
        f = mix(stones(p, n, WALL.which(an * 2.4 + 4., y), 24), joint.on(p, n, 1.1) * .80, WALL.gap(an * 2.4 + 4., y))
        c = np.where(near('bench')[..., None], f, c)
        for k, arch, sd in (('ring', RING, 25), ('low', BELOW, 26)):
            i, gap = arch.which(p)
            f = stones(p, n, i * 7 + 3, sd) * V(1.10, 1.02, .90) * 1.02
            c = np.where(near(k)[..., None], mix(f, joint.on(p, n, .8) * .75, step(.010, .005, gap)), c)
        c = np.where((near('shelf') | near('corbel') | near('cap'))[..., None], stone.on(p, n, 1.3) * V(1.02, .97, .90) * 1.02, c)
        c = np.where(near('cope')[..., None], stones(p, n, np.floor(an / (2 * np.pi) * 26).astype(int) + 40, 27), c)
        c = np.where(near('lid')[..., None], stones(p, n, np.floor((an - SEAT[0]) / .27).astype(int) + 60, 28) * 1.05, c)
        # soot: the smoke comes out of the mouth and goes up into the chimney
        inn = step(.03, .005, room(p)) * step(FRONT - .02, FRONT - .10, z)
        up = y - FLOOR - .40
        lick = np.exp(-(x / (.36 + .10 * np.maximum(up, 0))) ** 2) * step(-.12, .12, up) * step(1.30, .25, up) * step(1.1, 1.45, z)
        lick = np.clip(lick * (1.45 - 1.0 * M.fbm(p, 4., 3)) * 1.05, 0, 1)
        rim = step(.10, .0, np.abs(RING.hole(p))) * step(FRONT - .5, FRONT - .05, z) * step(-.35, .05, up)
        k = np.maximum(lick * .85, rim * .80) * (1 - inn) * np.where(near('shelf'), .3, 1)
        c = mix(c, grey(c)[..., None] * V(.23, .20, .18), k)
        c = mix(c, c * .22, step(CHIMNEY - .45, CHIMNEY - .02, y + .2 * N.fbm(p, 5., 2)) * .8 * (near('flue') | near('cap')))
        flour = near('shelf') * step(.80, .97, n[..., 1]) * step(.44, .66, N.fbm(p, 3.4, 4)) * step(1.9, 2.02, z)      # and some flour on the shelf
        c = mix(c, V(.80, .76, .68), flour * .50)
        # green where it stays damp: low, and on the side that looks away from the sun
        wet = step(.42, .02, y) * .72 + step(.0, -1.6, z) * step(.8, .4, y) * .22 * (r < 2.1) + step(4.4, 5.4, y) * step(.2, -.6, n[..., 2]) * .4
        g = step(.50, .66, wet * .55 + .55 * N.fbm(p, 2.6, 4) + .10 * step(.2, .8, n[..., 1])) * (1 - inn) * (y < TOP + .02) + step(.62, .72, N.fbm(p, 3.3, 4)) * (y > 4.6) * .7
        c = mix(c, moss.on(p, n, .7), g * .85)
        c = mix(c, c * V(.62, .54, .46), step(.22, -.02, y) * .75 * (1 - inn))
        # inside: burnt clay, dark above from the smoke, grey ash on its floor
        w = clay.on(p, n, 1.5) * V(1.0, .86, .72)
        w = mix(w, grey(w)[..., None] * V(.34, .30, .27), step(FLOOR + .10, FLOOR + .62, y + .25 * (N.fbm(p, 3., 3) - .5)) * .8)
        fl = step(.7, .95, n[..., 1]) * step(FLOOR + .06, FLOOR + .02, y)
        w = mix(w, ash.on(p, n, .9) * .9, fl * .75)
        c = mix(c, w, inn)
        s = step(.02, .004, store(p)) * step(1.80, 1.70, z)
        c = mix(c, c * .55, s)
        return c * (.34 + .66 * a)[..., None]
    return go


def inside(c):
    return (room(c) < .02) & (c[:, 2] < FRONT - .06)


def make(src):
    p = paint(src)
    below = lambda m: m[:, 1] < -.05
    Thing('Dome', upper, (-1.8, .85, -1.85), (1.8, 5.85, 2.0), .022, 2900, p, reach=.10, key='f', cut=lambda m: m[:, 1] < .91).put()
    Thing('Foot', lower, (-2.65, -.10, -2.65), (2.2, 1.05, 2.05), .022, 2700, p, reach=.10, key='f', cut=below).put()
    Thing('Shelf', board, (-1.15, .55, 1.1), (1.15, 1.02, 2.45), .012, 300, p, reach=.10, key='e').put()
    s = lambda c: Scan(src + '/mortar_plaster-broken', .62, .66, c, size=512)
    clay = s((1.06, .93, .78))
    Thing('Collar', collar, (-.62, 4.86, FLUE - .62), (.62, 5.34, FLUE + .62), .02, 170, lambda q, n, a: clay.on(q, n, .9) * (.4 + .6 * a)[..., None], reach=.06).put()
