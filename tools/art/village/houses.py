"""The houses of the village, each one by hand. All of them wear their roof like a hood: straw pulled low over the door. A house's own frame: see layout.json."""
import numpy as np

import plan as at
from kit import step, tube
from shapes import ONE, Hood, Pile, beam, beam_box, door, pane, post, rect_walls, sheet, slab, stack

up3 = lambda x, y, z: np.array([x, y, z], float)


def gable(w, d, eave, rise, front=1.0, low_front=.35, side=.45, sharp=1.25, sway=0., droop=0., tail=(1.6, .35, 0.), peak=0., hump=.12, crest=.0, cowl=.0):
    """a hood whose opening is the front of the house. w, d: outer half width and half depth, eave: height of its lower rim, rise: from there to the ridge.
    front: how far its peak reaches out over the door, low_front: how far its lower corners do. sharp 1: a straight gable, 2: a round one.
    tail: how far it runs out behind the back wall, how high its end hangs (1 the ridge, 0 the eave) and how far to the side. peak: how much higher the peak in front stands
    hump: the ridge swells over the middle. crest: a fold along the ridge. cowl: the opening widens to the front"""
    B = .66
    def P(u, v):
        a = np.abs(v)
        k = np.clip((u - B) / (1 - B), 0, 1)
        f = 1 - step(0., .42, u)
        small = np.maximum((1 - k) ** .85, .07 + .10 * np.sin(np.pi * k) ** 2)
        swell = 1 + hump * np.sin(np.pi * np.minimum(u / B, 1)) + 0 * v
        end = eave + rise * tail[1]
        yr = eave + rise * swell + peak * f
        mid = eave + rise * (1.0 + (tail[1] - 1.0) * k ** 1.3)
        yr = np.where(k > 0, mid + .10 * (1 - k) * k, yr)
        ye = np.where(k > 0, eave + (end - .30 - eave) * k ** .75, eave)
        half = (w + side) * small + .10 * np.sin(np.pi * u) * (k <= 0) + cowl * f
        x = np.sign(v) * half * (a + .13 * np.sin(np.pi * a)) + sway * np.minimum(u / B, 1) ** 1.5 * (1 - a) * (1 - k) + tail[2] * k ** 1.6 + sway * k * (1 - k) * .5
        y = ye + (yr - ye) * (1 - a ** sharp) + crest * np.exp(-(a / .10) ** 2) * (1 - k) - droop * step(.55, 1., a) * np.sin(np.pi * u)
        z0 = d + low_front + (front - low_front) * (1 - a) ** .8
        zb = -d - .30
        z = np.where(k > 0, zb - tail[0] * k, z0 + (zb - z0) * np.minimum(u / B, 1))
        return x, y, z
    return P


def along(w, d, eave_f, eave_b, ridge, front=.7, back=.5, side=.5, sag=0., brows=(), rz=0., round_=1.35, ends=.75, lift=None):
    """a hood pulled over a long house: its ridge runs from side to side. brows: (x, how wide, how high) where the front rim is lifted over a door.
    sag: the ridge hangs in the middle. ends: how far down the ridge comes at both ends"""
    def P(u, v):
        x0 = (u * 2 - 1)
        a = np.abs(v)
        end = step(.62, 1., np.abs(x0))
        x = x0 * (w + side) * (1 - .06 * (1 - a) * end)
        rid = ridge - ends * end ** 1.5 - sag * np.cos(x0 * np.pi / 2) ** 2 + (0 if lift is None else lift(x))
        ef = eave_f + sum(h * np.exp(-((x - bx) / bw) ** 4) for bx, bw, h in brows)
        e = np.where(v < 0, ef, eave_b)
        y = e + (rid - e) * (1 - a ** round_)
        out = np.where(v < 0, d + front + .25 * sum(np.exp(-((x - bx) / bw) ** 4) for bx, bw, _ in brows), d + back)
        z = rz + np.where(v < 0, 1, -1) * (out - np.where(v < 0, 1, -1) * rz) * (a + .10 * np.sin(np.pi * a))
        return x, y, z
    return P


def half(h):
    return np.array(h['inside']) / 2 + h['wall']


