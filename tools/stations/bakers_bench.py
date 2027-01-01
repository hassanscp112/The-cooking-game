"""The bakers' long bench for the camp (Hassan, 2027-01-01: "The pizza place also needs to be bigger"), 2.10 m of old boards over a flour trough, and
the step behind it on which all stands that goes on a pizza. Shape only, `make.py TILES bench` paints both into game/pizza/art/bench.glb and bench.png.
Same directions as shapes.py: x along the table, the cook stands at -z. The step comes later than the bench (with the oven), so it is a body of its own.
The numbers are those of BODY.end_left in game/stations/stations.gd, of game/pizza/shelf.gd and of game/dough/bakery.gd."""
import math

from cartlib import RNG, Part, lerp, ngon, rect, unit, v3
from shapes import P, UP, lantern, plank, rod

W, D, H = 1.05, .31, .88
BIN = .33                                                    # so much further out is the open flour than on the short table
STEP, DEEP = .10, .295                                       # how much higher the step is, and how deep
# what stands where (x, z, radius): make.py paints the ring each one wore into the wood
ON_BENCH = [(.94, .19, .062), (.76, .235, .050), (.36, .215, .046), (-.98, .245, .050)]
ON_STEP = [(-.74, .145), (-.40, .135), (-.125, .088), (.090, .088), (.305, .088), (.520, .088), (.735, .088)]


