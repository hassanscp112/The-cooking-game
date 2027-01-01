"""Only this house and its gardens from outside, for a quick look (15 s instead of the whole village's 110): writes game/village/two/tests/tmp/out.glb, which tests/look.tscn shows with OUT=1.
    python3 see_two.py [far]      far: the plain version for a distance
    python3 see_two.py serve &    holds the ground of the land in memory (40 s to load), then `echo > /tmp/two.ask; cat /tmp/two.told` builds in 3 s with house_two.py as it is now"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
V = os.path.join(HERE, '..', 'art', 'village')
sys.path.insert(0, V)
TMP = os.path.join(HERE, '..', '..', 'game', 'village', 'two', 'tests', 'tmp')
sys.argv = ['build.py', '/tmp/two_out'] + sys.argv[1:]
os.environ['QUICK'] = '1'
code = open(os.path.join(V, 'build.py')).read()
exec(compile(code[:code.index("for i, s in enumerate(things.cobbles())")], 'build.py', 'exec'))


def _again():
    """house_two.json may have changed since the ground was loaded"""
    at.HOUSES['two'].update(json.load(open(os.path.join(V, 'house_two.json'))))      # noqa: F821


if 'serve' in sys.argv:
    for f in ('/tmp/two.ask', '/tmp/two.told'):
        if not os.path.exists(f):
            os.mkfifo(f)
    print('ready', flush=True)
    while True:
        words = open('/tmp/two.ask').read().split()
        if 'stop' in words:
            sys.exit()
        kid = os.fork()
        if not kid:
            out = os.open('/tmp/two.told', os.O_WRONLY)
            os.dup2(out, 1), os.dup2(out, 2)
            sys.argv = sys.argv[:2] + words
            _again()
            break
        os.waitpid(kid, 0)
t0 = time.time()                                               # noqa: F821
import house_two                                               # noqa: E402
h = at.HOUSES['two']                                           # noqa: F821
m = mat4(h['at'][0], h['high'], h['at'][1], np.radians(h['turn']))      # noqa: F821
far = 'far' in sys.argv
PLAIN[0] = far                                                 # noqa: F821
house = house_two.outside(h)
count = lambda p: sum(s.count() for k, s in p.of.items() if k[0] not in '@~')
print('house %d triangles, its plants %d' % (count(house), sum(s.count() for k, s in house.of.items() if k[0] in '@~')))
put('House_two', house, m)                                     # noqa: F821
for i, o in enumerate(h['openings']):
    q = Pile()                                                 # noqa: F821
    side = o['hinge']
    wide = o['to'] - o['from'] - .02
    house_two.leaf(q, o, wide, o['high'] - .03, side)
    x = o['from'] + .01 if side == 1 else o['to'] - .01
    a = np.radians(OPEN if (OPEN := float(os.environ.get('DOOR', 0))) else 0) * side      # noqa: F821
    put('Leaf_%d' % i, q, m @ mat4(x, 0, h['inside'][1] / 2 + h['wall'] * .62, a))      # noqa: F821
p = Pile()                                                     # noqa: F821
house_two.yard(p)
print('gardens %d triangles, their plants %d' % (count(p), sum(s.count() for k, s in p.of.items() if k[0] in '@~')))
put('Things', p)                                               # noqa: F821
G = Pile()                                                     # noqa: F821
x, z = np.meshgrid(np.arange(-16, 16.1, .5), np.arange(-14, 18.1, .5))      # noqa: F821
q = at.outof(h['at'], h['turn'], np.stack([x.ravel(), z.ravel()], 1))      # noqa: F821
P = np.stack([q[:, 0], at.height(q), q[:, 1]], 1).reshape(*x.shape, 3)      # noqa: F821
from shapes import sheet                                       # noqa: E402
sheet(G['grass'], P, np.array([0, 1., 0]))                     # noqa: F821
put('Ground', G)                                               # noqa: F821
over = sky.Sky(np.concatenate([q for name, pile, m_ in parts for q in world(pile, m_)]))      # noqa: F821
for name, pile, m_ in parts:                                   # noqa: F821
    store(g, name, mat, *worn(name, pile, m_))                 # noqa: F821
grown = [('Plants', leafage), ('Tufts', [(k, v, u, c) for k, v, u, c in blades])]      # noqa: F821
for name, all_ in grown:
    if all_:
        v, u, c = (np.concatenate([np.concatenate(q[i]) for q in all_]) for i in (1, 2, 3))
        c[:, 3] = 0
        w = np.zeros((len(v), 2)) if name == 'Plants' else np.concatenate([np.tile(np.array(wearing(q[0]), float), (sum(map(len, q[1])), 1)) for q in all_])      # noqa: F821
        store(g, name, mat, v, u, c, w)                        # noqa: F821
g.save(os.path.join(TMP, 'out.glb'))                           # noqa: F821
json.dump(dict(at=[h['at'][0], h['high'], h['at'][1]], turn=h['turn']), open(os.path.join(TMP, 'out.json'), 'w'))
print('%.1f s' % (time.time() - t0))                           # noqa: F821
