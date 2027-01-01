"""The gear maker's barn (thread "Rebuild the village cooking gear shop"). A steep roof like a pushed-back hood: its peak reaches three metres out over the gate, and on the left it
runs on over an open shed where old pans are mended. Its shingles are wood, and wherever one was lost an old pan or a lid went in its place. The chimney is a kettle.
Measures in house_gear.json. outside(h) gives a Pile in the house's frame: zero on the floor in the middle, +z out of the gate, +x right as seen from the street; the ground is at -.35."""
import numpy as np

import craft
import plants
from craft import barrel, bench, bracket, broom, bucket, climber_on, firewood, ladder, lid, ring, rope, sack, small, turned, turned_disc
from houses import flap, half, hangs, lantern, up3
from kit import stone, step, tube, unit
from shapes import ONE, PLAIN, Pile, beam, beam_box, post, quad, rect_walls, sheet, slab, wall

LOW = -.35                                                       # the ground
RIDGE, WALL, EAVE = 8.36, 3.76, 8.35                             # the underside of the roof at its ridge and at the inner wall face (x 7.0), and how far out its eaves are
BACK = -6.55
PITCH = (RIDGE - WALL) / 7.0
THICK = .20
SHED = (-3.9, 4.6)                                               # the mending shed at the left, from z to z
dim = lambda c, green=0.: np.array([c, 0., green, 0.])


def under(x, z):
    """the underside of the roof: straight over the room, a little flatter where it leaves the walls, its ridge higher at both ends"""
    x, z = np.abs(np.asarray(x, float)), np.asarray(z, float)
    y = RIDGE - PITCH * x + .26 * np.clip(x - 7.0, 0, None) ** 1.3
    return y + .30 * (np.clip(np.abs(z) - 2.0, 0, None) / 6.) ** 2 * np.clip(1 - x / 9, 0, 1)


def front(x):
    """how far the roof reaches out at the front: three metres at the peak, a step at the eaves"""
    return 6.35 + 2.35 * np.clip(1 - np.abs(x) / 7.6, 0, 1) ** 1.15


def shed_under(x):
    t = (-np.asarray(x, float) - 7.35) / 4.35
    return 3.30 - 1.02 * t + .10 * np.sin(np.pi * np.clip(t, 0, 1)) * -1


class Skin:                                                      # what houses.hangs asks for: where a head may meet the roof
    def __init__(self, P):
        self.inn = self.out = P
        self.under = under


def courses(p, line, z0, z1, rows, n, seed, old=0., cols=1.):
    """shingles in courses from the eave up. line(t, z) -> place on the roof's back for t 0 at the eave .. 1 at the top, z0(t), z1(t) its two ends. old: how many of them are pans"""
    g = np.random.default_rng(seed)
    pans = []
    for i in range(rows):
        t0, t1 = i / rows, min((i + 1.32) / rows, 1.)
        a, b = z0(t0), z1(t0)
        m = max(3, int(round(n * (b - a) / 15.)))
        cut = np.linspace(a, b, m + 1)
        cut[1:-1] += g.uniform(-.22, .22, m - 1) * (b - a) / m
        for k in range(m):
            za, zc = cut[k], cut[k + 1]
            slip = g.uniform(-.13, .10) / rows if i else g.uniform(-.25, .0) / rows
            e = line(t0 + slip, za), line(t0 + slip, zc), line(t1, zc), line(t1, za)
            nn = unit(np.cross(e[1] - e[0], e[3] - e[0]))
            nn = nn if nn[1] > 0 else -nn
            up = .060 + .035 * g.random()
            q = [e[0] + nn * up, e[1] + nn * (up + g.uniform(-.012, .012)), e[2] + nn * .012, e[3] + nn * .012]
            green = np.clip(.62 - 1.1 * t0 + .5 * np.sin(za * .9 + seed) * np.sin(za * .37 + i * .5), 0, .85)
            c = np.stack([dim(s, green * f) for s, f in ((.92, 1.), (.92, 1.), (.62, .7), (.62, .7))]) * [g.uniform(.72, 1.), 1, 1, 1]
            u, v = .125 * g.integers(16), g.random()
            stuff = ('wood:dark', 'wood:brown', 'beam')[int(g.choice(3, p=(.62, .22, .16)))]
            L, W = np.linalg.norm(e[3] - e[0]) / 2, (zc - za) / 2
            quad(p[stuff], q, [[u, v], [u + W, v], [u + W, v - L], [u, v - L]], c, nn)
            quad(p[stuff], [e[0] - nn * .01, e[1] - nn * .01, q[1], q[0]], [[u, v], [u + W, v], [u + W, v + .05], [u, v + .05]], dim(.55), e[0] - e[3])
            mid = (e[0] + e[1]) / 2 * .55 + (e[2] + e[3]) / 2 * .45
            want = old * (.20 + .95 * step(.05, .55, np.sin(mid[2] * .55 + mid[0] * .31 + seed) + .5 * np.sin(mid[2] * 1.3 - mid[0] * .8)))
            if i and i < rows - 1 and g.random() < want:
                pans.append((mid + nn * (up + .02), nn + unit(e[0] - e[3]) * .16, min(W, .50) * g.uniform(.78, .98), g.random(), k))
    for m, nn, r, what, k in pans if not PLAIN[0] else ():        # a lid still has its knob, a pan its stump of a handle
        s = p['copper' if what < .42 else 'copper:dark' if what < .62 else 'iron']
        nn = unit(nn)
        round_pan(s, m, nn, r, .045 + .05 * (what * 7 % 1), 10, what * 20, True)
        if k % 3 == 0:
            tube(p['iron'], [m + nn * .05, m + nn * .13], [.03, .045], 5, 2., craft.plain, close=True)
        elif k % 3 == 1:
            d = unit(np.cross(nn, [.3, .2, 1.]))
            beam_box(p['iron'], m + d * r * 1.12 + nn * .03, d, nn, np.cross(d, nn), [r * .5, .022, .05])


