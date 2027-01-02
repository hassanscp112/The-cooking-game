"""The trees of the wood, in the order the land file numbers them. Those with a picture for far away come first, in the order of its sheet (game/great/trees/grove.gd, PICTURED).
How high they are made, how thick their foot is, how wide their crown, how close it is: metres, from tools/art/great/floor/wood.py and the shapes themselves."""
ALL = {  # name: (tall, thick, wide, close)
    "beech_0": (28.5, 1.03, 7.4, 1.), "beech_1": (28.6, 1.02, 8.2, 1.), "beech_2": (28.4, .99, 8.2, 1.), "beech_old": (31.8, 1.25, 8.6, .9), "beech_young": (16.3, .25, 3.9, .9), "beech_dead": (14.4, .91, 0, 0),
    "oak_0": (30.2, 1.15, 7.4, .8), "oak_1": (31.6, .95, 7.2, .75), "oak_2": (27.8, 1.4, 9.6, .8), "oak_old": (27., 1.8, 10., .75), "oak_wide": (23.5, 1.75, 13., .75), "oak_young": (14.6, .25, 3.8, .75), "oak_dead": (14.2, 1.05, 0, 0),
    "alder_0": (17., 1.5, 4.5, .8), "alder_1": (18., 1.3, 4.8, .8), "alder_2": (20.5, .55, 3.8, .8), "hornbeam_0": (13.9, .36, 4.5, .9), "hornbeam_old": (16., .62, 6., .9),
    "beech_edge_0": (26., .95, 7.5, .9), "beech_edge_1": (19., .7, 6., .9), "oak_edge_0": (23., 1.1, 7.6, .8), "birch_0": (19., .28, 2.7, .5), "birch_1": (15., .36, 2.8, .5), "willow_0": (5., 1.2, 3.7, .6),
    "beech_pole": (7.7, .09, 2., .6), "beech_sapling": (2., .04, 1.2, .25), "oak_small": (4., .10, 1.6, .4), "beech_bush": (1.3, .5, .9, .15), "hazel_0": (4.3, .7, 2., .55), "hazel_1": (3., .5, 1.6, .45),
    "oak_stump": (.7, 1.5, 0, 0), "oak_stump_small": (.4, .4, 0, 0), "oak_stump_old": (.7, 1.6, 0, 0), "beech_stump_old": (.5, 1.2, 0, 0), "beech_stump_torn": (2.5, 1.3, 0, 0), "oak_fallen": (1.5, 1.2, 0, 0), "beech_fallen": (1.2, 1.1, 0, 0), "oak_limb": (.6, .3, 0, 0),
    "alder_young": (7., .7, 2., .5), "hornbeam_1": (10.8, .30, 4.3, .85), "hornbeam_young": (5.1, .12, 1.8, .6),
    "hawthorn_0": (5., .3, 2.6, .5), "hawthorn_1": (1.7, .5, 1.2, .2), "blackthorn_0": (2.6, 1., 2.2, .3), "blackthorn_1": (1.4, .6, 1.1, .2), "bramble_0": (1., 1., 1.5, .1), "bramble_1": (.6, .5, .7, .05), "birch_young": (5., .08, 1.2, .3), "willow_1": (2.8, .7, 2., .4)}
NAMES = list(ALL)
K = {n: i for i, n in enumerate(NAMES)}
PICTURED = 24
ROOTED = ("beech_0", "beech_1", "beech_2", "beech_old", "oak_0", "oak_1", "oak_2", "oak_old", "oak_wide", "beech_edge_0", "beech_edge_1", "oak_edge_0")      # these have roots of the floor's own round their foot
IVY = ("oak_0", "oak_1", "oak_2")
LOW = ("stump", "hazel", "bush", "alder", "fallen", "limb", "thorn", "bramble", "willow")      # no cushion of moss round these, they would drown in it
