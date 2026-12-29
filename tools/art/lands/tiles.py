"""The photo tiles of all lands in one pile (game/assets/lands/tiles.png): every one from a CC0 scan, its relief pressed into the colour, 256 dots wide.
How wide a tile lies on the ground says the shader. python tiles.py /mnt/project-files/cc0/scans-lands /mnt/project-files/cc0/scans OUT.png [LOOK.jpg]"""
import json
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from scans import grade, read, small                            # noqa: E402

SIZE = 256
# name: (scan, saturation, brightness, tint, crop, how strongly its big light and dark patches are evened out 0..1)
TILES = {
    'snow': ('Snow006', .25, 1.02, (.95, .99, 1.05), None, .9),
    'crust': ('Snow013', .5, 1.10, (.95, 1., 1.04), None, .6),
    'snowrock': ('snow_field_aerial', .35, 1.05, (.97, 1., 1.05), None, .3),
    'greyrock': ('Rock023', .5, .82, (.98, 1., 1.04), None, .3),
    'darkrock': ('Rock050', .6, 1.05, (.98, 1., 1.04), None, .3),
    'needles': ('rocky_terrain_02', .55, .80, (.78, 1.02, .92), None, .5),
    'spruce': ('bark_pine', .6, .72, (1.02, .97, .92), None, .2),
    'grass': ('Ground037', .72, .60, (.80, 1.04, .62), None, .75),
    'meadow': ('rocky_terrain_02', .80, 1.28, (.92, 1.06, .78), None, .6),
    'mossrock': ('Rock063', .60, .68, (.92, 1.02, .84), None, .3),
    'cliff': ('Rock051', .45, .84, (1.0, 1., .97), None, .3),
    'path': ('grass_path_2', .55, .78, (1.05, .98, .88), None, .6),
    'pebbles': ('gray_rocks', .6, .86, (1.0, .99, .95), None, .3),
    'redsand': ('Ground089', .92, .84, (1.10, .84, .70), None, .8),
    'palesand': ('Ground087', .75, .90, (1.06, .92, .78), None, .8),
    'sandstone': ('sandstone_cracks', .92, .72, (1.08, .84, .72), None, .4),
    'ironstone': ('tiger_rock', .85, 1.12, (1.10, .84, .74), None, .3),
    'layers': ('dry_riverbed_rock', .85, 1.12, (1.14, .86, .74), None, .3),
    'gravel': ('Ground079S', .75, .78, (1.08, .88, .76), None, .5),
    'palm': ('bark_dead-trunk', .45, .72, (1.10, .95, .78), None, .2),
    'bark': ('bark_dark-rough', .7, .98, (1.05, .96, .84), None, 0.),
    'crackmud': ('mud_cracked_dry_03', .75, .74, (1.08, .90, .78), None, .4),
}


def crowns(seed, dark, light, snow, many=620, wide=(7, 12)):
    """a wood from far above, drawn crown by crown: for slopes so far away that no tree is a thing of its own any more. It goes on over the edges"""
    g = np.random.default_rng(seed)
    out = np.ones((SIZE, SIZE, 3)) * np.array(dark) * .55
    zz, xx = np.mgrid[:SIZE, :SIZE]
    for _ in range(many):
        r, c = g.uniform(*wide) / 2, g.random(2) * SIZE
        dx, dz = (xx - c[0] + SIZE / 2) % SIZE - SIZE / 2, (zz - c[1] + SIZE / 2) % SIZE - SIZE / 2
        d = np.hypot(dx, dz) / (r * (1 + .28 * np.sin(np.arctan2(dz, dx) * 7 + g.random() * 6)))
        t = np.array(dark) + (np.array(light) - dark) * g.random()
        m = d < 1
        out[m] = (t * (1.25 - .75 * d[..., None]))[m]
        if snow is not None:
            m = d < g.uniform(.35, .75)
            out[m] = (np.array(snow) * g.uniform(.72, 1.))
    return np.clip(out + g.normal(0, .012, out.shape[:2])[..., None], 0, 1)


def tile(where, t):
    scan, sat, bright, tint, crop, even = t
    folder = next(os.path.join(w, scan) for w in where if os.path.exists(os.path.join(w, scan, 'colour.jpg')))
    c = read(folder, crop)
    if even:                                                  # no blot that one meets again every two metres
        g = c @ [.3, .59, .11]
        soft = ndimage.gaussian_filter(g, 110, mode='wrap')
        c = c * (1 + even * (g.mean() / np.maximum(soft, .02) - 1))[..., None]
    return small(grade(c, sat, bright, tint), SIZE)


def pile(where, tiles, out, drawn=None, look=None):
    """tiles: like TILES above. drawn: {name: picture (256, 256, 3)} that come after them. A land with stuffs of its own calls this for a pile of its own"""
    them = [tile(where, t) for t in tiles.values()] + list((drawn or {}).values())
    os.makedirs(os.path.dirname(out), exist_ok=True)
    Image.fromarray((np.concatenate(them, 0) * 255 + .5).astype('uint8')).save(out, optimize=True)
    with open(out + '.import', 'w') as f:
        f.write('[remap]\n\nimporter="2d_array_texture"\ntype="CompressedTexture2DArray"\n\n[params]\n\ncompress/mode=0\nmipmaps/generate=true\nslices/horizontal=1\nslices/vertical=%d\n' % len(them))
    k = [np.sqrt(c @ [.3, .59, .11]) for c in them]            # how light each is and how much its dots differ: two tiles bite into each other by that (lands/land.gd)
    json.dump([[round(float(c.mean()), 3), round(float(c.std()), 3)] for c in k], open(out.replace('.png', '.json'), 'w'))
    if look:
        s = Image.new('RGB', (6 * 260, (len(them) + 5) // 6 * 260))
        for i, c in enumerate(them):
            s.paste(Image.fromarray((c * 255).astype('uint8')), (i % 6 * 260, i // 6 * 260))
        os.makedirs(os.path.dirname(os.path.abspath(look)), exist_ok=True)
        s.save(look, quality=90)
    return {n: i for i, n in enumerate([*tiles, *(drawn or {})])}


if __name__ == '__main__':
    print(pile(sys.argv[1:3], TILES, sys.argv[3], {'snowwood': crowns(3, (.13, .17, .17), (.19, .24, .22), (.70, .76, .84)), 'wood': crowns(4, (.10, .15, .08), (.20, .26, .12), None, 640, (8, 17))}, sys.argv[4] if len(sys.argv) > 4 else None))
