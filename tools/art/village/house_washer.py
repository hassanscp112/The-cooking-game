"""The washer's house. Its measures are in house_washer.json, its place in layout.json. outside(h) gives a Pile in the frame of the house: zero on the
floor in the middle, +z out of the front, +x to the right for whoever looks at the front from the street.
Its roof is a hood that got wet: the front rim is turned up, over the water wheel the hem is lifted, and behind the house its tip has been wrung out and still drips.
A spring in a stone feeds a channel along the wall; a small wheel with clay jars stands in it, fills the gutter for the basin in front and turns the drum inside.
What moves (wheel, hoods and sheets on the lines) is made by tools/shops/room_washer.py and hung up by game/village/washer/washer.gd."""
import numpy as np

import craft
import plan as at
import plants
from craft import barrel, basket, bench, bracket, broom, bucket, climber_on, firewood, lid, pot, rope, small, turned
from houses import gable, grass_on, half, hangs, lantern, up3
from kit import step, stone, tube
from plants import clump
from shapes import ONE, PLAIN, Hood, Pile, beam, beam_box, post, quad, rect_walls, sheet, slab, stack, wall

LOW = -.35                                                       # the ground round it, seen from its floor
WHEEL = dict(x=-5.45, y=1.10, z=1.75, r=1.42, wide=.34)          # its axle goes through the wall, room_washer.AXLE
SPOUT = (1.72, 1.18)                                             # height and z of the hole where a part of the water goes in to the drum
BASIN = dict(x=-3.4, z=5.12, long=2.3, wide=1.06, high=.74)
CHANNEL = (4.55, -4.75)                                          # from the spring to where it seeps away, along x = WHEEL x
TIP = up3(-1.45, 2.12, -5.98)                                     # where the wrung end of the roof drips
SIGN = up3(1.12, 3.16, 4.62)                                      # the hood that hangs out over the street
VENT = -1.05
# the lines behind the house: from, to (x, z), and how high over the ground there. They fan out like fingers, and none of them stands in the way through
LINES = (((-5.35, -6.95), (5.25, -6.60), 2.42), ((-5.55, -8.65), (5.35, -8.25), 2.38), ((-5.30, -10.45), (5.30, -10.0), 2.40))
PROPS = (.40, .52, .36)                                          # where on its way each one is held up by a forked stick


def roof(h):
    w, d = half(h)
    f = gable(w, d, 2.30, 3.78, 1.25, .75, .42, 1.28, .22, .05, (1.75, .42, -1.05), .10, .05, .10, .10)
    B = .66

    def P(u, v):
        u = np.where(np.asarray(u) < .5, np.asarray(u) * 2 * B, B + (np.asarray(u) - .5) * 2 * (1 - B))      # the wrung end needs as many rows as all the rest
        x, y, z = (np.broadcast_to(q, np.broadcast(u, v).shape).astype(float) for q in f(u, v))
        a = np.abs(v)
        k = step(.15, 0., u)                                      # the front rim is turned up, as wet straw dries
        x, y, z = x * (1 + .05 * k), y + .62 * k * (1 - .45 * a), z + .03 * k
        y = y + 1.12 * np.exp(-((z - WHEEL['z']) / 1.45) ** 4) * step(.42, 1., a) * (v < 0) * (u < B)       # over the wheel its hem is lifted
        t = np.clip((u - B) / (1 - B), 0, 1)                      # and its end has been wrung out: it turns round itself, in three strands
        if np.any(t > 0):
            cx, cy = (np.broadcast_to(q, x.shape) for q in (f(u, 0 * v)[0], (f(u, 0 * v)[1] + f(u, 0 * v + 1.)[1]) / 2))
            turn, on = 1.5 * np.pi * t ** 1.3, step(.05, .42, t)
            an = np.pi * v + turn
            r = (1.05 - .76 * t ** .75) * (1 + .13 * np.cos(3 * an - 1.6 * turn) * step(0., .25, t))
            x = x * (1 - on) + (cx + np.sin(an - turn) * r) * on
            y = y * (1 - on) + (cy - .75 * t ** 2.2 + np.cos(an - turn) * r) * on
        return x, y, z
    return Hood(P, 21, 15, .34, .04, 41)


