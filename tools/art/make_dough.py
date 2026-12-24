"""The skin of the dough.   python make_dough.py OUT_DIR"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdfkit import *  # noqa

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
N1, N2 = Noise(5), Noise(21)

# dough: seen from above, floured, slightly warmer towards the rim
s = 192
Y, X = np.meshgrid(np.arange(s), np.arange(s), indexing='ij')
p = np.stack([X / 24., Y / 24., X * 0 + 3.], -1)
r = np.hypot(X - s / 2, Y - s / 2) / (s / 2)
f1, f2 = N1.fbm(p, 1.1, 4), N2.fbm(p, 2.6, 3)
c = mix(hexc('#e6c890'), hexc('#f6e3b8'), step(.36, .64, f1))
c = mix(c, hexc('#d3a96a'), step(.72, 1.0, r) * .55)
c = mix(c, hexc('#fffaea'), step(.55, .70, f2) * .75)                 # flour
c = mix(c, hexc('#b98c50'), step(.30, .24, f2) * .5)
bub = N2(p, 5.)
c = mix(c, hexc('#c79a5c'), step(.86, .93, bub) * .7)
picture(os.path.join(OUT, 'dough.png'), c)
