"""The photo tiles of the three shops, one pile of pictures for all of them (game/shops/tiles.png). Every tile covers 2 x 2 metres at 128 dots
a metre, so stone, wood and cloth have dots of the same size. Grain and threads run up the picture.   python tiles.py SCANS_DIR OUT.png [LOOK.jpg]"""
import os
import sys

import numpy as np
from PIL import Image

sys.path[:0] = [os.path.join(os.path.dirname(os.path.abspath(__file__)), *k) for k in ((), ('..', 'art'), ('..', 'art', 'place'))]
from scans import grade, read

SIZE, METRES = 256, 2.
# name: (scan, crop left top right bottom or None, metres that the crop covers, turned by a quarter, saturation, brightness, tint)
TILES = {
    'plaster': ('mortar_plaster-broken', None, 2., 0, .55, .98, (1.02, 1., .93)),
    'fieldstone': ('stone_wall-field', None, 2., 0, .50, .72, (1.02, 1., .95)),
    'slab': ('stone_blocks-worn', (.07, .29, .28, .41), 1., 0, .35, .80, (1.0, 1., .97)),
    'flag': ('moss_rock-lichen', None, 1., 0, .30, .86, (1.06, .99, .88)),
    'wood': ('wood_beam-rough', None, 1., 0, .85, .85, (1.10, .93, .74)),
    'warm': ('wood_oiled-worn-table', None, 1., 1, .50, 1.36, (1.02, .98, .90)),
    'dark': ('wood_oiled-dark', None, 1., 1, .45, 1.15, (1., .98, .95)),
    'grey': ('wood_grey-raw', None, 1., 0, .5, .78, (1.05, .98, .86)),
    'green': ('wood_paint-green', (.0, .55, 1., .74), 2., 1, .75, .72, (.96, 1., .86)),
    'end': ('wood_end-grain-cracked', (.22, .22, .78, .78), 1., 0, .7, .62, (1.04, .93, .76)),
    'bark': ('bark_dark-rough', (.36, .0, 1., .64), 1.4, 0, .55, .92, (1.08, .97, .82)),
    'moss': ('ground_moss-and-roots', None, 2., 0, .75, .74, (.92, 1., .75)),
    'sack': ('cloth_burlap-dense', (0, 0, .5, .5), 1., 0, .75, .78, (1., .95, .84)),
    'linen': ('cloth_canopy-coarse', (0, 0, .5, .5), 1., 0, .8, .84, (1.03, .98, .88)),
    'wicker': ('wicker_dark', (.05, .42, .68, .95), 1., 0, .85, 1.75, (1.12, .96, .72)),
    'clay': ('clay_fired-pot', (.0, .66, .5, .95), 1., 0, .70, .84, (1.12, .94, .66)),
    'glaze': ('iron_worn-dark', None, 1., 0, 1., .80, (.62, 1.02, .66)),
    'copper': ('iron_rust-smooth', (.30, .15, .95, .80), 1., 0, .72, 1.08, (1.08, .94, .76)),
    'iron': ('iron_worn-dark', None, 1., 0, .5, .50, (1.04, .98, .92)),
    'rust': ('iron_rust-smooth', None, 1., 0, .55, .62, (1.04, .95, .86)),
    'straw': ('reed_thatch', None, .8, 0, .5, 1.25, (1.32, 1.04, .62)),
    'mud': ('ground_mud-trodden', None, 2., 0, .7, .72, (1.05, .95, .84)),
    'coal': ('ground_burned', None, 1., 0, .4, .40, (1.05, .97, .9)),
    'flour': ('food_flour-close', None, 1., 0, .6, .92, (1.02, .98, .90)),
    'indigo': ('cloth_canopy-coarse', (0, 0, .5, .5), 1., 0, .4, .50, (.50, .72, 1.05)),
    'wool': ('cloth_wool-herringbone', (0, 0, .35, .35), 1., 0, .4, .92, (1.30, .62, .40)),
    'leather': ('leather_fine-brown', (0, 0, .5, .5), 1., 0, .8, 1.10, (1.05, .96, .88)),
    'rope': ('cloth_burlap-dense', (0, 0, .25, .25), .5, 0, .7, .66, (1., .92, .78)),
    'leaf': ('leaves_beech', (.06, .10, .24, .28), .5, 0, .75, .62, (.92, 1., .70)),
    'amber': ('ground_leaves-autumn', None, 1., 0, .9, .78, (1.08, .92, .72)),
    'horn': ('food_flour', None, 2., 0, .0, 1.35, (.99, .93, .52)),
    'glow': ('food_flour', None, 2., 0, .0, 1.35, (1., 1., 1.)),
}
NAMES = list(TILES) + ['food%d' % k for k in range(6)]           # the last ones: the skins of all foods, see foods.py
GOODS = ('more0', 'more1', 'lentils', 'peas', 'peppercorn', 'turmeric', 'pot', 'pour', 'weave', 'plait', 'buff', 'slip', 'honeyed')      # what came later, behind all others: more skins, and what goods.py paints
NAMES += list(GOODS)
WAX = ('honey', 'comb', 'wax')
NAMES += list(WAX)                             # what bees make, drawn by wax_tiles.py
CLOTH = ('red', 'ochre', 'sage', 'brown')
NAMES += list(CLOTH)                           # wool dyed with roots, onion skins, nettles and walnuts, by cloth_tiles.py
NAMES += ['knit', 'chickpeas', 'bags', 'more2']          # the scarf of the grocery's tree, what lies in a sack there, and the cloth of the small bags one buys, by goods.py


