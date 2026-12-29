"""The photo tiles of the black volcanic land, in a pile of its own (tiles.png): python volcanic_stuffs.py [LOOK.jpg] shows them on one sheet. All from CC0 scans."""
import os
import sys

import tiles

WHERE = ['/mnt/project-files/cc0/scans-volcanic', '/mnt/project-files/cc0/scans-lands', '/mnt/project-files/cc0/scans']
# name: (scan, saturation, brightness, tint, crop, how strongly its big light and dark patches are evened out)
STUFFS = {
    'blacksand': ('Gravel043', .25, .60, (.91, .99, 1.09), None, .9),
    'blackgravel': ('Gravel040', .35, 1.0, (.98, 1., 1.04), None, .7),
    'lava': ('Rock050', .10, .68, (.92, .99, 1.08), None, .4),
    'greymoss': ('Moss001', .30, 1.0, (.98, 1.03, .92), None, .7),
    'moss': ('Moss001', .58, .96, (.96, 1.05, .76), None, .7),
    'sinter': ('stadium_limestone_gravel_floor', .10, 1.25, (.98, 1.0, 1.02), None, .8),
    'algae': ('Ground068', .72, .92, (1.10, .92, .72), None, .6),
    'path': ('Gravel035', .45, .72, (1.06, .99, .92), None, .8),
    'coldgravel': ('Gravel041', .35, .72, (.97, 1., 1.02), None, .6),
    'rhyolite': ('Rock056', .24, 1.0, (1.05, .97, .88), None, .5),
    'snow': ('Snow006', .25, 1.0, (.95, .99, 1.05), None, .9),
    'turf': ('Ground037', .72, .62, (.94, 1.02, .64), None, .75),
    'oldwood': ('wood_grey-raw', .5, .72, (1.03, 1., .95), None, .2),
    'mud': ('Ground091', .10, .52, (.94, 1., 1.06), None, .8),
    'basalt': ('Rock030', .12, .70, (.97, 1., 1.05), None, .5),
    'stonewall': ('Rock064', .5, .75, (1., 1., .92), None, .3),
}


def pile(where, look=None):
    return tiles.pile(WHERE, STUFFS, os.path.join(where, 'tiles.png'), None, look)


if __name__ == '__main__':
    here = os.path.dirname(os.path.abspath(__file__))
    print(pile(os.path.join(here, '../../../game/assets/lands/volcanic'), sys.argv[1] if len(sys.argv) > 1 else None))