def wrung(p, r):
    """the wet end of the roof: three strands turned round each other as one wrings a cloth, tied off above, frayed below"""
    ends = [np.mean([r.on(u, v)[0] for v in (-.75, -.25, .25, .75)], axis=0) for u in (.90, .97)]
    a, f = ends[1], (ends[1] - ends[0]) / np.linalg.norm(ends[1] - ends[0])
    knots = np.array([a - f * .30, a + f * .10, a + f * .42 - [0, .16, 0], [TIP[0], TIP[1] + .38, TIP[2]], TIP])
    t = np.linspace(0, 1, 17)
    k = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(knots, axis=0), axis=1))])
    from scipy.interpolate import PchipInterpolator
    c = PchipInterpolator(k / k[-1], knots)(t)
    d = np.gradient(c, axis=0)
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    s = np.cross(d, [1., 0, 0])
    s /= np.linalg.norm(s, axis=1, keepdims=True)
    n = np.cross(d, s)
    fat = .205 - .155 * t ** 1.1
    for i in range(3):
        w = 2 * np.pi * (i / 3 + 2.3 * t)
        tube(p['straw'], c + (s * np.cos(w)[:, None] + n * np.sin(w)[:, None]) * (fat * .98)[:, None], fat, 6, 2., craft.plain)
    for j, k in ((9, 0.), (9, .055)):                    # a rope holds it
        tube(p['bark'], [c[j] + d[j] * k + (s[j] * np.cos(q) + n[j] * np.sin(q)) * fat[j] * 2.02 for q in np.linspace(0, 2 * np.pi, 12)], np.full(12, .028), 4, 2., craft.plain)
    g = np.random.default_rng(3)
    for i in range(7):
        q = TIP + up3(.05 * np.cos(i * 1.9), .06, .05 * np.sin(i * 1.9))
        post(p['straw'], q, q + up3(.05 * np.cos(i * 1.9), -.15 - .10 * g.random(), .05 * np.sin(i * 1.9)), .012, i, 4)


def back_side(p):
    """what is built as a front, set against the back wall"""
    q, m = Pile(), np.diag([-1., 1., -1., 1.])
    return q, lambda: q.into(p, m)