# ------------------------------------------------------------ the three shops: their shells only. From the inner face of the walls inwards everything comes from tools/shops
def butcher(h):
    """the cold house: thick field stone half dug into the slope, a sod of grass for a hood, pulled down so far that no sun comes in"""
    p, (w, d) = Pile(), half(h)
    r = Hood(gable(w, d, 2.15, 1.95, 1.15, .55, .42, 1.75, .25, .0, (1.5, -.1, .4), .10, .12), 15, 17, .40, .07, 3)
    r.put(p['grass'], p['earth']), r.hem(p['straw'], .17)
    hangs(p, r)
    rect_walls(p['field'], h, r.under, None, False, low=-1.6, jambs=p['field'])
    stack(p['field'], (w - .7, -d + .9), 3.0, 4.75, .46, .32, 5, (.1, -.05))
    post(p['beam'], up3(-w - .20, -.05, d + .60), up3(-w - .10, 2.35, d + .42), .11, 1)
    post(p['beam'], up3(w + .18, -.6, d + .60), up3(w + .08, 2.35, d + .42), .12, 2)
    p.stops += [[up3(-w - .20, 0, d + .60), .13, None], [up3(w + .18, 0, d + .60), .14, None]]
    beam(p['wood'], up3(2.05, .86, d + .22), up3(.15, .86, d + .22), .46, .07)      # the board of the hatch
    lantern(p, up3(-.32, float(r.inn[0, 9][1]) - .18, d + .62))
    slab(p['stone'], up3(-1.55, -.02, d + .45), [1.9, .16, .9])
    p.stops.append([up3(w + .42, 0, -.325), .36, None])
    stone_channel(p, up3(-w - .08, .98, -.325), up3(-w + .47, .95, -.325)), stone_channel(p, up3(w - .3, .86, -.325), up3(w + .75, .80, -.325))
    return p


def stone_channel(p, a, b, wide=.34):
    """a trough of flat stones that carries water"""
    d = (b - a) / np.linalg.norm(b - a)
    side = np.cross(d, [0, 1, 0])
    beam_box(p['stone'], (a + b) / 2 - [0, .07, 0], d, np.cross(side, d), side, [np.linalg.norm(b - a), .08, wide])
    for k in (-1, 1):
        beam_box(p['stone'], (a + b) / 2 + side * k * wide / 2, d, np.cross(side, d), side, [np.linalg.norm(b - a), .20, .07])


