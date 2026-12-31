"""What hangs in the air round the houses?   python floats.py [NAME ...]    settles everything like the builder does and then says what is still loose. Nothing is written."""
import sys

import numpy as np

import houses
import plan as at
import settle
from kit import mat4

for n, h in at.HOUSES.items():
    if len(sys.argv) > 1 and n not in sys.argv[1:]:
        continue
    m = mat4(h['at'][0], h['high'], h['at'][1], np.radians(h['turn']))
    p = houses.outside(n)
    settle.settle(n, p, m)
    settle.loose(n, p, m)
    print('---', n)