def roof(p):
    for s in (-1, 1):
        line = lambda t, z: up3(s * EAVE * (1 - t), float(under(EAVE * (1 - t), z)) + THICK, z)
        courses(p, line, lambda t: BACK, lambda t: float(front(EAVE * (1 - t))), 22, 20, 3 + s, (.16, .30)[s > 0])
        x = np.linspace(EAVE, 0, 9)
        P = np.array([[up3(s * a, float(under(a, z)), z) for z in np.concatenate([[BACK], np.linspace(-5.7, 5.7, 3), np.linspace(5.75, float(front(a)), 4)])] for a in x])
        sheet(p['wood:dark'], P, up3(0, -1, 0), c=np.tile(dim(.62), P.shape[:2] + (1,)))
        if PLAIN[0]:                                             # from far away single shingles are lost: no sky through the roof
            sheet(p['wood:dark'], P + up3(0, THICK + .02, 0), up3(0, 1, 0), c=np.tile(dim(.8), P.shape[:2] + (1,)))
        for end, zf in ((1, front), (-1, lambda a: BACK)):       # the boards along both slopes at front and back, thick as a hand and a bit wavy
            a = np.linspace(EAVE + .05, .0, 11)
            for lo, hi, out, st in ((-.20, THICK + .09, .05, 'beam'),):
                f = np.array([[up3(s * q, float(under(q, zf(q))) + y, float(zf(q)) + o * end) for y, o in ((lo, -.10), (lo, out), (hi, out), (hi, -.10))] for q in a])
                for j, to in ((0, up3(0, -1, 0)), (1, up3(0, 0, end)), (2, up3(0, 1, 0)), (3, up3(0, 0, -end))):
                    sheet(p[st], f[:, [j, (j + 1) % 4]], to, c=np.tile(dim((.6, .95, .9, .6)[j]), (11, 2, 1)))
        e = np.array([[up3(s * EAVE, float(under(EAVE, z)) + y, z) for y in (-.02, THICK + .05)] for z in np.linspace(BACK, float(front(EAVE)), 5)])
        sheet(p['beam'], e, up3(s, 0, 0), c=np.tile(dim(.7), (5, 2, 1)))
        for z in (6.05, 7.98):                                   # what carries the peak: two pairs of rafters. The hoist's beam ends before the second one, so that they never lie across each other
            a = np.interp(z + .30, front(np.linspace(8, 0, 40)), np.linspace(8, 0, 40))
            beam(p['beam'], up3(s * min(a, 7.5), float(under(min(a, 7.5), z)) - .08, z), up3(s * .04, float(under(0, z)) - .11, z), .15, .19, dim(.8))
    zz = np.linspace(BACK - .05, float(front(0)) + .12, 9)         # a capping of bent copper sheets along the ridge, green with age here and there
    for k in range(8):
        a, b = zz[k] - .05, zz[k + 1] + .02
        P = np.array([[up3(x, float(under(0, z)) + THICK + y + .03 * (k % 2), z) for x, y in ((-.34, -.13), (-.16, .07), (0, .12), (.16, .07), (.34, -.13))] for z in (a, b)])
        sheet(p['copper:dark' if k % 3 else 'copper'], P, up3(0, 1, 0), c=np.tile(dim(.9), (2, 5, 1)))


def kettle(p):
    """the chimney: a kettle on its pipe, big enough to sleep in"""
    m, y0 = up3(2.25, 0, -4.22), 7.80
    q = Pile()
    turned(q['field'], m, [(.62, 6.2), (.60, 7.50), (.68, 7.57), (.66, 7.69), (.40, 7.71)], 9, .3, False, .05, 2)
    for v in q['field'].v:                                        # its foot follows the slope: from inside nobody sees it
        v[:, 1] = np.maximum(v[:, 1], under(v[:, 0], v[:, 2]) + .13)
    q.into(p, np.eye(4))
    turned(p['iron'], m, [(.44, 7.65), (.40, y0 + .02)], 11, 0., False)
    rings = [(.40, y0), (.86, y0 + .10), (1.10, y0 + .34), (1.16, y0 + .66), (1.06, y0 + 1.00), (.80, y0 + 1.26), (.50, y0 + 1.40), (.46, y0 + 1.46), (.56, y0 + 1.50), (.52, y0 + 1.56), (.22, y0 + 1.72), (.06, y0 + 1.76), (.06, y0 + 1.82), (.13, y0 + 1.90), (.08, y0 + 1.98)]
    turned(p['copper'], m, rings, 26, 0., True, .006, 1)
    turned(p['iron'], m, [(1.09, y0 + .27), (1.17, y0 + .33), (1.18, y0 + .40), (1.10, y0 + .43)], 26, 0., False)
    s = up3(.80, 0, .60)
    tube(p['copper'], [m + s * .95 + [0, y0 + .45, 0], m + s * 1.55 + [0, y0 + .66, 0], m + s * 1.85 + [0, y0 + 1.15, 0], m + s * 2.22 + [0, y0 + 1.55, 0], m + s * 2.40 + [0, y0 + 1.60, 0]], [.25, .19, .14, .13, .15], 9, 2., craft.plain, 0., 2)
    tube(p['iron:char'], [m + s * 2.37 + [0, y0 + 1.595, 0], m + s * 2.41 + [0, y0 + 1.602, 0]], [.125, .02], 7, 2., craft.plain)
    a = np.linspace(.30, np.pi - .30, 10)                           # its handle has fallen back
    k = up3(-.60, 0, .80)
    tube(p['iron'], [m + k * 1.0 * np.cos(q) + [0, y0 + 1.02 + .80 * np.sin(q), 0] - s * .46 * np.sin(q) for q in a], np.full(10, .042), 5, 2., craft.plain)
    p.smoke.append([m + s * 2.45 + [0, y0 + 1.68, 0], .8])