def grocery(h):
    """an old tree grows out of its roof, vegetables grow on it"""
    p, (w, d) = Pile(), half(h)
    r = Hood(gable(w, d, 2.30, 3.0, 1.75, .65, .5, 1.28, -.35, .05, (2.2, .55, -.9), .45, .06, .22, .10), 21, 19, .32, .06, 7)
    r.put(p['straw']), r.hem(p['straw'])
    hangs(p, r)
    rect_walls(p['plaster'], h, r.under, None, False, jambs=p['beam'], foot=p['field'])
    for x in (-3.44, -1.25, .35, 3.05, 3.42):                      # uprights only, nothing crosses them
        beam(p['beam'], up3(x, .1, d + .02), up3(x, float(r.under(x, d)) + .05, d + .02), .17, .09)
    beam(p['wood'], up3(2.95, .86, d + .24), up3(.45, .86, d + .24), .50, .07)
    slab(p['stone'], up3(-2.15, -.03, d + .45), [1.9, .16, .9])
    lantern(p, up3(-.45, 2.95, d + .75), 1.1)
    post(p['iron'], up3(-.45, 2.94, d + .75), up3(-.45, float(r.under(-.45, d + .75)), d + .75), .012, 1, 4)
    p.stops.append([up3(.6, .10, d + 1.05), up3(2.7, .10, d + 1.05), .32])
    for k, x in enumerate((.8, 1.65, 2.5)):                         # crates stand on steps before the hatch
        slab(p['wood'], up3(x, .22 + .0 * k, d + 1.05), [.72, .40, .55], .06 * (k - 1))
    # beds on the sunny side of the roof: boards that hold earth
    n = r.n
    for i in (4, 6, 8):
        for k in (3,):
            a, b = r.out[i - 1, k - 1] * .5 + r.out[i - 1, k] * .5, r.out[i + 1, k - 1] * .5 + r.out[i + 1, k] * .5
            nn = n[i, k]
            dr = (b - a) / np.linalg.norm(b - a)
            beam_box(p['earth'], (a + b) / 2 + nn * .10, dr, nn, np.cross(dr, nn), [np.linalg.norm(b - a) * .80, .26, .62])
            low = np.cross(dr, nn)
            low = low if low[1] < 0 else -low
            beam_box(p['wood'], (a + b) / 2 + nn * .12 + low * .33, dr, nn, low, [np.linalg.norm(b - a) * .86, .36, .05])
    p.stops.append([up3(-w - 1.0, 0, .6), .30, None])
    a, b = up3(-w - 1.15, 0, .6), up3(-w + .75, 3.75, .5)            # the ladder up to them
    for z in (-.2, .2):
        post(p['wood'], a + [0, 0, z], b + [0, 0, z * .85], .035, 3, 5)
    for t in np.linspace(.08, .94, 11):
        post(p['wood'], a + (b - a) * t + [0, 0, -.23], a + (b - a) * t + [0, 0, .23], .02, 4, 4)
    stack(p['field'], (-w + .9, -d + .8), 3.5, 5.6, .38, .25, 9, (-.12, 0))
    x, z, rr = h['tree']                                             # the tree: its trunk stands inside, the crown is over the roof
    trunk = [up3(x - .02, 3.0, z + .02), up3(x, 3.6, z + .06), up3(x + .06, 4.3, z + .10), up3(x + .35, 5.8, z + .05)]
    bark = lambda q, t, k: np.tile(ONE, (len(q), 1))
    tube(p['bark'], trunk, [rr * .88, rr * .82, rr * .74, rr * .5], 9, 2., bark, .06, 5)
    g = np.random.default_rng(8)
    top = trunk[2]
    for k, (ax, rx, ry) in enumerate(((.3, 2.0, 2.0), (1.6, 1.8, 2.4), (2.7, 2.2, 1.7), (3.9, 1.9, 2.2), (5.2, 2.0, 1.8))):
        e = top + [np.cos(ax) * rx, ry, np.sin(ax) * rx]
        tube(p['bark'], [top + [0, -.3 + .3 * (k % 2), 0], (top + e) / 2 + [0, .25, 0], e], [.24, .15, .06], 6, 2., bark, .06, 20 + k, close=True)
        crown(p['moss'], e + [0, .3, 0], 1.75 + .35 * g.random(), 40 + k)
    crown(p['moss'], trunk[-1] + [0, 1.3, 0], 2.2, 60)
    return p


def crown(s, m, r, seed):
    """a clump of leaves, for the grey village only"""
    from kit import stone
    stone(s, np.asarray(m) - [0, r * .5, 0], np.array([r * 2, r * 1.35, r * 1.9]), seed, 2., lambda p, n: np.tile(ONE * [.55 + .45 * step(-.4, .9, n[1]), 1, 1, 1], (3, 1)), 0., 26)


