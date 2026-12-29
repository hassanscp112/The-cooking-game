"""Where the fields of the farm meadow lie: hills, brook, lane, and for every spot what grows there and which way it was ploughed.
Long narrow strips that bend like a drawn-out S, side by side: so fields looked when a team of eight oxen drew the plough and turned in a wide bow."""
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from scipy.spatial import Voronoi, cKDTree

from landkit import FAR, NEAR, at, curve, line_far, noise, step

# what grows: the numbers in the map of fields (game/lands/looks/meadow.gd has a row for each)
PASTURE, WHEAT, BARLEY, HAY, MOWN, EARTH, FLAX, BEANS, POPPIES, STUBBLE, WOOD, ROUGH, MARSH, VERGE, PATH, SHORE = range(16)
TALL = {WHEAT: .60, BARLEY: .52, FLAX: .36, BEANS: .58}         # how high the closed body of a crop stands, its ears stand over it

BROOK = curve([(2100, -560), (1500, -400), (1000, -440), (640, -300), (440, -236), (300, -150), (196, -98), (112, -66), (60, -86), (22, -74), (-32, -56), (-92, -82), (-160, -66), (-250, -100), (-380, -62), (-560, -122), (-800, -90), (-1200, -190), (-1600, -120), (-2100, -160)], 3.)
LANE = curve([(128, 330), (104, 262), (76, 205), (40, 150), (-14, 112), (-64, 82), (-84, 44), (-58, 10), (-6, -8), (30, -36), (24, -74), (0, -106), (-8, -150), (22, -206), (66, -262)], 1.)
LANE2 = curve([(66, -262), (138, -318), (180, -420), (222, -545), (168, -672), (214, -745), (166, -815), (190, -905), (118, -985), (28, -1030), (70, -1110), (62, -1220), (40, -1320)], 4.)      # it winds up the hill where it is least steep
LANE3 = curve([(128, 330), (192, 440), (204, 540), (222, 620), (262, 740), (320, 900)], 4.)
CROWN = np.array([-150., -650.])                             # the hill with the beeches
OAK = np.array([44., 98.])                                   # the old oak by the lane
FORD = np.array([24., -74.])
E1 = curve([(-84, 44), (-128, 56), (-190, 42), (-262, 60), (-420, 36)], 2.)      # under the wheat
E2 = curve([(-14, -5), (34, 16), (92, 22), (160, 6), (262, 26), (420, 6)], 2.)    # between the meadow and the hay on the flat
E3 = curve([(-420, -300), (-262, -262), (-120, -276), (66, -262), (180, -286), (262, -270), (420, -330)], 2.)      # over the strips beyond the brook
STEPS_FAR = 2048


def heights(p):
    x, z = p[..., 0], p[..., 1]
    d, _, side = line_far(p, BROOK)
    q = p + np.stack([60 * noise(p, 520, 5, 3), 60 * noise(p, 520, 6, 3)], -1)
    north = 7 * step(4, 90, d) + 30 * step(60, 420, d) + 26 * step(330, 760, d)
    south = 9 * step(4, 80, d) + 13 * step(60, 230, d) + 26 * step(260, 900, d) + 22 * step(900, 1700, d)
    is_n = z < BROOK_Z(x)
    h = np.where(is_n, north, south)
    h = h + (18 * noise(q, 820, 7, 3) + 5 * noise(q, 260, 8, 3)) * step(60, 420, d)
    r = np.hypot(q[..., 0] - CROWN[0], (q[..., 1] - CROWN[1]) * 1.25)
    h += 34 * np.exp(-(r / 190) ** 2)
    # little dry side valleys that run down to the brook
    for c, w, deep in ((curve([(-420, -90), (-470, -260), (-420, -430), (-330, -600)], 8.), 85, 15), (curve([(330, -170), (330, -330), (240, -470), (170, -640), (190, -820)], 8.), 95, 17),
                       (curve([(300, -140), (330, 60), (420, 240)], 8.), 80, 9), (curve([(-330, -70), (-370, 90), (-320, 260), (-420, 420)], 8.), 90, 11)):
        dv, _, _ = line_far(p, c)
        h -= deep * np.exp(-(dv / w) ** 2) * step(20, 200, d)
    # behind the crown it goes down, and then up to the long ridge at the end of the land
    back = step(-820, -1120, q[..., 1])
    h -= 34 * back * (1 - step(-1250, -1900, q[..., 1]))
    ridge = q[..., 1] + 160 * noise(p, 900, 9, 3)
    h += 104 * step(-1280, -1850, ridge) * (.80 + .35 * noise(p, 700, 10, 3))
    h += 60 * step(1000, 1900, np.abs(x + 200)) * (.6 + .6 * noise(p, 800, 11, 3))
    return np.maximum(h, 0) + .4


def BROOK_Z(x):
    i = np.argsort(BROOK[:, 0])
    return np.interp(x, BROOK[i, 0], BROOK[i, 1])


