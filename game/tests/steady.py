"""How much does the picture flicker? Reads what tests/steady.tscn kept:  python3 tests/steady.py OUT_DIR/*.raw
blinking dots: how many of 100 dots went brighter and back again (or darker and back) by more than 16 of 255 within three pictures. That is what one sees as twinkling; a dot that only
changes once while the head moves doesn't count. Next to each FILE a FILE.heat.png shows where."""
import re
import sys

import numpy as np
from PIL import Image

LUMA = np.array([.299, .587, .114], np.float32)


def load(f):
    m = re.search(r'_([a-z]+)_(\d+)_(\d+)_(\d+)\.raw$', f)
    w, h, n = map(int, m.groups()[1:])
    return np.fromfile(f, np.uint8).reshape(n, h, w, 3).astype(np.float32), m[1]


def halved(a):
    """four fine dots make one of the picture, see `fine` in look/pixel_view.gd"""
    return (a[:, ::2, ::2] + a[:, 1::2, ::2] + a[:, ::2, 1::2] + a[:, 1::2, 1::2]) / 4


def judge(name, a, mode, save=None):
    g = a @ LUMA
    d = np.abs(np.diff(g, axis=0))
    if mode == 'still':
        most = d.max(0)
        print('%-46s still: dots that change by more than 8: %.2f %%, by more than 24: %.2f %%' % (name, 100 * (most > 8).mean(), 100 * (most > 24).mean()))
        heat = most * 4
    else:
        u, v = g[2:] - g[1:-1], g[1:-1] - g[:-2]
        back = np.minimum(abs(u), abs(v)) * (np.sign(u) != np.sign(v))
        print('%-46s %s: blinking dots %.2f %%' % (name, mode, 100 * (back > 16).mean()))
        heat = back.mean(0) * 12
    if save:
        Image.fromarray(np.clip(heat, 0, 255).astype(np.uint8)).save(save)


for f in sys.argv[1:]:
    a, mode = load(f)
    judge('/'.join(f.split('/')[-2:])[:-4], a, mode, f[:-4] + '.heat.png')
    if a.shape[1] == 720:
        judge('   the same with four dots as one', halved(a), mode)
