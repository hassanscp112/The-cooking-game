"""What is in the built lands, measured the same way for all of them: python catalogue.py [LAND ...]
It puts its lines into game/lands/CATALOGUE.md, between <!-- measured LAND --> and <!-- end -->, and says which land has no entry there yet.
Heights are the ground's, over y = 0. An edge is the rim of the fine land, 256 m from the middle: north is -z, south +z, west -x, east +x."""
import json
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
WHERE = os.path.join(HERE, '../../../game/assets/lands')
PAGE = os.path.join(HERE, '../../../game/lands/CATALOGUE.md')


def glb(path):
    """name: how many triangles"""
    b = open(path, 'rb').read()
    j = json.loads(b[20:20 + int.from_bytes(b[12:16], 'little')])
    return {m['name']: sum(j['accessors'][p['indices']]['count'] // 3 for p in m['primitives']) for m in j['meshes']}


def land(name):
    f = lambda x: os.path.join(WHERE, name, x)
    told = json.load(open(f('places.json')))
    h = np.fromfile(f('heights.bin'), np.float32)
    n = int(h.size ** .5)
    h = h.reshape(n, n)
    size = sum(os.path.getsize(f(x)) for x in os.listdir(f('')) if not x.endswith('.import') and x != '.gitignore')
    said = []
    print = lambda x: said.append(x)
    print('- Built, on the disk: %.0f MB' % (size / 1e6))
    print('- The fine land is %.0f to %.0f m high.' % (h.min(), h.max()))
    line = np.array(told.get('line', []))
    edges = []
    for way, e in (('north', h[0]), ('south', h[-1]), ('west', h[:, 0]), ('east', h[:, -1])):
        edges.append('%s %.0f to %.0f (%.0f, %.0f)' % (way, *np.percentile(e, (25, 75)), e.min(), e.max()))
    print('- Edges, how high the middle half of each is (and its lowest and highest place), in metres: ' + '; '.join(edges) + '.')
    if len(line):
        inside = line[np.abs(line[:, [0, 2]]).max(1) < 256]
        far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(inside[:, [0, 2]], axis=0), axis=1))]
        high = np.interp(np.arange(0, far[-1], 1.), far, inside[:, 1])
        slope = np.abs(high[10:] - high[:-10]) / 10
        a, b = inside[0], inside[-1]
        print('- The way: %.0f m from (%.0f, %.0f), %.1f m high, to (%.0f, %.0f), %.1f m high; steepest 10 m of it %.0f in 100, and %.0f %% of it climbs more than the cart may (8 in 100).' % (
            far[-1], a[0], a[2], a[1], b[0], b[2], b[1], 100 * slope.max(), 100 * (slope > .08).mean()))
    told['spots'] and print('- Places (x, z): ' + ', '.join('%s (%.0f, %.0f)' % (k, v[0], v[2]) for k, v in told['spots'].items()) + '.')
    kinds = glb(f('kinds.glb')) if os.path.exists(f('kinds.glb')) else {}
    print('- Crowds (how many, triangles from near to far): ' + ', '.join('%s %d x %s' % (c['name'], sum(x[5] for x in c['cells']), '/'.join('+'.join('picture' if k == 'sprite' else str(kinds.get(k, '?')) for k in l) or '-' for l in c['lods'])) for c in told['crowds']) + '.')
    return '\n'.join(said)


page = open(PAGE).read()
for k in sys.argv[1:] or sorted(x for x in os.listdir(WHERE) if os.path.exists(os.path.join(WHERE, x, 'places.json'))):
    a, b = page.find('<!-- measured %s -->' % k), page.find('<!-- end -->', page.find('<!-- measured %s -->' % k))
    if a < 0:
        print('no entry for', k)
        continue
    page = page[:a] + '<!-- measured %s -->\n' % k + land(k) + '\n' + page[b:]
open(PAGE, 'w').write(page)
