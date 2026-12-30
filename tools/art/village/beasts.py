"""What lives between the houses: a sheep, a duck, and where butterflies and glow-worms are at home.   python beasts.py [OUT_FOLDER]   (20 s)
The game bends and moves them: game/village/life/. A corner says in UV2: x its part * 100 + its light * 100, y how much of the movement it shares * 100.
Nobody has a face: a sheep's head is bare and black with nothing in it, a duck has its head under its feathers or under water."""
import json
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'place'), os.path.join(HERE, '..')]
OUT = os.path.join(HERE, '..', '..', '..', 'game', 'village', 'life')
import plan as at  # noqa: E402
from hay_life import Skin, up3  # noqa: E402

BODY, HEAD, FL, FR, BL, BR, TAIL, BELL = range(8)
circle = lambda n, a=0.: a + np.linspace(0, 2 * np.pi, n + 1)[:-1]


def sheep():
    """looks along +z, stands on zero, its back 0.80 m high. The fleece hangs in locks: no smooth egg"""
    s, g = Skin(), np.random.default_rng(12)
    rows = [(.455, .600, .05, .06), (.43, .585, .165, .175), (.33, .560, .235, .235), (.17, .545, .262, .250), (-.02, .540, .272, .255), (-.21, .545, .270, .258), (-.38, .555, .235, .235), (-.49, .570, .160, .170), (-.525, .585, .05, .06)]
    a = circle(13)
    R = np.array([[[np.cos(t) * rx * k, y + np.sin(t) * ry * k * (1. if np.sin(t) > 0 else 1.10), z + .02 * g.normal()] for t, k in zip(a + .12 * (i % 2), 1 + .075 * g.normal(size=13) * (rx > .1))] for i, (z, y, rx, ry) in enumerate(rows)])
    light = .50 + .50 * np.clip((R[..., 1] - .30) / .34, 0, 1)
    s.rings(R, BODY, 0., light * (1 + .10 * g.normal(size=light.shape)).clip(.8, 1.1))
    # the neck is wool to the ears
    c = np.array([[0, .600, .30], [0, .680, .43], [0, .765, .520], [0, .820, .555]])
    b = circle(9)
    R = np.array([[c[i] + r * k * up3(np.cos(t), .72 * np.sin(t), -.70 * np.sin(t)) for t, k in zip(b, 1 + .07 * g.normal(size=9))] for i, r in enumerate((.185, .150, .118, .080))])
    s.rings(R, BODY + 8, [0., .45, .9, 1.], [.70, .85, .95, 1.])      # part 8: wool that goes with the head
    # the head: short black hair, a long bow from the brow to the nose
    rows = [(.835, .505, .060, .050), (.830, .580, .078, .072), (.795, .660, .070, .074), (.742, .735, .054, .060), (.700, .790, .045, .046), (.684, .812, .018, .020)]
    b = circle(8, np.pi / 8)
    f = np.array([0, -.58, .81])                                       # along the head
    up = np.array([0, .81, .58])
    R = np.array([[up3(np.cos(t) * rx, y, z) + up * np.sin(t) * ry for t in b] for y, z, rx, ry in rows])
    s.rings(R, HEAD, 1., [.8, .95, 1., .95, .85, .7])
    # a tuft between the ears
    R = np.array([[up3(0, y, z) + r * k * up3(np.cos(t), .25 * np.sin(t), np.sin(t)) for t, k in zip(circle(7), 1 + .12 * g.normal(size=7))] for y, z, r in ((.872, .555, .078), (.918, .560, .066), (.940, .558, .012))])
    s.rings(R, BODY + 8, 1., [.8, 1., 1.], mid=np.array([[0, .84, .555]] * 3))
    for k in (-1, 1):                                                 # ears: they hang out and down, never straight
        q = [up3(k * .062, .855, .545), up3(k * .115, .858, .560), up3(k * .175, .800, .570), up3(k * .165, .768, .562), up3(k * .100, .800, .548)]
        n = up3(k * .3, .5, .8)
        for sg in (1, -1):
            for t in ([0, 1, 4], [1, 2, 4], [2, 3, 4]):
                s.tri(np.array(q)[t] + n * .004 * sg, [[.0, .0], [.02, .03], [.03, .0]], HEAD, 1., .95 if sg > 0 else .7, n * sg)
    # legs: thin, black, a knee, a hoof
    for x, z, part in ((-.115, .27, FL), (.115, .27, FR), (-.120, -.34, BL), (.120, -.34, BR)):
        back = part in (BL, BR)
        rows = [(.400, .058, -.01 if back else 0.), (.255, .034, -.035 if back else .005), (.195, .034, -.030 if back else .008), (.060, .023, .000), (.045, .031, .006), (.0, .035, .010)]
        R = np.array([[up3(x + np.cos(t) * r, y, z + dz + np.sin(t) * r * 1.1) for t in circle(6)] for y, r, dz in rows])
        s.rings(R, part, 1., [.55, .70, .78, .80, .70, .60])
    R = np.array([[up3(np.cos(t) * r, y, z + np.sin(t) * r * .7) for t in circle(6)] for y, r, z in ((.66, .02, -.485), (.60, .062, -.525), (.45, .055, -.555), (.375, .015, -.550))])
    s.rings(R, TAIL, [0, .3, .8, 1.], [1., .95, .8, .6])
    # a bell of beaten copper on a strap. Only one of them wears it
    R = np.array([[up3(np.cos(t) * r, y, .520 + np.sin(t) * r * .8) for t in circle(7)] for y, r in ((.640, .012), (.628, .030), (.575, .042), (.545, .054), (.560, .040))])
    s.rings(R, BELL, .75, [1., 1., .95, .85, .4])
    return s


