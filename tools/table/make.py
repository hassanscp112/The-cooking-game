"""The work table for every station beside the cart: python tools/table/make.py TILES_DIR game/assets/table/table
1.44 x 0.72 m, 88 cm high, dark boards like the cart's counter. Its legs go a little into the ground, which is never quite flat."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import shop
from cartlib import RNG, Part, rect, v3
import scene as S

S.reset()
Z = v3(0, 0, 1)
W, D, H = .72, .36, .88                              # half sizes and height
p = Part('Table', (0, 0, 0), 'Kit')
RNG.seed(11)
y = -D + .001
ws = [RNG.uniform(.9, 1.1) for _ in range(5)]
ws = [w / sum(ws) * (2 * D - .002) for w in ws]
for i, w in enumerate(ws):                           # five boards; their ends are not quite even
    a, b = RNG.uniform(0, .012), RNG.uniform(0, .012)
    p.board((-W + a, y + w / 2, H - .0225), (W - b, y + w / 2, H - .0225), w - .0003, .045, Z, 'pale', .0028, 3, .0004, tone=RNG.uniform(.35, .75))
    y += w
lx, ly = W - .13, D - .075
for x in (-lx, lx):                                  # a beam under the boards at each end carries them
    p.board((x, -D + .03, H - .045 - .035), (x, D - .03, H - .045 - .035), .075, .070, Z, 'oak', .005)
    for s in (-1, 1):                                # legs, a little spread
        out = 1 if x > 0 else -1
        p.sweep([v3(x + out * .045, s * (ly + .05), -.10), v3(x + out * .02, s * (ly + .02), H * .45), v3(x, s * ly, H - .046 - .068)], rect(.066, .066, .006), v3(0, 1, 0), 'oak', scale=lambda t: (.92 + .08 * t, .92 + .08 * t))
    p.board((x + (.028 if x > 0 else -.028), -ly - .03, .24), (x + (.028 if x > 0 else -.028), ly + .03, .24), .045, .05, Z, 'oak', .004)
for s, h in ((-1, .775), (1, .775)):                 # long rails close under the top
    p.board((-lx - .01, s * (ly + .012), h - .02), (lx + .01, s * (ly + .012), h - .02), .03, .085, Z, 'oak', .004, 2)
y = -.17
for w in (.105, .12, .11):                           # three boards low down: here sacks and jars stand
    p.board((-W + .06, y + w / 2, .278), (W - .07, y + w / 2, .278), w - .006, .024, Z, 'dark', .003, 2, .0008, tone=RNG.uniform(.3, .7))
    y += w + .003
shop.make([p], sys.argv[2], 512, sys.argv[1])
