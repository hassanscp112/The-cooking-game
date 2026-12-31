"""The washer's house from the inner wall face inwards: everybody's hoods are washed, dyed, wrung, hung up and folded in here. Metres in the house's own
frame: zero on the floor in the middle, +z out of the front door, +x to the right for somebody who looks at the front from the road.
Water wheel (outside, on the -x side) -> its axle turns the slatted drum in the tub -> the wringer -> the lines under the roof -> the folding table ->
the pigeonholes, where each hood waits for its owner. The big hood under the ridge belongs to nobody anybody has seen.
python room_washer.py [--quick]      -> game/village/washer/inside.glb and .json      pip install embreex meshoptimizer==0.2.30a0 trimesh fast_simplification"""
import json
import math
import os
import sys
import time

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art'), os.path.join(HERE, '..', 'art', 'place')]
import washer_tiles
MINE = __name__ == '__main__' or bool(os.environ.get('WASHER'))
if MINE:
    import tiles as _shared
    sys.modules['tiles'] = washer_tiles                         # this house has a pile of its own, the kit asks for `tiles`
import hand
import light
from hand import SOFT, TAU, UP, Bag, Noise, fine, place, step, unit, v3
from light import Door, Lamp
from parts import stones, wall
from washer_parts import cut_board, disc_of_boards, frame, gear, hank, lavender, log, masonry, rivet, rolled, round_wall, stacked, straight, tag
from household import cloth as hh
from household import crocks, home, lights

import gloss
if MINE:                                                        # nobody else gets the washer's tiles by reading this file
    sys.modules['tiles'] = _shared
    light.MEAN = np.load(os.path.join(HERE, 'washer_mean.npy'))
N_ = washer_tiles.NAMES.index
OUT = os.path.join(HERE, '..', '..', 'game', 'village', 'washer')
W, D, H, RIDGE = 4.4, 3.4, 2.8, 5.7                             # half its width, half its depth, how high the walls and the ridge are, inside
# what the outside has to leave open: (from x, to x, low, high)
FRONT_DOOR, WINDOW, BACK_DOOR = (1.45, 2.95, 0., 2.35), (-3.5, -.8, .95, 2.05), (.95, 2.45, 0., 2.35)
GABLE = (-.075, .775, 3.80, 4.60)                              # the window in the front gable: glass and sash belong to the outside
AXLE = (1.10, 1.75)                                             # height and z of the axle that comes in through the wall at -x
SPOUT = (1.72, 1.18)                                            # and of the wooden spout
CHIMNEY = (-3.98, -2.98)
VENT = (.42, -1.75, -.35)                                       # the opening in the ridge: half its width, from z, to z
roof = lambda x: H + (RIDGE - H) * (1 - np.abs(x) / W)
DRUM = v3(-3.32, AXLE[0], AXLE[1])
POT = v3(-3.12, 0, -2.12)
VATS = ((-1.28, 'red'), (-.38, 'indigo'), (.50, 'ochre'))
BIG = (-.35, 1.15)


# ============================================================ the house
DYES = ('red', 'ochre', 'sage', 'indigo', 'brown', 'pumpkin', 'mauve')


class Wash(Bag):
    def __init__(self):
        super().__init__(77)
        self.w, self.d, self.lamps, self.doors = W, D, [], []
        self.cloths = []                                        # (bag, which way it swings, how high its line is)
        self.water, self.wheel, self.lumps = Bag(6), Bag(7), []
        self.kinds = []                                         # of every piece of water: 0 foam in the tub, 1 dye, 2 boiling, 3 running, 4 falling

    def hang(self, out, top):
        c = Bag(100 + len(self.cloths))
        c.wets = []
        self.cloths.append((c, unit(v3(*out)), float(top)))
        return c

    def wet(self, kind, fn):
        n = len(self.water.p)
        fn(self.water)
        self.kinds += [kind] * (len(self.water.p) - n)

    def disc(self, kind, at, r, tile, n=24):
        """water in something round"""
        self.wet(kind, lambda w: w.heap(at, r, r, 0., tile, 1, n, 4, 0.))


def board(b, a, c, w, t, up=UP, tile='warm', seg=3, bev=.007, bow=0., wob=.05, **k):
    b.plank(a, c, w, t, up, tile, seg, bev, bow, wob, **k)


def fit(q, fn, w, h, d, turn=0., most=1.):
    """what fn puts into a bag, made to fit w x h x d: its middle over (0, 0, 0), its foot on the floor"""
    t = Bag(int(q.r.integers(1e9)))
    fn(t)
    p = np.concatenate(t.p).reshape(-1, 3) @ place((0, 0, 0), turn)[:3, :3].T
    lo, hi = p.min(0), p.max(0)
    s = min(most, w / (hi[0] - lo[0]), h / (hi[1] - lo[1]), d / (hi[2] - lo[2]))
    m = place((0, 0, 0), turn, size=s)
    m[:3, 3] = -np.array([(lo[0] + hi[0]) / 2, lo[1], (lo[2] + hi[2]) / 2]) * s
    q.take(t, m)
    return (hi - lo) * s


def shell(b, r):
    for x0, x1 in ((-W - .06, -2.01), (-1.75, W + .06)):         # what one sees between the stones
        b.quads([[v3(x0, -.016, D + .06), v3(x1, -.016, D + .06), v3(x1, -.016, -D - .06), v3(x0, -.016, -D - .06)]], [[(x0, 0), (x1, 0), (x1, 6.9), (x0, 6.9)]], 'mud')
    flip = lambda q: (W - q[1], W - q[0], q[2], q[3])
    back = lambda q: (W + q[0], W + q[1], q[2], q[3])
    end = lambda s: float(roof(s - W))
    wall(b, (-W, 0, -D), (1, 0, 0), 2 * W, H, 'plaster', [back(BACK_DOOR)], cell=.11, bulge=.022, top=end, seed=1)
    wall(b, (W, 0, -D), (0, 0, 1), 2 * D, H, 'plaster', cell=.32, bulge=.032, seed=2)
    wall(b, (-W, 0, D), (0, 0, -1), 2 * D, H, 'plaster', cell=.32, bulge=.032, seed=3)
    wall(b, (W, 0, D), (-1, 0, 0), 2 * W, H, 'plaster', [flip(FRONT_DOOR), flip(WINDOW)], cell=.32, bulge=.022, seed=4, free=True)
    for x, f in ((-W - .075, False), (W + .075, True)):           # behind the plaster, where two of its pieces meet
        b.quads([[(x, -.05, D + .07), (x, -.05, -D - .07), (x, H + .05, -D - .07), (x, H + .05, D + .07)]], [[(0, 0), (6.9, 0), (6.9, -H), (0, -H)]], 'plaster', flip=f)
    q = GABLE                                                   # its gable, with the hole for the window up there
    xs, ys = (np.unique(np.round(np.concatenate([np.linspace(lo, hi, n), marks]), 3)) for lo, hi, n, marks in ((-W, W, 31, q[:2]), (H, RIDGE + .07, 11, q[2:])))
    X, Y = np.meshgrid(xs, ys)
    Y2 = np.minimum(Y, roof(X) + .07)
    far = np.hypot(np.maximum(np.maximum(q[0] - X, X - q[1]), 0), np.maximum(np.maximum(q[2] - Y2, Y2 - q[3]), 0))
    P = np.stack([X, Y2, D - SOFT(np.stack([X, Y2, 0 * X + D], -1) + 4 * 7.3, .9) * .022 * 1.6 * step(0, .5, far) * step(0, .4, Y2 - H)], -1)
    mid = lambda a: (a[:-1, :-1] + a[1:, 1:]) / 2
    it = iter(((mid(X) > q[0]) & (mid(X) < q[1]) & (mid(Y) > q[2]) & (mid(Y) < q[3])).reshape(-1))
    b.grid(P, np.stack([W - X + 4 * .37, -Y2], -1), 'plaster', b.group(), flip=True, hole=lambda _: next(it))
    for x in (q[0] - .035, q[1] + .035):
        board(b, (x, q[2] - .01, D - .01), (x, q[3] + .01, D - .01), .08, .07, (0, 0, 1), 'dark', 2, .010)
    for y in (q[2] - .035, q[3] + .035):
        board(b, (q[0] - .12, y, D - .015), (q[1] + .12, y, D - .015), .08, .09, (0, 0, 1), 'dark', 3, .012)
    # the lower part is laid of field stones, as high as water splashes, and a hand's width further in; mortar runs from it up to the plaster
    t = .058
    for k, (o, dx, w, gaps) in enumerate((((-W, 0, -D), (1, 0, 0), 2 * W, [(W + BACK_DOOR[0] - .11, W + BACK_DOOR[1] + .11)]), ((W, 0, -D), (0, 0, 1), 2 * D, [(D - 3.03, D + .79)]), ((-W, 0, D), (0, 0, -1), 2 * D, []),
                                          ((W, 0, D), (-1, 0, 0), 2 * W, [(W - FRONT_DOOR[1] - .11, W - FRONT_DOOR[0] + .11)]))):
        f = straight(o, dx, t)
        masonry(b, f, w, .86, 4, .40, 10 + k, gaps=gaps)
        s = 0.
        for g0, g1 in gaps + [(w, w)]:
            if g0 - s > .06:
                x = np.linspace(s, g0, max(2, int((g0 - s) / .22)))
                up = .012 * SOFT(np.stack([x, 0 * x + k, 0 * x], -1), .3)
                rows = [(.845, -.022), (.868, -.004), (.885, -.016), (.915, -.036), (.955, -t - .045)]
                P = np.array([f(x, y + up * (j > 0), 0 * x + d_) for j, (y, d_) in enumerate(rows)])
                b.grid(P, np.stack(np.meshgrid(x, [-y for y, _ in rows]), -1), 'plaster', b.group())
            s = g1
    b.soil(lambda p, f, t: ((.80 * step(.26, .0, p[:, 1] + .12 * SOFT(p, .4)) * (np.abs(f[:, 1]) < .5)), .60 * step(.1, .75, SOFT(p, .7) + .25 * (p[:, 0] < -3.)) * step(1.5, .4, p[:, 1])), 'mud', 'moss')
    # thresholds, frames with wooden nails, and the sill
    for q, z, s in ((FRONT_DOOR, D, 1), (BACK_DOOR, -D, -1)):
        b.slab([(q[0] - .02, z - s * .12), (q[0] + .7, z - s * .135), (q[1] + .02, z - s * .12), (q[1] + .02, z + s * .40), (q[0] - .02, z + s * .40)], -.1, .012, 'slab', bev=.02, dip=.012)
        for x in (q[0] - .055, q[1] + .055):
            board(b, (x, -.02, z - s * .015), (x, q[3] + .02, z - s * .015), .13, .10, (0, 0, 1), 'dark', 5, .014, wob=.10)
            for y in (.35, 1.95):
                b.lathe([(.013, 0), (.013, .006), (.008, .011), (.001, .012)], 8, (x + .02, y, z - s * .066), 'warm', .06, axis=(0, 0, -s))
        board(b, (q[0] - .20, q[3] + .08, z - s * .02), (q[1] + .20, q[3] + .08, z - s * .02), .18, .13, (0, 0, 1), 'dark', 5, .018, .012, wob=.10)
    q = WINDOW
    board(b, (q[0] - .12, q[2] - .02, D - .08), (q[1] + .12, q[2] - .02, D - .08), .30, .06, UP, 'warm', 6, .014, wob=.05)
    for x in (q[0] - .05, q[1] + .05):
        board(b, (x, q[2] + .01, D - .015), (x, q[3] + .02, D - .015), .11, .09, (0, 0, 1), 'dark', 3, .013, wob=.10)
    board(b, (q[0] - .18, q[3] + .07, D - .02), (q[1] + .18, q[3] + .07, D - .02), .16, .12, (0, 0, 1), 'dark', 6, .018, .012, wob=.10)
    # the floor: wet field stones, and a runnel through it that takes away what drips
    X0, X1 = -2.00, -1.76
    stones(b, -W, X0, -D, D, .62, 'flag', 3, .026, 0., .06, .016, rows=False, uneven=.006, keep=lambda m: math.hypot(m[0] - POT[0], m[1] - POT[2]) > .75)
    stones(b, X1, W, -D, D, .70, 'flag', 5, .026, 0., .06, .016, rows=False, uneven=.006)
    z = np.linspace(D, -D - .02, 26)
    for x, s in ((X0, 1), (X1, -1)):
        wx = x + s * .012 * np.sin(np.arange(26) * 1.3)
        P = np.array([[(xx + s * d_, y, zz) for xx, zz in zip(wx, z)] for y, d_ in ((-.10, .012), (-.012, .008), (.003, -.004), (.004, -.055), (-.03, -.060))])
        b.grid(P, np.stack(np.meshgrid(z, [0, -.09, -.11, -.16, -.2]), -1), 'slab', b.group(), flip=s < 0)
    b.wet(3, lambda w: w.grid(np.array([[(x, -.052, zz) for zz in z[::-1]] for x in (X0 - .01, X1 + .01)]), np.stack(np.meshgrid(z[::-1], [0, .24]), -1), 'flag', w.group(), flip=False))