def seamless(c):
    """the crop's edges are blended into each other, so that it can be laid again and again"""
    s = c.shape[0]
    k = s // 6
    t = (np.arange(k) + .5) / k
    for _ in range(2):
        a = c[:k] * t[:, None, None] + c[-k:][::1] * (1 - t[:, None, None])
        c = np.concatenate([a, c[k:-k]], 0)
        c = np.asarray(Image.fromarray((np.clip(c, 0, 1) * 255).astype('uint8')).resize((c.shape[1], s), Image.LANCZOS), float) / 255
        c = c.transpose(1, 0, 2)
    return c


def tile(src, line):
    scan, crop, metres, turned, sat, bright, tint = line
    c = read(os.path.join(src, scan), None, 1024)
    if crop:
        n = 1024
        c = c[int(crop[1] * n):int(crop[3] * n), int(crop[0] * n):int(crop[2] * n)]
    if turned:
        c = np.rot90(c)
    dots = int(round(SIZE * metres / METRES))
    many = SIZE / dots
    n = int(np.ceil(many - 1e-6))
    dots = SIZE // n
    c = np.asarray(Image.fromarray((np.clip(c, 0, 1) * 255 + .5).astype('uint8')).resize((dots * 2, dots * 2), Image.LANCZOS), float) / 255
    if crop:
        c = seamless(c)
    c = grade(c, sat, bright, tint)
    c = np.asarray(Image.fromarray((np.clip(c, 0, 1) * 255 + .5).astype('uint8')).resize((dots, dots), Image.LANCZOS), float) / 255
    return np.tile(c, (n + 1, n + 1, 1))[:SIZE, :SIZE]


def mean(src):
    return {n: tile(src, l).mean((0, 1)) for n, l in TILES.items()}


if __name__ == '__main__':
    src, out = sys.argv[1:3]
    import foods
    pages = foods.tiles()[0]
    assert len(pages) == len(NAMES) - len(TILES) - len(GOODS) - len(WAX) - len(CLOTH) - 2, len(pages)
    pile = np.concatenate([tile(src, l) for l in TILES.values()] + pages, 0)
    import goods
    import wax_tiles
    pile = np.concatenate([pile] + goods.pages() + wax_tiles.pages(), 0)
    Image.fromarray((pile * 255 + .5).astype('uint8')).save(out, optimize=True)
    with open(out + '.import', 'w') as f:
        f.write('[remap]\n\nimporter="2d_array_texture"\ntype="CompressedTexture2DArray"\n\n[params]\n\ncompress/mode=0\nmipmaps/generate=true\nslices/horizontal=1\nslices/vertical=%d\n' % len(NAMES))
    np.save(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'mean.npy'), pile.reshape(len(NAMES), -1, 3).mean(1))
    for i, n in enumerate(NAMES):
        print('%2d %-10s mean %3d' % (i, n, pile[i * SIZE:(i + 1) * SIZE].mean() * 255))
    if len(sys.argv) > 3:
        w = 7
        s = Image.new('RGB', (w * 258, -(-len(NAMES) // w) * 258))
        for i in range(len(NAMES)):
            s.paste(Image.fromarray((pile[i * SIZE:(i + 1) * SIZE] * 255).astype('uint8')), (i % w * 258, i // w * 258))
        s.save(sys.argv[3], quality=92)
