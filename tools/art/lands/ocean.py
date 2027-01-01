"""Open sea and nothing else: the bench on which the shared water (game/lands/water/) is looked at, far from any coast. The bed lies 60 m down and is never seen.
The sky's clouds are heaped ones that sail (cliffs_clouds.py)."""
import numpy as np

import boats
import cliffs_clouds
import cliffs_things
import clouds
import towers
from landbuild import Land
from landkit import N

land = Land('ocean')
bed = np.full((N, N), -60.)
none = np.zeros((N, N, 4))
land.pictures(bed, bed, none, none)
land.shape('bed', np.array([[-9., -60, -9], [9, -60, -9], [0, -60, 9]]), np.tile([0, 1., 0], (3, 1)), np.array([[0, 2, 1]]), 'bed')
boats.skiff(land)
boats.lantern(land)
boats.log(land)
boats.whale(land)
cliffs_things.spray_picture(land)
clouds.puffs(land.file('puffs.png'), low=900, high=1700, cover=.42, long=2100, flat=.8, seed=12, dense=.012)
land.png_import('puffs.png')
cliffs_clouds.fleet(land.file('fleet.png'))
land.png_import('fleet.png')
towers.towers(land.file('towers.png'))
land.png_import('towers.png')
clouds.horizon(land.file('horizon.png'), [(1., .0005, 5, .5)], 12, 9.)
land.png_import('horizon.png')
land.save(bed)