def roof_in(b, r):
    n = 8
    vx = VENT[0]
    hv = float(roof(vx))
    # straw laid on in courses: each comes out from under the one above it, its cut ends not even
    many = 9
    top = 1 - vx / W
    for s in (-1, 1):
        zs = np.unique(np.concatenate([np.linspace(-D - .05, D + .05, 44), [VENT[1], VENT[2]]]))
        rows, thick = [-.03], [0.]
        for k in range(many):
            a, c = top * k / many, top * (k + 1) / many
            rows += [a + .002, a + .010, a + (c - a) * .55]
            thick += [.012, .052, .030]
        rows += [top, 1.]
        thick += [.012, .012]
        Z, T = np.meshgrid(zs, rows)
        K = np.repeat(np.array(thick)[:, None], len(zs), 1)
        i = np.arange(len(rows))[:, None]
        edge = ((i % 3 == 2) | (i % 3 == 1)) & (i > 0) & (i < len(rows) - 2)
        T = T + edge * .007 * SOFT(np.stack([Z * 3, T * 7, 0 * Z + s], -1), .5)
        K = K * (1 + .30 * SOFT(np.stack([Z * 2, T * 9, 0 * Z + s * 3], -1), .5))
        nn = unit((-s * (RIDGE - H), -W, 0))
        P = np.stack([s * W * (1 - T), H + (RIDGE - H) * T + .075, Z], -1) + K[..., None] * nn
        b.grid(P, np.stack([Z, -T * 5.2], -1), 'straw', b.group(), flip=s < 0, hole=lambda m: abs(m[0]) < vx - .01 and VENT[1] < m[2] < VENT[2])
    at_ = [-D + .28 + (2 * D - .56) * i / (n - 1) for i in range(n)]
    for z in at_:
        for s in (-1, 1):
            inn = VENT[1] - .05 < z < VENT[2] + .05
            x1 = vx + .03 if inn else .02
            board(b, (s * (W + .02), H - .03, z + r.uniform(-.03, .03)), (s * x1, float(roof(x1)) - .08, z + r.uniform(-.02, .02)), .11, .14, unit((s * (RIDGE - H), W, 0)), 'dark', 7, .016, -.03, .12)
    for x in (-W + .07, W - .07):
        board(b, (x, H - .03, -D), (x, H - .03, D), .15, .14, UP, 'dark', 8, .018, 0, .12)
    # the steam hole: a frame, and above it the day, under a little roof of its own
    up = .42
    for s in (-1, 1):
        board(b, (s * vx, hv - .02, VENT[1] - .06), (s * vx, hv - .02, VENT[2] + .06), .10, .14, UP, 'dark', 3, .012)
        q = [(s * vx, hv, VENT[2]), (s * vx, hv, VENT[1]), (s * vx, hv + .10, VENT[1]), (s * vx, hv + .10, VENT[2])]
        b.quads([q], [[(0, 0), (1.4, 0), (1.4, .1), (0, .1)]], 'dark', flip=s > 0)
        q = [(s * vx, hv + .10, VENT[2]), (s * vx, hv + .10, VENT[1]), (s * vx, hv + up, VENT[1]), (s * vx, hv + up, VENT[2])]
        b.quads([q], [[(0, 0), (1.4, 0), (1.4, .3), (0, .3)]], 'glow', flip=s > 0)              # the sky there
        b.quads([[(s * (vx + .05), hv + up - .02, VENT[2]), (s * (vx + .05), hv + up - .02, VENT[1]), (0, hv + up + .38, VENT[1]), (0, hv + up + .38, VENT[2])]], [[(0, 0), (1.4, 0), (1.4, .5), (0, .5)]], 'straw', flip=s > 0)
        for k in range(4):
            z = VENT[1] + (VENT[2] - VENT[1]) * (k + .5) / 4
            board(b, (s * (vx - .01), hv + .06, z), (s * (vx - .01), hv + up, z), .06, .05, (1, 0, 0), 'dark', 1, .006)
    for z, f in ((VENT[1], False), (VENT[2], True)):
        q = np.array([(-vx, hv - .02, z), (vx, hv - .02, z), (vx, hv + up, z), (0, hv + up + .38, z), (-vx, hv + up, z)])
        i = np.array([(0, 1, 2), (0, 2, 4), (4, 2, 3)])
        b.tris(q[i[:, ::-1] if f else i], q[i[:, ::-1] if f else i][..., :2], 'wood')
    b.doors.append(Door((0, hv + .30, (VENT[1] + VENT[2]) / 2), (vx, 0, 0), (0, 0, (VENT[2] - VENT[1]) / 2), (0, -1, 0), 3.4))
    for q, z, s in ((FRONT_DOOR, D + .02, -1), (WINDOW, D + .02, -1), (BACK_DOOR, -D - .02, 1)):
        b.doors.append(Door(((q[0] + q[1]) / 2, (q[2] + q[3]) / 2, z), ((q[1] - q[0]) / 2, 0, 0), (0, (q[3] - q[2]) / 2, 0), (0, 0, s), 2.5))
    return at_