def shed(p, w):
    """the open shed at the left: here old pans are mended, and the work is still lying there"""
    g = np.random.default_rng(12)
    line = lambda t, z: up3(-11.72 + 4.42 * t, float(shed_under(-11.72 + 4.42 * t)) + .13, z)
    courses(p, line, lambda t: SHED[0] - .35, lambda t: SHED[1] + .35, 9, 11, 21, .22)
    xs = np.linspace(-11.68, -7.32, 4)
    zz = np.linspace(SHED[0] - .33, SHED[1] + .33, 5)
    P = np.array([[up3(x, float(shed_under(x)) + .04, z) for z in zz] for x in xs])
    sheet(p['wood:dark'], P, up3(0, -1, 0), c=np.tile(dim(.6), (4, 5, 1)))
    for z, to in ((zz[0], -1), (zz[-1], 1)):
        e = np.array([[up3(x, float(shed_under(x)) + y, z + .02 * to) for y in (-.14, .24)] for x in xs])
        sheet(p['beam'], e, up3(0, 0, to), c=np.tile(dim(.9), (4, 2, 1))), sheet(p['beam'], e, up3(0, 0, -to), c=np.tile(dim(.6), (4, 2, 1)))
    e = np.array([[up3(-11.70, float(shed_under(-11.7)) + y, z) for y in (.0, .19)] for z in zz])
    sheet(p['beam'], e, up3(-1, 0, 0), c=np.tile(dim(.8), (5, 2, 1)))
    # posts of whole young trees, a plate on top of them. They end under it
    plate = float(shed_under(-11.25)) - .05
    beam(p['beam'], up3(-11.25, plate - .02, SHED[0] - .1), up3(-11.25, plate - .02, SHED[1] + .1), .19, .20)
    beam(p['beam'], up3(-w - .10, 3.10, SHED[0]), up3(-w - .10, 3.10, SHED[1]), .16, .20)
    for k, z in enumerate((SHED[0] + .15, .10, SHED[1] - .15)):
        post(p['bark'], up3(-11.25 + .04 * (k - 1), LOW - .1, z), up3(-11.25, plate - .10, z), .125, k + 2, 8)
        slab(p['field'], up3(-11.25 + .04 * (k - 1), LOW + .03, z), [.46, .22, .42], .2 * k)
        p.stops.append([up3(-11.25, LOW, z), .19, None])
        beam(p['beam'], up3(-11.2, plate - .02, z), up3(-w - .05, float(shed_under(-w - .1)) - .06, z), .13, .15, dim(.75))
    if PLAIN[0]:
        return
    for i in range(6):                                            # its floor: worn flags
        for k in range(3):
            x, z = -10.75 + 1.32 * k + g.uniform(-.05, .05), SHED[0] + .72 + 1.42 * i + g.uniform(-.05, .05)
            slab(p['stone'], up3(x, LOW + .0 + .012 * g.random(), z), [1.27, .12, 1.36], .02 * g.normal(), dim(g.uniform(.72, .95), .3 * g.random()))
    # the bench along the barn's wall, with a kettle that gets a new bottom
    x, z0, z1, y = -w - .52, -2.6, 1.0, LOW + .92
    slab(p['pale'], up3(x, y - .05, (z0 + z1) / 2), [.72, .10, z1 - z0], 0, dim(.8))
    for z in (z0 + .25, (z0 + z1) / 2 - .2, z1 - .25):
        slab(p['beam'], up3(x, LOW + .41, z), [.56, .84, .13], 0, dim(.75))
    slab(p['wood:dark'], up3(x, LOW + .22, (z0 + z1) / 2), [.54, .05, z1 - z0 - .3])
    p.stops.append([up3(x, LOW, z0 + .3), up3(x, LOW, z1 - .3), .42])
    turned(p['copper'], up3(x - .02, y, -.35), [(.004, .0), (.17, .003), (.25, .08), (.26, .20), (.19, .31), (.12, .33), (.10, .30), (.17, .20), (.004, .03)], 24, 0., False)
    tube(p['copper'], [up3(x - .20, y + .12, -.22), up3(x - .34, y + .20, -.12), up3(x - .38, y + .32, -.09)], [.06, .04, .03], 6, 2., craft.plain)
    round_pan(p['copper'], up3(x + .10, y + .02, .15), up3(.1, 1, 0), .20, .015, 20), round_pan(p['iron'], up3(x - .14, y + .025, .52), up3(-.1, 1, .1), .15, .02, 18)
    beam_box(p['iron'], up3(x - .12, y + .035, .05), up3(1, 0, .5), up3(0, 1, 0), up3(-.5, 0, 1), [.13, .07, .06]), beam_box(p['pale'], up3(x - .02, y + .03, .26), up3(.3, 0, 1), up3(0, 1, 0), up3(1, 0, -.3), [.36, .032, .032])
    for k, (zz_, r_, st) in enumerate(((-2.20, .23, 'iron'), (-1.62, .27, 'copper'), (-1.05, .19, 'copper:dark'))):          # they wait for their turn
        turned(p[st], up3(x + .03, y, zz_), [(.004, 0), (r_ * .8, 0), (r_, r_ * .5), (r_, r_ * 1.1), (r_ * 1.09, r_ * 1.13), (r_ * .93, r_ * 1.13), (r_ * .86, .03), (.004, .03)], 16, k, False)
    for k, (zz_, r_, st) in enumerate(((-2.1, .26, 'iron'), (-1.35, .22, 'iron'), (-.6, .25, 'copper:dark'), (.3, .20, 'iron'))):
        turned(p[st], up3(x + .02, LOW + .245, zz_), [(r_ * .5, 0), (r_ * .95, r_ * .4), (r_, r_ * .9), (r_ * .8, r_ * 1.3), (r_ * .9, r_ * 1.36), (r_ * .7, r_ * 1.3), (r_ * .85, r_ * .8), (.004, .03)], 14, k, False)
    # hammers, shears and tongs hang along a lath over it, each by its own nail
    beam(p['wood'], up3(-w - .04, LOW + 1.98, -2.42), up3(-w - .04, LOW + 1.98, -.18), .05, .09)
    for k in range(7):
        z, long = -2.30 + .335 * k, .26 + .10 * (k * 5 % 3)
        t = up3(-w - .10, LOW + 1.95, z)
        if k % 3 == 0:
            tube(p['pale'], [t, t - [0, long, 0]], [.014, .018], 5, 2., craft.plain), beam_box(p['iron'], t - [0, long + .03, 0], up3(.2, 0, 1), up3(0, 1, 0), up3(1, 0, -.2), [.15, .07, .06])
        elif k % 3 == 1:
            for q in (-1, 1):
                tube(p['iron'], [t + [0, 0, q * .012], t + [-.01, -long * .7, q * .045], t + [-.01, -long - .12, q * .012]], [.010, .011, .008], 4, 2., craft.plain)
        else:
            tube(p['cloth:brown'], [t, t - [0, .06, 0]], [.006, .006], 3, 2., craft.plain), round_pan(p['copper'], t - [.01, .06 + long * .55, 0], up3(-1, 0, 0), long * .55, .035, 16)
    # a stump with the biggest cauldron of the village turned over on it: three patches, the fourth is being nailed on
    m = up3(-9.55, LOW, 2.55)
    turned(p['bark'], m, [(.47, 0), (.40, .14), (.38, .52)], 10, .4, False, .05, 3), lid(p['end'], m, .38, .52, 10, .4)
    big = [(.80, .30), (.86, .33), (.83, .40), (.80, .70), (.66, 1.02), (.38, 1.20), (.05, 1.25)]
    turned(p['iron'], m + [.05, .20, 0], big, 30, 0., False, .006, 5)
    for a, y_, r_, st in ((2.4, .60, .20, 'copper'), (3.4, .84, .17, 'copper:dark'), (4.5, .56, .15, 'copper')):
        o = up3(np.cos(a), 0, np.sin(a))
        q = m + [.05, .20 + y_, 0] + o * (.825 if y_ < .7 else .765)
        round_pan(p[st], q, unit(o + [0, .12 if y_ < .7 else .55, 0]), r_, .02, 16, a)
    p.stops.append([m, .92, None])
    slab(p['wood'], up3(-10.45, LOW + .44, 1.75), [.42, .06, .34], .5)          # whoever hammers sits here
    for k in range(3):
        a = .5 + 2.09 * k
        post(p['wood'], up3(-10.45 + .20 * np.cos(a), LOW, 1.75 + .17 * np.sin(a)), up3(-10.45 + .12 * np.cos(a), LOW + .42, 1.75 + .10 * np.sin(a)), .026, k, 5)
    p.stops.append([up3(-10.45, LOW, 1.75), .24, .5])
    # the grindstone in its trough
    m = up3(-10.1, LOW, -1.15)
    for z in (-.21, .21):
        beam(p['beam'], m + [-.42, 0, z], m + [-.05, .82, z], .09, .10), beam(p['beam'], m + [.42, 0, z], m + [.05, .82, z], .09, .10)
    o = m + [0, .86, 0]
    a = np.linspace(0, 2 * np.pi, 27)
    e = np.stack([np.cos(a), np.sin(a), 0 * a], 1) * .37
    sheet(p['stone'], np.stack([o + e - [0, 0, .065], o + e + [0, 0, .065]], 1), np.stack([e, e], 1))
    for q in (-1, 1):
        turned_disc(p['stone'], o + [0, 0, .066 * q], .37, 26, (0, 0, q))
    tube(p['iron'], [o + [0, 0, -.34], o + [0, 0, .40], o + [.20, -.06, .42], o + [.20, -.06, .56]], [.022, .022, .02, .03], 5, 2., craft.plain, close=True)
    p.stops.append([m, .46, None])
    # what waits: broken pans in a heap, iron bars, coal
    c = up3(-10.35, LOW, -3.05)
    for k in range(15):
        a, q = 2.4 * k, .62 * np.sqrt((k + .5) / 15)
        round_pan(p[('iron', 'copper:dark', 'iron', 'copper')[k % 4]], c + up3(np.cos(a) * q * 1.1, .10 + .46 * (1 - (q / .62) ** 1.5) + .04 * g.random(), np.sin(a) * q * .8), up3(np.cos(a) * .7 + .3 * g.normal(), .9, np.sin(a) * .7 + .3 * g.normal()), .21 + .11 * g.random(), .029, 14, k)
    turned(p['iron:char'], c, [(.70, 0), (.55, .22), (.25, .42), (.02, .48)], 9, 0., False, .08, 4)
    p.stops.append([c, .72, .55])
    for k in range(7):
        post(p['iron'], up3(-w - .55 + .05 * k, LOW, 1.55 + .07 * (k * 3 % 5)), up3(-w - .08, LOW + 1.7 + .20 * (k * 3 % 4), 1.45 + .09 * k), .017, k, 4)
    lantern(p, up3(-9.6, float(shed_under(-9.6)) - .02, 1.05), 1.15)


