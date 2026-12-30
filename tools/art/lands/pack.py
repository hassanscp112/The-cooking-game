"""Before a build is packed: heights and places of the built lands to 2 and 4 millimetres. Finer nobody sees, and it is a third of the download.   python3 pack.py"""
import glob
import os

import numpy as np

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../../game/assets/lands')
for f in glob.glob(HERE + '/**/*.bin', recursive=True):
    what, a = os.path.basename(f), np.fromfile(f, np.float32) if os.path.getsize(f) % 4 == 0 else np.zeros(0)
    if '/green/' in f or not len(a):                       # green's files are in git
        continue
    if what == 'heights.bin':
        np.ldexp(np.round(np.ldexp(a, 9)), -9).astype(np.float32).tofile(f)
    elif what == 'places.bin':
        r = a.reshape(-1, 20)
        p = np.zeros(20, bool)
        p[[3, 7, 11]] = True
        np.where(p, np.round(r * 256) / 256, np.round(r * 1024) / 1024).astype(np.float32).tofile(f)
