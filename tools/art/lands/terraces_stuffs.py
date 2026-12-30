"""What the rice terraces are made of: mud, clay, thatch and stone from CC0 photo scans, and three drawn ones: tea and rice from above, a wood from far above."""
import json
import os

import numpy as np
from scipy import ndimage

import tiles
from tiles import SIZE, crowns

SCANS = ['/mnt/project-files/cc0/scans-lands', '/mnt/project-files/cc0/scans']
TILES = {
    'grass': ('Ground037', .62, .62, (.90, 1.0, .68), None, .75),
    'floor': ('ground_leaves-small-dark', .7, .80, (1.0, .96, .80), None, .5),
    'path': ('ground_earth-stony', .62, .86, (1.10, .94, .80), None, .5),
    'mud': ('ground_mud-dark', .75, .92, (1.08, .95, .82), None, .4),
    'dry': ('aerial_grass_rock', .60, .92, (.98, 1.0, .78), None, .6),
    'mossrock': ('Rock063', .55, .72, (.98, 1.02, .88), None, .3),
    'thatch': ('reed_thatch', .55, .74, (1.06, .97, .82), None, .3),
    'clay': ('mortar_wall-smeared', .8, .82, (1.12, .92, .70), None, .4),
    'stones': ('stone_wall-rubble', .5, .74, (1.02, 1.0, .94), None, .3),
    'bark': ('bark_dark-rough', .7, .98, (1.05, .98, .86), None, 0.),
    'oldwood': ('wood_planks-old-dark', .6, .92, (1.05, .96, .84), None, .2),
    'reeds': ('grass_path_2', .7, .74, (.95, 1., .74), None, .6),
}


def strokes(seed, dark, light, many, long, wide, turn=6.3, tips=None, shares=.2):
    """leaves from above, one over the other, the deep ones darker. It goes on over the edges"""
    g = np.random.default_rng(seed)
    out = np.ones((SIZE, SIZE, 3)) * np.array(dark) * .45
    zz, xx = np.mgrid[:SIZE, :SIZE]
    for i in range(many):
        c, a = g.random(2) * SIZE, g.random() * turn
        dx, dz = (xx - c[0] + SIZE / 2) % SIZE - SIZE / 2, (zz - c[1] + SIZE / 2) % SIZE - SIZE / 2
        s, t = dx * np.cos(a) + dz * np.sin(a), -dx * np.sin(a) + dz * np.cos(a)
        l, w = long * g.uniform(.7, 1.25), wide * g.uniform(.8, 1.2)
        k = s / l
        m = (np.abs(k) < 1) & (np.abs(t) < w * (1 - k * k))
        deep = (i / many) ** .8
        col = np.array(dark) + (np.array(light) - dark) * (deep * g.uniform(.6, 1.1))
        if tips is not None and deep > .55 and g.random() < shares:
            col = np.array(tips) * g.uniform(.8, 1.1)
        out[m] = (col * (1 + .22 * np.sign(t) * (np.abs(t) > .6))[..., None] * (.82 + .25 * k)[..., None])[m]
    return np.clip(out, 0, 1)


def poles(seed):
    """bamboo from close by: pale rings where a piece of the pole ends, a dusty bloom under each, streaks along it. Four poles side by side, two metres high"""
    g = np.random.default_rng(seed)
    out = np.zeros((SIZE, SIZE, 3))
    for k in range(4):
        tone = np.array([(.25, .29, .13), (.29, .31, .15), (.34, .32, .17), (.22, .27, .14)][k])
        streak = ndimage.gaussian_filter1d(g.standard_normal((SIZE, SIZE // 4)), 26, axis=0, mode='wrap')
        a = tone * (1 + .55 * streak / streak.std() * .16)[..., None]
        y = np.arange(SIZE)
        for r in np.round((np.arange(5) + g.uniform(-.12, .12, 5) + k * .27) * SIZE / 5).astype(int):
            e = (y - r + SIZE / 2) % SIZE - SIZE / 2
            a[(e >= 0) & (e < 3)] = tone * .52
            a[(e >= -4) & (e < 0)] = tone * .6 + np.array([.20, .20, .15])
            m = (e >= 3) & (e < 15)
            a[m] = a[m] * .72 + np.array([.12, .13, .10]) * ((15 - e[m]) / 12)[:, None, None]
        out[:, k * SIZE // 4:(k + 1) * SIZE // 4] = a
    return np.clip(out + g.normal(0, .010, out.shape[:2])[..., None], 0, 1)


def make(land, look=None):
    out = land.file('tiles.png')
    drawn = lambda: {
        'wood': crowns(14, (.085, .125, .070), (.185, .225, .105), None, 620, (9, 19)),
        'tea': strokes(5, (.075, .115, .050), (.215, .275, .105), 2100, 7.5, 2.6, tips=(.36, .42, .16), shares=.22),
        'rice': strokes(6, (.10, .14, .05), (.33, .42, .16), 1500, 15, 1.7, tips=(.44, .50, .22), shares=.15),
        'pole': poles(9),
        'pale': strokes(7, (.20, .20, .11), (.46, .45, .27), 1500, 13, 2.2),
    }
    names = [*TILES, 'wood', 'tea', 'rice', 'pole', 'pale']
    note, told = '/tmp/lands_terraces_tiles.json', json.dumps([TILES, open(__file__).read()])
    if not (os.path.exists(out) and os.path.exists(note) and open(note).read() == told):
        tiles.pile(SCANS, TILES, out, drawn(), look or '/tmp/lands_terraces_tiles.jpg')
        open(note, 'w').write(told)
    return {n: i for i, n in enumerate(names)}