def outside(h):
    p, (w, d) = Pile(), half(h)
    r = roof(h)
    r.thatch(p, rows=4, seed=41, cap=.44, fringe=(.06, .20), wild=.25, fine=.62), r.hem(p['straw'], .15)
    hangs(p, r)
    wrung(p, r)
    win = (-3.5, -.8, .95, 2.05)
    rect_walls(p['plaster'], h, r.under, {'front': [(-.075, .775, 3.80, 4.60)], 'left': [(SPOUT[1] - .13, SPOUT[1] + .13, SPOUT[0] - .10, SPOUT[0] + .16)]}, False, jambs=p['beam'])
    # it stands on field stone, up to where water splashes
    doors = {'front': [(1.45, 2.95)], 'back': [(.95, 2.45)], 'left': [], 'right': []}
    for name, (a, b, along) in {'front': ((w, d), (-w, d), lambda x: w - x), 'back': ((-w, -d), (w, -d), lambda x: x + w), 'left': ((-w, d), (-w, -d), None), 'right': ((w, -d), (w, d), None)}.items():
        a, b = np.array(a), np.array(b)
        dr = (b - a) / np.linalg.norm(b - a)
        o = np.array([dr[1], -dr[0]]) * .075
        g = np.random.default_rng(len(name))
        cut = [(min(along(x0), along(x1)) + .075, max(along(x0), along(x1)) + .075, -9., 9.) for x0, x1 in doors[name]]
        wall(p['field'], a + o - dr * .075, b + o + dr * .075, -.9, lambda x: .80 + .07 * np.sin(x * 2.3 + len(name)) + .03 * g.normal(size=len(x)), .12, cut, False)
    craft.frame(p, 1.45, 2.95, 2.35, d, .4)
    q, done = back_side(p)
    craft.frame(q, -2.45, -.95, 2.35, d, .4)
    done()
    # stone steps to both doors, worn in the middle
    for x, z, s in ((2.2, d, 1), (1.7, -d, -1)):
        slab(p['stone'], up3(x, -.26, z + s * .40), [2.0, .18, .80], .02 * s)
        slab(p['stone'], up3(x + .1, -.44, z + s * .62), [2.3, .20, .95], -.03 * s)
    # the wash window: wide open all day, so that everybody sees the drum turn. A thick board to lean on
    for x in (win[0] - .07, win[1] + .07):
        beam_box(p['beam'], up3(x, (win[2] + win[3]) / 2, d - .18), [0, 1, 0], [1, 0, 0], [0, 0, 1], [win[3] - win[2] + .02, .17, .50])
    beam_box(p['beam'], up3(-2.15, win[3] + .09, d - .18), [1, 0, 0], [0, 1, 0], [0, 0, 1], [3.10, .19, .54])
    slab(p['pale'], up3(-2.15, win[2] - .035, d - .11), [2.98, .08, .58], .008)
    for sg, x, turn in ((-1, win[0] - .17, 3.03), (1, win[1] + .17, 3.07)):                  # its two shutters lie back against the wall
        dr = up3(-sg * np.cos(turn), 0, np.sin(turn))
        n = np.cross(dr, [0, 1, 0])
        for i in range(4):
            beam_box(p['blue'], up3(x, 1.50, d + .06) + dr * (i + .5) * .27, [0, 1, 0], dr, n, [1.14 + .02 * (i % 2), .255, .04], ONE * [.84 + .05 * (i * 3 % 4), 1, 1, 1])
        for y in (1.18, 1.82):
            beam_box(p['iron'], up3(x, y, d + .06) + dr * .42 + n * sg * -.028, dr, [0, 1, 0], n, [.84, .055, .018])
    craft.window(p, .35, 4.20, .85, .80, d - .15, shut=('blue', 2.7, 2.9), box=[(plants.DAISY, .36, .30), (plants.LAVENDER, .4, .36)], seed=9, panes='scale', behind=True)
    # timbers at the corners that carry the hem
    for x in (-w + .10, w - .10):
        for z in (d + .03, -d - .03):
            beam(p['beam'], up3(x, -.2, z), up3(x, float(r.under(x, z)) + .05, z), .20, .12)
    # the chimney of the boiler, and the steam's own way out: a little roof on the ridge
    stack(p['field'], (-3.98, -2.98), 2.6, 7.35, .50, .33, 43, (.10, .05), 9)
    p.smoke.append([up3(-3.88, 7.35, -2.93), .8])
    top = float(r.on(.42, 0.)[0][1])
    c = up3(float(r.on(.42, 0.)[0][0]), top - .15, VENT)
    for x in (-.46, .46):
        for z in (-.72, .72):
            post(p['beam'], c + [x, -.25, z], c + [x * .96, .62, z], .055, int(x * 9 + z * 5) + 40, 6)
        quad(p['cloth:char'], [c + [x * .8, -.2, -.66], c + [x * .8, -.2, .66], c + [x * .8, .60, .66], c + [x * .8, .60, -.66]], [[0, 0], [.6, 0], [.6, .3], [0, .3]], ONE * [.4, 1, 1, 1], up3(x, 0, 0))
        for k in range(4):                                       # slats against the rain
            beam_box(p['pale'], c + [x * 1.02, .02 + .16 * k, 0], [0, 0, 1], [x, -.35, 0], [0, 1, 0], [1.40, .13, .025], ONE * [.75 + .06 * k, 1, 1, 1])
    for z in (-.70, .70):
        beam_box(p['pale'], c + [0, .20, z], [1, 0, 0], [0, 1, 0], [0, 0, 1], [.92, .90, .04], ONE * [.7, 1, 1, 1])
    cap = Hood(lambda u, v: (c[0] + v * .92 + .03 * np.sin(u * 7), c[1] + .52 + .78 * (1 - np.abs(v) ** 1.2) + .10 * np.abs(u * 2 - 1) ** 2 * (1 - np.abs(v)), c[2] + (u * 2 - 1) * 1.08), 5, 7, .20, .03, 44)
    cap.thatch(p, rows=2, lift=.05, seed=44, cap=0, fringe=(.05, .13), fine=.60, rafters=0)
    # the axle's outer end lies on a post in the ground; where it goes into the wall there is a worn stone
    o = WHEEL
    post(p['beam'], up3(-6.02, LOW - .4, o['z']), up3(-6.02, o['y'] + .05, o['z']), .13, 45, 8)
    beam_box(p['beam'], up3(-6.02, o['y'] - .02, o['z']), [0, 0, 1], [0, 1, 0], [1, 0, 0], [.44, .20, .24])
    p.stops.append([up3(-6.02, LOW, o['z']), .18, None])
    q = Pile()
    turned(q['stone'], up3(0, 0, 0), [(.30, 0), (.28, .09), (.13, .10)], 10, .2, False, .04, 5)
    q.into(p, np.array([[0, -1., 0, -w - .01], [1, 0, 0, o['y']], [0, 0, 1, o['z']], [0, 0, 0, 1.]]))
    gutter(p, w)
    basin(p)
    by_the_wall(p, w, d)
    return p


def trough(p, a, b, wide=.20, high=.13, stuff='pale'):
    """three boards that carry water"""
    a, b = np.asarray(a, float), np.asarray(b, float)
    f = (b - a) / np.linalg.norm(b - a)
    s = np.cross(f, [0, 1., 0])
    s /= np.linalg.norm(s)
    n = np.cross(s, f)
    L = np.linalg.norm(b - a)
    beam_box(p[stuff], (a + b) / 2 - n * .015, f, n, s, [L, .03, wide + .05])
    for k in (-1, 1):
        beam_box(p[stuff], (a + b) / 2 + n * high * .45 + s * k * wide / 2, f, n, s, [L, high, .03], ONE * [.88 + .08 * k, 1, 1, 1])