def gear(h):
    """a dark barn for everything one cooks with. Its hood is shingled with old pans and lids, its chimney is a kettle"""
    p, (w, d) = Pile(), half(h)
    r = Hood(gable(w, d, 2.85, 3.2, 2.5, .8, .55, 1.38, .4, .0, (2.6, .20, 1.6), .75, .05, .25, .15), 21, 21, .24, .05, 11)
    r.put(p['wood']), r.hem(p['copper'], .13)
    hangs(p, r)
    rect_walls(p['wood'], h, r.under, None, False, jambs=p['beam'], foot=p['field'])
    for x in (-w + .1, -2.55, .75, 1.65, 3.75, w - .1):
        beam(p['beam'], up3(x, .1, d + .03), up3(x, float(r.under(x, d)) + .05, d + .03), .22, .10)
    g = np.random.default_rng(4)
    for i in range(1, len(r.out) - 2):                               # pans, lids and trays, laid like shingles
        for k in range(1, r.out.shape[1] - 2):
            if g.random() < .10:
                continue
            m = r.out[i:i + 2, k:k + 2].mean((0, 1))
            disc(p['copper' if g.random() < .6 else 'iron'], m + r.n[i, k] * (.05 + .03 * ((i + k) % 2)), r.n[i, k], .30 + .16 * g.random(), .05, 9, g.random() * 6)
    m = up3(3.6, 0, -2.75)                                          # the kettle: belly, spout with the smoke, lid
    y0 = 4.35
    ring = [(.34, y0 - .35), (.36, y0), (.80, y0 + .15), (.98, y0 + .55), (.86, y0 + 1.0), (.46, y0 + 1.28), (.40, y0 + 1.34), (.50, y0 + 1.40), (.16, y0 + 1.62), (.12, y0 + 1.80)]
    tube(p['copper'], [m + [0, y, 0] for _, y in ring], [q for q, _ in ring], 11, 2., lambda q, t, k: np.tile(ONE, (len(q), 1)), 0., 1, start=[1, 0, 0], close=True)
    tube(p['copper'], [m + [.8, y0 + .45, .1], m + [1.35, y0 + .75, .15], m + [1.55, y0 + 1.35, .15], m + [1.8, y0 + 1.7, .15]], [.22, .17, .13, .16], 8, 2., lambda q, t, k: np.tile(ONE, (len(q), 1)), 0., 2)
    beam(p['beam'], up3(.05, float(r.under(0., d + 1.2)) - .08, d + 2.05), up3(.05, float(r.under(0., d + .2)) - .08, d - .4), .20, .24)      # the hoist: a beam under the peak
    post(p['iron'], up3(.05, 3.6, d + 1.75), up3(.05, float(r.under(0., d + 1.2)) - .1, d + 1.75), .02, 1, 4)
    tube(p['copper'], [up3(.05, y, d + 1.75) for y in (3.02, 3.06, 3.30, 3.52, 3.58)], [.12, .30, .40, .36, .39], 10, 2., lambda q, t, k: np.tile(ONE, (len(q), 1)), 0., 3)
    slab(p['stone'], up3(-.9, -.03, d + .5), [3.4, .16, 1.0])
    lantern(p, up3(1.2, 2.75, d + .5), 1.2)
    beam(p['iron'], up3(1.2, 2.78, d), up3(1.2, 2.78, d + .62), .05)
    beam(p['wood'], up3(3.60, .86, d + .22), up3(1.80, .86, d + .22), .46, .07)
    return p


def disc(s, m, n, r, thick, sides=9, turn=0.):
    n = n / np.linalg.norm(n)
    a = np.cross(n, [0, 0, 1] if abs(n[2]) < .8 else [1, 0, 0])
    a /= np.linalg.norm(a)
    b = np.cross(n, a)
    an = turn + 2 * np.pi * np.arange(sides + 1) / sides
    e = m + (a * np.cos(an)[:, None] + b * np.sin(an)[:, None]) * r
    for i in range(sides):
        s.tris([[m + n * thick, e[i], e[i + 1]]], [[[.5, .5], [0, 0], [.2, 0]]], [np.tile(ONE, (3, 1))])


# ------------------------------------------------------------ the homes
def keeper(h):
    """the bridge keeper lives high and narrow and leans over the road; the long tip of the hood carries the lantern that shows the way"""
    p, (w, d) = Pile(), half(h)
    def P(u, v):
        x, y, z = gable(w, d, 4.15, 3.1, 1.0, .55, .42, 1.2, .0, .0, (2.4, -.45, .3), .1, .10, .15, .08)(u, v)
        k = step(.50, 0., u) * (1 - np.abs(v)) ** 1.6                  # the peak runs out into a long tip that bows down again
        return x + .55 * k, y + .55 * k - 1.1 * k ** 4, z + 1.5 * k ** 1.5
    r = Hood(P, 21, 17, .28, .05, 13)
    r.put(p['straw']), r.hem(p['straw'], .13)
    hangs(p, r)
    rect_walls(p['plaster'], h, r.under, {'front': [(-.9, .25, 0., 2.2), (.55, 1.35, 3.0, 3.9)], 'right': [(-.5, .4, 1.1, 1.9)]}, False, jambs=p['beam'], foot=p['field'])
    door(p, -.325, 1.15, 2.2, d - .18)
    pane(p, .95, 3.45, .8, .9, d - .15)
    quad_side(p, w - .15, 1.5, -.05, .8, .9)
    for x in (-w + .09, w - .09):                                    # below the long beam only the corners, above it only over the middle of the door and beside the window: never one over the other, no crosses
        beam(p['beam'], up3(x, .2, d + .03), up3(x, 2.54, d + .03), .17, .09)
    for x in (-.33, 1.60):
        beam(p['beam'], up3(x, 2.70, d + .03), up3(x, float(r.under(x, d)), d + .03), .15, .09)
    beam(p['beam'], up3(-w, 2.62, d + .06), up3(w, 2.62, d + .06), .20, .16)
    stack(p['field'], (-w + .1, -.5), -.6, 7.4, .62, .27, 15, (.35, .1))
    p.stops.append([up3(-w + .1, 0, -.5), .66, None])
    e = r.inn[0, 8]
    post(p['iron'], e + [0, -.42, -.1], e + [0, .05, -.1], .015, 1, 4)
    lantern(p, e + [0, -.42, -.1])
    lean = lambda v: v + np.stack([.028 * v[:, 1], 0 * v[:, 1], .072 * v[:, 1]], 1)      # straight, so that boards stay on their wall
    p.bend(lean)
    return p


