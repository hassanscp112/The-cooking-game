"""Every thing of the household alone, as the game draws it, from 40 cm:   python3 near.py OUT_DIR [cloth | lights | ...] [name ...]    WASHER=1: with the washer's own tiles
A file of the household says what it has in ALL = {name: fn(bag)}; each stands round (0, 0, 0) on the floor."""
import importlib
import math
import os
import subprocess
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.dirname(HERE), os.path.join(HERE, '..', '..', 'art'), os.path.join(HERE, '..', '..', 'art', 'place')]
import tiles  # noqa: E402
if os.environ.get('WASHER'):
    import washer_tiles
    sys.modules['tiles'] = washer_tiles
import hand  # noqa: E402
import light  # noqa: E402
if os.environ.get('WASHER'):
    light.MEAN = np.load(os.path.join(HERE, '..', 'washer_mean.npy'))
from hand import Bag, fine  # noqa: E402


def main(out, which, names):
    import room_washer as rw
    from sdfkit import Glb
    from thin import fairly, used
    m = importlib.import_module('household.' + which)
    names = names or list(m.ALL)
    os.makedirs(out, exist_ok=True)
    glb = Glb(2048)
    say = []
    for n in names:
        b = Bag(3)
        m.ALL[n](b)
        p, u, t, bl, s = b.all()
        lo, hi = p.reshape(-1, 3).min(0), p.reshape(-1, 3).max(0)
        many = len(p)
        q = Bag(4)                                                # a floor and a wall behind
        z = min(lo[2] - .002, -.0)
        q.quads([[(-1.5, -.001, 1.5), (1.5, -.001, 1.5), (1.5, -.001, z), (-1.5, -.001, z)], [(-1.5, 0, z), (1.5, 0, z), (1.5, 2, z), (-1.5, 2, z)]], [[(0, 0), (3, 0), (3, 1.5), (0, 1.5)]] * 2, 'plaster')
        a = q.all()
        p, u, t, bl, s = (np.concatenate([x, y]) for x, y in zip((p, u, t, bl, s), a))
        p, u, bl, t, s = fine(p, u, bl, t, s, .2)
        l = light.shine(p, u, t, bl, s, [light.Lamp((.75, 1.5, 1.1), 1.0, .08)], [light.Door((-1.1, 1.2, 1.4), (.5, 0, .4), (0, .6, 0), (.62, -.1, -.78), 4.)], 32, 2)
        v, uv, c, w, tri = rw.corners(p, u, bl, t, s, l)
        tri = fairly(v, uv * .5, np.concatenate([c, w[:, 1:]], 1) * [.40, .28, .30, .30, .40], tri, .02, fair=float(os.environ.get('FAIR', .0045)))
        tri, v, uv, c, w = used(tri, v, uv, c, w)
        glb.add(n, v, np.zeros_like(v) + [0, 1, 0], uv, tri, glb.material('room'), colours=c, uv2=w)
        mid, size = (lo + hi) / 2, max(hi - lo)
        say.append('%s:%s' % (n, ','.join('%.3f' % x for x in (*mid, size))))
        print('%-14s %5d made, %5d kept with its wall' % (n, many, len(tri)), flush=True)
    f = os.path.join(out, 'things.glb')
    glb.save(f)
    game = os.path.join(HERE, '..', '..', '..', 'game')
    r = subprocess.run(['xvfb-run', '-a', '-s', '-screen 0 1280x720x24', 'godot', '--rendering-driver', 'opengl3', '--audio-driver', 'Dummy', '--resolution', '1280x720', '--path', game, 'res://shops/tests/things_near.tscn', '--',
                        f, out, 'res://village/washer/tiles.png' if os.environ.get('WASHER') else 'res://shops/tiles.png', *say], capture_output=True, text=True, timeout=600)
    print('\n'.join(x for x in (r.stdout + r.stderr).splitlines() if 'rror' in x or 'at:' in x)[:3000])
    from PIL import Image
    w = 3
    pics = [Image.open(os.path.join(out, n + '.png')).resize((1920, 540)) for n in names]
    for k in range(0, len(pics), 4):
        s = Image.new('RGB', (1920, 540 * len(pics[k:k + 4])))
        for i, q in enumerate(pics[k:k + 4]):
            s.paste(q, (0, 540 * i))
        s.save(os.path.join(out, 'sheet_%d.png' % (k // 4)))


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else 'cloth', sys.argv[3:])