def bench():
    p = Part('Bench')
    RNG.seed(21)
    x0, x1 = -W + .004, 1.045 + BIN
    # the lid one works on: three wide old boards, the one in front as thick as a fist and worn round
    z = -D
    for k, w in enumerate((.226, .190, .204)):
        t = .058 if k == 0 else .044
        plank(p, P(-W + RNG.uniform(0, .008), H - t / 2, z + w / 2), P(W - .002, H - t / 2, z + w / 2), w, t, UP, 'pale', .010 if k == 0 else .0, tone=RNG.uniform(.35, .7))
        z += w
    # the long sides lean out: 0.83 high at the rim, 0.58 at the floor
    top, low, t = .268, .190, .030
    L = x1 - x0
    for s in (-1, 1):
        q = [P(x0, .835, s * top), P(x1, .835, s * top)]
        a = [P(x0, .56, s * low), P(x0, .835, s * top), P(x0, .835, s * (top - t)), P(x0, .60, s * (low - t + .035))]
        b = [v + v3(L, 0, 0) for v in a]
        F = [[0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3]]
        uv = [[(0, 0), (L, 0), (L, .3), (0, .3)], [(0, .3), (L, .3), (L, .33), (0, .33)], [(0, .4), (L, .4), (L, .65), (0, .65)]]
        if s < 0:
            F, uv = [f[::-1] for f in F], [u[::-1] for u in uv]
        p.add(a + b, F, uv, 'oak', tone=.45 + .2 * s)
    p.add([P(x0, .60, -low), P(x1, .60, -low), P(x1, .60, low), P(x0, .60, low)], [[3, 2, 1, 0]], [[(0, .4), (L, .4), (L, 0), (0, 0)]], 'pale', tone=.6)
    p.add([P(x0, .555, -low), P(x1, .555, -low), P(x1, .555, low), P(x0, .555, low)], [[0, 1, 2, 3]], [[(0, 0), (L, 0), (L, .4), (0, .4)]], 'dark', tone=.5)
    # two bands of iron hold the long trough together
    for x in (-.52, .50):
        for s in (-1, 1):
            p.sweep([P(x, .548, s * (low + .005)), P(x, .836, s * (top + .005))], rect(.042, .008, 0), (1, 0, 0), 'iron', cap=0, caps=False, tone=.5)
    # inner wall between the closed part and the open flour
    p.board(P(.708 + BIN, .60, 0), P(.708 + BIN, .838, 0), .52, .026, (1, 0, 0), 'oak', 0, 1, taper=(1.0, 1), cap=0)
    # the two ends: thick boards with ears to carry it by
    for x, s in ((x0 - .020, -1), (x1 + .016, 1)):
        hi = .875 if s < 0 else .905
        ears = [(-.155, .505), (.155, .505), (.215, .60), (.290, .79), (.365, .835), (.378, hi - .02), (.340, hi), (.21, hi - .012), (.12, hi - .030), (-.12, hi - .030), (-.21, hi - .012), (-.340, hi), (-.378, hi - .02), (-.365, .835), (-.290, .79), (-.215, .60)]
        if s < 0:                                            # this one ends under the lid
            ears = [(-.155, .505), (.155, .505), (.215, .60), (.276, .79), (.296, .834), (-.296, .834), (-.276, .79), (-.215, .60)]
        p.prism(ears, .044, P(x, 0, 0), (0, 1, 0), (0, 0, 1), 'oak', .006, tone=.35)
    # legs: three pairs of branches as they grew, none like the other
    for x, z, bow, r in ((-.84, -.16, .045, .044), (-.86, .17, -.05, .046), (.14, -.16, -.030, .042), (.11, .17, .035, .044), (1.16, -.16, -.05, .045), (1.13, .17, .04, .043)):
        sx, sz = (0 if abs(x) < .3 else 1 if x > 0 else -1), (1 if z > 0 else -1)
        pts = [P(x, .60, z), P(x + bow * .8, .42, z + sz * .045), P(x + sx * .03 + bow, .22, z + sz * .045), P(x + sx * .055, .06, z + sz * .080), P(x + sx * .07, -.06, z + sz * .095)]
        rod(p, pts, [r * 1.15, r * .92, r, r * .84, r * .95], 6, 'bark_thin', (1, 0, 0), caps=False)
    # low down a board from leg to leg, and on it what a baker keeps dry: two sacks of flour, a clay jar with its lid, rolled linen
    plank(p, P(-.80, .205, 0), P(1.08, .205, 0), .30, .034, UP, 'dark', ends=True, tone=.45)
    for x, z, r, h, turn in ((-.55, .0, .150, .250, .2), (-.24, .02, .135, .225, 1.1)):
        k = lambda a: 1 + .05 * math.sin(3 * a + turn)
        prof = [(.0, .004), (.72, .0), (.98, .07), (1.0, .36), (.92, .70), (.62, .90), (.30, .985), (.24, 1.02)]
        p.lathe([(r * a, h * b) for a, b in prof], 8, P(x, .222, z), UP, 'linen', True, wob=.05)
        p.ring(P(x, .222 + h * .99, z), UP, r * .27, .011, 6, 3, 'rope')
        p.lathe([(r * .24, h * 1.02), (r * .42, h * 1.13), (r * .46, h * 1.22), (r * .30, h * 1.18), (0, h * 1.10)], 6, P(x, .222, z), UP, 'linen', True, wob=.12)
    p.lathe([(.078, 0), (.120, .075), (.122, .150), (.088, .205), (.092, .222)], 8, P(.44, .222, .01), UP, 'pot_clay', True)
    p.lathe([(.104, .218), (.104, .232), (.030, .246), (.026, .268), (0, .272)], 8, P(.44, .222, .01), UP, 'oak', False)
    for h, w, t, x in ((.250, .25, .050, .80), (.296, .23, .042, .81), (.334, .21, .036, .80)):
        p.sweep([P(x - .12, h, .01), P(x + .12, h, .01 + (h - .28) * .3)], rect(w, t, .014), UP, 'linen', cap=0, tone=RNG.uniform(.3, .7))
    # a wooden rod from the far side bends over the open flour and carries the lantern
    a = [P(.93 + BIN, .52, .27), P(.945 + BIN, .90, .345), P(.965 + BIN, 1.30, .380), P(.955 + BIN, 1.66, .385), P(.895 + BIN, 1.90, .365), P(.785 + BIN, 1.975, .320), P(.665 + BIN, 1.935, .270), P(.625 + BIN, 1.900, .250)]
    rod(p, a, [.026, .025, .023, .021, .018, .015, .011, .005], 5, 'rod', (1, 0, 0), caps=False)
    for h in (.62, .79):                                     # tied to the trough
        k = lerp(a[0], a[1], (h - .52) / .38)
        p.ring(k, unit(a[1] - a[0]), .030, .008, 6, 3, 'rope')
    lantern(p, .665 + BIN, 1.635, .270, 1.0)
    p.sweep([P(.665 + BIN, 1.935, .270), P(.665 + BIN, 1.815, .270)], ngon(.0055, 4), (1, 0, 0), 'iron', cap=0, caps=False)
    # a little hand broom for the flour hangs at the cook's side of the open end
    x = 1.085 + BIN
    k = P(x, .80, -.20)
    p.nail(P(x - .005, .825, -.20), (1, 0, 0), .011, .030, 5)
    p.sweep([k + UP * .015 + v3(.02, 0, 0), k - UP * .12 + v3(.018, 0, 0)], ngon(.012, 5), (0, 1, 0), 'rod', cap=0, smooth=True)
    p.sweep([k - UP * .11 + v3(.018, 0, 0), k - UP * .17 + v3(.02, 0, 0), k - UP * .285 + v3(.026, -.012, 0)], ngon(1, 6, .034, .020), (1, 0, 0), 'straw', scale=lambda s: (lerp(.55, 1.5, s), lerp(.7, 1.1, s)), cap=0, smooth=True)
    return p