def outside(h):
    p, (w, d) = Pile(), half(h)
    roof(p), kettle(p)
    hangs(p, Skin(np.array([[up3(s * x, float(under(x, z)), z) for z in np.linspace(BACK, float(front(x)), 12)] for s in (-1, 1) for x in np.linspace(5., EAVE, 6)])))
    rect_walls(p['wood:dark'], h, under, None, False, low=LOW - .3, over=.12, jambs=p['beam'])
    g_ = np.random.default_rng(17)
    # its foot: stone as high as a hip. Rain has painted it green
    for (a, b, holes) in (((w, d), (-w, d), [(w - 2.05, w + 2.05, -9., 9.)]), ((-w, -d), (w, -d), []), ((-w, d), (-w, -d), []), ((w, -d), (w, d), [])):
        a, b = np.array(a), np.array(b)
        dr = unit(b - a)
        n = np.array([dr[1], -dr[0]])
        wall(p['field'], a + n * .13 - dr * .13, b + n * .13 + dr * .13, LOW - .3, lambda x: .80 + .05 * np.sin(x * 1.9), .16, [(q0 + .13, q1 + .13, y0, y1) for q0, q1, y0, y1 in holes], False)
        L = np.linalg.norm(b - a) + .26
        cuts = [(0, L)] if not holes else [(0, holes[0][0] + .13), (holes[0][1] + .13, L)]
        for x0, x1 in cuts:                                      # flat stones on top, the rain runs off them
            k = max(1, int((x1 - x0) / 1.15))
            for i in range(k):
                x = x0 + (x1 - x0) * (i + .5) / k
                q = a + n * .06 + dr * (x - .13)
                beam_box(p['stone:cream'], up3(q[0], .83 + .02 * np.sin(i * 4. + a[0]), q[1]), up3(dr[0], 0, dr[1]), up3(n[0] * .25, 1, n[1] * .25), up3(n[0], -.25, n[1]), [(x1 - x0) / k - .015, .09, .32], dim(.70 + .16 * abs(np.sin(i * 2.3)), 0))
                if i and i % 3 == 1 and not PLAIN[0]:                # real cushions of moss, only where two stones meet and water stays
                    for u in range(2):
                        o = a + n * (.02 + .10 * g_.random()) + dr * (x0 + (x1 - x0) * i / k - .13 + g_.uniform(-.09, .09))
                        e = g_.uniform(.035, .085)
                        turned(p['moss'], up3(o[0], .868 + .02 * np.sin(i * 4. + a[0]), o[1]), [(e, 0), (e * .80, e * .34), (e * .05, e * .50)], 7, u, False, .10, u + i)
    # the frame shows: uprights only, nothing runs across them
    for x in (-w + .13, -4.55, 2.62, 6.35, w - .13):
        beam(p['beam'], up3(x, .85, d + .03), up3(x, float(under(x, d)) + .05, d + .03), .24, .12)
    for x in (-w, w):
        for z in (-5.05, -2.6, 0., 2.6, 5.05):
            top = 3.02 if x < 0 and SHED[0] < z < SHED[1] else float(under(x, z)) + .05          # where the shed's plate lies they end under it
            beam(p['beam'], up3(x * 1.004, .85, z), up3(x * 1.004, top, z), .24, .12)
    for x in (-5.0, -1.7, 1.7, 5.0):
        beam(p['beam'], up3(x, .85, -d - .03), up3(x, float(under(x, -d)) + .05, -d - .03), .24, .12)
    craft.frame(p, -1.8, 1.8, 3.2, d, .4, wide=.30, out=.10, sill=False)
    # the way in: worn flags that rise a foot's height over two and a half metres. No step anywhere
    g = np.random.default_rng(5)
    tip = np.arctan2(.35, 2.4)
    for i in range(4):
        cut = np.array([-2.3, -.75, .85, 2.3]) + (np.r_[0, g.uniform(-.35, .35, 2), 0])
        z = 5.62 + .60 * (i + .5)
        for k in range(3):
            beam_box(p['stone'], up3((cut[k] + cut[k + 1]) / 2, .0 - .35 * (z - 5.62) / 2.4 - .115 + .008 * g.random(), z), up3(1, 0, 0), up3(0, np.cos(tip), np.sin(tip)), up3(0, -np.sin(tip), np.cos(tip)), [cut[k + 1] - cut[k] - .02, .24, .595], dim(g.uniform(.8, 1.), .3 * g.random()))
    slab(p['stone'], up3(0, -.06, 5.40), [3.6, .12, .46])
    # the loft: a door in the gable, a beam over it, and a pot that is being pulled up
    for x, o in ((-.17, -1), (1.37, 1)):
        beam(p['beam'], up3(x, 4.80, d + .05), up3(x, 6.42, d + .05), .16, .16)
    beam(p['beam'], up3(-.30, 6.50, d + .06), up3(1.50, 6.50, d + .06), .20, .17), beam(p['beam'], up3(-.35, 4.83, d + .10), up3(1.55, 4.83, d + .10), .26, .12)
    for i in range(4):
        beam_box(p['wood'], up3(1.52 + .33 * (i + .5), 5.62, d + .13 + .006 * (i % 2)), [0, 1, 0], [1, 0, 0], [0, 0, 1], [1.44 - .03 * (i % 2), .32, .045], dim(.72 + .06 * i))
    # sacking hangs behind the opening: the braces of the roof cross behind it, and seen from the right they stood in the frame like a slanted cross
    x = np.linspace(-.12, 1.32, 13)
    P = np.array([[up3(t, 6.40 - 1.46 * k, d - .29 + .035 * (.4 + k) * np.sin(i * 1.9 + k)) for i, t in enumerate(x)] for k in (0., .5, 1.)])
    c = np.array([[[f * (.80 + .20 * np.sin(i * 1.9 + 1.2)), 1, 1, 0] for i in range(13)] for f in (.50, .72, .84)])
    for o in (1, -1):
        sheet(p['sack'], P + up3(0, 0, .004 * o), up3(0, 0, o), c=c)
    if not PLAIN[0]:                                               # and before it stands what goes up and down there
        sack(p, up3(.18, 4.93, d - .10), .20, .56, 3)
        for k, (r, t) in enumerate(((.25, .17), (.21, .16), (.17, .15))):
            turned(p['copper' if k != 1 else 'iron'], up3(.86, 4.93 + .13 * k, d - .04), [(r * .84, 0), (r, t * .22), (r, t * .90), (r * 1.07, t * .93), (r * 1.07, t), (r * .95, t), (r * .90, t * .5)], 16, k, False)
        lid(p['iron'], up3(.86, 5.19, d - .04), .16, .14, 20, 0, .4)
    y = float(under(-.8, 8.0)) - .36
    beam(p['beam'], up3(-.8, y, d - .3), up3(-.8, y, 7.80), .20, .24)
    turned(p['iron'], up3(-.8, y - .30, 7.58), [(.04, .0), (.13, .02), (.13, .10), (.04, .12)], 16, 0., True)
    post(p['cloth:brown'], up3(-.8, 4.25, 7.58), up3(-.8, y - .1, 7.58), .034, 1, 4)
    turned(p['copper'], up3(-.8, 3.42, 7.58), [(.004, 0), (.34, .03), (.46, .10), (.54, .21), (.55, .32), (.51, .54), (.57, .64), (.55, .67), (.48, .54), (.52, .30), (.38, .09), (.004, .04)], 26, 0., False)
    a = np.linspace(.0, np.pi, 13)
    tube(p['iron'], [up3(-.8 + .54 * np.cos(q), 4.03 + .26 * np.sin(q), 7.58) for q in a], np.full(13, .020), 6, 2., craft.plain)
    flap(p, h, 'wood', 12)
    beam(p['pale'], up3(5.92, .88, d + .26), up3(3.08, .88, d + .26), .56, .09)
    for x in (3.45, 5.55):                                        # two knees carry the board
        beam(p['beam'], up3(x, .42, d + .15), up3(x, .82, d + .46), .10, .11)
    p.stops.append([up3(3.3, LOW, d + .22), up3(5.7, LOW, d + .22), .34])
    if not PLAIN[0]:
        lamps_and_wares(p, w, d)
    shed(p, w)
    return p