def washing_drum(b, r):
    """a half round tub of staves, and in it a drum of slats that the wheel outside turns. The hoods in it are lifted, fall, and are lifted again"""
    c = DRUM
    L, R, x0 = 1.62, .80, DRUM[0] - .81
    ax = v3(1, 0, 0)
    y = c[1] - .06
    many = 15
    for k in range(many):                                       # staves
        a = math.pi * (k + .5) / many
        o = v3(0, -math.sin(a), math.cos(a))
        w = math.pi * R / many
        m = v3(c[0], y, c[2]) + o * (R - .024)
        e = r.uniform(-.006, .006, 2)
        board(b, m - ax * (L / 2 + e[0]), m + ax * (L / 2 + e[1]), w * 1.0, .048, o, 'wood' if k % 4 else 'warm', 5, .007, wob=.03)
    for s in (-1, 1):                                           # its two ends, sawn from boards, stand a little in from the staves' ends
        disc_of_boards(b, (c[0] + s * (L / 2 - .07), y, c[2]), ax * s, UP, R - .046, 5, .045, 'warm', half=True)
    hp = math.pi
    for x in (-L / 2 + .20, 0.02, L / 2 - .20):                  # hoops, pulled together by a bolt at each upper end
        b.lathe(rolled(R + .001, 0, .052, .007), 30, (c[0] + x, y, c[2]), 'iron', .0, -hp / 2, axis=ax, arc=hp)
        for s in (-1, 1):
            p = v3(c[0] + x, y + .012, c[2] + s * (R + .008))
            b.box(p + v3(0, .010, s * .012), (.026, .030, .014), 'iron', 0, .005)
            b.lathe([(.017, 0), (.017, .010), (.010, .013), (.010, .030), (.001, .031)], 6, p + v3(0, .040, s * .012), 'iron', 0)
            for q in (.22, .5):
                a = hp / 2 - s * (hp / 2 - q)
                o = v3(0, -math.cos(hp / 2 - q), s * math.sin(hp / 2 - q)) if False else v3(0, -math.sin(q), s * math.cos(q))
                rivet(b, v3(c[0] + x, y, c[2]) + o * (R + .0075), o, .009)
    for s in (-1, 1):
        board(b, (x0 - .03, y + .012, c[2] + s * (R - .02)), (x0 + L + .03, y + .012, c[2] + s * (R - .02)), .095, .045, UP, 'warm', 5, .012, wob=.05)
        x = c[0] + s * .52                                      # it lies in two cradles of thick wood
        board(b, (x, .13, c[2] - .64), (x, .13, c[2] + .64), .20, .26, UP, 'dark', 4, .018, wob=.06)
        for k in (-1, 1):
            board(b, (x, .05, c[2] + k * .66), (x, .62, c[2] + k * .755), .18, .13, (0, 0, 1), 'dark', 3, .018, wob=.08)
            w = v3(x, .30, c[2] + k * .50)                      # a wedge under its belly
            board(b, w + v3(-.11, 0, 0), w + v3(.11, 0, 0), .16, .09, unit((0, 1, -k * .8)), 'wood', 1, .010)
            for yy in (.12, .22):
                b.lathe([(.016, 0), (.016, .008), (.009, .014), (.001, .015)], 8, (x, yy, c[2] + k * .733), 'warm', .05, axis=(0, .1, k))
    b.stop((c[0], .47, c[2]), (L / 2 + .02, .50, R + .01))
    # the post that carries the axle, on this side of the tub; on the other it goes into the wall
    xp = x0 + L + .15
    board(b, (xp, -.02, c[2]), (xp, c[1] - .055, c[2]), .20, .14, (1, 0, 0), 'dark', 4, .018, wob=.08)
    for k in (-1, 1):
        board(b, (xp, -.01, c[2] + k * .36), (xp, .44, c[2] + k * .07), .10, .10, (1, 0, 0), 'dark', 2, .012, wob=.08)
        board(b, (xp, c[1] - .10, c[2] + k * .083), (xp, c[1] + .10, c[2] + k * .083), .034, .11, (1, 0, 0), 'dark', 1, .008)
    b.box((xp, c[1] + .115, c[2]), (.060, .018, .118), 'iron', 0, .006)      # the cap over the bearing, with two bolts
    for k in (-1, 1):
        b.lathe([(.018, 0), (.018, .012), (.010, .015), (.010, .028), (.001, .029)], 6, (xp, c[1] + .132, c[2] + k * .085), 'iron', 0)
    b.stop((xp, .6, c[2]), (.07, .62, .10))
    b.lathe([(.052, -.075), (.066, -.070), (.066, .070), (.052, .075), (.001, .076)], 18, (xp, c[1], c[2]), 'copper', 0, 0, axis=ax)
    b.lathe([(.24, 0), (.25, .03), (.23, .07), (.10, .075)], 18, (-W - .01, c[1], c[2]), 'slab', .04, .4, smooth=False, axis=ax)
    # the drum itself is a thing of its own, round (0, 0, 0), it turns round x
    q = b.wheel
    rd, l = .66, L - .26
    q.tube([(-W - c[0] - .02, 0, 0), (-.3, 0, 0), (.3, 0, 0), (xp - c[0] + .045, 0, 0)], .048, 14, 'dark', wob=.02)
    for s in (-1, 1):
        x = s * (l / 2)
        disc_of_boards(q, (x, 0, 0), ax * s, UP, rd - .004, 7, .042, 'warm')
        q.lathe(rolled(rd - .003, 0, .050, .009), 36, (x, 0, 0), 'iron', 0, 0, axis=ax)
        board(q, (x + s * .032, 0, -rd + .06), (x + s * .032, 0, rd - .06), .11, .026, ax * s, 'dark', 3, .008)      # a batten holds its boards together
        for k in (-.48, -.30, .30, .48):
            rivet(q, v3(x + s * .045, .02 * (-1 if k > 0 else 1), k), ax * s, .011)
        q.lathe([(.125, .020), (.125, .052), (.118, .058), (.075, .060), (.070, .085), (.050, .086)] if s > 0 else [(.050, -.086), (.070, -.085), (.075, -.060), (.118, -.058), (.125, -.052), (.125, -.020)], 20, (x, 0, 0), 'iron', 0, 0, axis=ax)
        for k in range(6):
            a = TAU * k / 6 + .2
            rivet(q, v3(x + s * .058, math.cos(a) * .098, math.sin(a) * .098), ax * s, .010)
        for k in range(8):                                      # holes, so that the water runs through, each with a burnt edge
            a = TAU * k / 8 + .39
            m = v3(x + s * .0225, -math.cos(a) * .45, math.sin(a) * .45)
            q.lathe([(.046, .001), (.001, .001)] if s > 0 else [(.001, -.001), (.046, -.001)], 14, m, 'coal', 0, 0, axis=ax)
    many = 13
    for k in range(many):
        a = TAU * k / many
        o = v3(0, math.cos(a), math.sin(a))
        lid = k in (0, 1, 2)
        board(q, o * (rd - .035) - ax * (l / 2 - .021), o * (rd - .035) + ax * (l / 2 - .021), .128, .032, o, 'warm' if lid else ('wood' if k % 3 else 'grey'), 4, .008, wob=.05)
        for s in (-1, 1):
            rivet(q, o * (rd - .019) + ax * s * (l / 2 - .06), o, .008)
    a = np.linspace(-.27, TAU / many * 2 + .27, 12)              # three of them are the lid: two bands across it, hinges and a bolt
    for x in (-.40, .40):
        ring = np.array([[v3(x + dx, math.cos(v) * R_, math.sin(v) * R_) for v in a] for dx, R_ in ((-.022, rd - .018), (-.020, rd - .010), (.020, rd - .010), (.022, rd - .018))])
        q.grid(ring, np.stack(np.meshgrid(a * rd, [0, .01, .05, .06]), -1), 'iron', 0, flip=False), q.grid(ring[::-1], np.stack(np.meshgrid(a * rd, [0, .01, .05, .06]), -1), 'iron', 0)
        o = v3(0, math.cos(a[0]), math.sin(a[0]))
        q.tube([v3(x - .045, 0, 0) + o * (rd - .006), v3(x + .045, 0, 0) + o * (rd - .006)], .012, 10, 'iron')
    o = v3(0, math.cos(a[-1]), math.sin(a[-1]))
    q.tube([v3(-.09, 0, 0) + o * (rd - .004), v3(.09, 0, 0) + o * (rd - .004)], .009, 9, 'iron')
    for x in (-.06, .05):
        q.box(v3(x, 0, 0) + o * (rd - .008), (.014, .016, .016), 'iron', 0, .004)
    for k, tile in enumerate(('red', 'ochre', 'indigo', 'sage', 'mauve')):
        u = Bag(60 + k)
        fit(u, lambda t: hh.hood_lying(t, (0, 0, 0), tile, seed=k, side=k % 2 == 1, s=.9), .42, .24, .40, (.3, 1.7, -.6, 2.6, .9)[k])
        for p in u.p:
            p[..., 1] -= .10
        b.lumps.append((u, c + v3((-.44, -.20, .03, .25, .45)[k], -.40, (.08, -.14, .12, -.05, .15)[k])))
    wy = c[1] - .22
    half = math.sqrt((R - .05) ** 2 - (.16) ** 2)
    X, Z = np.meshgrid(np.linspace(-L / 2 + .09, L / 2 - .09, 17), np.linspace(-1, 1, 13) * half)
    P = np.stack([X + c[0], X * 0 + wy, -Z + c[2]], -1)
    b.wet(0, lambda w: w.grid(P, np.stack([P[..., 0], P[..., 2]], -1), 'foam', w.group()))
    b.mark('tub', (c[0], wy, c[2]))
    # the spout: the wheel's gutter ends in here
    sy, sz = SPOUT
    board(b, (-W - .05, sy - .055, sz), (-W + .47, sy - .085, sz), .16, .025, UP, 'grey', 3, .005, wob=.05)
    for s in (-1, 1):
        board(b, (-W - .05, sy - .01, sz + s * .075), (-W + .46, sy - .04, sz + s * .075), .10, .022, (0, 0, 1), 'grey', 3, .005, wob=.05)
    b.lathe([(.18, 0), (.19, .02), (.17, .05), (.09, .055)], 14, (-W - .01, sy - .02, sz), 'slab', .05, .2, smooth=False, axis=ax)
    xe = -W + .47
    b.wet(3, lambda w: w.grid(np.array([[(-W, sy - .02, sz + z), (xe, sy - .045, sz + z)] for z in (.066, -.066)]), np.array([[(0, z), (.5, z)] for z in (0, .13)]), 'flag', 0))

    def fall(w):
        t = np.linspace(0, 1, 9)
        x = xe + .16 * t ** .5
        yy = sy - .045 + (wy - sy + .045) * t ** 1.6
        for a in (0., .9):
            wd = .060 * (1 - .45 * t)
            P = np.array([[(x[i] + k * wd[i] * math.sin(a), yy[i], sz + k * wd[i] * math.cos(a)) for k in (-1, -.5, 0, .5, 1)] for i in range(8, -1, -1)])
            U = np.array([[(k * .06, -t[i] * .8) for k in (-1, -.5, 0, .5, 1)] for i in range(8, -1, -1)])
            w.grid(P, U, 'foam', 0), w.grid(P, U, 'foam', 0, flip=True)
    b.wet(4, fall)
    b.mark('fall', (xe + .15, wy, sz))