def profile(h, line, gap, most=.075, ford=None):
    """the way's own height: soft, never steeper than a horse with a cart likes it"""
    y = ndimage.gaussian_filter1d(at(h, line, FAR), 14 / gap, mode='nearest')
    pin = None if ford is None else int(np.hypot(*(line - ford).T).argmin())
    up = np.arange(len(y)) * gap * most
    for _ in range(3):                                         # cut the tops and fill the hollows by the same amount until no step is too steep
        lo = np.minimum.accumulate(y + 0 * up - up)[::1] + up
        lo = np.minimum(lo, np.minimum.accumulate((y - up[::-1])[::-1])[::-1] + up[::-1])
        hi = np.maximum.accumulate(y + up) - up
        hi = np.maximum(hi, np.maximum.accumulate((y + up[::-1])[::-1])[::-1] - up[::-1])
        y = (lo + hi) / 2
        if pin is not None:                                    # through the water it runs level
            away = np.maximum(np.abs(np.arange(len(y)) - pin) * gap - 4, 0)
            y = np.clip(y, .10 - away * most, .10 + away * most)
        y = ndimage.gaussian_filter1d(y, 4 / gap, mode='nearest')
    return y


def ring(*lines):
    return [tuple(q) for l in lines for q in l]


def strips(p, mid, turn, luck, crops, wide=(13, 25), bow=11.):
    """which crop: strips side by side, each a little wider or narrower, that bend like an S"""
    g = np.random.default_rng(luck)
    c, s = np.cos(turn), np.sin(turn)
    q = p - mid
    v, u = q[..., 0] * c + q[..., 1] * s, -q[..., 0] * s + q[..., 1] * c
    u = u + bow * np.sin(np.clip(v / 150, -1.4, 1.4) * np.pi * .62) + 2.2 * noise(np.stack([v, 0 * v + luck], -1), 60, 77, 2)
    edges = np.cumsum(g.uniform(*wide, 90)) - 45 * sum(wide) / 2
    k = np.searchsorted(edges, u)
    row = np.empty(92, int)
    for i in range(92):
        row[i] = g.choice([o for o in crops if i == 0 or o != row[i - 1]] or crops)
    near_edge = np.minimum(np.abs(u - edges[np.clip(k, 0, 89)]), np.abs(u - edges[np.clip(k - 1, 0, 89)]))
    return row[k], near_edge, k