GUTTER = (up3(-5.04, 1.98, .85), up3(-5.04, 1.58, 5.12), up3(-4.22, 1.50, 5.12))


def gutter(p, w):
    a, b, c = GUTTER
    trough(p, a, b + [0, 0, .10]), trough(p, b - [.02, .05, 0], c)
    beam_box(p['pale'], a + [0, .05, -.01], [1, 0, 0], [0, 1, 0], [0, 0, 1], [.24, .15, .03])
    trough(p, up3(-4.96, SPOUT[0] + .10, SPOUT[1]), up3(-w + .30, SPOUT[0] - .03, SPOUT[1]), .15, .11)
    for x, z, y in ((-5.04, 3.62, 1.66), (-5.04, 5.12, 1.46)):          # it lies in forked sticks
        g = up3(x, LOW - .3, z + .04)
        t = up3(x, y - .06, z)
        post(p['bark'], g, t, .065, int(z * 7), 7)
        for s in (-1, 1):
            post(p['bark'], t - [0, .07, 0], t + [s * .17, .24, 0], .034, int(z * 5) + s, 5)
        p.stops.append([up3(x, LOW, z), .10, None])


def basin(p):
    """the wash place in front: a trough of thick stones, a sloping stone to beat and rub on, and what belongs to it"""
    b = BASIN
    m = up3(b['x'], LOW, b['z'])
    L, W, H = b['long'], b['wide'], b['high']
    slab(p['stone'], m + [0, .02, 0], [L + .5, .10, W + .6], .015)
    for s in (-1, 1):
        slab(p['stone'], m + [0, H / 2, s * (W / 2 - .075)], [L, H, .15], .006 * s, ONE * [.95, 1, 1, 1])
        slab(p['stone'], m + [s * (L / 2 - .08), H / 2 + .01, 0], [.16, H + .02, W - .28], .01, ONE * [.9, 1, 1, 1])
    slab(p['field'], m + [0, .20, 0], [L - .3, .34, W - .28])
    slab(p['stone'], m + [.72, H + .015, .06], [.52, .07, W * .98], .02, ONE, tip=-.10)           # to beat on
    from craft import ring
    p.stops += [[m + [-L / 2 + .45, H - .30, 0], m + [L / 2 - .45, H - .30, 0], .50]]
    # the ribbed board leans in it, and a wet heap waits on the stone
    q = m + up3(-.35, H - .10, .18)
    f = np.array([.10, .92, .38]) / np.linalg.norm([.10, .92, .38])
    s = np.cross(f, [0, 0, 1.])
    s /= np.linalg.norm(s)
    n = np.cross(s, f)
    n = n if n[2] > 0 else -n
    beam_box(p['wood'], q + f * .20, f, s, n, [.66, .38, .028])
    for k in range(8):
        beam_box(p['pale'], q + f * (-.04 + .062 * k) + n * .022, s, f, n, [.32, .030, .028], ONE * [.78 + .04 * (k % 3), 1, 1, 1])
    g = np.random.default_rng(5)
    for k, (x, z, t, a) in enumerate(((.66, .22, 'red', .30), (.80, -.10, 'blue', .34), (.60, -.18, 'brown', .26))):
        stone(p['cloth:' + t], m + up3(x, H + .11 + .02 * k, z), np.array([a, .17, a * .8]), 60 + k, 2., None, .16, 16)
    from craft import turned_disc
    for k in range(3):                                           # soap on the rim
        slab(p['fleece'], m + up3(-.92 + .13 * k, H + .045, -W / 2 + .08), [.09, .055, .065], .4 * k)
    # a low stool, a basket of what is still to do, a bucket under the gutter's end, a beater
    x, z = b['x'] - .10, b['z'] + 1.02
    turned(p['wood'], up3(x, LOW + .30, z), [(.17, 0), (.185, .02), (.18, .055), (.15, .06)], 10, 0., True, .03, 3)
    for k in range(3):
        a = 2.1 * k + .3
        post(p['wood'], up3(x + .15 * np.cos(a), LOW, z + .15 * np.sin(a)), up3(x + .09 * np.cos(a), LOW + .31, z + .09 * np.sin(a)), .022, k, 5)
    p.stops.append([up3(x, LOW, z), .15, LOW + .36])
    e = up3(b['x'] + 1.62, LOW, b['z'] + .30)
    basket(p, e, .33, .36, None, 5)
    for k, t in enumerate(('ochre', 'mauve', 'sage', 'brown', 'pumpkin')):
        stone(p['cloth:' + t], e + up3(.13 * np.sin(k * 1.9), .32 + .03 * (k % 2), .13 * np.cos(k * 1.9)), np.array([.34, .20, .28]), 50 + k, 2., None, .16, 14)
    p.stops.append([e, .34, LOW + .42])
    q = m + up3(.98, H + .06, .16)
    beam_box(p['pale'], q, [.3, .02, 1.], [1, 0, 0], [0, 1, 0], [.30, .15, .045]), post(p['pale'], q + up3(.04, 0, .13), q + up3(.12, .0, .36), .017, 4, 5)