def round_pan(s, m, n, r, thick, sides=16, turn=0., nailed=False):
    """a round sheet seen from both sides, n looks out of it: a pan with a rim, or, thinner than 3 cm, a hammered patch. nailed: nobody ever sees its back. The photo lies flat on it"""
    n = unit(np.array(n, float))
    a = unit(np.cross(n, [0, 0, 1] if abs(n[2]) < .8 else [1, 0, 0]))
    b = np.cross(n, a)
    t = np.array([(0, .25), (.80, .25), (.93, 1.), (1., 1.), (.99, .8), (.84, 0), (0, 0)] if thick >= .03 else [(0, 1.), (.6, .9), (.93, .5), (1., 0), (0, -.2)])
    if nailed:
        t = np.array([(0, .5), (.84, .5), (1., 0)] if r > .26 else [(0, .5), (1., .5)])      # a small one is only a round sheet: from the street nobody sees more
    q, h = t[:, 0] * r, t[:, 1] * thick
    an = turn + 2 * np.pi * np.arange(sides + 1) / sides
    P = m + q[:, None, None] * (a * np.cos(an)[:, None] + b * np.sin(an)[:, None]) + h[:, None, None] * n
    d = np.gradient(t * [r, thick], axis=0)
    N = -d[:, 1][:, None, None] * (a * np.cos(an)[:, None] + b * np.sin(an)[:, None]) + d[:, 0][:, None, None] * n
    uv = np.stack([.12 + .37 * ((P - m) @ a + r) / max(2 * r, .75), .1 + .37 * ((P - m) @ b + r) / max(2 * r, .75)], -1)
    i, w = np.arange(sides), sides + 1
    t_ = [np.stack([i, w + i, w + i + 1], 1)] + [x for k in range(1, len(t) - 1 - (not nailed)) for x in (np.stack([k * w + i, (k + 1) * w + i, (k + 1) * w + i + 1], 1), np.stack([k * w + i, (k + 1) * w + i + 1, k * w + i + 1], 1))]
    if not nailed:
        k = len(t) - 2
        t_.append(np.stack([k * w + i, (k + 1) * w + i, k * w + i + 1], 1))
    t_, v = np.concatenate(t_), P.reshape(-1, 3)
    if (np.cross(v[t_[:, 1]] - v[t_[:, 0]], v[t_[:, 2]] - v[t_[:, 0]]) * N.reshape(-1, 3)[t_[:, 0]]).sum() < 0:
        t_ = t_[:, ::-1]
    s.mesh(v, t_, uv.reshape(-1, 2), np.tile(ONE, (len(v), 1)))