def boiler(b, r):
    """the copper boiler on its round hearth of stones, and the chimney in the corner"""
    c = POT
    A = -math.pi / 4                                            # where its fire mouth looks: into the room
    hw = .36
    hy = .86
    f = v3(math.cos(A), 0, -math.sin(A))
    s = v3(-f[2], 0, f[0])
    masonry(b, round_wall(c, .985, A + hw), .985 * (TAU - 2 * hw), hy - .07, 4, .30, 31, proud=.022)
    masonry(b, lambda q, y, d: round_wall(c, .985, A - hw)(q, y + .70, d), .985 * 2 * hw, .09, 1, .36, 32, proud=.02)
    many = 13                                                   # a ring of flat stones on top, the pot sits in it
    for k in range(many):
        a0, a1 = TAU * k / many + .012, TAU * (k + 1) / many - .012
        o = r.uniform(1.0, 1.035)
        an = np.linspace(a0, a1, 4)
        pts = [(c[0] + math.cos(a) * o, c[2] - math.sin(a) * o) for a in an] + [(c[0] + math.cos(a) * .775, c[2] - math.sin(a) * .775) for a in an[::-1]]
        b.slab(pts, hy - .085, hy + r.uniform(-.004, .006), 'slab' if k % 3 else 'flag', bev=.014, dip=-.002)
    b.lathe([(.79, .60), (.79, hy - .01)], 24, c, 'soot', 0, 0, inside=True)
    b.lathe([(.66, .60), (.64, .3), (.64, 0.)], 18, c, 'soot', .02, A + hw * 1.3, smooth=False, inside=False, arc=TAU - 2.6 * hw)
    for k in (-1, 1):                                           # two standing stones and a lintel
        p = c + s * k * .365
        q = [p + f * .60, p + f * 1.03, p + f * 1.03 + UP * .6, p + f * .60 + UP * .6]
        b.quads([[v - s * k * .02 for v in q]], [[(0, 0), (.4, 0), (.4, -.6), (0, -.6)]], 'soot', flip=k > 0)
        board(b, p + f * 1.0 - UP * .03, p + f * 1.0 + UP * .60, .16, .16, f, 'slab', 4, .024, wob=.14)
    board(b, c + s * -.54 + f * 1.0 + UP * .665, c + s * .54 + f * 1.0 + UP * .665, .20, .17, f, 'slab', 5, .028, .012, wob=.12)
    for fl in (False, True):
        b.quads([[c + s * -.36 + f * .55 + UP * .57, c + s * .36 + f * .55 + UP * .57, c + s * .36 + f * 1.0 + UP * .57, c + s * -.36 + f * 1.0 + UP * .57]], [[(0, 0), (.7, 0), (.7, .4), (0, .4)]], 'soot', flip=fl)
    b.slab([tuple((c + s * a + f * g)[[0, 2]]) for a, g in ((-.42, .95), (.42, .95), (.52, 1.18), (.48, 1.38), (.05, 1.44), (-.44, 1.40), (-.50, 1.15))], -.05, .035, 'slab', bev=.022)
    b.quads([[c + s * -.6 + f * -.6 + UP * .02, c + s * .6 + f * -.6 + UP * .02, c + s * .6 + f * 1. + UP * .02, c + s * -.6 + f * 1. + UP * .02]], [[(0, 0), (1.2, 0), (1.2, 1.6), (0, 1.6)]], 'coal')
    e = c + f * .42
    b.heap(e + UP * .02, .34, .34, .12, 'coal', 2, 18, 6, .05)
    b.mark('embers', e + UP * .13)
    for k, (a, l) in enumerate(((.5, .62), (-.35, .66), (1.5, .5), (2.6, .55))):
        d = v3(math.cos(a + A), .05, -math.sin(a + A))
        log(b, e + UP * (.15 + .035 * k) - d * l * .45, d, l, .044, ('round', 'half', 'round', 'quarter')[k], k * 1.3, 70 + k)
        if k % 2:
            for i in range(1, 8):
                b.t[-i][:, 0] = N_('coal')
    b.lamps.append(Lamp(e + UP * .30, 1.5, .12, 'ember', .12))
    # iron door of the fire, swung open, on two pins
    h = c + s * .30 + f * 1.10 + UP * .33
    dd = unit(f * .9 + s * .45)
    m = frame(h + dd * .19, dd, np.cross(dd, UP))
    cut_board(b, [(-.18, -.22), (.18, -.22), (.18, .12), (.14, .20), (.06, .235), (-.06, .235), (-.14, .20), (-.18, .12)], .010, m @ place((0, 0, 0), math.pi), 'iron', .003)
    for y in (-.13, .13):
        for g in (-1, 1):
            board(b, h + UP * y + dd * .01 + np.cross(dd, UP) * g * .008, h + UP * y + dd * .33 + np.cross(dd, UP) * g * .008, .030, .006, np.cross(dd, UP) * g, 'iron', 2, .002)
        b.tube([h + UP * (y - .035), h + UP * (y + .035)], .013, 10, 'iron')
        b.tube([h + UP * y, h - dd * .02 - f * .035 + UP * y], .008, 7, 'iron')
    q = h + dd * .325
    nn = np.cross(dd, UP)
    b.ring(np.array([q + nn * .020 + UP * (math.cos(t) * .028 - .02) + nn * .0 + dd * math.sin(t) * .028 for t in np.linspace(0, TAU, 13)[:-1]]), .0042, 7, 'iron')
    # copper: beaten, black below, green nowhere because it is scoured each week
    ch = .72
    prof = b.bend([(.30, -.16, 0), (.60, -.09, 0), (.755, .03, 0), (.82, .16, 0), (.838, .34, 0), (.822, .52, 0), (.800, ch - .07, 0)], 3)[:, :2]
    prof = np.concatenate([prof, [(.812, ch - .040), (.850, ch - .018), (.872, ch - .004), (.880, ch + .010), (.874, ch + .024), (.858, ch + .028), (.842, ch + .018), (.815, ch - .008), (.785, ch - .055), (.800, .35), (.800, .30)]])
    no = Noise(77, 24)
    beat = lambda A, h: 1 + .0032 * no(np.stack([np.cos(A) * 1.2, h * 1.5, np.sin(A) * 1.2], -1), .09)
    b.lathe(prof, 48, c + UP * hy, 'copper', .0, 0., shape=beat)
    # where its two sheets are riveted together
    b.lathe([(.838, .385), (.8445, .387), (.8445, .443), (.834, .445)], 48, c + UP * hy, 'copper', 0, 0.)
    for k in range(40):
        a = TAU * k / 40
        o = v3(math.cos(a), 0, -math.sin(a))
        if o @ unit(v3(1, 0, 1)) > -.75:
            rivet(b, c + o * .8435 + UP * (hy + .415), o, .0095, 'copper', 7)
    b.soil(lambda p, f, t: (1.3 * step(hy + .36, hy + .02, p[:, 1] + .22 * SOFT(p, .2)) * (t == N_('copper')) * (np.hypot(p[:, 0] - c[0], p[:, 2] - c[2]) > .5), None), 'soot')
    for k in range(3):                                          # riveted ears, a ring in each
        a = A + TAU / 3 * k + .9
        o = v3(math.cos(a), 0, -math.sin(a))
        t = v3(-o[2], 0, o[0])
        y = hy + ch - .17
        b.box(c + o * .826 + UP * y, (.055, .040, .006), 'iron', math.atan2(o[0], o[2]), .003)
        for g in (-.034, .034):
            rivet(b, c + o * .832 + t * g + UP * y, o, .009)
        b.tube(b.bend([c + o * .83 - t * .018 + UP * (y + .012), c + o * .866 - t * .014 + UP * (y + .006), c + o * .866 + t * .014 + UP * (y + .006), c + o * .83 + t * .018 + UP * (y + .012)], 3), .0075, 8, 'iron')
        an = np.linspace(0, TAU, 17)[:-1]
        b.ring(np.array([c + o * (.872 + .012 * math.cos(v)) + t * math.sin(v) * .062 + UP * (y - .046 + math.cos(v) * .062) for v in an]), .0075, 8, 'iron')
    y = hy + ch - .13
    b.disc(2, c + UP * y, .79, 'flag', 32)
    b.mark('boil', c + UP * y)
    b.stop((c[0], hy / 2, c[2]), (.90, hy / 2, .72)), b.stop((c[0], hy / 2, c[2]), (.72, hy / 2, .90)), b.drum((c[0], hy + ch / 2, c[2]), .88, ch / 2)
    for k, (x, z, t, q) in enumerate(((-.30, .22, 'red', .44), (.30, -.20, 'indigo', .48), (.18, .40, 'ochre', .36))):      # three hoods are in it, swollen with air
        u = Bag(40 + k)
        fit(u, lambda g: hh.hood_lying(g, (0, 0, 0), t, seed=k + 2, side=k == 1), q, .20, q)
        b.take(u, place(c + v3(x, y - .085, z), k * 2.1))
    p0, p1 = c + v3(.12, y - .25, .05), c + v3(.98, hy + ch + .80, .45)      # the paddle to push them under
    d = unit(p1 - p0)
    b.tube([p0, p0 + (p1 - p0) * .3, p0 + (p1 - p0) * .6, p1 - d * .02, p1], [.019, .019, .018, .017, .010], 12, 'grey', wob=.02)
    board(b, p0 - d * .22, p0 + d * .10, .15, .025, (0, 0, 1), 'grey', 2, .008)
    # the chimney: four stones to a course, laid round it like the arms of a mill, a ledge where it gets narrower
    x, z = CHIMNEY
    top = float(roof(abs(x) + .1)) + .25
    y0 = 0.
    k = 0
    while y0 < top:
        h = .42 if y0 < 1.52 else (.45 if y0 < 1.66 else .32)
        t = r.uniform(.15, .21) if y0 < 1.45 or y0 > 1.66 else .12
        for j in range(4):
            if j == (3 if k % 2 else 2):
                pass
            m = place((x, y0 + t / 2, z), j * math.pi / 2)[:3]
            wd = h * 2 - .24
            split = r.uniform(.35, .65) if h > .4 and (j + k) % 2 else 1.
            a = -h if k % 2 else -h + .24
            for g0, g1 in ((0, split), (split, 1.)):
                if g1 - g0 < .01:
                    continue
                q = Bag(int(r.integers(1e9)))
                q.plank((a + wd * g0 + .004, 0, h - .12 + r.uniform(-.006, .006)), (a + wd * g1 - .004, 0, h - .12 + r.uniform(-.006, .006)), .24, t - .008, UP, 'slab' if r.random() < .6 else 'flag', 2, .016, 0, .06)
                mm = np.eye(4)
                mm[:3] = m
                b.take(q, mm)
        b.box((x, y0 + t / 2, z), (h - .030, t / 2 + .004, h - .030), 'mud')
        y0 += t
        k += 1
    b.stop((x, 1.4, z), (.42, 1.4, .42))
    b.soil(lambda p, f, t: (np.where(np.hypot(p[:, 0] - (c + f * 0)[:, 0] - .75, p[:, 2] - c[2] - .75) < .75, 1.2 * step(1.05, .45, np.abs(p[:, 1] - .62) + .25 * SOFT(p, .25)) * (p[:, 1] < 1.2), 0) * np.isin(t, (N_('slab'), N_('flag'))), None), 'soot')
    # steps to look into it, and wood for the fire along the wall
    for k, (h, z) in enumerate(((.40, -.93), (.20, -.66))):
        board(b, (-3.55, h - .02, z), (-2.85, h - .02, z), .29, .045, UP, 'warm', 3, .010, wob=.04)
        for x in (-3.48, -2.92):
            board(b, (x, 0, z), (x, h - .042, z), .25, .042, (1, 0, 0), 'wood', 2, .007, wob=.06)
            for g in (-.07, .07):
                b.lathe([(.007, 0), (.001, .0035)], 7, (x, h + .002, z + g), 'iron', 0)
        b.stop((-3.2, h / 2, z), (.35, h / 2, .145))
    z0, z1 = -.42, .80
    for k, (z, y, q) in enumerate(stacked(z0 + .05, z1 - .05, .82, 8)):
        l = r.uniform(.37, .45)
        log(b, (-W + .075 + r.uniform(0, .02), y, z), (1, 0, 0), l, q * .985, ('round', 'half', 'round', 'quarter', 'round')[int(r.integers(5))], r.uniform(0, TAU), 100 + k)
    for z in (z0, z1):                                          # two posts keep it from rolling
        board(b, (-W + .34, 0, z), (-W + .33, .86, z), .07, .07, (1, 0, 0), 'grey', 3, .012, wob=.12)
    b.stop((-W + .28, .40, (z0 + z1) / 2), (.25, .40, (z1 - z0) / 2 + .03))


def vats(b, r):
    for k, (x, dye) in enumerate(VATS):
        c = v3(x, 0, -2.86)
        R, h = .42, (.78, .72, .80)[k]
        hh.tub(b, c, R, h, 'dark', k * 1.3, 30 + k, ears=False, belly=.05, thick=.028, n=20)
        b.disc(1, c + UP * (h - .09), R * 1.0 - .035, dye)
        b.drum((x, h / 2, c[2]), R + .01, h / 2)
        b.mark('vat_%d' % k, c + UP * (h - .09))
        a = (.5, 2.2, 1.0)[k]                                   # one long stick stands in it
        o = v3(math.cos(a), 0, math.sin(a))
        b.tube([c + o * .12 + UP * .2, c + o * .30 + UP * (h * .5 + .3), c + o * .50 + UP * (h + .60), c + o * .505 + UP * (h + .612)], [.017, .016, .014, .008], 10, 'grey', wob=.03)
    for k, (x, dye) in enumerate(VATS):                          # what ran over has dyed the staves and the floor
        def run(p, f, t, x=x, k=k):
            a = np.arctan2(p[:, 2] + 2.86, p[:, 0] - x)
            near = np.hypot(p[:, 0] - x, p[:, 2] + 2.86)
            streak = np.maximum(0, np.sin(a * 9 + k * 2) * .6 + .5 * np.sin(a * 23 + k)) * step(.1, .75, p[:, 1])
            splash = .95 * step(.75, .42, near + .18 * SOFT(p + k * 3, .16)) * (p[:, 1] < .03)
            on = np.isin(t, (N_('dark'), N_('iron'))) & (near < .50) & (p[:, 1] < .9)
            return np.where(on, streak * 1.2, np.where((t == N_('flag')) & (p[:, 2] > -2.7), splash, 0) + np.isin(t, (N_('plaster'),)) * (p[:, 2] < -3.) * 1.1 * step(.46, .16, np.hypot((p[:, 0] - x) * .9, (p[:, 1] - 1.0) * 1.0) + .16 * SOFT(p + (0, 27, 10)[k], .30) + .06 * SOFT(p + (0, 31, 18)[k], .15))), None
        b.soil(run, dye)
    # the pole with the wool, on two ropes from the rafters
    y, z = 2.02, -2.62
    b.tube([(-1.86, y, z), (-1.84, y, z), (-1., y - .012, z), (0., y - .015, z), (.85, y + .01, z), (.87, y + .01, z)], [.015, .026, .029, .028, .025, .014], 12, 'grey', wob=.03)
    for x in (-1.70, .72):
        top = (x, float(roof(x)) - .03, z)
        b.rope((x, y + .02, z), top, 0, .010, n=7)
        an = np.linspace(0, TAU, 13)[:-1]
        for k in range(3):
            b.ring(np.array([(x + (k - 1) * .019, y + math.cos(v) * .037, z + math.sin(v) * .037) for v in an]), .010, 6, 'rope')
    n = 0
    for x, dye in VATS:
        for dx in (-.24, .02, .27):
            C = b.hang((0, 0, 1), y)
            long = (.62, .74, .58, .68)[(n * 2) % 4]
            hank(C, (x + dx, y + .008, z), long, 'undyed' if n % 4 == 1 else dye, n, 11, .080 + .008 * (n % 3))
            C.wets.append((y - long * .45, dye, None))
            n += 1
    # a shelf over them with what the colours are made of
    y = 1.44
    board(b, (-1.80, y, -D + .15), (.78, y, -D + .15), .25, .035, UP, 'wood', 6, .008, wob=.04)
    for x in (-1.55, -.5, .55):
        board(b, (x, y - .22, -D + .03), (x, y - .018, -D + .03), .055, .045, (0, 0, 1), 'dark', 1, .007)
        board(b, (x, y - .19, -D + .045), (x, y - .035, -D + .21), .045, .035, (1, 0, 0), 'dark', 1, .006)
    on = lambda x, dz=0.: v3(x, y + .018, -D + .15 + dz)
    crocks.jug(b, on(-1.62, -.01), .085, .235, 'cork', seed=3)
    crocks.bowl(b, on(-1.36, .02), .095, .065, 'red', .035, 'wood', 1)
    crocks.crock(b, on(-1.10), .080, .165, None, 'cloth', seed=5)
    lavender(b, on(-.90, -.05) + v3(-.03, .018, 0), (.95, .02, .30), .31, 14, 3)
    lavender(b, on(-.88, .03) + v3(-.03, .020, 0), (.98, .04, .02), .28, 12, 4)
    crocks.bowl(b, on(-.42, .01), .105, .060, 'indigo', .040, 'wood', 4)
    crocks.jug(b, on(-.17, -.02), .070, .190, 'cloth', seed=8)
    crocks.bowl(b, on(.05, .03), .080, .055, 'pumpkin', .030, 'red', 6)
    crocks.crock(b, on(.28, -.01), .090, .150, 'ochre', None, seed=9)
    crocks.flask(b, on(.47, .02), .050, .125, seed=2)
    crocks.bowls(b, on(.65, -.01), .085, .05, 3, seed=7)


