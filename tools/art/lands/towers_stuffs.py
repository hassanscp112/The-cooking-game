"""What the stone towers are made of: pale limestone, the dark and the rusty skin the rain leaves on it, moss, river pebbles, bamboo litter from CC0 photo scans, and a few drawn ones:
bushes and ferns on the rock, green and dry bamboo poles, woven cane."""
import json
import os

import numpy as np
from scipy import ndimage

import tiles
from terraces_stuffs import poles, strokes
from tiles import SIZE, crowns

SCANS = ['/mnt/project-files/cc0/scans-lands', '/mnt/project-files/cc0/scans-rainforest', '/mnt/project-files/cc0/scans']
TILES = {
    'grass': ('Ground037', .62, .60, (.88, 1.0, .70), None, .75),
    'litter': ('ground_leaves-small-dark', .7, .82, (1.06, .98, .78), None, .5),
    'path': ('ground_earth-stony', .55, .80, (1.06, .96, .84), None, .5),
    'pebbles': ('river_small_rocks', .55, .92, (1.0, 1.0, .94), None, .4),
    'mud': ('ground_mud-dark', .7, .86, (1.05, .95, .82), None, .4),
    'meadow': ('aerial_grass_rock', .60, .84, (.92, 1.0, .74), None, .6),
    'lime': ('Rock026', .55, .92, (1.01, 1.0, .96), None, .5),
    'dark': ('Rock050', .5, .90, (.98, 1.0, .99), None, .4),
    'rust': ('Rock052', .55, .92, (1.06, .97, .84), None, .5),
    'mossrock': ('Rock063', .55, .74, (.94, 1.02, .82), None, .3),
    'lime2': ('Rock023', .5, .98, (1.01, 1.0, .95), None, .5),
    'bark': ('bark_dark-rough', .6, 1.02, (1.04, .99, .90), None, 0.),
    'oldwood': ('wood_planks-old-dark', .5, .98, (1.03, .97, .88), None, .2),
    'gravel': ('stadium_limestone_gravel_floor', .5, .78, (1.0, 1.0, .95), None, .5),
    'silt': ('brown_mud_leaves_01', .6, .86, (1.05, .97, .82), None, .5),
}


def woven(seed):
    """split bamboo, plaited aslant: over two, under two"""
    g = np.random.default_rng(seed)
    y, x = np.mgrid[:SIZE, :SIZE]
    u, v = (x + y) / 16., (x - y) / 16.
    i, j = np.floor(u), np.floor(v)
    over = ((i + j) % 4) < 2
    w = np.where(over, u - i, v - j)
    along = np.where(over, v, u)
    tone = np.random.default_rng(seed).random((64, 64))[(np.where(over, i, j) % 16).astype(int), over.astype(int)]
    a = np.array([.44, .35, .20]) * (.80 + .35 * tone[..., None]) * (.55 + .55 * np.sin(np.pi * np.clip(w, 0, 1)) ** .5)[..., None]
    a = a * (1 + .10 * np.sin(along * 9))[..., None]
    return np.clip(a + g.normal(0, .015, (SIZE, SIZE))[..., None], 0, 1)


def dry(seed):
    """the same poles after years on the water: grey and straw-coloured, darker at the rings"""
    a = poles(seed)
    g = a @ [.3, .59, .11]
    t = np.array([[.52, .45, .30], [.44, .39, .28], [.50, .47, .36], [.40, .34, .23]])[(np.arange(SIZE) * 4 // SIZE)]
    n = ndimage.gaussian_filter1d(np.random.default_rng(seed).standard_normal((SIZE, SIZE)), 18, axis=0, mode='wrap')
    return np.clip(t[None] * (g / g.mean())[..., None] ** .9 * (1 + .12 * n / n.std())[..., None], 0, 1)


def make(land, look=None):
    out = land.file('tiles.png')
    drawn = lambda: {
        'bush': crowns(24, (.075, .110, .055), (.190, .225, .100), None, 560, (12, 26)),      # bushes on a tower, seen from the side and from above
        'ivy': strokes(25, (.075, .115, .050), (.225, .285, .110), 1700, 9., 4.2, tips=(.34, .37, .15), shares=.18),
        'pole': poles(9),
        'dry': dry(31),
        'woven': woven(4),
        'wood': crowns(14, (.080, .115, .065), (.180, .215, .105), None, 620, (9, 19)),
    }
    names = [*TILES, 'bush', 'ivy', 'pole', 'dry', 'woven', 'wood']
    note, told = '/tmp/lands_towers_tiles.json', json.dumps([TILES, open(__file__).read()])
    if not (os.path.exists(out) and os.path.exists(note) and open(note).read() == told):
        tiles.pile(SCANS, TILES, out, drawn(), look or '/tmp/lands_towers_tiles.jpg')
        open(note, 'w').write(told)
    return {n: i for i, n in enumerate(names)}