def cast(p, m, rings, sides, seed=0):
    """a pot of cast iron, not one grey: soot below, dull and rubbed places above, the grain of the sand it was poured in"""
    g = np.random.default_rng(seed)
    r, y = np.array(rings).T
    a = np.linspace(0, 2 * np.pi, sides + 1)
    f = np.stack([sum(np.sin(a * n + g.uniform(0, 6.3) + i * g.uniform(.2, .9)) / n ** .5 for n in (2, 3, 5, 8, 11)) for i in range(len(r))]) / 3.
    q = r[:, None] * (1 + .003 * f)
    P = np.stack([m[0] + q * np.cos(a), np.repeat((m[1] + y)[:, None], sides + 1, 1), m[2] - q * np.sin(a)], 2)
    d = np.stack([np.gradient(r), np.gradient(y)], 1)
    d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
    N = np.stack([np.cos(a) * d[:, 1:], np.repeat(-d[:, :1], sides + 1, 1), -np.sin(a) * d[:, 1:]], 2)
    dark = (.34 + .62 * step(.12, .5, y))[:, None] * (.92 + .30 * f)
    c = np.stack([np.clip(dark, .22, 1.2), 0 * f, 0 * f, 0 * f], 2)
    sheet(p['stone:dark'], P, N, .9, c=c)                         # the grain of a stone in the colour of iron: `iron` itself is smooth, hammered stuff


