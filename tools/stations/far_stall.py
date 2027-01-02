"""The far trader's stall for the camp: three steps of bamboo under straw mats, a frame of bent poles, a paper lantern.
Shape only, `make.py TILES far` paints it into game/east/art/stall.glb and stall.png. Same directions as shapes.py: x along the table,
the cook stands at -z. The steps are the same numbers as STEP, LOW and FRONT in game/east/part.gd: five crates stand on each."""
import math

from cartlib import RNG, Part, lerp, ngon, rect, v3
from shapes import P, UP, plank, rod

W, D, H = .90, .43, .88
STEP, RISE = .2867, .130


def cane(p, a, b, r, n=6, mat='rod', tone=.5, knots=3, up=(0, 1, 0)):
    """a bamboo cane: straight, with knots that stand out a little, never the same distance apart"""
    a, b = v3(*a), v3(*b)
    at = sorted((k + .5 + RNG.uniform(-.22, .22)) / knots for k in range(knots))
    L = float(((b - a) ** 2).sum()) ** .5
    e = .007 / L
    pts, fat = [0.], [1.]
    for t in at:
        pts += [t, t + e]
        fat += [.95, 1.14]
    pts.append(1.)
    fat.append(1.)
    p.sweep([a + (b - a) * t for t in pts], ngon(r, n), up, mat, scale=lambda s: (fat[min(range(len(pts)), key=lambda i: abs(pts[i] - s))],) * 2, cap=0, tone=tone)


def tie(p, at, axis, r, k=3, step=.0085):
    """rope round a cane, so many turns beside each other"""
    a = v3(*axis)
    for i in range(k):
        p.ring(v3(*at) + a * (i - (k - 1) / 2) * step, axis, r, .0060, 6, 3, 'rope')


def paper_lantern(p, x, h, z):
    """a round one of oiled paper over five ribs that only run upwards; (x, h, z) is the middle of its flame"""
    c = P(x, h - .100, z)
    n = 11
    prof = [(.030, .012), (.062, .040), (.080, .085), (.084, .120), (.076, .160), (.052, .196), (.030, .212)]
    p.lathe(prof, n, c, UP, 'horn', True, seed=.5)
    for y, r in ((.004, .034), (.208, .034)):                # its two wooden rims
        p.lathe([(0, y), (r, y), (r, y + .014), (0, y + .014)], 7, c, UP, 'dark', False)
    for i in range(5):
        a = 2 * math.pi * (i + .25) / 5
        d = v3(math.cos(a), math.sin(a), 0)
        p.sweep([c + d * (r + .0015) + UP * y for r, y in prof], ngon(.0042, 3), d, 'dark', cap=0, caps=False)
    p.sweep([c + UP * .216, c + UP * .330], ngon(.0045, 4), (1, 0, 0), 'rope', cap=0, caps=False)