def step():
    p = Part('Step')
    RNG.seed(45)
    h, z0, z1 = H + STEP, D, D + DEEP
    # two boards, their ends not in one line, and a low lip behind so that nothing rolls off
    plank(p, P(-W, h - .017, z0 + .074), P(W - .010, h - .017, z0 + .074), .148, .034, UP, 'pale', .007, tone=.42)
    plank(p, P(-W + .012, h - .017, z0 + .2215), P(W, h - .017, z0 + .2215), .147, .034, UP, 'pale', tone=.62)
    plank(p, P(-W, h + .004, z1 + .010), P(W, h + .004, z1 + .010), .084, .020, (0, 1, 0), 'ochre', .004, tone=.5)
    # its front is closed down to the bench and leans against its back edge: no gap to see the ground through
    p.add([P(-W + .03, H - .008, z0 - .004), P(W - .03, H - .008, z0 - .004), P(W - .03, h - .032, z0 + .022), P(-W + .03, h - .032, z0 + .022)], [[3, 2, 1, 0]], [[(0, .1), (2.0, .1), (2.0, 0), (0, 0)]], 'dark', tone=.5)
    for x, s in ((-W + .028, -1), (W - .028, 1)):            # and so are its ends
        plank(p, P(x, h - .034 - .055, z0 + .030), P(x, h - .034 - .055, z1 - .010), .110, .026, (1, 0, 0), 'ochre', tone=.45)
    plank(p, P(-W + .03, h - .034 - .055, z1 - .020), P(W - .03, h - .034 - .055, z1 - .020), .110, .022, (0, 1, 0), 'ochre', ends=False, tone=.55)
    # three legs behind, each with a strut to the bench
    for x in (-.96, .02, .98):
        p.sweep([P(x, h - .034, z1 - .050), P(x + .004, .45, z1 - .040), P(x, -.05, z1 - .020)], rect(.058, .050, .007), (1, 0, 0), 'oak', cap=0, caps=False, tone=RNG.uniform(.35, .6))
        p.sweep([P(x, h - .100, z0 + .030), P(x, .62, z1 - .066)], rect(.040, .034, .004), (1, 0, 0), 'oak', cap=0, caps=False, tone=.5)
    return p


ALL = [bench, step]