def lamps_and_wares(p, w, d):
    e = bracket(p, up3(-2.30, 2.95, d + .10), .62)
    lantern(p, e, 1.35)
    e = bracket(p, up3(2.95, 2.75, d + .10), .50)
    lantern(p, e, 1.1)
    # the sign of the house: a pan as wide as a cart wheel, hung by its handle at the left of the gate
    m = up3(-5.75, 2.35, d + .16)
    turned_ = [(.70, .010), (.835, .028), (.875, .070), (.93, .165), (.955, .172), (.970, .188), (.955, .205), (.925, .200), (.90, .185), (.845, .085), (.80, .062), (.40, .058), (0, .056)]
    a = np.linspace(0, 2 * np.pi, 37)
    P = np.array([[m + up3(np.cos(q) * r, np.sin(q) * r, y) for q in a] for r, y in turned_])
    dd = np.gradient(np.array(turned_), axis=0)
    dd /= np.linalg.norm(dd, axis=1, keepdims=True)
    flat = lambda x, y: np.stack([.33 + (.85 * x + .53 * y) / 3.7, .42 + (.85 * y - .53 * x) / 3.7], -1)      # less than half a photo and turned: the photo repeats, and its seams would draw a cross on the round
    sheet(p['copper'], P, np.array([[up3(np.cos(q) * t[1], np.sin(q) * t[1], -t[0]) for q in a] for t in dd]), uv=flat(P[..., 0] - m[0], P[..., 1] - m[1]))
    tube(p['iron'], [m + up3(.0, .88, .12), m + up3(.02, 1.20, .10), m + up3(.03, 1.86, .07)], [.075, .05, .055], 6, 2., craft.plain, close=True)
    ring(p['iron'], m + up3(.03, 1.95, .06), .075, .016, 9)
    beam(p['iron'], m + up3(.03, 2.01, -.06), m + up3(.03, 2.03, .16), .035)
    # below it a bench with today's pots, and what is too big for it stands beside it
    bench(p, up3(-6.95, LOW, d + .62), up3(-4.75, LOW, d + .62), .46, .46, 'pale', True)
    for k, (x, r, t, st) in enumerate(((-6.68, .20, .24, 'copper'), (-6.18, .24, .30, 'iron'), (-5.68, .17, .20, 'copper'), (-5.30, .15, .26, 'copper:dark'), (-4.96, .13, .15, 'iron'))):
        q = up3(x, LOW + .46, d + .60 + .03 * (k % 2))
        turned(p[st], q, [(r * .84, 0), (r, t * .22), (r, t * .90), (r * 1.07, t * .93), (r * 1.07, t), (r * .95, t), (r * .90, t * .5)], 16, k, False)
        lid(p['iron'], q, r * .95, t * .97, 11, k, .4) if k % 2 == 0 else lid(p[st], q, r * .9, t * .10, 11, k, .5)
    m = up3(-4.10, LOW, d + .75)
    cast(p, m, [(.05, .105), (.22, .110), (.36, .135), (.455, .200), (.507, .290), (.525, .400), (.533, .404), (.533, .424), (.524, .430), (.512, .560), (.482, .670), (.448, .742), (.432, .775), (.440, .800), (.478, .832), (.498, .842),
                (.500, .858), (.484, .868), (.455, .856), (.415, .800), (.408, .760), (.440, .690), (.470, .600)], 32, 4)
    lid(p['iron:blue'], m, .468, .61, 26, 0., .8)                      # rain water stands in it
    for k in range(3):
        q = .4 + 2.09 * k
        tube(p['iron'], [m + up3(np.cos(q) * .33, .23, np.sin(q) * .33), m + up3(np.cos(q) * .385, .11, np.sin(q) * .385), m + up3(np.cos(q) * .40, .025, np.sin(q) * .40), m + up3(np.cos(q) * .43, 0, np.sin(q) * .43)], [.058, .042, .034, .046], 11, 2., craft.plain, close=True)
    for q in (.0, np.pi):                                          # two ears one could put a pole through
        a = np.linspace(-.1, np.pi + .1, 11)
        o, t = up3(np.cos(q), 0, np.sin(q)), up3(-np.sin(q), 0, np.cos(q))
        tube(p['iron'], [m + o * (.470 + .085 * np.sin(g)) + t * .085 * np.cos(g) + [0, .72 + .03 * np.sin(g), 0] for g in a], np.full(11, .017), 9, 2., craft.plain)
    p.stops.append([m, .55, .8])
    # at the right of the hatch pots stand in each other, the smallest one on top of all
    m, y = up3(6.62, LOW, d + .62), 0.
    for k, (q, t) in enumerate(((.46, .46), (.38, .36), (.30, .30), (.22, .23), (.15, .17), (.10, .12))):
        o = m + up3(.03 * np.sin(k * 2.), y, .02 * np.cos(k * 3.))
        turned(p[('iron', 'copper', 'iron', 'copper', 'copper:dark', 'copper')[k]], o, [(q * .82, 0), (q * .97, t * .25), (q, t * .92), (q * 1.08, t * .94), (q * 1.08, t), (q * .94, t)], 18, k, False)
        lid(p['iron'], o, q * .95, t * .96, 12, k, .35)
        y += t * .87
    p.stops.append([m, .52, y])
    # the right wall: ladles and lids under the eave, where the wind makes them knock, a water barrel, ivy
    x = w + .30
    rail = up3(x, 2.62, 2.36), up3(x, 2.62, .24)
    beam(p['beam'], *rail, .06)
    for q in rail:
        post(p['iron'], q, up3(q[0], float(under(q[0], q[2])), q[2]), .014, 1, 4)
    for k in range(5):
        t, long = up3(x, 2.60, 2.18 - k * .44), .42 + .10 * (k * 5 % 3)
        if k % 3 == 1:
            post(p['cloth:brown'], t, t - [0, .14, 0], .008, k, 3)
            for s in (-1, 1):
                round_pan(p['copper'], t - [0, .36, 0], up3(s, 0, 0), .22, .04, 14)
        else:
            post(p['iron'], t, t - [0, long, 0], .013, k, 4)
            turned(p['copper' if k % 2 else 'iron'], t - [0, long + .08, 0], [(.004, 0), (.075, .02), (.085, .08), (.07, .08), (.05, .03), (.004, .02)], 10, k, False)
    barrel(p, up3(w + .58, LOW, 4.75), .36, .92, 'water', 5)
    tube(p['copper:dark'], [up3(EAVE - .02, 3.24, 5.35), up3(w + .62, 2.70, 5.0), up3(w + .58, 1.0, 4.78)], [.055, .05, .06], 6, 2., craft.plain)      # rain comes down through old spouts
    firewood(p, up3(w + .14, LOW, -2.6), 2.6, 1.10, .46, np.pi / 2, 4)
    p.stops.append([up3(w + .40, LOW, -3.7), up3(w + .40, LOW, -1.5), .34])
    climber_on(p, plants.IVY, up3(w, 3.0, -3.9), (0, 0, -1), (1, 0, 0), 1.6, 2.7, 12)
    # behind: the ladder for the roof leans there, charcoal in sacks
    ladder(p, up3(-3.5, LOW, -d - 1.25), up3(-3.38, 4.35, -d - .06), .46, 13)
    p.stops.append([up3(-3.5, LOW, -d - 1.1), .34, None])
    for k, x in enumerate((3.0, 3.6, 4.25)):
        sack(p, up3(x, LOW, -d - .55 - .06 * (k % 2)), .28, .62 - .05 * k, k, ':char')
    p.stops.append([up3(3.0, LOW, -d - .55), up3(4.25, LOW, -d - .55), .32])
    climber_on(p, plants.IVY, up3(-6.2, 3.2, -d), (1, 0, 0), (0, 0, -1), 2.2, 3.2, 14)
