"""The four dyed wools in the pile of pictures all rooms share: the washer's own (washer_tiles.py), put where tiles.NAMES says, into game/shops/tiles.png and
mean.npy; every other page stays as it is.   python cloth_tiles.py SCANS_DIR"""
import os
import sys

import numpy as np
from PIL import Image

import washer_tiles
from tiles import CLOTH, NAMES

HERE, N = os.path.dirname(os.path.abspath(__file__)), 256
path = os.path.join(HERE, '..', '..', 'game', 'shops', 'tiles.png')


def longer(a, n):
    return np.concatenate([a, np.zeros((n - len(a), *a.shape[1:]), a.dtype)]) if len(a) < n else a[:n].copy()


pile = longer(np.asarray(Image.open(path).convert('RGB')), len(NAMES) * N)
mean = longer(np.load(os.path.join(HERE, 'mean.npy')), len(NAMES))
for name in CLOTH:
    k = NAMES.index(name)
    pile[k * N:(k + 1) * N] = (washer_tiles.tile(sys.argv[1], name) * 255 + .5).astype('uint8')
    mean[k] = pile[k * N:(k + 1) * N].reshape(-1, 3).mean(0) / 255
Image.fromarray(pile).save(path, optimize=True)
np.save(os.path.join(HERE, 'mean.npy'), mean)
w = open(path + '.import').read()
i = w.index('slices/vertical=')
j = w.find('\n', i)
open(path + '.import', 'w').write(w[:i] + 'slices/vertical=%d' % len(NAMES) + (w[j:] if j > 0 else '\n'))
print(len(NAMES), 'pages')
