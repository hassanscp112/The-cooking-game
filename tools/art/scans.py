"""Real photo scans (CC0), made small: relief pressed into the colour, then graded darker and less colourful.
Every tile that ends up in the game is one line in TILES.   python scans.py SCANS_DIR OUT_DIR"""
import os
import sys

import numpy as np
from PIL import Image

L = np.array([-.45, .55, .7]) / np.linalg.norm([-.45, .55, .7])
# file: (scan, saturation, brightness, tint, crop as left top right bottom in 0..1)
TILES = {
    'mud': ('ground_mud-dark', .75, 1.0, (1.04, .96, .90), None),
    'earth': ('ground_mud-trodden', .8, .86, (1.06, .95, .82), None),
    'leaves': ('ground_forest-floor-needles', .85, .92, (1.06, .95, .80), None),
    'moss': ('ground_moss-and-roots', .75, .74, (.92, 1., .75), None),
    'bark': ('bark_dark-rough', .7, .98, (1.05, .96, .84), None),
    'burned': ('ground_burned', .5, .42, (1.05, .97, .9), None),
    'stone': ('moss_rock-lichen', .35, .80, (1.05, .98, .86), None),
    'wood': ('wood_beam-rough', .85, .85, (1.08, .93, .75), None),
    'iron': ('iron_rust-smooth', .35, .50, (1., .95, .9), None),
    'rope': ('cloth_burlap-dense', .7, .62, (1., .93, .8), (0, 0, .25, .25)),
    'log_end': ('wood_end-grain-cracked', .7, .62, (1.04, .93, .76), (.05, .07, .97, .92)),
    'ash': ('ash_fire-pit', .5, .8, (1., .97, .92), (.22, .34, .77, .89)),
}


def read(folder, crop=None, size=1024):
    """colour with its relief baked in, 0..1"""
    get = lambda n: Image.open(os.path.join(folder, n)).convert('RGB')
    c = get('colour.jpg')
    w = min(c.size)
    box = (0, 0, w, w) if crop is None else tuple(int(k * n) for k, n in zip(crop, c.size * 2))
    c = np.asarray(c.crop(box).resize((size, size), Image.LANCZOS), float) / 255
    n = np.zeros_like(c) + [.5, .5, 1.]
    if os.path.exists(os.path.join(folder, 'normal_gl.jpg')):
        n = np.asarray(get('normal_gl.jpg').crop(box).resize((size, size), Image.LANCZOS), float) / 255
    ao = np.ones(c.shape[:2])
    if os.path.exists(os.path.join(folder, 'ao.jpg')):
        ao = np.asarray(get('ao.jpg').crop(box).resize((size, size), Image.LANCZOS), float)[..., 0] / 255
    return c * (.45 + .55 * ao)[..., None] * np.clip(.55 + .6 * ((n * 2 - 1) @ L), .35, 1.25)[..., None]


def grade(c, sat, bright, tint=(1, 1, 1)):
    g = (c @ [.3, .59, .11])[..., None]
    return np.clip((g + (c - g) * sat) * bright * np.array(tint), 0, 1)


def small(c, size=256):
    return np.asarray(Image.fromarray((np.clip(c, 0, 1) * 255 + .5).astype(np.uint8)).resize((size, size), Image.LANCZOS), float) / 255


class Scan:
    """a scan to paint a model with: look up colours by place"""
    def __init__(self, folder, sat=1., bright=1., tint=(1, 1, 1), size=256, crop=None):
        self.c = small(grade(read(folder, crop), sat, bright, tint), size)
        self.s = size

    def at(self, u, v):
        x, y = (np.asarray(u) % 1) * self.s, (np.asarray(v) % 1) * self.s
        return self.c[y.astype(int) % self.s, x.astype(int) % self.s]

    def on(self, p, n, scale):
        """from the side that the surface faces most; `scale` = length of one repeat"""
        a = np.abs(n).argmax(-1)
        q = p / scale
        u = np.where(a == 0, q[..., 2], q[..., 0])
        v = np.where(a == 1, q[..., 2], -q[..., 1])
        return self.at(u, v)


if __name__ == '__main__':
    src, out = sys.argv[1:3]
    os.makedirs(out, exist_ok=True)
    for name, (scan, sat, bright, tint, crop) in TILES.items():
        c = small(grade(read(os.path.join(src, scan), crop), sat, bright, tint))
        path = os.path.join(out, name + '.png')
        Image.fromarray((c * 255 + .5).astype(np.uint8)).save(path, optimize=True)
        if not os.path.exists(path + '.import'):     # smaller copies for far away, or the dots shimmer
            with open(path + '.import', 'w') as f:
                f.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=0\nmipmaps/generate=true\ndetect_3d/compress_to=0\n')
        print('%-10s mean %3d  from %s' % (name, c.mean() * 255, scan))
