"""The photo tiles of the washer's house, inside: a pile of its own (game/village/washer/tiles.png), because so much in there is dyed cloth, wet stone and
copper. The same sizes and the same recipe as for the three shops (tiles.py).   python washer_tiles.py SCANS_DIR OUT.png [LOOK.jpg]"""
import importlib.util
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
_s = importlib.util.spec_from_file_location('shop_tiles', os.path.join(HERE, 'tiles.py'))
shop = importlib.util.module_from_spec(_s)
_s.loader.exec_module(shop)
SIZE, METRES = shop.SIZE, shop.METRES
FELT, WOOL, LINEN = ('cloth_felt-plain', None, 1., 0), ('cloth_wool-coat', None, 1., 0), ('cloth_linen', (0, 0, .5, .5), 1., 0)
keep = ('slab', 'flag', 'wood', 'warm', 'dark', 'grey', 'end', 'bark', 'moss', 'sack', 'wicker', 'clay', 'glaze', 'iron', 'rust', 'straw', 'mud', 'coal', 'rope', 'leaf', 'horn', 'glow')
TILES = {k: shop.TILES[k] for k in keep}
TILES |= {
    'plaster': ('mortar_plaster-broken', None, 2., 0, .40, .84, (1.02, 1., .95)),
    'fieldstone': ('stone_wall-field', None, 2., 0, .45, .66, (1.0, 1., .97)),
    'copper': ('iron_rust-smooth', (.30, .15, .95, .80), 1., 0, .60, 1.02, (1.04, .92, .80)),
    'soot': ('ground_burned', None, 1., 0, .3, .62, (1.05, .97, .9)),
    'blue': ('wood_paint-blue', None, 2., 1, .62, .72, (.92, 1., 1.02)),
    'undyed': LINEN + (.6, .72, (1.10, .94, .70)),            # as it comes from the sheep and the field: never white
    'red': WOOL + (.0, 1.05, (1.05, .34, .22)),
    'ochre': WOOL + (.0, 1.15, (1.15, .74, .28)),
    'sage': WOOL + (.0, 1.05, (.68, .84, .54)),
    'mauve': WOOL + (.0, 1.0, (.88, .55, .78)),
    'indigo': WOOL + (.0, .95, (.42, .60, .95)),
    'brown': WOOL + (.0, .85, (.92, .68, .46)),
    'pumpkin': WOOL + (.0, 1.0, (1.12, .62, .32)),
    'lavender': ('ground_moss-and-roots', None, .7, 0, .0, .95, (.98, .80, 1.25)),
    'foam': ('food_flour', None, 1., 0, .2, .80, (.95, 1., .98)),
}
# what the household's makers ask for, behind all others, so that the yard's numbers stay
TILES |= {k: shop.TILES[k] for k in ('flour', 'linen', 'leather', 'green', 'wool')}
TILES |= {k: None for k in ('pot', 'pour', 'weave', 'plait', 'buff', 'slip', 'honeyed')}      # painted, see goods.py
NAMES = list(TILES)
for _name, _at in (('slab', 2), ('copper', 17), ('iron', 18)):   # game/shops/room.gdshader knows these by their place: what shines
    _i = NAMES.index(_name)
    NAMES[_i], NAMES[_at] = NAMES[_at], NAMES[_i]
CLOTH = ('undyed', 'red', 'ochre', 'sage', 'mauve', 'indigo', 'brown', 'pumpkin')
assert len(NAMES) < 64


def _goods(name, kept=[]):
    import goods
    if not kept:
        kept += goods.pages()
    return kept[shop.GOODS.index(name)]


def tile(src, name):
    """cloth that has been washed a hundred times is not of one colour any more: the big soft spots of a felt scan lie over it"""
    if TILES[name] is None:
        return _goods(name)
    c = shop.tile(src, TILES[name])
    if name in CLOTH:
        k = CLOTH.index(name)
        g = shop.read(os.path.join(src, 'cloth_felt-dirty'), None, SIZE).mean(-1)
        s = np.asarray(Image.fromarray((g * 255).astype('uint8')).resize((24, 24), Image.LANCZOS).resize((SIZE, SIZE), Image.BICUBIC), float) / 255
        s = np.roll((s - s.mean()) / s.std(), 37 * k, k % 2)
        f = (g - g.mean()) / g.std()
        c = c * np.clip(1 + .045 * s + .06 * f, .6, 1.35)[..., None]
        grey = c.mean(-1, keepdims=True)
        c = grey + (c - grey) * (.80 + .05 * s[..., None])
    return np.clip(c, 0, 1)


if __name__ == '__main__':
    src, out = sys.argv[1:3]
    pile = np.concatenate([tile(src, n) for n in NAMES], 0)
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    Image.fromarray((pile * 255 + .5).astype('uint8')).save(out, optimize=True)
    with open(out + '.import', 'w') as f:
        f.write('[remap]\n\nimporter="2d_array_texture"\ntype="CompressedTexture2DArray"\n\n[params]\n\ncompress/mode=0\nmipmaps/generate=true\nslices/horizontal=1\nslices/vertical=%d\n' % len(NAMES))
    np.save(os.path.join(HERE, 'washer_mean.npy'), pile.reshape(len(NAMES), -1, 3).mean(1))
    for i, n in enumerate(NAMES):
        print('%2d %-10s %s' % (i, n, (pile[i * SIZE:(i + 1) * SIZE].mean((0, 1)) * 255).astype(int)))
    if len(sys.argv) > 3:
        w = 8
        s = Image.new('RGB', (w * 258, -(-len(NAMES) // w) * 258))
        for i in range(len(NAMES)):
            s.paste(Image.fromarray((pile[i * SIZE:(i + 1) * SIZE] * 255).astype('uint8')), (i % w * 258, i // w * 258))
        s.save(sys.argv[3], quality=92)