def far():
    p = Part('Far')
    RNG.seed(41)
    zs = [-D + STEP * i for i in range(4)]
    hs = [H + RISE * i for i in range(3)]
    for i in range(3):
        z0, z1 = zs[i], zs[i + 1]
        # a mat of straw on each step, its edge bound in dark linen, two canes before it so that nothing slides off
        plank(p, P(-W + .004, hs[i] - .006, (z0 + z1) / 2 + .008), P(W - .004, hs[i] - .006, (z0 + z1) / 2 + .008), z1 - z0 - .020, .012, UP, 'straw', .002, tone=.5)
        plank(p, P(-W, hs[i] - .020, (z0 + z1) / 2), P(W, hs[i] - .020, (z0 + z1) / 2), z1 - z0, .018, UP, 'dark', .0, ends=False, tone=.4)
        cane(p, P(-W - .012, hs[i] - .010, z0 - .002), P(W + .012, hs[i] - .010, z0 - .002), .0165, 6, tone=RNG.uniform(.4, .6), knots=5)
        # the front of each step: canes one over the other
        low = .500 if i == 0 else hs[i - 1] + .004
        high = hs[i] - .030
        k = max(3, int(round((high - low) / .052)))
        for j in range(k):
            y = lerp(low + .016, high - .010, j / (k - 1))
            cane(p, P(-W + .006, y, z0 + .016), P(W - .006, y, z0 + .016), (high - low) / k * .52, 4, tone=RNG.uniform(.25, .75), knots=2 if j % 2 else 3)
        foot = low - (.01 if i == 0 else .07)                                # one looks steeply down behind the mat: it has to reach below it
        p.add([P(-W, foot, z0 + .018), P(W, foot, z0 + .018), P(W, high + .01, z0 + .018), P(-W, high + .01, z0 + .018)], [[3, 2, 1, 0]], [[(0, .1), (1.8, .1), (1.8, 0), (0, 0)]], 'dark', tone=.2)
    # behind, and under it
    for y0, y1, t in ((.500, .690, .35), (.692, .880, .55), (.882, 1.118, .45)):
        plank(p, P(-W, (y0 + y1) / 2, D - .012), P(W, (y0 + y1) / 2, D - .012), y1 - y0, .020, (0, -1, 0), 'dark', ends=False, tone=t)
    p.add([P(-W, .502, -D + .01), P(W, .502, -D + .01), P(W, .502, D), P(-W, .502, D)], [[0, 1, 2, 3]], [[(0, 0), (1.8, 0), (1.8, .9), (0, .9)]], 'dark')
    # its ends are woven, in a frame that follows the steps
    e = .030
    line = [(-D + .004, .505), (D - .004, .505), (D - .004, hs[2] + e), (zs[2] + .006, hs[2] + e), (zs[2] + .006, hs[1] + e), (zs[1] + .006, hs[1] + e), (zs[1] + .006, hs[0] + e), (-D + .004, hs[0] + e)]
    for x in (-W - .006, W + .006):
        p.prism([(-a, b) for a, b in line], .016, P(x, 0, 0), (0, 1, 0), (0, 0, 1), 'straw', .002, tone=.35)
        s = 1 if x > 0 else -1
        xx = x + s * .010
        rim = line[2:] + []
        for (za, ha), (zb, hb) in zip(rim[:-1], rim[1:]):
            cane(p, P(xx, ha, za), P(xx, hb, zb), .0115, 4, tone=.55, knots=1)
        cane(p, P(xx, .512, D), P(xx, .512, -D), .0150, 6, tone=.4, knots=5)
    # four legs of thick cane, splayed, tied to the frame
    for x in (-1, 1):
        for z in (-1, 1):
            a, b = P(x * (W + .014), (hs[0] + .050) if z < 0 else .60, z * (D - .018)), P(x * (W + .020), -.05, z * (D - .004))
            cane(p, a, b, .0285, 6, tone=RNG.uniform(.35, .6), knots=4, up=(1, 0, 0))
            for h in ((.525, .840) if z < 0 else (.525,)):
                tie(p, P(x * (W + .016), h, z * (D - .012)), (0, 0, 1), .0335, 2)
    # low down a shelf of five canes with what a long way needs: two rolled mats, a hamper with its lid on
    for j in range(5):
        cane(p, P(-W - .01, .172, -.17 + j * .085), P(W + .01, .172, -.17 + j * .085), .0150, 4, tone=RNG.uniform(.3, .7), knots=1)
    for z in (-.20, .20):
        cane(p, P(-W - .014, .150, z * 1.9), P(-W - .014, .150, -z * 1.9), .0135, 4, knots=1) if z < 0 else cane(p, P(W + .014, .150, -z * 1.9), P(W + .014, .150, z * 1.9), .0135, 4, knots=1)
    for x0, x1, y, z, r, t in ((-.80, -.12, .250, -.085, .063, .6), (-.76, -.16, .244, .060, .057, .4)):
        p.sweep([P(x0, y, z), P((x0 + x1) / 2, y + .002, z), P(x1, y, z + .01)], ngon(r, 9), (0, 1, 0), 'straw', cap=0, tone=t)
        for x in (lerp(x0, x1, .22), lerp(x0, x1, .79)):
            tie(p, P(x, y, z + .003), (1, 0, 0), r + .002, 1)
    q = (.40, .187, -.005)
    p.lathe([(.145, 0), (.168, .060), (.172, .150)], 13, P(*q), UP, 'coil', True)
    p.lathe([(.178, .140), (.180, .165), (.120, .205), (.030, .222), (0, .223)], 13, P(*q), UP, 'coil', True, tone=.7)
    p.lathe([(.172, .1401), (.178, .1400)], 13, P(*q), UP, 'dark', False)
    # two poles behind and a cane over them that bends up at its ends, as a yoke one carries such a stall on
    top = 1.700
    for s in (-1, 1):
        cane(p, P(s * (W - .030), .52, D + .020), P(s * (W - .010), top, D + .012), .0215, 6, tone=.5, knots=5, up=(1, 0, 0))
        for h in (.66, 1.06):
            tie(p, P(s * (W - .028 + (h - .52) * .017), h, D + .0185), (0, 0, 1), .0265, 2)
    bow = [(-1.100, .070), (-1.000, .030), (-.80, .008), (-.45, 0), (.0, -.004), (.45, 0), (.80, .008), (1.000, .030), (1.100, .070)]
    p.sweep([P(x, top + .020 + y, D + .012) for x, y in bow], ngon(.0225, 7), UP, 'rod', scale=lambda s: (lerp(1, .55, abs(s * 2 - 1) ** 2),) * 2, cap=0, tone=.55)
    for s in (-1, 1):
        tie(p, P(s * (W - .010), top + .024, D + .012), (1, 0, 0), .0275, 2)
    # a thinner pole leans forward from the cook's left end, the lantern hangs at its tip
    a = [P(-.890, 1.18, D + .034), P(-.915, 1.48, D + .006), P(-.910, 1.75, .310), P(-.880, 1.895, .140), P(-.845, 1.925, -.010), P(-.820, 1.895, -.085)]
    rod(p, a, [.017, .016, .014, .012, .009, .006], 6, 'rod', (1, 0, 0), caps=False)
    for h in (1.20, 1.36):
        tie(p, P(-.893 - (h - 1.2) * .03, h, D + .026), (0, 0, 1), .030, 2)
    paper_lantern(p, -.822, 1.660, -.082)
    return p


ALL = [far]