def quad_side(p, x, y, z, w, h):
    from shapes import quad
    p.lamps.append((np.array([x + .5, y, z]), .45))
    quad(p['glow'], [[x, y - h / 2, z - w / 2], [x, y - h / 2, z + w / 2], [x, y + h / 2, z + w / 2], [x, y + h / 2, z - w / 2]], [[0, 0], [.2, 0], [.2, .2], [0, .2]], ONE, np.array([1., 0, 0]))


def hangs(p, *hoods):
    from scipy.ndimage import zoom
    p.hood = hoods[0]                                                # for the shops: ALL['grocery'](HOUSES['grocery']).hood.under(x, z) is how high its roof is from inside
    p.low += [zoom(k, (4, 4, 1), order=1).reshape(-1, 3) for r in hoods for k in (r.inn, r.out)]


def lantern(p, m, size=1.):
    """hangs from m: four panes of horn under a small roof"""
    c = lambda q, t, k: np.tile(ONE, (len(q), 1))
    s = size
    p.lamps.append((m - [0, .24 * s, 0], size))
    tube(p['iron'], [m, m - [0, .10 * s, 0]], [.02 * s, .15 * s], 6, 2., c, 0., 1, start=[1, 0, 0])
    tube(p['glow'], [m - [0, .10 * s, 0], m - [0, .34 * s, 0]], [.11 * s, .09 * s], 6, 2., c, 0., 1, start=[1, 0, 0])
    tube(p['iron'], [m - [0, .34 * s, 0], m - [0, .38 * s, 0]], [.12 * s, .10 * s], 6, 2., c, 0., 1, start=[1, 0, 0], close=True)


def sleeper(h):
    """long and low; its straw hangs down over its eyes, and only over the door it is pushed up a little"""
    p, (w, d) = Pile(), half(h)
    f = along(w, d, 1.42, .75, 4.15, .95, .85, .65, .45, [(1.35, 1.25, 1.24)], -.2, 1.45, .7)
    def P(u, v):                                                     # and one end runs out into the tip of a nightcap
        t = np.minimum(u / .74, 1)
        x, y, z = f(t, v)
        k = np.clip((u - .74) / .26, 0, 1)
        small = np.maximum((1 - k) ** .8, .10)
        cy = 2.6 + (.95 - 2.6) * k ** 1.7
        return x + 2.5 * np.sin(k * 1.9) / np.sin(1.9), np.where(k > 0, cy + (y - 2.6) * small + .35 * np.sin(np.pi * k), y), np.where(k > 0, z * small + .5 * k ** 1.5, z)
    r = Hood(P, 29, 17, .38, .07, 17)
    r.put(p['straw'])
    hangs(p, r)
    tip = r.out[-1].mean(0)
    from kit import stone
    stone(p['straw'], tip - [0, .30, 0], np.array([.62, .62, .62]), 5, 2., None, 0., 30)      # and on it a ball
    rect_walls(p['plaster'], h, r.under, {'front': [(.75, 1.95, 0., 1.98), (-2.4, -1.5, .75, 1.35)]}, False, jambs=p['beam'], foot=p['field'])
    door(p, 1.35, 1.2, 1.98, d - .18)
    pane(p, -1.95, 1.05, .9, .6, d - .15)
    for x in (.62, 2.08):
        beam(p['beam'], up3(x, .1, d + .02), up3(x, float(r.under(x, d)), d + .02), .17, .09)
    lantern(p, up3(2.35, 2.06, d + .26), .8)
    stack(p['field'], (-w + 1.6, -.35), 2.6, 5.1, .50, .34, 19, (-.15, 0))
    p.stops += [[up3(-2.75, .23, d + .5), up3(-1.05, .23, d + .5), .22], [tip * [1, 0, 1], .36, None]]
    slab(p['wood'], up3(-1.9, .42, d + .5), [2.1, .07, .42])         # the bench under the eave
    for x in (-2.75, -1.05):
        slab(p['wood'], up3(x, .19, d + .5), [.10, .42, .34])
    return p