def duck():
    """floats: zero is the water. Its bill is under the feathers of its back, or under water when it stands on its head"""
    s = Skin()
    rows = [(.165, .055, .008, .008), (.145, .045, .048, .055), (.08, .030, .082, .080), (-.01, .028, .094, .084), (-.10, .036, .080, .072), (-.175, .060, .048, .042), (-.235, .095, .022, .014), (-.262, .112, .004, .004)]
    R = np.array([[[np.cos(t) * rx, y + np.sin(t) * ry, z] for t in circle(9, .17)] for z, y, rx, ry in rows])
    s.rings(R, 0, 0., .62 + .38 * np.clip((R[..., 1] + .01) / .08, 0, 1))
    # the neck bends back over the shoulders, the head lies in the down
    c = np.array([[0, .085, .100], [0, .140, .110], [0, .172, .070], [0, .160, .020], [0, .128, -.015]])
    v = np.gradient(c, axis=0)
    v /= np.linalg.norm(v, axis=1)[:, None]
    R = np.array([[c[i] + r * (np.cos(t) * up3(1, 0, 0) + np.sin(t) * np.cross(v[i], [1, 0, 0])) for t in circle(7)] for i, r in enumerate((.046, .038, .042, .046, .020))])
    s.rings(R, 1, 1., [.75, .95, 1., .95, .6])
    for k in (-1, 1):                                                 # folded wings, their tips over the tail; two feet for whoever sees it from below
        P = np.array([[k * .052, .105, .060], [k * .098, .060, .045], [k * .104, .055, -.050], [k * .070, .078, -.150], [k * .018, .118, -.205], [k * .040, .118, -.060]])
        for t in ([0, 1, 5], [1, 2, 5], [2, 3, 5], [3, 4, 5]):
            s.tri(P[t], np.stack([P[t][:, 2], P[t][:, 1]], 1), 2, 0., [.9, .85, 1.], up3(k, 1., 0))
        f = np.array([[k * .035, -.030, -.080], [k * .060, -.060, -.175], [k * .040, -.055, -.190], [k * .018, -.060, -.170]])
        for sg in (1, -1):
            for t in ([0, 1, 2], [0, 2, 3]):
                s.tri(f[t] + up3(0, .002 * sg, 0), np.zeros((3, 2)), 3, k * .5 + .5, .9, up3(0, sg, 0))
    return s


def homes():
    """where butterflies fly (over beds, lavender and flowers) and glow-worms sit (at hedges, walls and the brook): x, height, z"""
    g = np.random.default_rng(8)
    y = lambda q: at.height(q, feet=False)
    beds = np.array([[x + g.normal(0, long / 3), z + g.normal(0, .5)] for x, z, long, t in at.L['beds'] for _ in range(2)])
    lav = np.array(at.HOUSES['bees']['at'])[None] + g.normal(0, 5.5, (12, 2))
    two = at.outof(at.HOUSES['two']['at'], at.HOUSES['two']['turn'], np.stack([g.uniform(-7, 7, 8), g.uniform(5.5, 8.5, 8)], 1))
    q = np.concatenate([beds, lav, two, np.stack([g.uniform(80, 150, 14), g.uniform(8, 80, 14)], 1)])
    q = q[(at.water(q) > .5)]
    fly = np.stack([q[:, 0], y(q), q[:, 1]], 1)
    lines = [np.array(l, float) for l in at.L['hedges'] if np.ndim(l) == 2] + [np.array(l[1:], float) for l in at.L['walls']]
    q = []
    for l in lines:
        for a, b in zip(l, l[1:]):
            n = max(int(np.hypot(*(b - a)) / 2.4), 1)
            side = np.array([-(b - a)[1], (b - a)[0]]) / np.hypot(*(b - a))
            q += [a + (b - a) * g.random() + side * g.choice([-1, 1]) * g.uniform(.6, 1.0) for _ in range(n)]
    s = g.uniform(at.brook.s[0] + 20, at.brook.s[-1] - 5, 46)
    q = np.concatenate([np.array(q), at.brook.point(s, g.choice([-1, 1], 46) * (at.brook_half(s) + g.uniform(.4, 1.6, 46)))])
    q = q[at.water(q) > .15]
    return fly, np.stack([q[:, 0], y(q) + g.uniform(.05, .35, len(q)), q[:, 1]], 1)


if __name__ == '__main__':
    from kit import Glb, store
    out = sys.argv[1] if len(sys.argv) > 1 else OUT
    os.makedirs(out, exist_ok=True)
    m, mat = Glb(), None
    mat = m.material('Life')
    for name, s in dict(Sheep=sheep(), Duck=duck()).items():
        v, u, c = np.concatenate(s.v), np.concatenate(s.u), np.concatenate(s.c)
        w = np.stack([np.round(c[:, 1] * 8 - .5) * 100 + np.round(np.clip(c[:, 0], 0, .99) * 100), np.round(c[:, 2] * 100)], 1)
        store(m, name, mat, v, u, np.ones_like(c), w)
        print(name, len(v) // 3)
    m.save(os.path.join(out, 'life.glb'))
    fly, glow = homes()
    json.dump(dict(fly=np.round(fly, 2).tolist(), glow=np.round(glow, 2).tolist()), open(os.path.join(out, 'homes.json'), 'w'))
    print(len(fly), 'butterflies', len(glow), 'glow-worms')
