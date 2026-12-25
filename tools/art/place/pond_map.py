"""What lies under the pond, seen from above, one picture for look/pond.gdshader: how deep it is (r, 1 is 1.4 m), where weeds grow (g),
stones on the ground and how light each dot of them is (b). Its place goes into camp.json as pond.map: x, z, wide, long in metres."""
import numpy as np
from PIL import Image

import layout as at
from kit import step

DOTS = 16                                                            # to a metre
BOX = (np.floor(at.POND.min(0) - 1), np.ceil(at.POND.max(0) + 1))
FACTS = [float(v) for v in (*BOX[0], *(BOX[1] - BOX[0]))]


def draw(path):
    g = np.random.default_rng(53)
    w, h = (np.array(FACTS[2:]) * DOTS).astype(int)
    q = np.stack(np.meshgrid((np.arange(w) + .5) / DOTS + BOX[0][0], (np.arange(h) + .5) / DOTS + BOX[0][1]), -1).reshape(-1, 2)
    deep = np.concatenate([at.POND_LEVEL - at.height(part, feet=False) for part in np.array_split(q, 24)])
    n = at.N1.fbm(at.lift(q, 41.), .55, 3)
    deep = deep + (n - .5) * .16 * step(.05, .4, deep)
    fish = np.minimum(at.beside(at.L['bank'][0], at.L['bank'][-1], q) - 1.6, at.beside(*at.JETTY, q) - 1.4)       # where one wades and fishes the ground is bare
    weed = step(.46, .62, at.N2.fbm(at.lift(q, 44.), .45, 3)) * step(.12, .35, deep) * step(1.25, .85, deep) * step(0, 1.2, fish)
    weed = weed * (.25 + .75 * step(.40, .58, at.N3.fbm(at.lift(q, 45.), 1.5, 3)))           # tufts, not a lawn
    stones = np.zeros(h * w).reshape(h, w)
    many = 0
    spots = g.random((9000, 2)) * FACTS[2:] + BOX[0]
    d = at.POND_LEVEL - np.concatenate([at.height(part, feet=False) for part in np.array_split(spots, 6)])
    group = at.N1.fbm(at.lift(spots, 47.), .5, 2)
    want = step(-.02, .06, d) * step(1.0, .30, d) * (.08 + .50 * step(.47, .60, group))
    X, Y = q[:, 0].reshape(h, w), q[:, 1].reshape(h, w)
    for c in spots[g.random(len(spots)) < want]:
        r = np.exp(g.normal(np.log(.11), .42)).clip(.065, .25)
        i, j = ((c - BOX[0]) * DOTS).astype(int)
        k = int(r * DOTS * 1.6) + 2
        cut = np.s_[max(j - k, 0):j + k + 1, max(i - k, 0):i + k + 1]
        a, flat = g.random() * 3.14, .62 + .38 * g.random()
        x, y = X[cut] - c[0], Y[cut] - c[1]
        u, v = (x * np.cos(a) + y * np.sin(a)) / r, (y * np.cos(a) - x * np.sin(a)) / r / flat
        bend = np.arctan2(v, u)
        o = np.hypot(u, v) * (1 + .10 * np.sin(bend * 3 + c[0] * 9) + .06 * np.sin(bend * 5 + c[1] * 7))
        pale = .62 + .30 * g.random()
        lit = pale * (.86 - .30 * (x + y) / r * .7)                  # one side a little lighter, so it lies there as a lump
        stones[cut] = np.where(o < 1, np.clip(lit, .42, 1), stones[cut])
        many += 1
    out = np.dstack([np.clip(deep / 1.4, 0, 1).reshape(h, w), weed.reshape(h, w), stones])
    Image.fromarray((out * 255 + .5).astype(np.uint8), 'RGB').save(path, optimize=True)
    print('the pond\'s ground: %d x %d dots, %d stones' % (w, h, many))
