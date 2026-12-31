"""Things of the household set, each one alone, from 40 cm, baked and drawn as in the game.   python gallery.py MODULE OUT_DIR [NAME ...]
MODULE: a file of household/ that has SHOW = [(name, 'stand' or 'hang', f(b, at)), ...]: `at` is a place on a table, or a nail in a wall that looks along +z.
Writes OUT_DIR/<module>_0.png, _1.png ...: twelve things on each. 25 s for twenty things."""
import importlib
import json
import os
import subprocess
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art'), os.path.join(HERE, '..', 'art', 'place')]
import light
import make
from gloss import bends
from hand import UP, Bag, fine, v3
from sdfkit import Glb

GAME = os.path.join(HERE, '..', '..', 'game')
STEP = 1.3


def main(module, out, only):
    m = importlib.import_module('household.' + module)
    show = [s for s in m.SHOW if not only or any(o in s[0] for o in only)]
    os.makedirs(out, exist_ok=True)
    b, cams, sizes = Bag(1), [], []
    lamps, doors = [], []
    for k, (name, kind, f) in enumerate(show):
        x = k * STEP
        for j in range(4):
            b.plank((x - STEP / 2 + STEP / 8 * (2 * j + 1), .5, -.015), (x - STEP / 2 + STEP / 8 * (2 * j + 1), 2.6, -.015), STEP / 4 - .004, .03, v3(0, 0, 1), 'wood', 1)
        q = Bag(k + 11)
        if kind == 'stand':
            b.plank((x - .5, .78, .36), (x + .5, .78, .36), .62, .04, UP, 'warm', 3, .006)
            f(q, v3(x, .80, .36))
        else:
            f(q, v3(x, 1.75, 0))
        p = np.concatenate([a.reshape(-1, 3) for a in q.p])
        sizes.append(sum(len(a) for a in q.p))
        lo, hi = p.min(0), p.max(0)
        mid, half = (lo + hi) / 2, np.linalg.norm(hi - lo) / 2
        d = max(.40, half * 1.55)                              # 40 cm, or as far as it takes to see all of it
        way = v3(.22, .55, .80) if kind == 'stand' else v3(.30, .10, .95)
        cams.append([*(mid + way / np.linalg.norm(way) * d), *mid, 70])
        b.take(q)
        lamps.append(light.Lamp((x - .45, mid[1] + .55, .85), .10))
        doors.append(light.Door((x + .60, 1.5, 1.5), (.4, 0, .2), (0, .5, 0), (-.4, 0, -.9), 1.9))
    p, u, t, bl, s = b.all()
    p, u, bl, t, s = fine(p, u, bl, t, s, .30)
    l = light.shine(p, u, t, bl, s, lamps, doors, 40, 1)
    l[t[:, 0] == make.HORN] = (.16, 0, 0)
    v, uv, c, w, tri = make.corners(p, u, bl, t, s, l)
    small = np.isin(t[:, 0], (make.WOOL, make.ROPE))
    v, uv, c, w, tri = make.thin(v, uv, c, w, tri, .013, small, np.isin(t[:, 0], make.FOOD))
    v, uv, c, w, tri, n = bends(v, uv, c, w, tri)
    mid = v[tri].mean(1)
    left = np.bincount(np.clip(np.round(mid[:, 0] / STEP).astype(int), 0, len(show) - 1)[(mid[:, 1] > .8) & (mid[:, 2] > .002)], minlength=len(show))
    g = Glb(2048)
    g.add('things', v, n, uv, tri, g.material('room'), colours=c, uv2=w)
    g.save(os.path.join(out, 'things.glb'))
    json.dump(cams, open(os.path.join(out, 'cams.json'), 'w'))
    for k, (name, _, _) in enumerate(show):
        print('%2d %-20s made %5d, in the room %5d' % (k, name, sizes[k], left[k]))
    r = subprocess.run(['xvfb-run', '-a', '-s', '-screen 0 1280x720x24', 'godot', '--rendering-driver', 'opengl3', '--audio-driver', 'Dummy', '--resolution', '1280x720', 'res://shops/tests/things.tscn', '--', os.path.abspath(out)], cwd=GAME, capture_output=True, text=True, timeout=110)
    print('\n'.join(x for x in (r.stdout + r.stderr).splitlines() if 'rror' in x)[:800])
    sheet(module, out, [s[0] for s in show])


def sheet(module, out, show):
    from PIL import Image, ImageDraw
    for page in range(0, len(show), 12):
        some = show[page:page + 12]
        rows = -(-len(some) // 4)
        im = Image.new('RGB', (4 * 640, rows * 480))
        for i, name in enumerate(some):
            a = Image.open(os.path.join(out, 'thing_%d.png' % (page + i))).convert('RGB').crop((160, 0, 1120, 720)).resize((640, 480), Image.LANCZOS)
            ImageDraw.Draw(a).text((8, 6), name, fill=(255, 255, 255))
            im.paste(a, (i % 4 * 640, i // 4 * 480))
        im.save(os.path.join(out, '%s_%d.png' % (module, page // 12)))


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2], sys.argv[3:])
