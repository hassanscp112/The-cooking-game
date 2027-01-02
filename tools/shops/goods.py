"""The pictures for clay, glaze, willow and what lies in heaps (household/crocks.py), painted here. They come behind the scans of tiles.py.
python goods.py       puts these pictures behind the others in game/shops/tiles.png, without the scans. With names behind it (goods.py chickpeas): only these"""
import math
import os

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
SIZE = 256
TAU_ = 2 * math.pi


# ------------------------------------------------------------ pictures
def _soft(r, n, cells):
    """round noise that goes on over the edges, about 0 +- 1. cells: (up, across)"""
    from PIL import Image
    g = r.normal(size=(cells[0], cells[1]))
    g = np.tile(g, (3, 3))
    c = np.asarray(Image.fromarray(g.astype('f4')).resize((n * 3, n * 3), Image.BICUBIC))[n:2 * n, n:2 * n]
    return (c - c.mean()) / c.std()


def _seeds(r, many, size, colour, vary, long=1.0, wrinkled=0., dark=.30):
    """seeds in heaps, one over the other, lit from above"""
    c = np.zeros((SIZE, SIZE, 3)) + np.array(colour) * dark
    Y, X = np.mgrid[:SIZE, :SIZE] + .5
    n = _soft(r, SIZE, (64, 64))
    for k in range(many):
        x, y, a = r.uniform(0, SIZE), r.uniform(0, SIZE), r.uniform(0, math.pi)
        s = size * r.uniform(.85, 1.15)
        dx, dy = (X - x + SIZE / 2) % SIZE - SIZE / 2, (Y - y + SIZE / 2) % SIZE - SIZE / 2
        u, v = (dx * math.cos(a) + dy * math.sin(a)) / (s * long), (-dx * math.sin(a) + dy * math.cos(a)) / s
        q = u * u + v * v
        on = q < 1
        h = np.sqrt(np.clip(1 - q, 0, 1))
        light = .50 + .42 * h - .20 * dy / s + wrinkled * n
        rim = np.clip((1 - q) / .22, .55, 1)
        me = np.array(colour) * (1 + r.normal() * vary) * (1 + r.normal(size=3) * vary * .35)
        c[on] = (me * (light * rim)[..., None])[on]
    return np.clip(c, 0, 1)


def pages():
    """in the order of GOODS in tiles.py"""
    from PIL import Image
    import foods
    out = foods.tiles(True)[0]
    assert len(out) == 2, len(out)
    r = np.random.default_rng(12)
    out.append(_seeds(r, 1500, 8.2, (.47, .205, .075), .12, 1.12))                         # lentils, the colours of grains/grain.gd
    out.append(_seeds(r, 620, 12.5, (.41, .46, .20), .10, 1.0))                          # peas
    out.append(_seeds(r, 1900, 6.4, (.21, .165, .135), .22, 1.0, .10, .35))              # peppercorns
    a, b, d = _soft(r, SIZE, (128, 128)), _soft(r, SIZE, (40, 40)), _soft(r, SIZE, (9, 9))
    out.append(np.clip(np.array([.76, .47, .10]) * (1 + .07 * a + .07 * b + .06 * d)[..., None], 0, 1))      # turmeric
    # a pot off the wheel: rings the fingers left, darker where the fire was, small chips
    rings = _soft(r, SIZE, (52, 2)) * .6 + _soft(r, SIZE, (19, 3)) * .5
    cloud, fine, chips = _soft(r, SIZE, (5, 5)), _soft(r, SIZE, (110, 90)), _soft(r, SIZE, (46, 40))
    k = (1 + .085 * rings + .10 * cloud + .05 * fine)[..., None]
    pot = np.array([.53, .305, .185]) * k
    pot = pot * (1 - .10 * np.clip(cloud, 0, 2)[..., None] * np.array([0, .5, 1]))
    pot = np.where((chips > 2.35)[..., None], np.array([.68, .50, .36]) * k, pot)
    out.append(np.clip(pot, 0, 1))
    # what was poured over it: green that ran down in streaks, brown where it is thin
    run, sag, spot = _soft(r, SIZE, (3, 46)) * .6 + _soft(r, SIZE, (7, 90)) * .4, _soft(r, SIZE, (6, 7)), _soft(r, SIZE, (90, 90))
    thin = np.clip(.5 + .34 * run + .28 * sag, 0, 1)[..., None]
    pour = (np.array([.33, .29, .14]) * (1 - thin) + np.array([.205, .335, .215]) * thin) * (1 + .10 * run + .045 * spot)[..., None]
    out.append(np.clip(pour, 0, 1))
    # willow: the weave and the plaited rim of the basket one gathers with, the same as in one's hand
    im = np.asarray(Image.open(os.path.join(foods.GAME, 'gather/gather.png')).convert('RGB'), float) / 255
    weave = im[0:48, 0:256]
    out.append(np.tile(weave, (6, 1, 1))[:SIZE])
    plait = im[49:63, 0:256]
    out.append(np.tile(np.asarray(Image.fromarray((plait * 255).astype('uint8')).resize((256, 16), Image.NEAREST), float) / 255, (16, 1, 1)))
    # pale clay, with rust where iron was in it
    rings, cloud, fine, rust = _soft(r, SIZE, (48, 2)) * .6 + _soft(r, SIZE, (22, 3)) * .4, _soft(r, SIZE, (5, 6)), _soft(r, SIZE, (110, 100)), _soft(r, SIZE, (64, 60))
    k = (1 + .065 * rings + .07 * cloud + .045 * fine)[..., None]
    buff = np.array([.55, .455, .325]) * k
    out.append(np.clip(np.where((rust > 2.2)[..., None], np.array([.42, .27, .16]) * k, buff), 0, 1))
    # milk-white slip, thin on the edges of the rings, so that the clay shines through, a few fine cracks
    cloud, fine, thin = _soft(r, SIZE, (6, 6)), _soft(r, SIZE, (100, 100)), _soft(r, SIZE, (40, 3)) * .7 + _soft(r, SIZE, (30, 30)) * .6
    crack = np.abs(_soft(r, SIZE, (14, 14))) < .028
    slip = np.array([.66, .625, .53]) * (1 + .05 * cloud + .035 * fine)[..., None]
    slip = np.where((thin > 1.75)[..., None], np.array([.56, .43, .31]), slip)
    out.append(np.clip(np.where(crack[..., None], slip * [.80, .77, .72], slip), 0, 1))
    # honey glaze: amber where it is thin, near black where it gathered
    run, sag, spot = _soft(r, SIZE, (3, 40)) * .6 + _soft(r, SIZE, (8, 80)) * .4, _soft(r, SIZE, (6, 6)), _soft(r, SIZE, (90, 90))
    k = np.clip(.5 + .30 * run + .30 * sag, 0, 1)[..., None]
    out.append(np.clip((np.array([.50, .285, .10]) * k + np.array([.23, .125, .065]) * (1 - k)) * (1 + .06 * spot)[..., None], 0, 1))
    return out


