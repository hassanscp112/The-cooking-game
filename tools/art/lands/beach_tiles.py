"""The stuffs of the warm coast in a pile of their own: pale coral sand, leaf soil, mud, coral rock, bark, planks, roofs. Every one from a CC0 scan (tiles.py)."""
import os

import tiles

CC0 = '/mnt/project-files/cc0/'
TILES = {
    'sand': ('Ground080', .42, 1.42, (1.02, .99, .95), None, .85),          # 0 dry coral sand
    'flat': ('aerial_beach_01', .30, 1.24, (1.10, 1.02, .90), None, .8),    # 1 sand that the tide has drawn waves in
    'soil': ('rocky_terrain_02', .55, .84, (1.06, .94, .74), None, .6),     # 2 leaf soil under the trees (towards the rainforest)
    'low': ('Ground037', .66, .74, (.92, 1.02, .62), None, .7),             # 3 low green on the sand
    'weed': ('coast_sand_rocks_02', .55, .80, (.86, 1.0, .74), None, .6),   # 4 the lagoon's meadow of sea grass, seen from above
    'mud': ('forrest_sand_01', .45, .86, (1.0, .95, .84), None, .5),        # 5 grey mud between the mangroves
    'coral': ('rock_2', .42, .98, (1.0, .98, .95), None, .4),               # 6 old coral that has turned to stone, full of holes
    'dark': ('rock_boulder_dry', .35, .72, (1.0, .97, .92), None, .4),      # 7 the same where the rain has blackened it
    'algae': ('Rock063', .60, .70, (1.0, .98, .70), None, .3),              # 8 its foot in the water, green and brown
    'palm': ('palm_tree_bark', .40, .70, (1.04, .98, .88), (.45, 0, 1, .55), .3),       # 9 a coconut palm's trunk with its rings
    'root': ('roots', .10, .1, (1, 1, 1), None, 0.),                         # 10 taken out below
    'bark': ('bark_platanus', .55, 1.12, (1.10, .95, .84), None, .3),       # 11 mangroves and almonds
    'plank': ('wood_grey-raw', .60, .92, (1.05, .98, .88), None, .1),       # 12 boats and the way over the mud
    'paint': ('wood_paint-blue', .62, .78, (.95, 1.0, 1.0), None, 0.),      # 13 a boat's painted band
    'roof': ('thatch_roof_angled', .55, 1.5, (1.16, 1.0, .80), None, .2),   # 14 palm leaves on a roof
    'shell': ('stadium_limestone_gravel_floor', .55, 1.08, (1.02, .97, .92), None, .3),      # 15 broken shells and coral
}
TILES['root'] = ('bark_dark-rough', .55, 1.0, (1.10, .92, .80), None, .2)
WHERE = [CC0 + 'scans-lands', CC0 + 'scans', CC0 + 'scans-rainforest']


def build(out, look=None):
    return tiles.pile(WHERE, TILES, out, {'wood': tiles.crowns(4, (.09, .15, .07), (.19, .27, .11), None, 640, (8, 17))}, look)      # 16 a wood from far above


if __name__ == '__main__':
    import sys
    here = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../../game/assets/lands/beach')
    print(build(os.path.join(here, 'tiles.png'), sys.argv[1] if len(sys.argv) > 1 else None))