def bees(h):
    """round like a hive: rope upon rope of straw. Its door has a small hood of its own"""
    p, R = Pile(), h['round'] + h['wall']
    c = lambda q, t, k: np.tile(ONE, (len(q), 1))
    y, path, rad = 2.02, [], []
    n = 11
    for i in range(n):                                               # each rope a bulge
        t0, t1 = i / n, (i + 1) / n
        for t, out in ((t0 + .012, -.03), ((t0 + t1) / 2, .09), (t1 - .012, -.03)):
            a = t * 1.52
            path.append(up3(.35 * t ** 2, y + 3.55 * np.sin(a), -.12 * t ** 2)), rad.append(max((R + .62) * np.cos(a) ** .8 + out, .10))
    tube(p['straw'], path, rad, 20, 2., c, .012, 21, start=[1, 0, 0], close=True)
    p.low.append(np.array([[(R + q) * np.cos(a), y, (R + q) * np.sin(a)] for a in np.linspace(0, 2 * np.pi, 90) for q in (.1, .35, .62)]))
    ring = [[(R + .62) * np.cos(a), y + .02, (R + .62) * np.sin(a)] for a in np.linspace(0, 2 * np.pi, 21)]
    inn = [[(R - .1) * np.cos(a), y + .45, (R - .1) * np.sin(a)] for a in np.linspace(0, 2 * np.pi, 21)]
    sheet(p['straw'], np.stack([ring, inn], 1).astype(float), np.array([0, -1., 0]), c=np.tile([.6, 0, 0, 0], (21, 2, 1)))
    a = np.linspace(0, 2 * np.pi, 25)
    a0 = np.pi / 2
    da = .62 / R
    ks = np.concatenate([np.linspace(a0 + da, a0 + 2 * np.pi - da, 23)])
    lo, hi = [[R * np.cos(k), -.7, R * np.sin(k)] for k in ks], [[R * np.cos(k), 2.55, R * np.sin(k)] for k in ks]
    P = np.stack([lo, hi], 1).astype(float)
    sheet(p['plaster'], P, P * [1, 0, 1])
    lo, hi = [[(R + .09) * np.cos(k), -.8, (R + .09) * np.sin(k)] for k in ks], [[(R + .09) * np.cos(k), .42, (R + .09) * np.sin(k)] for k in ks]
    P = np.stack([lo, hi], 1).astype(float)
    sheet(p['field'], P, P * [1, 0, 1])
    door(p, 0., 1.24, 2.05, R - .22, arch=.35)
    for x in (-.70, .70):
        beam(p['beam'], up3(x, -.1, R - .02), up3(x, 2.15, R - .02), .18, .18)
    r = Hood(gable(.75, .55, 2.16, .85, .6, .3, .28, 1.5, 0, 0, (.5, .6, 0.)), 9, 9, .16, .03, 23)
    q = Pile()
    r.put(q['straw']), r.hem(q['straw'], .09)
    q.bend(lambda v: v + [0, 0, R - .05])
    q.into(p, np.eye(4))
    quad_side(p, R + .02, 1.25, .1, .5, .5)
    lantern(p, up3(.98, 2.24, R + .22), .8)
    p.stops.append([up3(-R - .97, 1.2, .8), up3(-R - .1, 1.2, 2.6), .28])
    slab(p['wood'], up3(-R - .55, .62, 1.7), [.5, .07, 2.4], .45)     # a bank with three real hives
    for x, z in ((-R - .72, 1.33), (-R - .38, 2.05)):                # its legs stand between the hives, never under one: with the board that would draw a cross
        slab(p['wood'], up3(x, .3, z), [.40, .60, .34], .45)
    for k, (x, z) in enumerate(((-R - .85, .95), (-R - .55, 1.7), (-R - .2, 2.4))):
        pts = [(.24, .66), (.27, .80), (.25, .94), (.20, 1.06), (.10, 1.16)]
        tube(p['straw'], [up3(x, y_, z) for _, y_ in pts], [q_ for q_, _ in pts], 9, 2., c, .02, 30 + k, start=[1, 0, 0], close=True)
    return p


