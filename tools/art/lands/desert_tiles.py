"""The desert's own stuffs, all from CC0 photo scans, and three drawn pictures: the colours of its layers, flutes like run wax, and ripples."""
import os

import numpy as np
from PIL import Image
from scipy import ndimage

import tiles
from desert_rock import BEDS
from landkit import noise

SCANS = [os.environ.get('SCANS_LANDS', '/mnt/project-files/cc0/scans-lands'), os.environ.get('SCANS', '/mnt/project-files/cc0/scans')]
# name: (scan, saturation, brightness, tint, crop, how strongly its big light and dark patches are evened out 0..1)
TILES = {
    'sand': ('Ground080', .30, .98, (1.24, .80, .62), None, .9),
    'palesand': ('Ground054', .55, 1.12, (1.12, .92, .76), None, .8),
    'hamada': ('terrain_red_01', .85, 1.35, (1.12, .92, .86), None, .4),
    'grit': ('Ground079S', .55, .86, (1.16, .82, .68), None, .7),
    'mud': ('mud_cracked_dry_03', .62, .92, (1.04, .92, .80), None, .4),
    'stone': ('rock_face_03', .80, 1.18, (1.16, .84, .74), None, .5),
    'dark': ('rock_face', .78, 1.02, (1.06, .86, .84), None, .4),
    'smooth': ('sandstone_cracks', .62, .84, (1.06, .86, .74), None, .5),
    'pits': ('rock_2', .60, .92, (1.12, .92, .80), None, .4),
    'cap': ('worn_rock_natural_01', .55, 1.16, (1.12, .96, .82), None, .6),
    'rubble': ('rock_04', .55, .95, (1.14, .86, .78), None, .3),
    'bark': ('bark_dark-rough', .55, .92, (1.05, .95, .85), None, 0.),
    'wet': ('Rock063', .60, .60, (.86, 1.0, .74), None, .3),
    'green': ('Ground037', .62, .66, (.88, 1.0, .62), None, .75),
}


def wax(n=512):
    """flutes, drips and small hollows of a wall 40 m wide and high, that goes on over its edges: how it faces across (r) and up (g), how open it is (b), a grain (a)"""
    a = np.arange(n) / n * 2 * np.pi
    u, v = np.meshgrid(a, a)
    ring = lambda ru, rv: np.stack([np.cos(u) * ru + np.cos(v) * rv, np.sin(u) * ru, np.sin(v) * rv + 9.], -1)      # round and round, so that it has no seam
    h = 1.0 * noise(ring(5.0, .55), 1., 5, 3, .5, kind='lump') + .55 * noise(ring(13., 1.6), 1., 6, 3, .5, kind='lump') + .55 * noise(ring(4., 6.), 1., 7, 4, .5)
    hole = noise(ring(7., 9.), 1., 8, 2)
    h -= 1.6 * np.clip(hole - .32, 0, 1)
    gy, gx = np.gradient(np.pad(h, 2, mode='wrap'))
    gy, gx = gy[2:-2, 2:-2] * 7, gx[2:-2, 2:-2] * 7
    k = 1 / np.sqrt(1 + gx * gx + gy * gy)
    open_ = np.clip(.80 + (h - ndimage.gaussian_filter(h, 9, mode='wrap')) * .55, .25, 1)
    grain = noise(ring(30., 2.), 1., 9, 3) * .5 + .5
    return (np.clip(np.stack([-gx * k * .5 + .5, gy * k * .5 + .5, open_, grain], -1), 0, 1) * 255 + .5).astype(np.uint8)


def scales(n=256, rows=7, many=5):
    """the trunk of a date palm: rows of old leaf feet, each a rounded scale over the next, painted with the grain of a real dead trunk"""
    grain = tiles.tile(SCANS, ('bark_dead-trunk', .45, .80, (1.10, .94, .78), None, .2)) @ np.array([.3, .59, .11])
    g = np.random.default_rng(5)
    y, x = np.mgrid[0:n, 0:n] / n
    out = np.full((n, n), .16)
    for r in range(rows + 1):                                  # upper rows hang over the lower ones
        for k in range(many):
            cx, low = (k + .5 * (r % 2) + g.uniform(-.06, .06)) / many, (r + .9 + g.uniform(-.1, .1)) / rows
            for wrap in (-1, 0, 1):
                for up in (-1, 0):
                    dx, dy = (x - cx - wrap) * many / .58, (low + up - y) * rows
                    inside = (dy > 0) & (dy < 1.45) & (np.abs(dx) < np.sqrt(np.clip(dy * 2.2, 0, 1)))
                    out = np.where(inside, (.62 - .30 * dy + .10 * np.sqrt(np.clip(1 - dx * dx, 0, 1))) * (.9 + .2 * ((k * 7 + r * 3) % 5) / 4), out)
    out = out * (.45 + 1.5 * grain)
    return np.clip(out[..., None] * [.92, .74, .56], 0, 1)


def make(land):
    names = tiles.pile(SCANS, TILES, land.file('tiles.png'), {'palm': scales()}, look=os.environ.get('LOOK'))
    b = BEDS.picture()
    b[..., :3] = np.clip(b[..., :3] * .5, 0, 1)
    b = np.repeat(b[::-1, None], 4, 1)
    land.picture('beds.png', (np.clip(b, 0, 1) * 255 + .5).astype(np.uint8), True)
    land.picture('wax.png', wax(), True)
    return names
