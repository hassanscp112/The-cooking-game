"""Looks at things of the set alone, from as close as a player gets, in the game's own picture.
python household/look_in_game.py FILE OUT_DIR [NAME ...] [--far .38] [--bare] [--fair .004]     FILE: wax, lights ... It needs a function show() -> {name: Bag}: each thing or group, standing round zero on y 0
For each one: from the front, from the right behind and from above, by candlelight and some day. OUT_DIR/FILE.png is one sheet with all of them. --bare: no thinning. --fair: how far off a thing may be, as a share of its length"""
import importlib
import os
import subprocess
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, '..'), os.path.join(HERE, '..', '..', 'art'), os.path.join(HERE, '..', '..', 'art', 'place')]
import light
from hand import UP, Bag, fine
from sdfkit import Glb
from tiles import NAMES

GAME = os.path.join(HERE, '..', '..', '..', 'game')


def main():
    import functools

    import make
    from make import corners, thin
    num = lambda w, d: float(sys.argv[sys.argv.index(w) + 1]) if w in sys.argv else d
    if '--fair' in sys.argv:
        make.fairly = functools.partial(make.fairly, fair=num('--fair', .012))
    word = [a for i, a in enumerate(sys.argv[1:], 1) if not a.startswith('--') and sys.argv[i - 1] not in ('--far', '--fair')]
    far = num('--far', .38)
    maker, out, names = importlib.import_module('household.' + word[0]), os.path.abspath(word[1]), word[2:]
    os.makedirs(out, exist_ok=True)
    glb, cams, fires = Glb(4096), [], []
    for i, (name, b) in enumerate((n, q) for n, q in maker.show().items() if not names or n in names):
        p = np.concatenate(b.p)
        lo, hi = p.reshape(-1, 3).min(0), p.reshape(-1, 3).max(0)
        table = Bag(1)
        n = 0
        for k in range(4):
            table.plank((-.6, -.02 + .001 * (k % 2), -.33 + .22 * k), (.6, -.02, -.33 + .22 * k), .216, .04, UP, 'wood', 3, .005)
        wall = Bag(2)
        wall.quads([[(-.9, -.5, -.6), (.9, -.5, -.6), (.9, 1.0, -.6), (-.9, 1.0, -.6)]], [[(0, 1.5), (1.8, 1.5), (1.8, 0), (0, 0)]], 'plaster')
        table.take(wall)
        tp, tu, tt, tb, ts = table.all()
        tp, tu, tb, tt, ts = fine(tp, tu, tb, tt, ts, .10)
        p, u, t, bl, s = b.all()
        n = len(p)
        many = len(p)
        p, u, bl, t, s = fine(p, u, bl, t, s, .12)
        n = len(p)
        P, U, T, B, S = (np.concatenate(x) for x in ((p, tp), (u, tu), (t, tt), (bl, tb), (s, ts)))
        lamps = [light.Lamp((.55, .75, .7), .042, .04)] + [light.Lamp(a + UP * .03, .006, .012, soft=.02) for k, (a, _) in b.marks.items() if k.startswith('flame_')]
        doors = [light.Door(np.array([-1.6, .9, 1.2]), np.array([.4, 0, .5]), UP * .6, np.array([.8, -.2, -.6]), 1.2)]
        l = light.shine(P, U, T, B, S, lamps, doors, 64, 2)
        if hasattr(maker, 'glow'):
            maker.glow(P, T, l, b.marks)
        v, uv, c, w, tri = corners(P[:n], U[:n], B[:n], T[:n], S[:n], l[:n])
        left = len(tri)
        if '--bare' not in sys.argv:
            v, uv, c, w, tri = thin(v, uv, c, w, tri, .009)
        print('%-14s %6d modelled, %6d in the room' % (name, many, len(tri)))
        at = np.array([i * 4., 0, 0])
        glb.add('T%d' % i, v + at, np.zeros_like(v) + [0, 1, 0], uv, tri, glb.material('room'), colours=c, uv2=w)
        v, uv, c, w, tri = corners(P[n:], U[n:], B[n:], T[n:], S[n:], l[n:])
        glb.add('W%d' % i, v + at, np.zeros_like(v) + [0, 1, 0], uv, tri, glb.material('room'), colours=c, uv2=w)
        fires += ['%.4f,%.4f,%.4f' % tuple(a + at) for k, (a, _) in b.marks.items() if k.startswith('flame_')]
        m = (lo + hi) / 2
        big = max(hi - lo) / 2
        for k, d in (('a', (.12, .35, 1.)), ('b', (.95, .30, .35)), ('c', (-.35, 1.2, .55))):
            d = np.array(d) / np.linalg.norm(d)
            e = m + d * (far + big * .55)
            cams.append('%s_%s %.3f %.3f %.3f %.3f %.3f %.3f' % (name, k, *(e + at), *(m + at)))
        _ = left
    f = os.path.join(out, word[0] + '.glb')
    glb.save(f)
    env = dict(os.environ)
    subprocess.run(['xvfb-run', '-a', '-s', '-screen 0 1280x720x24', 'godot', '--audio-driver', 'Dummy', '--resolution', '1280x720', 'res://shops/tests/set_look.tscn', '--', f, out, ';'.join(cams), ';'.join(fires)],
                   cwd=GAME, env=env, timeout=280, stdout=open(os.path.join(out, 'log.txt'), 'w'), stderr=subprocess.STDOUT)
    from PIL import Image, ImageDraw
    who = [c.split()[0] for c in cams]
    s = Image.new('RGB', (3 * 960, len(who) // 3 * 540))
    for i, q in enumerate(who):
        g = Image.open(os.path.join(out, q + '.png')).convert('RGB').resize((960, 540), Image.LANCZOS)
        ImageDraw.Draw(g).text((6, 4), q, fill=(255, 255, 255))
        s.paste(g, (i % 3 * 960, i // 3 * 540))
    s.save(os.path.join(out, word[0] + '.png'))


if __name__ == '__main__':
    main()
