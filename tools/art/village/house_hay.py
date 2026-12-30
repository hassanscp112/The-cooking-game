"""The hay barn in the fields. Its measures are in house_hay.json, its place in layout.json."""
import numpy as np

import plan as at
import plants
from craft import basket, crate, firewood, fleece, lid, pot, pumpkin, rope, small, turned
from houses import along, blades, gable, hangs, hood, lantern, up3
from kit import Shape, stone, step, tube, unit
from shapes import ONE, Hood, Pile, beam, beam_box, post, quad, sheet, slab, stack

plain = lambda q, t, k: np.tile(ONE, (len(q), 1))
high = lambda x, z: float(at.height([[x, z]])[0])


def outside(h):
    """a cap of straw on four poles that end inside the straw: a pole that stood out above would cross it"""
    p = Pile()
    w, d = np.array(h['inside']) / 2
    for x in (-w, w):
        for z in (-d, d):
            post(p['beam'], up3(x, -.5, z), up3(x * .98, 2.96, z * .98), .11, int(x * 5 + z * 11) + 70)
    an = np.linspace(0, 2 * np.pi, 13)[:-1]
    def P(u, v):                                                     # round like a hat: four flat sides would draw two crossing ridges, seen from the hill
        a = u * 2 * np.pi
        k = .80 + .06 * np.cos(2 * a)
        o = (1 - v) / 2
        return np.cos(a) / k * (w + .60) * o ** .85, 2.92 + 1.85 * (1 - o ** 1.25) + .10 * np.cos(4 * a + np.pi) * o, np.sin(a) / k * (d + .55) * o ** .85
    u, v = np.meshgrid(np.linspace(0, 1, 25), np.linspace(-1, .98, 9), indexing='ij')
    out = np.stack(P(u, v), 2)
    inn = out * [.93, 1, .93] - [0, .34, 0]
    sheet(p['straw'], out, out * [1, 0, 1] + [0, 1, 0])
    for a, b in ((.36, .66), (.60, 1.0), (.03, .40)):                 # three rings of new straw over the old, each with a thick ragged edge
        e = np.linspace(0, 1, 37)
        jag = .035 * np.random.default_rng(int(a * 99)).normal(size=37)
        jag[-1] = jag[0]
        lay = lambda o, up: np.stack(P(e, 1 - 2 * np.clip(o, .01, 1.02)), 1) + [0, up, 0]
        L = np.stack([lay(a + 0 * e, .02), lay((a + b) / 2 + 0 * e, .07), lay(b + jag, .10), lay(b + jag, -.01)], 1)
        sheet(p['straw'], L, L * [1, 0, 1] + [0, 1, 0], c=np.stack([np.tile([.72, .95, 1., .5], (37, 1))] + [np.zeros((37, 4))] * 3, 2))
    sheet(p['straw'], inn, -inn * [1, 0, 1] - [0, 1, 0], c=np.tile([.6, 0, 0, 0], (25, 9, 1)))
    P = np.stack([out[:, 0], inn[:, 0]], 1)
    sheet(p['straw'], P, P * [1, 0, 1])
    def P(u, v):                                                     # the heap: soft corners, it fills the space between the poles and has slumped to one side
        a = u * 2 * np.pi
        k = np.maximum(np.abs(np.cos(a)), np.abs(np.sin(a)))
        k = k * .72 + .28
        r = np.interp(v, [0, .25, .55, .8, .95, 1.], [1.10, .98, .86, .60, .28, .02])
        return np.cos(a) / k * (w - .05) * r + .12 * v, np.interp(v, [0, .25, .55, .8, .95, 1.], [-.3, .7, 1.6, 2.2, 2.45, 2.5]) + .06 * np.sin(3 * a), np.sin(a) / k * (d - .05) * r
    u, v = np.meshgrid(np.linspace(0, 1, 17), np.linspace(0, 1, 9), indexing='ij')
    P = np.stack(P(u, v), 2)
    P[1:-1] += (np.random.default_rng(4).random(P[1:-1].shape) - .5) * .20
    sheet(p['straw:cream'], P, P * [1, 0, 1] + [0, .6, 0])
    g = np.random.default_rng(8)
    for k in range(150):                                               # it is not combed
        i, j = g.integers(1, 16), g.integers(1, 7)
        m = P[i, j] + (P[i - 1, j] - P[i, j]) * g.random() + (P[i, j + 1] - P[i, j]) * g.random()
        blades(p['~straw'], m, unit(P[i, j] * [1, 0, 1] + [0, .6, 0]), .20 + .14 * g.random(), g)
    a, b = up3(w - .25, .0, d + .62), up3(w - .62, 1.75, d + .02)      # the fork: a branch that grew with two teeth
    post(p['pale'], a, b, .024, 3, 5)
    f = unit(b - a)
    for s in (-1, 1):
        tube(p['pale'], [b - f * .03, b + f * .16 + up3(.09 * s, 0, .02), b + f * .46 + up3(.08 * s, 0, .04)], [.022, .018, .006], 5, 2., plain)
    return p