def by_the_wall(p, w, d):
    g = np.random.default_rng(42)
    # left of the door: whose hood hangs here is being washed today (the hoods themselves swing: room_washer.yard). Under them the dyes that may stand outside
    beam_box(p['wood'], up3(.88, 1.92, d + .03), [1, 0, 0], [0, 1, 0], [0, 0, 1], [.74, .11, .045])
    for x in (.70, 1.06):
        post(p['pale'], up3(x, 1.90, d), up3(x, 1.95, d + .20), .017, int(x * 9), 5)
    for k, (x, dye, s) in enumerate(((.02, 'red', 1.), (.44, 'ochre', .84), (.84, 'blue', 1.12))):
        q = up3(x, LOW, d + .34 + .05 * (k % 2))
        turned(p['iron'], q, [(.13 * s, 0), (.20 * s, .09 * s), (.21 * s, .25 * s), (.18 * s, .31 * s), (.205 * s, .335 * s), (.175 * s, .335 * s), (.165 * s, .27 * s)], 8, k, False)
        lid(p['cloth:' + dye], q, .172 * s, .285 * s, 10, k)
    p.stops.append([up3(.02, LOW, d + .36), up3(.84, LOW, d + .36), .22])
    # the sign: an iron arm, and on it a hood that has never been dry
    post(p['iron'], up3(SIGN[0], SIGN[1] + .06, d - .05), SIGN + [0, .04, .10], .022, 3, 6)
    post(p['iron'], up3(SIGN[0], SIGN[1] - .42, d - .02), SIGN + [0, .03, -.28], .015, 4, 5)
    lantern(p, up3(3.55, 2.10, d + .30), .95)
    post(p['iron'], up3(3.55, 2.11, d - .05), up3(3.55, 2.11, d + .33), .016, 5, 5)
    # right side: lavender, which goes into every pile, a bench in the sun, a barrel under the hem
    for k in range(9):
        clump(p['@'], plants.LAVENDER, up3(w + .42 + .10 * (k % 2), LOW, 2.9 - .60 * k), .78, .62, k, 2, 110 + k, .45)
    for k in range(6):
        q = up3(w + .82 + .03 * (k % 2), LOW - .02, 2.9 - 1.0 * k)
        stone(p['field'], q, np.array([.34, .22, .86 + .1 * (k % 3)]), 70 + k, 2., None, .12, 16, .3)
    barrel(p, up3(w + .10, LOW, d + .42), .34, .86, 'water', 7)
    p.stops.append([up3(w + .10, LOW, d + .42), .36, LOW + .86])
    climber_on(p, plants.ROSE, up3(w + .02, 2.25, 1.4), (0, 0, -1), (1, 0, 0), 2.6, 2.2, 17), climber_on(p, plants.ROSE, up3(w + .02, 2.2, -1.9), (0, 0, -1), (1, 0, 0), 1.7, 1.6, 19)
    climber_on(p, plants.ROSE, up3(4.15, 2.9, d + .03), (-1, 0, 0), (0, 0, 1), .95, 2.7, 18)
    # behind: wood for the boiler under the hem, a bench with a basket, and a pail that catches what the roof still loses
    firewood(p, up3(-2.95, LOW, -d - .10), 1.9, .90, .46, np.pi, 3, True)
    p.stops.append([up3(-3.65, LOW, -d - .33), up3(-2.25, LOW, -d - .33), .27])
    q = up3(TIP[0], LOW - .04, TIP[2])
    turned(p['wood'], q, [(.30, 0), (.37, .30), (.375, .34), (.335, .34), (.31, .12)], 12, 0., False)
    turned(p['iron'], q, [(.345, .20), (.365, .20), (.372, .245), (.355, .245)], 12, 0., False)
    p.stops.append([q, .36, LOW + .30])
    broom(p, up3(3.30, LOW, -d - .30), up3(3.42, 1.15, -d - .10), 4)
    bench(p, up3(3.15, LOW, -d - .55), up3(4.75, LOW, -d - .52), .44, .36)
    p.stops.append([up3(3.3, LOW, -d - .54), up3(4.6, LOW, -d - .54), .2])
    basket(p, up3(4.25, LOW + .45, -d - .53), .23, .22, None, 6)
    for k, t in enumerate(('sage', 'red', 'brown')):
        stone(p['cloth:' + t], up3(4.25 + .08 * np.sin(k * 2.1), LOW + .66, -d - .53 + .08 * np.cos(k * 2.1)), np.array([.26, .16, .22]), 80 + k, 2., None, .16, 12)


