"""Everything of one maker side by side on boards, in the light and the look of a shop: python household/show.py crocks OUT_DIR
Takes the maker's SHOW: [(width, how high it hangs or None, f(bag, place)) ...]. One picture for each metre, from 60 cm away. Builds game/shops/stage.*, which is not kept (.gitignore)"""
import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SHOPS = os.path.join(HERE, '..')
sys.path[:0] = [SHOPS, os.path.join(SHOPS, '..', 'art'), os.path.join(SHOPS, '..', 'art', 'place')]
import importlib

import make
import rooms
from hand import UP
from light import Lamp
from room import HOUSES, Room, finished
from sdfkit import Glb

STEP = 1.0


def stage(show, rows):
    b = rooms.ALL['grocery'](False)
    marks = b.marks
    HOUSES['stage'] = dict(HOUSES['grocery'])
    s = Room('stage', 3)
    s.walls('plaster')
    s.quads([[(-5, 0, 4), (5, 0, 4), (5, 0, -4), (-5, 0, -4)]], [[(0, 0), (10, 0), (10, 8), (0, 8)]], 'warm')
    s.marks = dict(marks)
    s.lamps = [Lamp((x, 2.3, 1.2), .55) for x in (-3.4, 0, 3.4)]
    s.off, s.near = .042, True
    for k, row in enumerate(rows):
        y, z = (.30, .95, 1.75)[k % 3], -1. - .22 * (k % 3)
        s.plank((-4.7, y - .02, z), (4.7, y - .02, z), .50, .04, UP, 'wood', 6, .004)
        s.plank((-4.7, y + .74, z), (4.7, y + .74, z), .05, .05, UP, 'wood') if any(q[1] for q in row) else None
        x = -4.5
        for wide, hang, f in row:
            f(s, (x + wide / 2, y + (.70 if hang else 0), z))
            x += wide
    return s


if __name__ == '__main__':
    what, out = sys.argv[1], os.path.abspath(sys.argv[2])
    show = importlib.import_module('household.' + what).SHOW
    rows, x = [[]], 0
    for q in show:
        if x + q[0] > 9.:
            rows.append([])
            x = 0
        rows[-1].append(q)
        x += q[0]
    assert len(rows) <= 3, 'more than three boards'
    rooms.ALL['stage'] = lambda: stage(show, rows)
    g = Glb(2048)
    j = make.make('stage', '--quick' in sys.argv, g)
    g.save(os.path.join(make.OUT, 'stage.glb'))
    json.dump(j, open(os.path.join(make.OUT, 'stage.json'), 'w'))
    game = os.path.join(SHOPS, '..', '..', 'game')
    # numbers of tiles must arrive as they are, so it is taken in as the shops are
    q = open(os.path.join(make.OUT, 'grocery.glb.import')).read().replace('grocery', 'stage').splitlines()
    open(os.path.join(make.OUT, 'stage.glb.import'), 'w').write('\n'.join(x for x in q if not x.startswith(('uid=', 'path=', 'dest_files='))) + '\n')
    subprocess.run(['godot', '--headless', '--import'], cwd=game, capture_output=True, timeout=300)
    cams = []
    for k, row in enumerate(rows):
        y, z = (.30, .95, 1.75)[k], -1. - .22 * k
        x = -4.5 + STEP / 2
        while x - STEP / 2 < -4.5 + sum(q[0] for q in row):
            cams.append('stage:%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,62' % (x, y + .50, z + .78, x, y + (.13 if k < 2 else .28), z))
            x += STEP
    subprocess.run(['bash', 'shops/tests/look.sh', out, '11', 'real', *cams], cwd=game, env=os.environ | {'LONG': '300'})
