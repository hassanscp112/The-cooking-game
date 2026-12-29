"""The cloth of the cart's roof, out of real photo scans (CC0): python tools/art/wagon_cloth.py SCANS_DIR game/assets/scans
linen.png   one strip of cloth as a loom makes it, 0.757 m wide and just as long. Left and right are the seam where it is sewn to the next one, so the
            picture laid side by side is a sewn cloth. It repeats up and down
linen_edge.png   above: the hem, turned over and sewn, 4.5 cm wide, its outer edge on top. Below: the rope"""
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scans import grade, read, small  # noqa

SRC, OUT = sys.argv[1:3]
S = 512
rng = np.random.default_rng(3)


def even(c, k=64):
    """without the big light and dark places of the photo, or one sees it repeat"""
    im = Image.fromarray((np.clip(np.tile(c, (3, 3, 1)), 0, 1) * 255).astype(np.uint8))
    low = np.asarray(im.resize((3 * S // k, 3 * S // k), Image.BOX).resize((3 * S, 3 * S), Image.BICUBIC), float)[S:2 * S, S:2 * S] / 255
    return np.clip(c / np.maximum(low, .05) * c.mean((0, 1)), 0, 1)


heavy = small(read(os.path.join(SRC, 'cloth_canopy-heavy'), (0, 0, .85, .85), S), S)          # thick threads, each a little different
fine = small(read(os.path.join(SRC, 'cloth_burlap-dense'), (0, 0, .60, .60), S), S)             # and the weave between them
g = lambda c: (c @ [.3, .59, .11])[..., None]
heavy, fine = even(heavy), even(fine)
weave = g(heavy) / g(heavy).mean() * .62 + g(fine) / g(fine).mean() * .38
weave = 1 + (weave - 1) * .80
tone = np.array([.640, .570, .445])                                     # unbleached linen
warm = np.clip((weave - 1) * 1.2, -.3, .3) * np.array([.10, .0, -.14])   # where threads lie deep it is browner
cloth = np.clip(tone * weave + warm * .5, 0, 1)


def stitches(c, line, across, start, step=14, long=8, dark=.60):
    """a row of stitches, all the same way, along `line`"""
    n = c.shape[1] if across else c.shape[0]
    for a in range(start, n, step):
        w = slice(a, min(a + long, n))
        for d, k in ((0, dark), (1, dark * 1.12), (2, 1.12)):
            at = (line + d, w) if across else (w, line + d)
            c[at] = np.minimum(c[at] * k, 1)


strip = cloth.copy()
strip[:, :18] = strip[:, :18] * 1.07 + .012                              # the two edges lie over each other: a flat double strip, 2.6 cm
for col, k in ((16, .80), (17, .72), (18, .56), (19, .64), (20, .80), (21, .90), (-1, .68), (-2, .84)):
    strip[:, col] *= k
stitches(strip, 10, False, 2)
Image.fromarray((np.clip(strip, 0, 1) * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, 'linen.png'), optimize=True)

edge = np.zeros((64, S, 3))
hem = cloth[:32].copy() * np.linspace(1.12, 1.0, 32)[:, None, None]
hem[:2] *= .80
hem[29] *= .72
hem[30:32] *= .62
stitches(hem, 22, True, 4, 18, 10)
edge[:32] = hem
y, x = np.mgrid[:32, :S]
twist = (x / 32 + y / 32 * 1.0) % 1                                      # three strands laid round each other
round_ = np.sqrt(np.clip(1 - ((twist - .5) * 2) ** 2, 0, 1))
rope = small(grade(read(os.path.join(SRC, 'cloth_burlap-dense'), (0, 0, .25, .25)), .8, .95, (1., .93, .78)), S)[:32]
edge[32:] = np.clip(rope * (.38 + .80 * round_)[..., None], 0, 1)
Image.fromarray((edge * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, 'linen_edge.png'), optimize=True)
for n in ('linen', 'linen_edge'):
    p = os.path.join(OUT, n + '.png.import')
    if not os.path.exists(p):
        open(p, 'w').write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=0\nmipmaps/generate=true\ndetect_3d/compress_to=0\n')
print('cloth mean', cloth.mean((0, 1)) * 255)
