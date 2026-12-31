"""Pictures of household things alone, in lamp light and day, from as close as a player gets. For every maker: a dict SHOW = {name: function(bag)} at the end of your file, the thing
near (0, 0, 0) on the floor, no wider than 2 m.
    python3 tools/shops/household/see.py furniture [chair table ...] [--out DIR] [--raw] [--small]
Each gets three pictures: as a whole, from 40 to 50 cm, and from behind. --raw: without leaving out corners. --small: in the game's own picture (360 lines, ink) instead of sharp.
Makes DIR/NAME.png (all three side by side) and says how many triangles are left. Names may be cut or dyed as in inside_sleeper.py."""
import importlib
import os
import subprocess
import sys
import tempfile

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, '..')]
args = [a for a in sys.argv[1:] if not a.startswith('--')]
flags = [a for a in sys.argv[1:] if a.startswith('--')]
sys.argv = sys.argv[:1]
import inside_sleeper  # noqa: F401,E402  it teaches the tools to dye
import light  # noqa: E402
import make_sleeper as M  # noqa: E402
from hand import Bag, fine  # noqa: E402
from sdfkit import Glb  # noqa: E402

GAME = os.path.join(HERE, '..', '..', '..', 'game')


def bake(name, fn, out, raw):
    b = Bag(7)
    fn(b)
    n = b.size()
    P = np.concatenate(b.p)
    lo, hi = P.reshape(-1, 3).min(0), P.reshape(-1, 3).max(0)
    back = min(lo[2] - .02, -.6)
    for z in np.arange(back, 2.4, .19):
        b.plank((-1.8, -.02, z), (1.8, -.02, z), .186, .04, tile='grey', seg=3)
    b.grid([[(-1.8, 0, back), (1.8, 0, back)], [(-1.8, 2.2, back), (1.8, 2.2, back)]], [[(0, 0), (3.6, 0)], [(0, 2.2), (3.6, 2.2)]], 'plaster')
    p, u, t, bl, s = b.all()
    p, u, bl, t, s = fine(p, u, bl, t, s, .42)
    day = light.Door((-2.6, 1.6, .6), (0, 0, .5), (0, .5, 0), (1, 0, 0), 2.6)
    L = light.shine(p, u, t, bl, s, [light.Lamp((-1.1, 1.5, .5), .42)], [day], 64, 2)
    v, uv, c, w, tri = M.corners(p, u, bl, t, s, L)
    if not raw:
        v, uv, c, w, tri = M.thin(v, uv, c, w, tri, .008, np.zeros(len(p), bool))
    g = Glb(2048)
    g.add('Room', v, np.zeros_like(v) + [0, 1, 0], uv, tri, g.material('room'), colours=c, uv2=w)
    g.save(os.path.join(out, name + '.glb'))
    print('%-10s %6d made, %6d left' % (name, n, len(tri)))
    return lo, hi


def main():
    out = flags_value('--out') or os.path.join(tempfile.gettempdir(), 'household')
    os.makedirs(out, exist_ok=True)
    mod = importlib.import_module('household.' + args[0])
    names = args[1:] or list(mod.SHOW)
    names = [n for n in names if n in mod.SHOW]
    shots = []
    for n in names:
        lo, hi = bake(n, mod.SHOW[n], out, '--raw' in flags)
        m, s = (lo + hi) / 2, np.linalg.norm(hi - lo)
        d = np.array([.45, .42, 1.]) / np.linalg.norm([.45, .42, 1.])
        far = m + d * max(s * 1.05, .7)
        near = np.array([m[0] - .12 * s, min(hi[1] + .30, 1.6), hi[2] * .55 + .34])
        aim = np.array([m[0] - .02 * s, hi[1] - .12 * min(hi[1] - lo[1], 1.) - .02, m[2] + .1 * (hi[2] - lo[2])])
        rear = np.array([m[0] + .45 * s, max(lo[1] + .12, .12), m[2] + .75 * s])
        for k, (e, a) in enumerate(((far, m), (near, aim), (rear, m))):
            shots.append('%s/%s.glb %s %s 60 %s/%s_%d.png' % (out, n, ' '.join('%.3f' % x for x in e), ' '.join('%.3f' % x for x in a), out, n, k))
    lst = os.path.join(out, 'shots.txt')
    open(lst, 'w').write('\n'.join(shots))
    r = subprocess.run(['xvfb-run', '-a', '-s', '-screen 0 1280x720x24', 'godot', '--path', GAME, '--resolution', '1280x720', 'res://tests/thing_look.tscn', '--', lst, 'small' if '--small' in flags else 'sharp'], capture_output=True, text=True)
    bad = [l for l in (r.stdout + r.stderr).splitlines() if 'SCRIPT ERROR' in l or 'SHADER ERROR' in l]
    print('\n'.join(bad[:5]))
    from PIL import Image
    for n in names:
        im = [Image.open('%s/%s_%d.png' % (out, n, k)).convert('RGB') for k in range(3)]
        o = Image.new('RGB', (sum(i.width for i in im[:1]) + im[1].width, im[0].height * 1))
        w = Image.new('RGB', (1920, 720))
        w.paste(im[1], (0, 0))
        w.paste(im[0].resize((640, 360), Image.LANCZOS), (1280, 0)), w.paste(im[2].resize((640, 360), Image.LANCZOS), (1280, 360))
        w.save('%s/%s.png' % (out, n))


def flags_value(k):
    for i, a in enumerate(flags):
        if a.startswith(k + '='):
            return a.split('=', 1)[1]


main()
