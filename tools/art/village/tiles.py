"""The photo tiles of the village's outside, one pile of pictures (game/assets/village/tiles.png) in the order of TILES in shapes.py. Made like the shops'
tiles (tools/shops/tiles.py), and where a wall has an inside and an outside, from the same scan: every tile covers 2 x 2 metres, 128 dots a metre.
    python tiles.py SCANS_DIR OUT.png [LOOK.jpg]"""
import importlib.util
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "place"), os.path.join(HERE, "..")]
spec = importlib.util.spec_from_file_location('shop_tiles', os.path.join(HERE, '..', '..', 'shops', 'tiles.py'))
shop = importlib.util.module_from_spec(spec)
spec.loader.exec_module(shop)
sys.path.insert(0, HERE)                                       # there is another plan.py in art/place
from shapes import TILES as ORDER

SIZE = shop.SIZE
# name: (scan, crop left top right bottom or None, metres that the crop covers, turned by a quarter, saturation, brightness, tint)
TILES = {
    'straw': ('reed_thatch', None, 1., 0, .5, 1.12, (1.26, 1.03, .66)),
    'plaster': shop.TILES['plaster'],
    'field': shop.TILES['fieldstone'],
    'wood': ('wood_planks-old-dark', None, 2., 0, .60, 1.05, (1.10, .97, .82)),
    'beam': ('wood_beam-rough', None, 1., 0, .85, .62, (1.10, .93, .74)),
    'cobble': ('moss_rock-lichen', None, 1., 0, .30, .86, (1.06, .99, .88)),
    'earth': ('ground_earth-stony', None, 2., 0, .60, .92, (1.04, .97, .90)),
    'grass': ('moss_ground', None, 1., 0, .50, .56, (1.0, 1., .72)),
    'iron': shop.TILES['iron'],
    'copper': shop.TILES['copper'],
    'cloth': shop.TILES['linen'],
    'glow': shop.TILES['glow'],
    'bark': shop.TILES['bark'],
    'moss': ('ground_moss-and-roots', None, 2., 0, .75, .74, (.92, 1., .75)),
    'pale': ('wood_grey-raw', None, 1., 0, .5, .92, (1.08, .98, .82)),
    'stone': ('stone_blocks-worn', (.07, .29, .28, .41), 1., 0, .35, .80, (1.0, 1., .97)),
    'green': shop.TILES['green'],
    'blue': ('wood_paint-blue', None, 2., 1, .80, .80, (.90, .98, 1.02)),
    'end': shop.TILES['end'],
    'wicker': shop.TILES['wicker'],
    'fleece': ('fur_curly', (0, 0, .6, .6), 1., 0, .55, .74, (1.02, .98, .88)),
    'clay': shop.TILES['clay'],
    'sack': shop.TILES['sack'],
    'reed': ('reed_thatch', (0, .0, .5, .5), .5, 1, .4, .80, (1.22, 1.02, .68)),
}



def ends(src):
    """where straw is cut off one looks at the ends of it: every spot here is another stalk of the same scan"""
    a, g = shop.tile(src, TILES['straw']), np.random.default_rng(5)
    c = a[g.integers(0, SIZE, (SIZE, SIZE)), np.arange(SIZE)[None] + 0 * g.integers(0, 2, (SIZE, SIZE))]
    c = .62 * c + .38 * np.roll(c, 1, 0)                         # a stalk is a little more than one dot
    grey = c.mean(2, keepdims=True)
    return np.clip(c * (.74 + .42 * (grey > np.quantile(grey, .40))), 0, 1)      # bright ends, dark between them


def hay(src):
    import hay_tile
    p = hay_tile.tile(os.path.join(src, 'grass_withered', 'colour.jpg'), os.path.join(src, 'reed_thatch'))
    g = p.mean(-1, keepdims=True)
    return np.clip((g + (p - g) * hay_tile.FULL) * hay_tile.TINT, 0, 1)


def picture(src, name):
    return {'ends': ends, 'hay': hay}[name](src) if name in ('ends', 'hay') else shop.tile(src, TILES[name])


if __name__ == '__main__':
    src, out = sys.argv[1:3]
    pile = np.concatenate([picture(src, n) for n in ORDER], 0)
    Image.fromarray((pile * 255 + .5).astype('uint8')).save(out, optimize=True)
    if not os.path.exists(out + '.import'):
        with open(out + '.import', 'w') as f:
            f.write('[remap]\n\nimporter="2d_array_texture"\ntype="CompressedTexture2DArray"\n\n[params]\n\ncompress/mode=0\nmipmaps/generate=true\nslices/horizontal=1\nslices/vertical=%d\n' % len(ORDER))
    for i, n in enumerate(ORDER):
        print('%2d %-8s mean %3d' % (i, n, pile[i * SIZE:(i + 1) * SIZE].mean() * 255))
    if len(sys.argv) > 3:
        s = Image.new('RGB', (4 * 516, 7 * 516))
        for i in range(len(ORDER)):
            s.paste(Image.fromarray((pile[i * SIZE:(i + 1) * SIZE] * 255).astype('uint8')).resize((512, 512), 0), (i % 4 * 516, i // 4 * 516))
        s.save(sys.argv[3], quality=92)