def two(h):
    """two neighbours under one roof who do not agree: one half combed and sharp, the other shaggy, lower and full of tufts"""
    p, (w, d) = Pile(), half(h)
    m = .4                                                           # where one ends and the other begins
    def part(x0, x1, eave, ridge, sharp, rough, seed, brow, thick, over, nu):
        W = (x1 - x0) / 2
        f = along(W, d, eave, 1.75, ridge, over, .55, .0, .0, [brow], 0., sharp, .0)
        def P(u, v):
            x, y, z = f(u, v)
            return x + (x0 + x1) / 2, y, z
        return Hood(P, nu, 15, thick, rough, seed)
    neat = part(-w - .5, m + .05, 1.95, 4.95, 1.12, .012, 31, (-2.05 - (-w - .5 + m + .05) / 2, 1.0, .45), .26, .6, 11)
    wild = part(m - .05, w + .7, 1.55, 4.45, 1.5, .15, 33, (2.55 - (w + .7 + m - .05) / 2, 1.05, .85), .46, .95, 15)
    neat.put(p['straw']), wild.put(p['straw']), hangs(p, neat, wild)
    def under(x, z):
        y = np.where(np.asarray(x) < m, neat.under(x, z), wild.under(x, z))
        return float(y) if y.ndim == 0 else y
    rect_walls(p['plaster'], h, under, {'front': [(-2.65, -1.45, 0., 2.1), (-.85, -.15, 1.1, 1.8), (1.95, 3.15, 0., 2.05)], 'left': [(-.4, .4, 1.1, 1.9)]}, False, jambs=p['beam'], foot=p['field'])
    door(p, -2.05, 1.2, 2.1, d - .18), door(p, 2.55, 1.2, 2.05, d - .18, arch=.4)
    pane(p, -.5, 1.45, .7, .7, d - .15)
    lantern(p, up3(1.5, 1.75, d + .35), .85)
    for x in (-w + .09, -2.78, -1.32, m, 3.3):
        beam(p['beam'], up3(x, .1, d + .02), up3(x, float(under(x, d)), d + .02), .17, .09)
    stack(p['field'], (-w + 1.2, -.5), 3.2, 6.3, .36, .30, 35, (-.35, 0), 7)      # their chimneys lean away from each other
    stack(p['field'], (w - 1.0, -.6), 2.6, 5.6, .52, .30, 36, (.55, .1))
    return p


def washer(h):
    """washes the hoods of everybody. Its own is turned up at the front like one that got wet"""
    p, (w, d) = Pile(), half(h)
    def P(u, v):
        x, y, z = gable(w, d, 2.15, 2.6, 1.0, .65, .45, 1.42, .35, .0, (1.9, 1.35, .7), .0, .06, .12, .12)(u, v)
        k = step(.13, 0., u)
        return x * (1 + .06 * k), y + .55 * k * (1 - .35 * np.abs(v)), z + .02 * k
    r = Hood(P, 21, 17, .30, .05, 41)
    r.put(p['straw']), r.hem(p['straw'], .13)
    hangs(p, r)
    rect_walls(p['plaster'], h, r.under, {'front': [(-1.75, -.55, 0., 2.1), (.45, 1.25, 1.0, 1.85)], 'back': [(-.4, .5, 1.1, 1.8)]}, False, jambs=p['beam'], foot=p['field'])
    door(p, -1.15, 1.2, 2.1, d - .18)
    pane(p, .85, 1.42, .8, .85, d - .15)
    for x in (-w + .09, w - .09):
        beam(p['beam'], up3(x, .1, d + .02), up3(x, float(r.under(x, d)), d + .02), .17, .09)
    stack(p['field'], (w - .5, -.9), 2.2, 5.5, .40, .27, 43, (.1, .2))
    p.stops.append([up3(1.6, 0, d + 1.15), .58, .58])
    c = lambda q, t, k: np.tile(ONE, (len(q), 1))
    tube(p['wood'], [up3(1.6, y, d + 1.15) for y in (0., .5, .58)], [.50, .60, .60], 11, 2., c, 0., 5, start=[1, 0, 0])      # the tub
    tube(p['stone'], [up3(1.6, .46, d + 1.15), up3(1.6, .47, d + 1.15)], [.56, .02], 11, 2., c, 0., 5, start=[1, 0, 0])
    return p


ALL = dict(butcher=butcher, grocery=grocery, gear=gear, keeper=keeper, sleeper=sleeper, bees=bees, two=two, washer=washer)
