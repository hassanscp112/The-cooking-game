#!/usr/bin/env python3
"""How much pops. Each folder holds pictures of one and the same view, in which only the distance the land is drawn for went on, step by step. What changes from one to the next is not
the view moving but the land itself changing: popping. A few lone dots nobody sees; many dots side by side, in one frame, everybody does.   pops.py FOLDER...
   Pictures called 000a, 000b, 001a ... are pairs: only a and b of the same number are compared."""
import glob, sys
import numpy as np
from PIL import Image
from scipy import ndimage as ni
for d in sys.argv[1:]:
    f = sorted(glob.glob(d + '/*.png')); a = [np.asarray(Image.open(x).convert('RGB')).astype(int) for x in f]; n, big = [], []
    for p, q in zip(a[::2], a[1::2]) if f[0].endswith('a.png') else zip(a, a[1:]):
        c = np.abs(p - q).max(2) > 20; l, k = ni.label(c, np.ones((3, 3))); n.append(c.sum()); big.append(np.bincount(l.ravel())[1:].max() if k else 0)
    print('%-34s %2d steps, %d dots in the picture; change per step: middle %5d, most %6d (%.2f %%); biggest patch that changes at once: middle %4d, most %6d dots' % ('/'.join(d.rstrip('/').split('/')[-2:]), len(n), a[0].shape[0] * a[0].shape[1], np.median(n), max(n), 100 * max(n) / a[0].shape[0] / a[0].shape[1], np.median(big), max(big)))