def knit():
    r = np.random.default_rng(31)
    # a scarf knitted with thick needles: 16 stitches across, each a V, a milk-white stripe near both its edges
    Y, X = np.mgrid[:SIZE, :SIZE] + .5
    sx, sy = (X / 16) % 1, (Y / 12.8 + np.abs((X / 16) % 1 - .5) * 1.1) % 1
    round_ = np.clip(np.sin(math.pi * sy), 0, 1) ** .6 * np.clip(np.abs(np.sin(TAU_ * sx)), 0, 1) ** .35
    row = np.floor(Y / 12.8 + np.abs((X / 16) % 1 - .5) * 1.1)
    stripe = np.isin(row, (3, 4, 15, 16))[..., None]
    wool = np.where(stripe, np.array([.60, .53, .42]), np.array([.47, .19, .125]))
    return (np.clip(wool * (.34 + .74 * round_)[..., None] * (1 + .06 * _soft(r, SIZE, (120, 120)) + .05 * _soft(r, SIZE, (12, 12)))[..., None], 0, 1))


def chickpeas():
    """dry ones, the colour of grains/grain.gd, in two sizes so that they don't look sieved"""
    return _seeds(np.random.default_rng(37), 420, 15.5, (.70, .545, .33), .09, 1.08, .05)


def bags():
    """the cloth of the bag one carries home (dolma/kit.png), dyed as its card says (pantry/part.gd). Four of them on one page, in the order of GRAIN in stock.py: lentils, peas, flour, chickpeas"""
    from PIL import Image
    import foods
    im = Image.open(os.path.join(foods.GAME, 'dolma/kit.png')).convert('RGB').crop((96, 68, 140, 118)).resize((128, 128), Image.BICUBIC)
    c, out = np.asarray(im, float) / 255, np.zeros((SIZE, SIZE, 3))
    for k, dye in enumerate(((1., .86, .74), (.88, .95, .80), (1.08, 1.06, 1.02), (1., .93, .80))):
        x, y = k % 2 * 128, k // 2 * 128
        out[y:y + 128, x:x + 128] = np.clip(c * dye, 0, 1)
    return out


if __name__ == '__main__':
    import sys
    sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art'), os.path.join(HERE, '..', 'art', 'place')]
    from PIL import Image
    from tiles import GOODS, NAMES
    f = os.path.join(HERE, '..', '..', 'game', 'shops', 'tiles.png')
    old = np.asarray(Image.open(f).convert('RGB'))
    pile = np.zeros((len(NAMES) * SIZE, SIZE, 3), 'uint8')      # every page that isn't from here stays as it is
    pile[:min(len(old), len(pile))] = old[:len(pile)]
    import foods
    mine = dict(zip(GOODS, pages()), knit=knit(), chickpeas=chickpeas(), bags=bags(), more2=foods.tiles(2)[0][0], food5=foods.tiles()[0][5])      # the last page of skins had room for one more
    mine = {k: q for k, q in mine.items() if k in sys.argv[1:] or len(sys.argv) < 2}
    m = os.path.join(HERE, 'mean.npy')
    was = np.load(m)
    mean = np.zeros((len(NAMES), 3))
    mean[:min(len(was), len(mean))] = was[:len(mean)]
    for n, q in mine.items():
        k = NAMES.index(n)
        pile[k * SIZE:(k + 1) * SIZE] = (q * 255 + .5).astype('uint8')
        mean[k] = q.reshape(-1, 3).mean(0)
    Image.fromarray(pile).save(f, optimize=True)
    s = open(f + '.import').read().splitlines()
    open(f + '.import', 'w').write('\n'.join('slices/vertical=%d' % len(NAMES) if q.startswith('slices/vertical') else q for q in s) + '\n')
    np.save(m, mean)
