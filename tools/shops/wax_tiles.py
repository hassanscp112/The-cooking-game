"""Three pages for the pile of pictures all rooms share: what bees make. Nothing is photographed here, they are drawn.
  honey   skins for glasses, each once round the glass (2 m of the page) and 72 dots high: light, amber, dark; below them plain glass and plain honey
  comb    four fields of a metre: clean wax, lids over full cells, honey in open cells, old dark wax
  wax     bees' wax, seamless, for candles and cakes
python wax_tiles.py     puts them where tiles.NAMES says, into game/shops/tiles.png and mean.npy, and leaves every other page as it is.
So when two branches have both added pages: merge the names by hand, take the other one's picture, and run this."""
import os

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
N = 256
MINE = ('honey', 'comb', 'wax')
SKIN = 72                                                      # dots a glass is high


def soft(seed, size, across=None):
    """cloudy noise that meets itself at every edge, 0 to 1"""
    g = np.random.default_rng(seed)
    k = (N // size, N // (across or size))
    c = g.random(k)
    y, x = (np.arange(N) + .5) / N * k[0] - .5, (np.arange(N) + .5) / N * k[1] - .5
    f = lambda t: (np.floor(t).astype(int), (t % 1) ** 2 * (3 - 2 * (t % 1)))
    (i, a), (j, b) = f(y), f(x)
    a, b = a[:, None], b[None]
    q = lambda u, v: c[(i + u) % k[0]][:, (j + v) % k[1]]
    return q(0, 0) * (1 - a) * (1 - b) + q(1, 0) * a * (1 - b) + q(0, 1) * (1 - a) * b + q(1, 1) * a * b


def honey():
    g = np.random.default_rng(12)
    out = np.zeros((N, N, 3))
    x = np.arange(N)
    for k, (deep, light, glass) in enumerate((((.70, .36, .05), (.96, .66, .20), (.50, .46, .33)), ((.46, .185, .03), (.78, .40, .08), (.44, .38, .26)), ((.15, .055, .02), (.36, .145, .04), (.33, .28, .20)))):
        y = np.arange(SKIN)[:, None] / SKIN
        cloud = soft(20 + k, 32, 64)[:SKIN] * .6 + soft(30 + k, 8, 16)[:SKIN] * .4
        full = np.clip((y - .20) / .80, 0, 1)
        much = np.clip(.88 - .62 * full ** .8 + .34 * (cloud - .5), 0, 1)        # light gets in from above and stays there
        much = np.where(full > .93, much + .22, much)                                   # the thick foot of the glass gathers it once more
        c = np.array(deep) + (np.array(light) - deep) * np.clip(much, 0, 1)[..., None]
        air = y < .16 + 0 * cloud
        c = np.where(air[..., None], np.array(glass) * (.78 + .30 * cloud[..., None] + .25 * (y[..., None] < .04)), c)
        rim = (y >= .16) & (y < .205) & np.ones((1, N), bool)
        c = np.where(rim[..., None], np.array(light) * 1.12 + .04, c)                    # the honey creeps up at the wall
        for at, w, s in ((38, 5., .55), (50, 1.6, .30), (150, 6., .42), (221, 2.2, .34)):     # windows in the glass
            line = np.exp(-(((x + 1.6 * np.sin(np.arange(SKIN)[:, None] / 9.) - at) / w) ** 2)) * s
            line = line * np.clip((y - .10) / .10, 0, 1) * np.clip((.90 - y) / .12, 0, 1)
            c = c + line[..., None] * (np.array([1., .88, .62]) - c)
        for _ in range((26, 16, 7)[k]):                                                  # small bubbles, they hang near the top
            bx, by = int(g.integers(4, N - 4)), int(SKIN * (.24 + .5 * g.random() ** 2))
            c[by, bx] = np.array(light) * 1.2 + .05
            c[min(by + 1, SKIN - 1), bx] *= .8
        out[k * SKIN:(k + 1) * SKIN] = c
    y0 = 3 * SKIN
    q = soft(41, 16)[y0:, :]
    out[y0:, :128] = np.array([.47, .44, .33]) * (.82 + .36 * q[:, :128, None])
    out[y0:, 128:] = np.array([.76, .44, .09]) * (.86 + .30 * q[:, 128:, None])
    return out


def comb():
    a, b, c = soft(51, 32), soft(52, 8), soft(53, 4)
    m = (.55 * a + .3 * b + .15 * c)[..., None]
    out = np.array([.80, .60, .27]) * (.80 + .38 * m)
    out[:128, 128:] = (np.array([.76, .565, .29]) * (.78 + .44 * m))[:128, 128:]
    out[128:, :128] = (np.array([.74, .42, .085]) * (.74 + .52 * m))[128:, :128]
    out[128:, 128:] = (np.array([.36, .225, .095]) * (.72 + .55 * m))[128:, 128:]
    return out


def wax():
    a, b, c, d = soft(61, 64), soft(62, 16), soft(63, 4), soft(64, 32, 4)
    m = (.42 * a + .28 * b + .12 * c + .18 * d)[..., None]
    out = np.array([.68, .545, .30]) * (.84 + .32 * m)
    return out


def pages():
    return [np.clip(f(), 0, 1) for f in (honey, comb, wax)]


if __name__ == '__main__':
    from tiles import NAMES
    path = os.path.join(HERE, '..', '..', 'game', 'shops', 'tiles.png')
    old = np.asarray(Image.open(path).convert('RGB'))
    new = np.zeros((len(NAMES) * N, N, 3), 'uint8')
    new[:min(len(old), len(new))] = old[:len(new)]
    for n, q in zip(MINE, pages()):
        k = NAMES.index(n)
        new[k * N:(k + 1) * N] = (q * 255 + .5).astype('uint8')
    Image.fromarray(new).save(path, optimize=True)
    w = open(path + '.import').read()
    i = w.index('slices/vertical=')
    j = w.find('\n', i)
    open(path + '.import', 'w').write(w[:i] + 'slices/vertical=%d' % len(NAMES) + (w[j:] if j > 0 else '\n'))
    mean = np.load(os.path.join(HERE, 'mean.npy'))
    m = np.zeros((len(NAMES), 3))
    m[:min(len(mean), len(m))] = mean[:len(m)]
    for n in MINE:
        k = NAMES.index(n)
        m[k] = new[k * N:(k + 1) * N].reshape(-1, 3).mean(0) / 255
    np.save(os.path.join(HERE, 'mean.npy'), m)
    print(len(NAMES), 'pages')