def world(q):
    """places in the house's frame -> in the world"""
    h = at.HOUSES['washer']
    q = np.atleast_2d(np.asarray(q, float))
    e = at.outof(h['at'], h['turn'], q[:, [0, 2]])
    return np.stack([e[:, 0], q[:, 1] + h['high'], e[:, 1]], 1)


def ground(x, z):
    """how high the land lies there, from the floor of the house"""
    h = at.HOUSES['washer']
    return float(at.height(at.outof(h['at'], h['turn'], [[x, z]]))[0]) - h['high']


def lines():
    """every line as (one end, the place where the stick holds it, other end), in the house's frame"""
    out = []
    for (a, b, y), k in zip(LINES, PROPS):
        c = [a[i] + (b[i] - a[i]) * k for i in (0, 1)]
        out.append([up3(q[0], ground(*q) + y + e, q[1]) for q, e in ((a, .0), (c, .12), (b, .0))])
    return out


def sagging(a, b, n=13, sag=.13):
    t = np.linspace(0, 1, n)[:, None]
    return a + (b - a) * t - np.array([0, 1., 0]) * sag * np.sin(np.pi * t)


def yard(p):
    """round it, in the world's frame: the spring and its water, the lines, cloth laid out on the grass"""
    from things import WATER, runs, stands
    W = lambda x, y, z: world([x, y, z])[0]
    q = Pile()                                                    # in the house's frame, put down at the end
    x = WHEEL['x']
    z0, z1 = CHANNEL
    g = np.random.default_rng(9)
    zs = np.linspace(z0, z1, 11)
    bed = lambda z: LOW + .10 - .05 * (z0 - z) / (z0 - z1)
    for a, b in zip(zs[:-1], zs[1:]):                             # the channel, long stones that others have knelt on
        for s, off in ((-1, 0), (1, .3)):
            slab(q['stone'], up3(x + s * (.34 + .02 * g.random()), bed(a) - .10, (a + b) / 2), [.17, .42 + .05 * g.random(), abs(b - a) - .02], .02 * g.normal(), ONE * [.85 + .15 * g.random(), 1, 1, 1])
        slab(q['field'], up3(x, bed(a) - .22, (a + b) / 2), [.6, .10, abs(b - a)])
    runs(W(x, bed(z0), z0), W(x, bed(z1), z1), .54, .34, .10)
    q.stops.append([up3(x, LOW, WHEEL['z'] - 1.15), up3(x, LOW, WHEEL['z'] + 1.15), .28])      # over the channel one can walk, not through the wheel
    # the spring: a grey stone taller than a child, moss on its back, the water comes out of it by a wooden lip
    s = up3(x - .02, LOW, z0 + .42)
    stone(q['field'], s + [0, .42, .22], np.array([1.05, 1.75, .85]), 21, 2., None, .10, 40, .4)
    stone(q['moss'], s + [.05, 1.12, .28], np.array([.80, .42, .66]), 22, 2., None, .12, 24, .5), stone(q['field'], s + [-.62, .05, .02], np.array([.62, .60, .6]), 23, 2., None, .12, 24, .3), stone(q['field'], s + [.60, .02, .10], np.array([.55, .48, .6]), 24, 2., None, .12, 24, .3)
    trough(q, s + [0, .70, -.05], s + [0, .66, -.62], .13, .08)
    q.stops.append([s + [0, 0, .2], .52, None])
    runs(W(*(s + [0, .73, -.05])), W(*(s + [0, .69, -.62])), .11, .2, .3)
    fall(WATER, W, s + [0, .69, -.62], (0, -1), .69 - .10, .11)
    # it lifts: the jars pour into the gutter, one part goes in to the drum, the rest into the basin
    a, b, c = GUTTER
    runs(W(*(a + [0, .045, .02])), W(*(b + [0, .045, .06])), .17, .2, .22)
    runs(W(*(b + [-.02, -.01, 0])), W(*(c + [.0, .035, 0])), .17, .2, .25)
    runs(W(-4.95, SPOUT[0] + .125, SPOUT[1]), W(-4.5, SPOUT[0] + .0, SPOUT[1]), .12, .2, .3)
    fall(WATER, W, c + [0, .035, 0], (1, 0), c[1] - (LOW + BASIN['high'] - .14), .16)
    top = up3(-5.27, 2.24, 1.98)
    for k in (-.12, .10):
        fall(WATER, W, top + [0, -.02 * k, k], (1, 0), .27, .10, .17)
    m = BASIN
    y = LOW + m['high'] - .13
    runs(W(m['x'] - m['long'] / 2 + .14, y, m['z']), W(m['x'] + m['long'] / 2 - .14, y - .004, m['z']), m['wide'] - .28, .5, .12)
    stands(W(TIP[0], LOW + .20, TIP[2]), .32, .5)
    # where it seeps away: pebbles, ferns, a wet dark place
    e = up3(x, ground(x, z1 - .45), z1 - .50)
    stands(W(*(e + [0, .05, 0])), .50, .30)
    for k in range(17):
        a_ = 2 * np.pi * k / 17 + .2 * g.normal()
        r = .56 + .16 * g.random()
        stone(q['stone' if k % 3 else 'field'], e + up3(r * np.cos(a_), .02, r * np.sin(a_)) * [1.1, 1, .95], np.array([.26, .20, .24]) * (.7 + .8 * g.random()), 90 + k, 2., None, .1, 12, .3)
    for k in range(6):
        a_ = 1.0 * k + .5
        clump(q['@'], (plants.WEED, plants.FLAT)[k % 2], e + up3(.85 * np.cos(a_), 0, .8 * np.sin(a_)), .8, .66, k, 2, 130 + k, .4)
    # stepping stones from the street to the door, and what somebody has just brought: a barrow of bundles, and what fell out of it on the way
    for k in range(7):
        a_ = k / 6
        u, v = 2.2 - 1.15 * a_ ** 1.4 + .13 * (-1) ** k, 5.05 + 3.9 * a_
        slab(q['stone'], up3(u, ground(u, v) - .015, v), [.62 + .12 * g.random(), .09, .42 + .10 * g.random()], .5 * g.normal(), ONE * [.85 + .15 * g.random(), 1, 1, 1])
    barrow(q, 4.05, 5.75, -.55)
    for u, v, t in ((3.05, 6.15, 'red'), (1.45, 5.55, 'ochre'), (2.75, 5.05, 'mauve')):
        stone(q['cloth:' + t], up3(u, ground(u, v) + .02, v), np.array([.24, .09, .15]), int(u * 40), 2., None, .2, 14)
    for k in range(5):
        clump(q['@'], (plants.LAVENDER, plants.DAISY)[k % 2], up3(3.35 + .24 * k, LOW, 4.02 + .05 * (k % 2)), .55, .46, k, 2, 150 + k, .4)
    # the lines: a post at each end, a forked stick where it would sag
    for i, (a, c, b) in enumerate(lines()):
        for k, e in enumerate((a, b)):
            f = up3(e[0] + (.16 if k else -.16), ground(e[0], e[2]) - .4, e[2])
            post(q['bark'], f, e + [0, .05, 0], .068, 30 + 3 * i + k, 7)
            q.stops.append([up3(f[0], 0, f[2]), .10, None])
            tube(q['cloth:brown'], [e + [0, .02 * j - .04, 0] + .075 * up3(np.cos(j * 2.1), 0, np.sin(j * 2.1)) for j in range(7)], np.full(7, .013), 3, 2., craft.plain)
        f = up3(c[0] + .30, ground(c[0], c[2]) - .05, c[2] - .34)
        t = c - [0, .06, 0]
        post(q['bark'], f, t, .042, 50 + i, 6)
        for s_ in (-1, 1):
            post(q['bark'], t - [0, .05, 0], t + [0, .17, s_ * .09], .022, 55 + i + s_, 5)
        q.stops.append([up3(f[0], 0, f[2]), .06, None])
        for u, v in ((a, c), (c, b)):
            tube(q['cloth:brown'], sagging(u, v), np.full(13, .012), 3, 2., craft.plain)
    # laid out on the grass, as one bleaches cloth: stones on the corners against the wind
    for k, (cx, cz, wide, long, turn, dye) in enumerate(((3.75, -6.75, 1.15, 1.6, .12, 'brown'), (-2.9, -9.2, 1.3, 1.5, -.10, 'blue'))):
        n = 6
        u, v = np.meshgrid(np.linspace(-.5, .5, n) * wide, np.linspace(-.5, .5, n) * long, indexing='ij')
        xx, zz = cx + u * np.cos(turn) + v * np.sin(turn), cz - u * np.sin(turn) + v * np.cos(turn)
        yy = np.array([[ground(a_, b_) for a_, b_ in zip(r1, r2)] for r1, r2 in zip(xx, zz)]) + .022 + .012 * np.sin(u * 9 + v * 5)
        sheet(q['cloth:' + dye], np.stack([xx, yy, zz], 2), np.array([0, 1., 0]))
        for i in (0, -1):
            for j in (0, -1):
                stone(q['stone'], up3(xx[i, j] * .97 + cx * .03, yy[i, j] + .04, zz[i, j] * .97 + cz * .03), np.array([.17, .12, .15]), 140 + k * 4 + i * 2 + j, 2., None, .1, 10, .3)
    # a barrow's worth of wet things in a basket, set down half way
    e = up3(2.75, ground(2.75, -8.75), -8.75)
    basket(q, e, .34, .34, None, 15)
    for k, t in enumerate(('blue', 'red', 'sage', 'ochre')):
        stone(q['cloth:' + t], e + up3(.12 * np.sin(k * 1.7), .31 + .03 * (k % 2), .12 * np.cos(k * 1.7)), np.array([.36, .20, .30]), 150 + k, 2., None, .16, 14)
    q.stops.append([e, .34, e[1] + .4])
    h = at.HOUSES['washer']
    t = np.radians(h['turn'])
    M = np.array([[np.cos(t), 0, np.sin(t), h['at'][0]], [0, 1, 0, h['high']], [-np.sin(t), 0, np.cos(t), h['at'][1]], [0, 0, 0, 1.]])
    assert np.abs(world([1., 2., 3.])[0] - (M[:3, :3] @ [1., 2., 3.] + M[:3, 3])).max() < 1e-6
    q.into(p, M)
    return []