def pigeonholes(b, r):
    """each hood waits here for its owner. No four boards meet in one point"""
    x0, x1 = W - .53, W - .06
    zs = [-3.02, -2.22, -1.52, -.70, .02, .78]
    top = [2.32, 2.10, 2.46, 2.20, 2.38]
    holds = ['hood', 'pile', 'hood', 'socks', 'pile', 'roll', 'hood', 'pile', 'empty', 'hood', 'pile', 'hood', 'basket', 'pile', 'hood', 'mitts', 'pile', 'hood', 'roll', 'hood', 'pile', 'empty', 'hood', 'pile', 'socks', 'hood', 'pile', 'hood']
    n = 0
    xm, dp = (x0 + x1) / 2, x1 - x0
    for i, z in enumerate(zs):
        t = max(top[max(0, i - 1)], top[min(i, 4)]) + .03
        board(b, (xm, 0, z), (xm, t, z), dp, .034, (0, 0, 1), 'wood', 5, .006, wob=.02)
    for i in range(5):
        a, c = zs[i] + .017, zs[i + 1] - .017
        w, m = c - a, (a + c) / 2
        y = .12 + .035 * (i * 5 % 3)
        cells = []
        while y < top[i] - .15:
            board(b, (xm, y - .015, a), (xm, y - .015, c), dp - .01, .028, UP, 'warm' if n % 3 else 'wood', 3, .006, -.004, .03)
            high = r.uniform(.33, .43)
            if y + high > top[i] - .24:
                high = top[i] - y
            cells.append((y, high))
            y += high
        board(b, (xm - .015, top[i], a - .03), (xm - .015, top[i], c + .03), dp + .05, .034, UP, 'wood', 3, .008, 0, .03)
        k = max(2, round(w / .24))                               # its back, of upright boards
        for j in range(k):
            zz = a + w * (j + .5) / k
            board(b, (x1 + .012, .02, zz), (x1 + .012, top[i] - .01, zz), w / k - .005, .020, (-1, 0, 0), 'dark' if (i + j) % 2 else 'wood', 2, .004, 0, .02)
        for y, high in cells:
            q = Bag(500 + n)
            what = holds[n % len(holds)]
            t = [DYES[(n * 3 + i + j * 2) % 7] for j in range(4)]
            free = high - .06
            if what == 'hood':
                fit(q, lambda g: hh.hood_lying(g, (0, 0, 0), t[0], seed=n, side=bool(n // 3 % 2), trim=t[1] if n % 2 else None), w * .92, free, .44, r.uniform(-.5, .5), 1.05)
            elif what == 'pile':
                hh.pile(q, (r.uniform(-.03, .03), 0, 0), min(.40, w * .62), .34, t[:2 + n % 3] if free < .32 else t, r.uniform(-.06, .06), n)
            elif what == 'roll':
                for j, (dx, yy) in enumerate(((-.13, 0), (.02, 0), (-.055, .098), (.17, 0))[:4 if w > .7 else 3]):
                    hh.roll(q, (dx, yy, 0), .38 - .02 * j, .056, t[j], math.pi / 2 + r.uniform(-.05, .05), n + j)
            elif what == 'socks':
                hh.pile(q, (-.12, 0, 0), .24, .26, t[1:3], .05, n, layers=2)
                for j in range(3):
                    fit_at(q, lambda g: hh.sock(g, (0, 0, 0), t[j], seed=n + j, pegged=False), (.11 + .06 * j, .004, .02), r.uniform(-.2, .2))
            elif what == 'mitts':
                for j in range(4):
                    fit_at(q, lambda g: hh.mitten(g, (0, 0, 0), t[j // 2], seed=n + j, pegged=False, left=bool(j % 2)), (-.21 + .125 * j + .02 * (j // 2), .004, .01), r.uniform(-.12, .12))
            elif what == 'basket':
                crocks.basket(q, (0, 0, 0), .20, .17, 1.10)
                hh.heap(q, (0, .035, 0), .165, t[0], n, high=.10)
            b.take(q, place((x0 + .235, y, m), -math.pi / 2))
            if what in ('hood', 'pile') and n % 2 == 0:           # a tag on a string says whose
                u = Bag(n)
                u.lathe([(.004, 0), (.004, .012), (.006, .014), (.001, .016)], 8, (0, 0, 0), 'iron', 0, axis=(0, 0, 1))
                tag(u, (0, 0, .012), n)
                b.take(u, place((x0 + .003, y - .012, m + w * .30), -math.pi / 2))
            n += 1
    b.stop((xm, 1.2, (zs[0] + zs[-1]) / 2), (dp / 2 + .02, 1.25, (zs[-1] - zs[0]) / 2 + .02))
    # on top: two baskets, a rolled fleece
    crocks.basket(b, (W - .29, 2.337, -2.62), .20, .22, turn=.4)
    hh.heap(b, (W - .29, 2.40, -2.62), .165, 'undyed', 3, high=.12)
    crocks.basket(b, (W - .29, 2.217, -.34), .19, .19, turn=1.4)
    hh.heap(b, (W - .29, 2.27, -.34), .155, 'mauve', 4, high=.11)
    hh.roll(b, (W - .29, 2.117, -1.87), .40, .075, 'sage', math.pi / 2 + .1, 44)
    # a crate to stand on for the upper ones
    crocks.crate(b, (3.50, 0, -2.72), (.25, .28, .20), .15, slats=2, seed=3)
    m = place((3.50, .295, -2.72), .15)
    for k in range(2):
        q = Bag(60 + k)
        board(q, (-.27, 0, -.108 + .216 * k), (.27, 0, -.108 + .216 * k), .208, .024, UP, 'warm', 2, .006)
        b.take(q, m)
    b.stop((3.50, .15, -2.72), (.27, .155, .22), .15)


def fit_at(q, fn, at, turn=0.):
    """something that hangs, laid down flat: its front upwards. at: the middle under it"""
    t = Bag(int(q.r.integers(1e9)))
    fn(t)
    m = place((0, 0, 0), turn) @ place((0, 0, 0), 0., -math.pi / 2)
    p = np.concatenate(t.p).reshape(-1, 3) @ m[:3, :3].T
    lo, hi = p.min(0), p.max(0)
    m[:3, 3] = np.asarray(at, float) - [(lo[0] + hi[0]) / 2, lo[1], (lo[2] + hi[2]) / 2]
    q.take(t, m)


def table(b, r):
    m = v3(-.45, 0, -.62)
    w, d, h = 1.95, .86, .84
    for k in range(4):
        z = m[2] + (k - 1.5) * d / 4
        board(b, (m[0] - w / 2 + r.uniform(-.02, .02), h - .025, z), (m[0] + w / 2 + r.uniform(-.02, .02), h - .025, z), d / 4 - .005, .05, UP, 'warm' if k != 2 else 'wood', 7, .008, wob=.02)
        for x in (-1, 1):
            for g in (-.05, .05):
                b.lathe([(.009, 0), (.009, .0015), (.001, .002)], 8, (m[0] + x * (w / 2 - .13), h - .0005, z + g), 'end', 0)
    for x in (-1, 1):
        board(b, (m[0] + x * (w / 2 - .13), h - .085, m[2] - d / 2 + .05), (m[0] + x * (w / 2 - .13), h - .085, m[2] + d / 2 - .05), .09, .07, UP, 'wood', 2, .010)
        for z in (-1, 1):
            board(b, (m[0] + x * (w / 2 - .11), 0, m[2] + z * (d / 2 - .07)), (m[0] + x * (w / 2 - .14), h - .11, m[2] + z * (d / 2 - .11)), .085, .085, (0, 0, 1), 'wood', 4, .014, wob=.08)
        board(b, (m[0] + x * (w / 2 - .13), .20, m[2] - d / 2 + .08), (m[0] + x * (w / 2 - .13), .20, m[2] + d / 2 - .08), .05, .06, UP, 'wood', 2, .008)
    for k in range(3):
        board(b, (m[0] - w / 2 + .09, .245, m[2] + (k - 1) * .185), (m[0] + w / 2 - .09, .245, m[2] + (k - 1) * .185), .175, .026, UP, 'wood', 4, .006, wob=.03)
    b.stop((m[0], h / 2, m[2]), (w / 2 - .02, h / 2, d / 2 - .02))
    y = h + .001
    hh.pile(b, m + v3(-.68, y, -.10), .40, .32, ['red', 'ochre', 'brown', 'indigo', 'sage'], .06, 21)
    hh.pile(b, m + v3(-.21, y, -.17), .38, .30, ['mauve', 'pumpkin'], -.10, 22)
    q = Bag(9)                                                  # the hood whose turn it is
    fit(q, lambda g: hh.hood_lying(g, (0, 0, 0), 'sage', seed=1, trim='ochre'), .50, .3, .56, .5, 1.1)
    b.take(q, place(m + v3(.28, y, -.05)))
    hh.over_edge(b, m + v3(.72, y, d / 2 - .002), .34, .62, 'undyed', 0, 5, lies=.44, deep=.5, bands=((.05, .075, 'indigo'), (.09, .10, 'indigo')))
    # the smoothing stone with its wooden handle, still warm from the hearth, a brush, and lavender to go between
    p = m + v3(-.06, y, .20)
    b.lathe([(.001, .0), (.070, .001), (.082, .010), (.084, .026), (.074, .040), (.030, .046), (.001, .047)], 22, p, 'slab', .012, 0., (1.35, .85))
    for k in (-1, 1):
        b.tube([p + v3(k * .055, .040, 0), p + v3(k * .052, .080, 0)], .006, 8, 'iron')
    b.tube([p + v3(-.075, .084, 0), p + v3(-.06, .085, 0), p + v3(0, .087, 0), p + v3(.06, .085, 0), p + v3(.075, .084, 0)], [.010, .0145, .0165, .0145, .010], 12, 'warm')
    lavender(b, m + v3(-.62, y + .018, .22), (.96, .03, .22), .30, 15, 11)
    lavender(b, m + v3(-.60, y + .020, .31), (.99, .03, -.08), .27, 12, 12)
    hh.brush(b, m + v3(.44, y, .33), .4, 3, handle=.13)
    crocks.bowl(b, m + v3(-.80, y, .30), .070, .050, 'lavender', .02, 'green', 5)
    home.wool_ball(b, m + v3(.02, y, .35), .038, 'red', 3)
    crocks.basket(b, m + v3(-.50, .259, .0), .235, .23, turn=.3)
    hh.heap(b, m + v3(-.50, .33, 0), .195, 'brown', 6, high=.13)
    hh.heap(b, m + v3(-.46, .42, .02), .13, 'red', 7, high=.07)
    crocks.basket(b, m + v3(.06, .259, .03), .20, .19, turn=1., squash=(1.15, .9))
    for k in range(4):
        home.wool_ball(b, m + v3((-.09, .08, .01, -.02)[k], .259 + (.045, .045, .050, .115)[k], (.02, .05, -.08, .02)[k] + .03), .056 - .003 * k, ('indigo', 'ochre', 'mauve', 'undyed')[k], 20 + k, tail=False)
    q = Bag(11)
    home.sewing_box(q, (0, 0, 0), seed=2, threads=('red', 'indigo', 'undyed', 'sage', 'ochre'), lid=False)
    b.take(q, place(m + v3(.55, .259, .02), .12))
    # a stool, its seat worn hollow
    s = v3(.98, 0, -.02)
    b.lathe([(.001, .436), (.158, .436), (.172, .444), (.178, .458), (.176, .472), (.164, .480), (.120, .476), (.001, .470)], 24, s, 'warm', .006)
    for k in range(3):
        a = TAU * k / 3 + .4
        o = v3(math.cos(a), 0, math.sin(a))
        b.tube([s + o * .200, s + o * .175 + UP * .12, s + o * .135 + UP * .30, s + o * .105 + UP * .44], [.015, .020, .023, .017], 12, 'wood', wob=.02)
    b.stop(s + UP * .24, (.15, .24, .15))


def wringer(b, r):
    """two rollers, two toothed wheels and a crank: a hood goes in fat on one side and comes out flat on the other"""
    c = v3(3.72, 0, 2.42)
    hw = .50
    y = .98
    for s in (-1, 1):
        x = c[0] + s * hw
        board(b, (x, 0, c[2] - .02), (x, y + .26, c[2]), .13, .09, (1, 0, 0), 'dark', 5, .012, wob=.05)
        board(b, (x, .05, c[2] - .38), (x, .05, c[2] + .38), .11, .10, UP, 'dark', 3, .014)
        for z in (-1, 1):
            board(b, (x, .09, c[2] + z * .32), (x, .52, c[2] + z * .05), .06, .06, (1, 0, 0), 'dark', 2, .008)
        for yy in (.84, .98, 1.12):                              # an iron cheek holds both rollers
            pass
        b.box((x - s * .048, y, c[2]), (.004, .165, .050), 'iron', 0, .002)
        for yy in (-.140, .140):
            rivet(b, (x - s * .052, y + yy, c[2]), (-s, 0, 0), .010)
        # the screw that presses them together, with a wing to turn it
        b.tube([(x, y + .28, c[2]), (x, y + .40, c[2])], .011, 10, 'iron')
        for k in range(5):
            b.lathe([(.011, -.004), (.0145, 0), (.011, .004)], 12, (x, y + .325 + .013 * k, c[2]), 'iron', 0)
        b.tube([(x - .050, y + .405, c[2]), (x - .02, y + .400, c[2]), (x + .02, y + .400, c[2]), (x + .050, y + .405, c[2])], [.011, .008, .008, .011], 9, 'iron')
    board(b, (c[0] - hw - .08, y + .27, c[2]), (c[0] + hw + .08, y + .27, c[2]), .15, .07, UP, 'dark', 4, .013)
    for dy in (-.078, .078):
        n = 9
        b.tube([(c[0] - hw + .055 + (2 * hw - .11) * k / (n - 1), y + dy, c[2]) for k in range(n)], [.066, .072, .074, .075, .0755, .075, .074, .072, .066], 22, 'warm', wob=.004)
        for s in (-1, 1):
            b.tube([(c[0] + s * (hw - .06), y + dy, c[2]), (c[0] + s * (hw + (.13 if s < 0 else .06)), y + dy, c[2])], .018, 12, 'iron')
    x = c[0] - hw - .085                                        # outside, on the side one comes from: two wheels that turn each other
    gear(b, (x, y - .078, c[2]), (1, 0, 0), .087, 15, .026, turn=0.)
    gear(b, (x, y + .078, c[2]), (1, 0, 0), .087, 15, .026, turn=TAU / 30)
    x -= .055
    b.lathe([(.001, -.012), (.030, -.012), (.032, -.008), (.032, .012), (.001, .013)], 14, (x, y - .078, c[2]), 'iron', 0, 0, axis=(1, 0, 0))
    e = v3(x, y + .16, c[2] + .15)
    b.tube(b.bend([(x, y - .078, c[2]), (x - .004, y - .01, c[2] + .035), (x - .004, y + .09, c[2] + .11), e], 4), .0125, 10, 'iron', flat=.7, up=(1, 0, 0))
    b.tube([e + v3(.014, 0, 0), e - v3(.028, 0, 0)], .010, 10, 'iron')
    b.tube([e - v3(q, 0, 0) for q in (.022, .030, .060, .095, .130, .140)], [.012, .019, .0225, .021, .0195, .010], 14, 'warm')

    def strip(path, half, th, tile):
        """the hood: comes up out of the tub behind, flat between the rollers, and slides down a board in front of them"""
        path = np.asarray(path, float)
        t = np.linspace(0, 1, len(path))
        from scipy.interpolate import PchipInterpolator
        q = np.linspace(0, 1, 26)
        path, half, th = PchipInterpolator(t, path)(q), PchipInterpolator(t, half)(q), PchipInterpolator(t, th)(q)
        d = unit(np.gradient(path, axis=0))
        n = np.stack([0 * d[:, 0], d[:, 2], -d[:, 1]], 1)
        xs = np.linspace(-1, 1, 19)
        fold = np.sin(xs * 13 + 1) * .55 + np.sin(xs * 23 + 2) * .45
        lay = [np.array([[path[i] + v3(g * half[i], 0, 0) + n[i] * (sg * (th[i] * (1 - g ** 4) ** .5 * .55 + .0035) + th[i] * .55 * fold[j] * (1 - g ** 6)) for j, g in enumerate(xs)] for i in range(len(path))]) for sg in (-1, 1)]
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
        U = np.stack(np.meshgrid(xs * .3, L), -1)
        g = b.group()
        for P, fl in zip(lay, (False, True)):
            b.grid(P, U, tile, g, flip=fl)
        for j, fl in ((0, True), (-1, False)):                    # its two sides, and the end that lies on the board
            b.grid(np.stack([lay[0][:, j], lay[1][:, j]], 1), np.stack(np.meshgrid([0, .01], L), -1), tile, g, flip=not fl)
        b.grid(np.stack([lay[0][-1], lay[1][-1]], 0), np.stack(np.meshgrid(xs * .3, [0, .01]), -1), tile, g, flip=True), b.grid(np.stack([lay[0][-1], lay[1][-1]], 0), np.stack(np.meshgrid(xs * .3, [0, .01]), -1), tile, g)
    X = c[0] + .02
    strip([(X, .46, c[2] + .30), (X, .66, c[2] + .26), (X, .84, c[2] + .17), (X, y - .008, c[2] + .07), (X, y, c[2]), (X, y - .008, c[2] - .075), (X, y - .10, c[2] - .185), (X, y - .235, c[2] - .29), (X, y - .37, c[2] - .395)],
          [.15, .19, .23, .27, .30, .31, .32, .31, .29], [.060, .055, .035, .010, .002, .002, .003, .004, .006], 'indigo')
    q = unit(v3(0, -.32, -.36))
    nn = unit(np.cross(v3(1, 0, 0), q))
    nn = nn if nn[1] > 0 else -nn
    for k in range(3):                                          # the board it slides down, of three narrow ones, with a rail on each side
        x = c[0] + (k - 1) * .262
        board(b, v3(x, y - .175, c[2] - .10), v3(x, y - .52, c[2] - .49), .256, .024, nn, 'grey', 3, .006)
    for s in (-1, 1):
        board(b, v3(c[0] + s * .395, y - .155, c[2] - .10), v3(c[0] + s * .395, y - .50, c[2] - .49), .022, .060, nn, 'grey', 2, .005)
        board(b, (c[0] + s * .36, .05, c[2] - .37), (c[0] + s * .36, y - .47, c[2] - .37), .05, .05, (0, 0, 1), 'dark', 2, .008)
        board(b, (c[0] + s * .36, .05, c[2] - .355), (c[0] + s * (hw - .03), .05, c[2] - .355), .05, .05, UP, 'dark', 1, .008)
    hh.tub(b, (c[0], 0, c[2] + .31), .34, .42, 'wood', 1.55, 61)
    hh.heap(b, (c[0], .13, c[2] + .31), .275, 'indigo', 8, high=.18)
    crocks.basket(b, (c[0] + .02, 0, c[2] - .72), .27, .27, turn=.2)
    hh.heap(b, (c[0] + .02, .07, c[2] - .72), .225, 'pumpkin', 9, high=.14)
    hh.heap(b, (c[0] + .05, .17, c[2] - .70), .16, 'sage', 10, high=.08)
    b.stop((c[0], .65, c[2]), (hw + .06, .65, .12)), b.drum((c[0], .22, c[2] + .31), .35, .22), b.drum((c[0] + .02, .15, c[2] - .72), .28, .15)


def hoods_up(b, r, rafters):
    """what hangs under the roof. Every rope runs from rafter to rafter, side by side with them"""
    n = 0
    lines = ((0, 3.30, (-2.6, 2.6), ('hood', 'hood', 'mittens', 'hood')), (2, 3.42, (-2.7, 2.7), ('hood', 'sheet', 'trousers', 'hood')), (4, 3.36, (-2.7, 2.7), ('hood', 'shirt', 'socks', 'towel')), (7, 3.36, (-2.5, 2.5), ('towel', 'hood', 'mittens', 'hood')))
    for i, y, span, what in lines:
        z = rafters[i] + (.09 if i else .12)
        half = W * (1 - (y - H) / (RIDGE - H)) - .10
        sag = .13
        b.rope((-half, y + .02, z), (half, y + .02, z), sag, .008, 14, n=7)
        for s in (-1, 1):                                       # wound round the rafter and knotted
            an = np.linspace(0, TAU, 9)[:-1]
            b.lathe([(.006, -.02), (.017, -.010), (.019, .004), (.012, .016), (.004, .020)], 9, (s * (half - .02), y + .02, z), 'rope', .1, axis=(1, 0, 0))
        for j, k in enumerate(what):
            x = span[0] + (span[1] - span[0]) * (j + .5) / len(what) + r.uniform(-.12, .12)
            yy = y + .02 - sag * (1 - (x / half) ** 2)
            C = b.hang((0, 0, 1), yy)
            t = DYES[(n * 3 + i) % 7]
            face = 0. if z < .6 else math.pi
            at = (x, yy, z)
            if k == 'hood':
                hh.hood_on_line(C, at, t, face, r.uniform(1.25, 1.55), n, trim=(None, 'brown', 'ochre')[n % 3] if t not in ('brown', 'ochre') else 'red')
            elif k == 'sheet':
                hh.sheet(C, at, .95, .70, 'indigo', 0, n, bands=((.06, .12, 'undyed'), (.15, .165, 'undyed')))
            elif k == 'towel':
                hh.towel(C, at, .48, .60, 'undyed', face, n, bands=((.05, .075, t), (.09, .10, t)))
            elif k == 'shirt':
                hh.shirt(C, at, 'mauve', face, n, 1., pegs=True, wall=False, trim='ochre')
            elif k == 'trousers':
                hh.trousers(C, at, 'brown', face, n, .95)
            else:
                for q, dx in enumerate((-.22, -.02, .19)):
                    if k == 'mittens':
                        hh.mitten(C, (x + dx, yy, z), (t, t, 'sage')[q], face, n + q, 1.25, left=q == 1)
                    else:
                        hh.sock(C, (x + dx, yy, z), ('ochre', 'ochre', 'indigo')[q], face, n + q, 1.1)
            n += 1
    # the big one. It has hung here for as long as the washer remembers. It is still not dry
    x, z = BIG
    y = 4.52
    S = 3.3
    C = b.hang((0, 0, 1), y)
    P = hh.hood_on_line(C, (x, y, z), 'brown', 0, S, 3, trim='ochre', pegs=False, thick=.016)
    tip = v3(x, y, z) + P[-1].mean(0) if np.abs(P).max() > 1 else v3(x, y, z) + P[-1].mean(0) * S
    ends = v3(x, y, z) + np.array([P[0][P[0][:, 0].argmin()], P[0][P[0][:, 0].argmax()]]) * (1 if np.abs(P).max() > 1 else S)
    for s, q in zip((-1, 1), ends):
        q = q - v3(s * .03, .01, 0)
        b.rope(q + UP * .02, (q[0], float(roof(q[0])) + .02, z), 0, .016, n=8)
        for k in (-1, 1):                                       # held by two laths tied together
            board(b, q - UP * .17 + v3(0, 0, k * .030), q + UP * .11 + v3(0, 0, k * .016), .060, .024, (0, 0, k), 'grey', 2, .006)
        an = np.linspace(0, TAU, 11)[:-1]
        for k in range(3):
            b.ring(np.array([q + v3(math.cos(v) * .038, .050 + .015 * k, math.sin(v) * .034) for v in an]), .0085, 6, 'rope')
    b.mark('tip', tip)
    hh.tub(b, (tip[0], 0, tip[2]), .52, .36, 'wood', .4, 71, thick=.026)
    b.disc(1, (tip[0], .27, tip[2]), .478, 'flag', 28)
    b.drum((tip[0], .18, tip[2]), .53, .18)
    b.mark('drip', (tip[0], .27, tip[2]))


def rest_(b, r, rafters):
    # what came in today hangs by the door, each on its own peg, over a bench
    board(b, (-.55, 1.74, D - .05), (1.12, 1.74, D - .05), .13, .034, (0, 0, 1), 'warm', 4, .009, wob=.04)
    for k, (x, t, s) in enumerate(((-.36, 'mauve', 1.15), (.12, 'brown', 1.55), (.53, 'red', .85), (.91, 'sage', 1.35))):
        C = b.hang((0, 0, -1), 1.76)
        hh.hood(C, (x, 1.76, D - .072), t, math.pi, s, k, trim=(None, 'ochre', 'undyed', 'brown')[k])
        hh.wooden_peg(b, (x, 1.745, D - .070), .11, out=(0, .12, -1))
    for k in range(2):
        board(b, (-.50, .40, D - .355 + .175 * k), (1.10, .40, D - .355 + .175 * k), .170, .045, UP, 'warm' if k else 'wood', 5, .009, wob=.03)
    for x in (-.32, .92):
        board(b, (x, 0, D - .26), (x, .376, D - .26), .29, .052, (1, 0, 0), 'wood', 2, .009)
    board(b, (-.32, .14, D - .26), (.92, .14, D - .26), .05, .07, UP, 'wood', 3, .008)
    b.stop((.3, .21, D - .26), (.80, .21, .17))
    crocks.basket(b, (-.10, 0, D - .43), .17, .21, turn=.3)
    hh.heap(b, (-.10, .06, D - .43), .14, 'ochre', 11, high=.10)
    b.drum((-.10, .12, D - .43), .17, .12)
    home.shoes(b, (.30, 0, D - .50), 'clog', seed=3, turn=.25 + math.pi)
    home.shoes(b, (.66, 0, D - .30), 'boot', seed=5, turn=math.pi - .1, tidy=.6)
    # soap: a pile of it, one in its dish, a brush, a sponge
    y = .4235
    hh.soap_stack(b, (.02, y, D - .27), .08, 1)
    hh.soap_dish(b, (.30, y, D - .24), .3, 2)
    hh.brush(b, (.50, y, D - .30), -.35, 4)
    hh.sponge(b, (.70, y, D - .23), .2, 5)
    hh.fold(b, (-.32, y, D - .26), .26, .24, 3, 'undyed', .05, 6, band=((.03, .045, 'red'), (.055, .062, 'red')))
    # pails, washboards at the wall, a broom, the stick to stir with
    for x, z, k in ((-1.45, .55, 0), (-1.34, 2.90, 1)):
        hh.bucket(b, (x, 0, z), turn=(.4, 2.1)[k], seed=k, handle=('down', 'up')[k], tile=('grey', 'wood')[k])
        b.disc(1, (x, .195, z), .128, 'flag', 18)
        b.drum((x, .14, z), .15, .14)
    hh.washboard(b, (-2.28, 0, D - .24), math.pi + .06, 1)
    hh.washboard(b, (-2.72, 0, D - .24), math.pi - .08, 2, .30, .50)
    hh.broom(b, (2.72, 0, -D + .26), .1, 1, lean=.13)
    hh.dolly(b, (3.02, 0, -D + .30), -.2, 2)
    # lavender under the roof plate beside the back door
    for k, z in enumerate((-3.0, -2.78, -2.55)):
        x = 1.02 + .02 * k
        top = v3(x, 2.80 + .015 * k, z)
        b.rope(top - UP * .02, (x, float(roof(x)) - .0, z), 0, .0045, n=6)
        lavender(b, top, (.06, -1, .04), .40, 14, 30 + k, spread=.075, tie=.16)
    # boards to walk on, because the stones are always wet
    for k, (x, z, turn, n) in enumerate(((2.16, 1.55, .03, 8), (1.92, -.72, -.05, 9), (-1.42, -1.62, math.pi / 2 + .06, 6))):
        q = Bag(800 + k)
        for j in range(n):
            e = r.uniform(-.004, .004)
            board(q, (-.44 + r.uniform(-.02, .02), .042, (j - (n - 1) / 2) * .175), (.44 + r.uniform(-.02, .02), .042 + e, (j - (n - 1) / 2) * .175 + r.uniform(-.010, .010)), .150, .026, UP, 'grey' if (j * 3 + k) % 5 else 'wood', 3, .006, wob=.05)
            for sx in (-1, 1):
                for g in (-.035, .035):
                    q.lathe([(.0075, 0), (.001, .0035)], 6, (sx * .33, .055, (j - (n - 1) / 2) * .175 + g), 'iron', 0)
        for sx in (-1, 1):
            board(q, (sx * .33, .013, -(n - 1) / 2 * .175 - .04), (sx * .33, .013, (n - 1) / 2 * .175 + .04), .06, .03, UP, 'dark', 3, .006)
        b.take(q, place((x, .003, z), turn))
    # light: over the table, before the wringer, and by the window
    for k, (x, y, i, kind, p) in enumerate(((-.62, 2.42, 3, 'horn', .80), (2.75, 2.42, 5, 'horn', .70), (-1.75, 2.42, 6, 'horn', .60))):
        z = rafters[i]
        hook = lights.beam_hook(b, (x, float(roof(x)) - .165, z), 1.3)
        lights.hang(b, hook, kind, 1.15, 3 + k, p, hook[1] - y)


def build():
    b = Wash()
    r = np.random.default_rng(4)
    shell(b, r)
    rf = roof_in(b, r)
    washing_drum(b, r)
    boiler(b, r)
    vats(b, r)
    pigeonholes(b, r)
    table(b, r)
    wringer(b, r)
    hoods_up(b, r, rf)
    rest_(b, r, rf)
    # everything stands in the wet
    b.soil(lambda p, f, t: (.7 * step(.05, .75, SOFT(p, .55) + .35 * step(-1., -3.5, p[:, 0])) * (f[:, 1] > .8) * (p[:, 1] < .03) * np.isin(t, (N_('flag'), N_('slab'))), None), 'moss')
    b.mark('door', ((FRONT_DOOR[0] + FRONT_DOOR[1]) / 2, 0, D)), b.mark('back_door', ((BACK_DOOR[0] + BACK_DOOR[1]) / 2, 0, -D), 180)
    b.mark('keeper', (-1.55, 0, -1.25), 215)
    b.h = dict(door=FRONT_DOOR, hatch=WINDOW, high=H, ridge=RIDGE)
    return b


# ------------------------------------------------------------ the next two as in make.py, for a pile of tiles of one's own
squeeze = lambda x: np.sqrt(np.clip(x, 0, 4) / 4)


def corners(p, u, b, t, s, l, same=.10):
    """corners that are the same in everything become one. same: so far apart may their light be, else a seam stays there, and a thing full of seams can't be thinned"""
    n = len(p)
    tiles = t[:, 0] + 64 * t[:, 1] + 4096 * t[:, 2]
    c = np.concatenate([squeeze(l[..., :2]), b], 2).reshape(-1, 4)
    e = squeeze(l[..., 2]).reshape(-1)
    P, U = p.reshape(-1, 3), u.reshape(-1, 2) / washer_tiles.METRES
    k = np.concatenate([np.round(P * 2000), np.round(U * 512), np.repeat(tiles, 3)[:, None], np.round(c[:, 2:] * 40)], 1).astype(np.int64)
    one = np.unique(k, axis=0, return_inverse=True)[1].reshape(-1)
    L, m = np.stack([c[:, 0], c[:, 1], e], 1), one.max() + 1
    lo, hi = np.full((m, 3), 9.), np.full((m, 3), -9.)
    np.minimum.at(lo, one, L), np.maximum.at(hi, one, L)
    near = ((hi - lo).max(1) < same)[one]
    mean = np.stack([np.bincount(one, L[:, j]) for j in range(3)], 1) / np.bincount(one)[:, None]
    L = np.where(near[:, None], mean[one], L)
    c[:, :2], e = L[:, :2], L[:, 2]
    k = np.concatenate([one[:, None], np.round(L * 40).astype(np.int64)], 1)
    _, first, one = np.unique(k, axis=0, return_index=True, return_inverse=True)
    return P[first], U[first], c[first], np.stack([np.repeat(tiles, 3)[first].astype(float), e[first]], 1), one.reshape(n, 3)


def all_round(p, l):
    """what turns has no side that lies in the shade for good: every place on the drum gets what its whole ring gets"""
    q = p - DRUM
    f = unit(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]))
    m = q.mean(1)
    out = (f[:, 1] * m[:, 1] + f[:, 2] * m[:, 2]) / np.maximum(np.hypot(m[:, 1], m[:, 2]), 1e-6)
    P = q.reshape(-1, 3)
    k = np.stack([np.round(P[:, 0] * 8), np.round(np.hypot(P[:, 1], P[:, 2]) * 10), np.repeat(np.round(f[:, 0]), 3), np.repeat(np.round(out), 3)], 1)
    _, i = np.unique(k, axis=0, return_inverse=True)
    i = i.reshape(-1)
    L = l.reshape(-1, 3)
    n = np.bincount(i)
    return np.stack([(np.bincount(i, L[:, j]) / n)[i] for j in range(3)], 1).reshape(l.shape)


def seen(p, b, seed=2, step_=.45):
    """which triangles anybody can ever see, wherever they stand, sit or jump in there: backs of jars, undersides and buried potatoes are not drawn"""
    from embreex import rtcore_scene as rtcs
    from embreex.mesh_construction import TriangleMesh
    r = np.random.default_rng(seed)
    sc = rtcs.EmbreeScene()
    TriangleMesh(sc, p.astype(np.float32))
    f = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    f /= np.maximum(np.linalg.norm(f, axis=1, keepdims=True), 1e-9)
    m = p.mean(1)
    dots = np.stack([m] + [m + (p[:, k] - m) * .86 for k in range(3)] + [(p[:, k] + p[:, (k + 1) % 3]) / 2 * .9 + m * .1 for k in range(3)], 1) + f[:, None] * .0015
    eyes = []
    for x in np.arange(-b.w + .22, b.w - .2, step_):
        for z in np.arange(-b.d + .22, b.d - .2, step_):
            for y in (.8, 1.25, 1.62, 2.4):
                e = np.array([x, y, z]) + r.uniform(-.12, .12, 3) * [1, .4, 1]
                inside = any((o[0] == 'box' and np.all(np.abs(e - o[1]) < np.array(o[2]) + .02)) or (o[0] == 'drum' and np.hypot(*(e - o[1])[[0, 2]]) < o[2] and abs(e[1] - o[1][1]) < o[3]) for o in b.solid)
                if not inside:
                    eyes.append(e)
    for q in (FRONT_DOOR, WINDOW):                      # and from the street
        for k in range(14):
            eyes.append(np.array([r.uniform(q[0] - .8, q[1] + .8), r.uniform(1.2, 1.9), b.d + r.uniform(.3, 1.6)]))
    r.shuffle(eyes)
    see = np.linalg.norm(p - np.roll(p, 1, 1), axis=2).max(1) > .24       # big ones stay: a spot here and there says too little about them
    for e in eyes:
        i = np.nonzero(~see & (np.sum((e - m) * f, 1) > 0))[0]
        if not len(i):
            continue
        o = dots[i].reshape(-1, 3)
        q = np.asarray(sc.run(o.astype(np.float32), (e - o).astype(np.float32), dists=np.full(len(o), .999, np.float32), query='OCCLUDED'))
        see[i] = (q < 0).reshape(len(i), -1).any(1)
    return see


SOFT_ONES = [N_(k) for k in (*washer_tiles.CLOTH, 'linen', 'wool')]


def slim(p, u, t, bl, s, keep):
    """cloth falls in a fine net. What lies flat of it is joined before the light is worked out, else that takes an hour. keep: groups that stay as they are"""
    from thin import fairly
    P, U, B = p.reshape(-1, 3), u.reshape(-1, 2), bl.reshape(-1, 2)
    of = np.repeat(np.unique(np.concatenate([t, s[:, None]], 1), axis=0, return_inverse=True)[1].reshape(-1), 3)
    k = np.concatenate([np.round(P * 4000), np.round(U * 1000), np.round(B * 60), of[:, None]], 1).astype(np.int64)
    _, first, one = np.unique(k, axis=0, return_index=True, return_inverse=True)
    tri = one.reshape(-1, 3)
    fine_ = np.isin(s, list(keep)) | (t[:, 0] == N_('plaster')) & (bl.max((1, 2)) > .02) & (p[:, :, 2].max(1) < -3.2)      # and the dye on the wall
    soft = np.isin(t[:, 0], SOFT_ONES) & ~fine_
    go = lambda q, *a: np.asarray(fairly(P[first], U[first] * .5, B[first] * .3, tri[q], *a)).reshape(-1, 3)
    q = np.concatenate([tri[fine_], go(soft, .006, .005, .0019), go(~soft & ~fine_, .006, .0035)])
    f = first[q]
    return P[f], U[f], t[f[:, 0] // 3], B[f], s[f[:, 0] // 3]


FAIR = .024                                               # how far a thing may be off, as a share of its length
WEAK = {'room': 26500, 'cloth': 7000, 'Drum': 1200, 'Lump': 160}      # triangles for a weak phone


def bake(b, quick, weak, t0):
    """what is built, lit and thinned: {name: (v, n, uv, c, w, tri)}, corners in place. weak: b was built with plainer.strokes, only the light and the last crumbs are left to do"""
    import plainer
    import make
    from thin import fairly, lengths, thinner, used
    whole = []                                                  # (name, p, u, tiles, blend, smooth, extra)
    longest = 1.6 if weak else .60 if quick else .46

    def add(name, bag, off=(0, 0, 0), extra=None, cut=longest):
        p, u, t, bl, s = bag.all()
        if name != 'water':
            p, u, t, bl, s = slim(p, u, t, bl, s, set(getattr(bag, 'fine', ())) | set(getattr(Bag, 'fine', ())))
        p, u, bl, t, s = fine(p + np.asarray(off, float), u, bl, t, s, cut)
        whole.append([name, p, u, t, bl, s, extra])
    add('room', b)
    for i, (c, out, top) in enumerate(b.cloths):
        if c.wets:                                              # wool that has been in the vat up to its middle
            y, tile, _ = c.wets[0]
            c.soil(lambda p, f, t: (1.4 * step(y + .10, y - .06, p[:, 1] + .05 * SOFT(p, .06)), None), tile)
        add('cloth', c, extra=(out, top), cut=9.)
    add('Drum', b.wheel, DRUM)
    for i, (u, at) in enumerate(b.lumps):
        add('Lump_%d' % i, u, at)
    for k in sorted(set(b.kinds)):
        w = Bag(1)
        for j, kk in enumerate(b.kinds):
            if kk == k:
                w.p.append(b.water.p[j]), w.u.append(b.water.u[j]), w.t.append(b.water.t[j]), w.b.append(b.water.b[j]), w.s.append(b.water.s[j])
        add('water', w, extra=k, cut=.5)
    p, u, t, bl, s = (np.concatenate([w[i] for w in whole]) for i in range(1, 6))
    print('%d for the light, %.0f s' % (len(p), time.time() - t0), flush=True)
    horn = t[:, 0] == N_('horn')
    q = np.where(horn[:, None, None], p * .001 - [0, 90, 0], p)      # thin horn lets the flame through: for the light it is not there
    l = light.shine(q, u, t, bl, s, b.lamps, b.doors, 24 if quick else 64 if weak else 128, 1 if quick else 3)
    l[horn] = (.16, 0, 0)
    l = lights.glow(b, p, t, l)
    l[t[:, 0] == N_('glow')] = (0, .9, 0)
    e = b.marks['embers'][0]
    k = (t[:, 0] == N_('coal')) & (np.linalg.norm(p.mean(1) - e, axis=1) < .48)
    r = np.random.default_rng(5)
    l[k, :, 2] += .2 + 1.2 * np.clip(1 - np.hypot(p[k][..., 0] - e[0], p[k][..., 2] - e[2]) / .38, 0, 1) * r.uniform(.3, 1.4, (k.sum(), 1))
    k = (t[:, 0] == N_('copper')) & (p.mean(1)[:, 1] > .80)
    l[k, :, 2] *= .10
    n0, out = 0, {}
    print('lit, %.0f s' % (time.time() - t0), flush=True)
    ups = lambda v: np.zeros_like(v) + [0, 1, 0]
    for name, P, U, T, B, S, extra in whole:
        L = l[n0:n0 + len(P)]
        n0 += len(P)
        if name == 'Drum':
            L = all_round(P, L)
        v, uv, c, w, tri = corners(P, U, B, T, S, L, 9. if weak else .10)
        if name != 'water' and weak:
            many = len(b.cloths) if name == 'cloth' else 1
            goal = WEAK[name.split('_')[0]] / many
            a = np.concatenate([c, w[:, 1:]], 1) * [.12, .12, .30, .30, .12]
            soft, big = np.isin(T[:, 0], SOFT_ONES + [N_(k) for k in ('leather', 'foam', 'coal')]) & (S != 0), np.isin(T[:, 0], [N_('plaster'), N_('straw'), N_('mud')])
            go = lambda q, off, fair: plainer.loosely(v, uv * .3, a, tri[q], off, fair) if q.any() else tri[:0]
            look = lambda t_: t_[seen(v[t_], b, step_=.8)] if name == 'room' else t_
            firm = np.concatenate([np.asarray(thinner(v, uv * .2, a * .5, tri[big], .035)).reshape(-1, 3) if big.any() else tri[:0], look(np.asarray(fairly(v, uv * .4, a * .12, tri[~soft & ~big], .012, .016)).reshape(-1, 3))])      # these were made with few corners, they need nearly every one
            for k in (1., 1.4, 1.9, 2.6, 3.4):                      # cloth a little rougher all over until it is light enough
                t_ = np.concatenate([firm, look(go(soft, .012 * k, .030 * k))])
                if len(t_) <= goal:
                    break
            if name == 'room':
                print('cloth for a weak phone off by %.1f times, %d of %d triangles are firm' % (k, len(firm), len(t_)), flush=True)
            if name == 'room':                                  # crumbs under the size of an egg are no more than a dot on a phone
                t_ = t_[lengths(v, t_) > .065]
            tri, v, uv, c, w = used(t_, v, uv, c, w)
        elif name != 'water':
            small = np.isin(T[:, 0], [N_('rope')]) | np.isin(S, list(set(getattr(b, 'fine', ())) | set(getattr(Bag, 'fine', ()))))
            soft = np.isin(T[:, 0], SOFT_ONES) & ~small          # both sides of a cloth move together, so its thickness says nothing about how far
            dyed = T[:, 0] == N_('plaster')                          # walls in one piece, else light shines through the joints, and what splashed on them has its own outline
            high = v[tri][..., 1].min(1) > 2.1                       # nobody's eyes come nearer than a metre to that
            a = np.concatenate([c, w[:, 1:]], 1) * [.40, .28, .30, .30, .40]
            got = [make.thin(v, uv, c, w, tri[q], .009 * k, small[q], None, FAIR * k) for q, k in ((~soft & ~high & ~dyed, 1.), (~soft & high & ~dyed, 2.), (dyed, .12)) if q.any()]
            for q, how in ((soft & ~high, (.024, .042, .0085)), (soft & high, (.026, .055, .013))):
                t_ = np.asarray(fairly(v, uv * .5, a, tri[q], *how)).reshape(-1, 3) if q.any() else ()
                if len(t_):
                    t_, *rest = used(t_, v, uv, c, w)
                    got.append((*rest, t_))
            o = np.cumsum([0] + [len(g[0]) for g in got])
            tri = np.concatenate([g[4] + k for g, k in zip(got, o)])
            v, uv, c, w = (np.concatenate([g[k] for g in got]) for k in range(4))
        if name == 'room' and not weak:                         # only now: a thing with a hole in its back can't be thinned well
            ok = seen(v[tri], b, step_=.8 if quick else .45)
            tri, v, uv, c, w = used(tri[ok], v, uv, c, w)
        n = ups(v)
        if name in ('room', 'Drum'):
            v, uv, c, w, tri, n = gloss.bends(v, uv, c, w, tri)
        if name == 'cloth':                                     # how far below its line, and which way it swings, travel in the normal
            a = np.clip((extra[1] - v[:, 1]) / 2.5, 0, 1) * .9 * math.pi
            n = np.stack([np.sin(a) * extra[0][0], np.cos(a), np.sin(a) * extra[0][2]], 1)
        if name == 'water':
            w = np.stack([w[:, 0], np.full(len(v), float(extra))], 1)
        if name == 'Drum':
            v = v - DRUM
        if name.startswith('Lump'):
            v = v - b.lumps[int(name[-1])][1]
        out.setdefault(name, []).append((v, n, uv, c, w, tri))
    whole = {}
    for name, parts in out.items():
        o = np.cumsum([0] + [len(q[0]) for q in parts])
        whole[name] = (*(np.concatenate([q[k] for q in parts]) for k in range(5)), np.concatenate([q[5] + k for q, k in zip(parts, o)]))
        print('%-8s %6d triangles %6d corners%s' % (name, len(whole[name][5]), len(whole[name][0]), ' for a weak phone' if weak else ''))
    return whole


def main(quick, only=''):
    from sdfkit import Glb
    import plainer
    t0 = time.time()
    b = build()
    glb = Glb(2048)
    for name, (v, n, uv, c, w, tri) in bake(b, quick, False, t0).items():
        glb.add(name.capitalize(), v, n, uv, tri, glb.material(name.split('_')[0].lower()), colours=c, uv2=w)
    with plainer.strokes():
        for name, (v, n, uv, c, w, tri) in bake(build(), quick, True, t0).items():
            if name != 'water':
                glb.add(name.capitalize() + '_Weak', v, n, uv, tri, glb.material(name.split('_')[0].lower()), colours=c, uv2=w)
    glb.save(os.path.join(OUT, 'inside.glb'))
    json.dump(dict(marks={k: [[round(float(x), 4) for x in a], round(d, 2)] for k, (a, d) in b.marks.items()}, solid=b.solid, lamps=[dict(at=[float(x) for x in q.at], power=float(q.power), kind=q.kind) for q in b.lamps],
                   inside=[2 * W, 2 * D], high=H, ridge=RIDGE, lumps=[[round(float(x), 4) for x in at] for _, at in b.lumps], drum=[float(x) for x in DRUM]), open(os.path.join(OUT, 'inside.json'), 'w'), separators=(',', ':'))
    json.dump(dict(solid=b.solid), open(os.path.join(HERE, '..', '..', 'game', 'shops', 'washer.json'), 'w'), separators=(',', ':'))      # where feet stop, for village_land.gd
    print('%.0f s' % (time.time() - t0))


if __name__ == '__main__':
    main('--quick' in sys.argv)