class Fields:
    def __init__(self):
        a = (np.arange(STEPS_FAR) + .5) / STEPS_FAR * FAR - FAR / 2
        self.p_far = np.stack(np.meshgrid(a, a), -1)
        a = (np.arange(1024) + .5) / 1024 * NEAR - NEAR / 2
        self.p_near = np.stack(np.meshgrid(a, a), -1)
        g = np.random.default_rng(8)
        # squares of land with seeds pushed about
        gap = 215.
        i, j = np.meshgrid(np.arange(-11, 12), np.arange(-11, 12))
        self.seeds = np.stack([i.ravel() + .5 * (j.ravel() % 2), j.ravel() * .92], 1) * gap + g.uniform(-62, 62, (i.size, 2))
        self.warp = lambda p: p + np.stack([34 * noise(p, 330, 61, 2), 34 * noise(p, 330, 62, 2)], -1)
        self.kind = g.choice([PASTURE, WHEAT, -1, HAY, MOWN, ROUGH, BARLEY], len(self.seeds), p=[.30, .07, .36, .11, .08, .04, .04])
        self.luck = g.integers(1, 9999, len(self.seeds))
        self.turn = g.uniform(0, np.pi, len(self.seeds))

    def hand(self, p):
        """the fields round the lane, laid by hand: number of the field, or -1"""
        wide = FAR if p.shape[0] == STEPS_FAR else NEAR
        n = p.shape[0]
        im = Image.new('I', (n, n), 0)
        d = ImageDraw.Draw(im)
        dot = lambda pts: [((x / wide + .5) * n, (z / wide + .5) * n) for x, z in pts]
        bend = int(np.hypot(*(LANE - [-84, 44]).T).argmin())
        low = int(np.hypot(*(LANE - [-14, -5]).T).argmin())
        ford = int(np.hypot(*(LANE - FORD).T).argmin())
        b_ford = int(np.hypot(*(BROOK - FORD).T).argmin())
        top = int(np.hypot(*(LANE - [66, -262]).T).argmin())
        west, east = BROOK[b_ford:][BROOK[b_ford:, 0] > -440], BROOK[:b_ford + 1][BROOK[:b_ford + 1, 0] < 460]
        e3_mid = int(np.hypot(*(E3 - [66, -262]).T).argmin())
        d.polygon(dot(ring(LANE[:bend + 1], E1, [(-460, 210), (-300, 330), (-80, 380)])), fill=1)             # the wheat
        d.polygon(dot(ring(LANE[:low + 1], E2, [(440, 160), (300, 262), (190, 330)])), fill=2)                  # the meadow
        d.polygon(dot(ring(LANE[low:ford + 1], east[::-1], E2[::-1])), fill=3)                                  # hay on the flat by the water
        d.polygon(dot(ring(LANE[bend:ford + 1], west, E1[::-1])), fill=4)                                        # pasture in ridges
        d.polygon(dot(ring(LANE[ford:top + 1], E3[:e3_mid + 1][::-1], west[::-1])), fill=5)                      # strips beyond the brook, left of the lane
        d.polygon(dot(ring(LANE[ford:top + 1], E3[e3_mid:], east)), fill=6)                                      # and right of it
        return np.asarray(im) - 1

    def crops(self, p):
        """for places (n, n, 2): what grows, how it was ploughed (0 to pi), luck of the field 0 to 7, metres to the field's edge inside strips"""
        n = p.shape[0]
        q = self.warp(p)
        dist, cell = cKDTree(self.seeds).query(q.reshape(-1, 2), k=2)
        cell = cell[:, 0].reshape(n, n)
        what = self.kind[cell]
        turn = self.turn[cell]
        luck = self.luck[cell] % 8
        far = np.full((n, n), 99.)
        for c in np.unique(cell):
            m = cell == c
            if self.kind[c] == -1:
                g = np.random.default_rng(self.luck[c])
                w, e, k = strips(p[m], self.seeds[c], self.turn[c], int(self.luck[c]), list(g.choice([WHEAT, WHEAT, BARLEY, BARLEY, BEANS, BEANS, FLAX, EARTH, STUBBLE, STUBBLE, POPPIES, PASTURE, PASTURE, HAY, WHEAT], 5, replace=False)))
                what[m], far[m], luck[m] = w, e, (luck[m] + k) % 8
        hand = self.hand(p)
        for i, (w, t) in enumerate(((WHEAT, .35), (HAY, .8), (MOWN, .22), (PASTURE, 1.62))):
            m = hand == i
            what[m], turn[m], luck[m], far[m] = w, t, (3, 5, 2, 4)[i], 99
        for i, mid, t, s, crops in ((4, (-120, -170), 1.52, 41, [BARLEY, WHEAT, FLAX, EARTH, BEANS]), (5, (130, -180), 1.36, 45, [FLAX, STUBBLE, WHEAT, POPPIES, BARLEY, BEANS])):
            m = hand == i
            w, e, k = strips(p[m], np.array(mid, float), t, s, crops, (12, 22), 9.)
            what[m], turn[m], luck[m], far[m] = w, t, k % 8, e
        d, _, _ = line_far(p, BROOK)
        x, z = p[..., 0], p[..., 1]
        wood = (step(-1330, -1420, z + 90 * noise(p, 300, 63, 3)) * step(-1720, -1640, z + 60 * noise(p, 300, 64, 3)) > .5) & (noise(p, 420, 65, 3) > -.32)
        wood |= (noise(p, 330, 66, 3) > .46) & (np.hypot(x, z) > 420)
        wood |= (z > 620 + 120 * noise(p, 400, 67, 3)) & (noise(p, 380, 68, 3) > -.25)
        r = np.hypot(x - CROWN[0], (z - CROWN[1]) * 1.2) + 14 * noise(p, 60, 69, 2)
        what = np.where(wood, WOOD, what)
        what = np.where(r < 105, PASTURE, what)
        what = np.where(r < 46, WOOD, what)
        width = 4.6 + 2.6 * noise(p, 45, 70, 2)
        what = np.where(d < np.maximum(width, 3.4), MARSH, what)
        return what, turn, luck, far, d

    def finish(self, p, what, wide_px):
        """verges and ways over it"""
        dl, sl, side = line_far(p, LANE)
        verge = 3.5 + 1.0 * noise(p, 14, 71, 2)
        what = np.where(dl < verge, VERGE, what)
        for l, w in ((LANE, 1.55), (LANE2, 1.7), (LANE3, 1.7)):
            dd = dl if l is LANE else line_far(p, l)[0]
            what = np.where((dd < 3.4) & (l is not LANE), VERGE, what)
            if wide_px:
                what = np.where(dd < w, PATH, what)
        return what, dl, sl, side

    def edges(self):
        """hedges: lines between squares of land, bent like them. Gives [(line, how high)]"""
        v = Voronoi(self.seeds)
        g = np.random.default_rng(12)
        out = []
        for (a, b), r in zip(v.ridge_points, v.ridge_vertices):
            if -1 in r or g.random() > .74:
                continue
            q0, q1 = v.vertices[r[0]], v.vertices[r[1]]
            long = np.hypot(*(q1 - q0))
            if long < 30 or np.abs([q0, q1]).max() > 1700:
                continue
            q = q0 + (q1 - q0) * np.linspace(0, 1, max(int(long / 9), 2))[:, None]
            p = q.copy()
            for _ in range(8):
                p = q - (self.warp(p) - p)
            out.append(p)
        return out