def barrow(p, x, z, turn):
    """a hand barrow on one plank wheel, heaped with other people's washing"""
    c, s = np.cos(turn), np.sin(turn)
    y = ground(x, z)
    P = lambda a, b, h: up3(x + a * c + b * s, y + h, z - a * s + b * c)          # a: across, b: forward to the wheel
    A, B = P(1, 0, 0) - P(0, 0, 0), P(0, 1, 0) - P(0, 0, 0)
    for k in (-1, 1):
        post(p['wood'], P(.30 * k, -1.05, .62), P(.17 * k, .78, .24), .032, 3 + k, 6)          # handles that run on to the axle
        post(p['wood'], P(.27 * k, -.30, .47), P(.31 * k, -.36, -.02), .028, 5 + k, 5)
        beam_box(p['pale'], P(.36 * k, .02, .60), B - [0, .16, 0], [0, 1, 0], A, [.98, .26, .028], ONE * [.85 + .07 * k, 1, 1, 1])
    for k in range(3):
        beam_box(p['pale'], P(-.23 + .23 * k, .02, .46), B - [0, .16, 0], A, [0, 1, 0], [.98, .22, .028], ONE * [.80 + .07 * k, 1, 1, 1])
    beam_box(p['pale'], P(0, .50, .54), A, [0, 1, 0], B, [.72, .30, .028])
    q = Pile()
    turned(q['wood'], up3(0, -.035, 0), [(.235, 0), (.24, .01), (.24, .06), (.235, .07), (.05, .075), (.05, .10)], 12, .2, True, .02, 7)
    turned(q['iron'], up3(0, -.030, 0), [(.243, 0), (.252, .01), (.252, .05), (.243, .06)], 12, .2, False)
    m = P(0, .80, .24)
    q.into(p, np.array([[0, A[0], -B[0], m[0]], [1., 0, 0, m[1]], [0, A[2], -B[2], m[2]], [0, 0, 0, 1.]]))
    for k, (a, b, h, t) in enumerate(((-.16, -.24, .60, 'brown'), (.17, -.12, .62, 'blue'), (-.12, .18, .60, 'ochre'), (.15, .26, .58, 'sage'), (.0, .0, .80, 'red'))):
        stone(p['cloth:' + t], P(a, b, h), np.array([.42, .30, .38]), 170 + k, 2., None, .15, 20)
    p.stops.append([P(0, -.55, 0), P(0, .6, 0), .34])


def fall(water, W, a, way, deep, wide, out=.14):
    """water that falls from a, thrown out a little"""
    f = np.array([way[0], 0, way[1]], float)
    s = np.array([-f[2], 0, f[0]])
    P = np.stack([[W(*(np.asarray(a, float) + f * out * k ** .5 - [0, deep * k, 0] + s * e * wide * .5 * (1 - .3 * k))) for e in (-1, 0, 1)] for k in (0, .12, .35, .65, 1.)])
    n = W(*(f + 0.)) - W(0, 0, 0)
    for z in (-1, 1):
        sheet(water, P + n * .004 * z, n * z, uv=np.stack([np.tile([-wide / 2, 0, wide / 2], (5, 1)), np.repeat(np.array([0, .12, .35, .65, 1.])[:, None] * deep, 3, 1)], 2), c=np.tile([1., .4, .9, 0], (5, 3, 1)))
