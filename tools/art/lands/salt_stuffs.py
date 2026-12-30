"""The photo tiles of the salt flat: a pile of its own. All from CC0 scans (SOURCES.md beside them)."""
import numpy as np
from scipy import ndimage

import tiles as shared

WHERE = ['/mnt/project-files/cc0/scans-salt', '/mnt/project-files/cc0/scans-lands', '/mnt/project-files/cc0/scans']
# name: (scan, saturation, brightness, tint, crop, how strongly its light and dark patches are evened out)
TILES = {
    'plate': ('coast_sand_01', .05, 1.80, (1.0, .995, .99), None, .9),             # 0 grains of salt: sand without its colour (its dark specks: white() below)
    'ridge': ('Snow013', .10, 1.22, (1.0, .995, .985), None, .7),                   # 1 the crumbling ridges
    'mud': ('Ground054', .55, .92, (1.0, .95, .90), None, .6),                    # 2 wet mud that salt blooms on
    'sand': ('Ground087', .40, 1.08, (1.03, .96, .86), None, .8),                  # 3 the pale sand of the desert
    'reef': ('coral_ground_02', .42, 1.36, (1.0, .97, .91), None, .6),             # 4 the island's ground
    'tufa': ('coral_mud_01', .46, 1.02, (1.0, .97, .90), None, .4),                # 5 the old reef itself
    'wall': ('rock_boulder_dry', .18, 1.30, (.94, 1.0, 1.0), None, .5),           # 6 down in a hole
    'burnt': ('Ground089', .66, .92, (1.08, .88, .78), None, .6),                 # 7 red scree
    'lava': ('rocky_terrain_02', .30, 1.35, (1.06, .97, .86), None, .4),           # 8 the mountain's foot: dark stones and dry bushes
    'black': ('Rock030', .5, 1.30, (1.06, .98, .92), None, .4),                   # 9
    'skin': ('Rock057', .42, .52, (.92, 1.04, .72), None, .8),                    # 10 of a cactus
    'cork': ('bark_dead-trunk', .45, .80, (1.08, .95, .80), None, .3),            # 11 the foot of an old one
    'pebbles': ('gray_rocks', .5, .92, (1.03, .98, .92), None, .3),               # 12
}


def cut():
    """the side of a block sawn out of the crust: white, with a thin brown line for the dust of every dry year. Never two alike, all of them level"""
    a = shared.tile(WHERE, ('snow_field_aerial', .10, 1.0, (1., .99, .97), None, .9))
    grain = white()
    c = np.clip(.62 * grain + .38 * a, 0, 1) * 1.02
    g = np.random.default_rng(4)
    y = np.arange(256)[:, None] + 1.6 * ndimage.gaussian_filter(g.standard_normal((256, 256)), (6, 14), mode='wrap') * 12
    line = np.zeros((256, 256))
    at = 0.
    while at < 250:
        w, much = g.uniform(1.0, 3.2), g.uniform(.25, .8)
        line = np.maximum(line, much * np.exp(-((((y - at + 128) % 256) - 128) / w) ** 2))
        at += g.uniform(8, 21)
    return np.clip(c * (1 - line[..., None] * (1 - np.array([.66, .52, .40]))), 0, 1)


def white():
    """the plates: nothing in them darker than a grey grain, or the salt looks like dust"""
    a = shared.tile(WHERE, TILES['plate'])
    l = a.mean(-1, keepdims=True)
    m = np.median(l)
    want = np.where(l < m, m - (m - l) * .55, m + (l - m) * .9)
    return np.clip(a / np.maximum(l, .01) * want, 0, 1)


def tiles(land):
    import os
    note, told = '/tmp/lands_salt_tiles.txt', open(__file__).read()
    if os.path.exists(land.file('tiles.png')) and os.path.exists(note) and open(note).read() == told:
        return                                                 # the same as last time
    print(shared.pile(WHERE, TILES, land.file('tiles.png'), {'cut': cut(), 'white': white()}, '/tmp/salt/tiles.jpg'))
    open(note, 'w').write(told)
