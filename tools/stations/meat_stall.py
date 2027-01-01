"""The butcher's stall for the camp: three steps of cold stone in an oak frame, a rail with hooks behind, a lantern on a bent rod.
Shape only, `make.py TILES stall` paints it into game/meats/art/stall.glb and stall.png. Same directions as shapes.py: x along the table,
the cook stands at -z. The steps are the same numbers as STEP, LOW and FRONT in game/meats/part.gd: 15 crates stand on them, five on each."""
import math

from cartlib import RNG, Part, lerp, ngon, rect, v3
from shapes import P, UP, lantern, plank, rod

W, D, H = .90, .43, .88
STEP, RISE = .2867, .130


def stall():
    p = Part('Stall')
    RNG.seed(77)
    zs = [-D + STEP * i for i in range(4)]
    hs = [H + RISE * i for i in range(3)]
    # the steps: three slabs each, never joint over joint
    for i, cuts in enumerate(((-.31, .34), (-.24, .27), (-.36, .25))):
        xs = (-W + .002,) + cuts + (W - .002,)
        for k in range(3):
            z0, z1 = zs[i] - .012, zs[i + 1] + (.010 if i < 2 else -.004)
            plank(p, P(xs[k] + .003, hs[i] - .021, (z0 + z1) / 2), P(xs[k + 1] - .003, hs[i] - .021, (z0 + z1) / 2), z1 - z0, .042, UP, 'stone', .006, tone=RNG.uniform(.35, .65))
        y = hs[i] - .030                                     # wood under the joints: through an open one the bright ground shone like a tooth
        p.add([P(-W, y, zs[i] + .004), P(W, y, zs[i] + .004), P(W, y, zs[i + 1]), P(-W, y, zs[i + 1])], [[3, 2, 1, 0]], [[(0, 0), (1.8, 0), (1.8, .28), (0, .28)]], 'dark', tone=.3)
        if i:                                                # a board closes the front of each step
            p.add([P(-W, hs[i - 1] - .01, zs[i] + .004), P(W, hs[i - 1] - .01, zs[i] + .004), P(W, hs[i] - .040, zs[i] + .004), P(-W, hs[i] - .040, zs[i] + .004)], [[3, 2, 1, 0]], [[(0, .1), (1.8, .1), (1.8, 0), (0, 0)]], 'dark', tone=.5)
    # the box under them
    for y0, y1, t in ((.520, .688, .40), (.690, .836, .62)):
        plank(p, P(-W, (y0 + y1) / 2, -D + .014), P(W, (y0 + y1) / 2, -D + .014), y1 - y0, .026, (0, 1, 0), 'ochre', ends=False, tone=t)
    y = .520
    for h in (.19, .205, .18):
        plank(p, P(-W, y + h / 2, D - .014), P(W, y + h / 2, D - .014), h - .003, .026, (0, -1, 0), 'ochre', ends=False, tone=RNG.uniform(.3, .7))
        y += h
    p.add([P(-W, .525, -D), P(W, .525, -D), P(W, .525, D), P(-W, .525, D)], [[0, 1, 2, 3]], [[(0, 0), (1.8, 0), (1.8, .9), (0, .9)]], 'dark')
    # the sides follow the steps and stand a little higher, so that nothing slides off
    e = .034
    line = [(-D - .012, .49), (D + .012, .49), (D + .012, hs[2] + e + .012), (zs[2] + .02, hs[2] + e + .012), (zs[2] - .018, hs[2] + e - .02), (zs[2] - .018, hs[1] + e), (zs[1] - .018, hs[1] + e), (zs[1] - .018, hs[0] + e), (-D + .02, hs[0] + e), (-D - .012, hs[0] + e - .024)]
    for x, t in ((-W - .016, .42), (W + .016, .58)):
        p.prism([(-a, b) for a, b in line], .032, P(x, 0, 0), (0, 1, 0), (0, 0, 1), 'ochre', .005, tone=t)
    # four stout feet, splayed like a milking stool
    for x in (-1, 1):
        for z in (-1, 1):
            p.sweep([P(x * .800, .53, z * .345), P(x * .822, .25, z * .362), P(x * .838, -.05, z * .372)], rect(.088, .080, .010), (0, 1, 0), 'oak', scale=lambda s: (lerp(1, .82, s),) * 2, cap=0, caps=False, tone=RNG.uniform(.3, .6))
    # low down a board with what a butcher needs beside him: a bucket, linen, a coil of rope
    plank(p, P(-.80, .185, .03), P(.80, .185, .03), .36, .034, UP, 'dark', ends=False, tone=.45)
    c = P(-.40, .203, .02)
    p.lathe([(.098, 0), (.112, .10), (.127, .225)], 11, c, UP, 'oak', False, wob=.0)
    p.lathe([(.117, .225), (.100, .02), (0, .02)], 11, c, UP, 'dark', False)
    p.lathe([(.127, .225), (.117, .225)], 11, c, UP, 'oak', False)
    for h, r in ((.045, .1085), (.165, .1235)):
        p.lathe([(r, h), (r + .0015, h + .022)], 11, c, UP, 'iron', False)
    for h, w, t, x in ((.223, .215, .042, .06), (.262, .200, .036, .068), (.296, .190, .032, .055)):
        p.sweep([P(x - .09, h, .03), P(x + .10, h, .03 + (h - .25) * .3)], rect(w, t, .012), UP, 'linen', cap=0, tone=RNG.uniform(.3, .7))
    for k, (r, h) in enumerate(((.098, .220), (.104, .244), (.094, .267))):
        p.ring(P(.47, h, .02), UP, r, .0145, 9, 4, 'rope')
    # two posts at the back and a rail that lies on their ends: a gate, nothing stands out over it
    top = 1.760
    for x, s in ((-W - .010, -1), (W + .010, 1)):
        p.sweep([P(x + s * .030, .56, D + .020), P(x + s * .030, 1.20, D + .020), P(x + s * .018, top, D + .004)], rect(.056, .056, .006), (0, 1, 0), 'oak', cap=0, tone=.45)
    plank(p, P(-W - .075, top + .026, D + .004), P(W + .075, top + .026, D + .004), .066, .056, UP, 'dark', .008, tone=.5)
    # seven hooks, each driven into the rail from below and bent forward
    for k in range(7):
        x = -.69 + k * .215
        z = D - .006
        h = top - .004
        p.sweep([P(x, h + .012, z), P(x, h - .050, z), P(x + .004, h - .085, z - .012), P(x + .002, h - .096, z - .042), P(x - .002, h - .060, z - .060)], ngon(.0064, 4), (1, 0, 0), 'iron', scale=lambda s: (lerp(1, .55, s),) * 2, cap=0, caps=False)
    # a rod out of the post at the cook's left carries the lantern forward over the steps
    a = [P(.938, 1.34, D + .030), P(.985, 1.62, D + .010), P(.990, 1.86, .300), P(.950, 1.985, .130), P(.880, 2.010, -.020), P(.820, 1.975, -.100)]
    rod(p, a, [.022, .020, .017, .014, .010, .005], 6, 'bark_thin', (1, 0, 0), caps=False)
    lantern(p, .838, 1.690, -.075, .7)
    p.sweep([P(.838, 1.990, -.075), P(.838, 1.870, -.075)], ngon(.0055, 4), (1, 0, 0), 'iron', cap=0, caps=False)
    return p


ALL = [stall]
