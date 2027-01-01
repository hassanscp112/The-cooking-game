"""The washing outside the washer's house: what hangs on the lines behind it and by its door, what lies in barrow and baskets, and the water wheel with its clay jars.
Cloth of household/cloth.py in the washer's own tiles; places come from tools/art/village/house_washer.py. In the house's own frame.
python washer_yard.py      [--kept]     -> game/village/washer/yard.glb. --kept: everything is where it was (asking takes 40 s)"""
import json
import math
import os
import subprocess
import sys

import numpy as np

os.environ['WASHER'] = '1'                                      # its own tiles, or everything comes out orange and black
import room_washer as rw
from hand import SOFT, TAU, UP, Bag, fine, place, step, unit, v3
from household import cloth as hh
from room_washer import N_

ART = os.path.join(rw.HERE, '..', 'art', 'village')
ASK = ('import json, house_washer as h; r = lambda q: [float(x) for x in q]; w = h.washing(); '
       'print(json.dumps(dict(lines=[[r(p) for p in l] for l in h.lines()], wheel=h.WHEEL, sign=r(h.SIGN), lies={k: (float(v) if np_(v) == 0 else [r(x) for x in v] if np_(v) == 2 else r(v)) for k, v in w.items()})))').replace('np_', '__import__("numpy").ndim')


def sag(a, b, t, s=.13):
    return a + (b - a) * t - UP * s * math.sin(math.pi * t)


def lines(items, all_):
    """whose washing it is one can tell from what hangs beside each other. Nothing hangs where one walks through (x 1.05 to 2.35)"""
    # (what, where along x, size, colour, more)
    rows = [
        [('hood', -4.75, 1.25, 'red', 'ochre'), ('hood', -4.05, 1.1, 'indigo', None), ('shirt', -3.30, 1.1, 'brown', 'red'), ('sheet', -2.05, 1.45, 'sage', 'ochre'),
         *[('hood', -.98 + .42 * k, .62 + .04 * k, q, None) for k, q in enumerate(('pumpkin', 'mauve', 'indigo', 'ochre'))],
         ('towel', 2.78, .55, 'undyed', 'red'), ('trousers', 3.45, 1.0, 'mauve', None), ('hood', 4.15, 1.3, 'ochre', 'brown'), ('towel', 4.80, .5, 'indigo', 'undyed')],
        [('sheet', -4.35, 1.6, 'indigo', 'undyed'), *[('mitten', -3.10 + .24 * k, 1.05, q, None) for k, q in enumerate(('red', 'red', 'sage', 'ochre', 'ochre'))],
         ('hood', -1.35, 2.3, 'sage', 'brown'), ('shirt', .20, 1.1, 'pumpkin', 'brown'), ('hood', 2.95, 1.1, 'red', None), ('sheet', 4.25, 1.4, 'ochre', 'red')],
        [('towel', -4.75, .6, 'red', 'undyed'), ('hood', -4.0, 1.3, 'indigo', 'ochre'), ('sock', -3.38, 1.1, 'sage', None), ('sock', -3.18, 1.1, 'sage', None), ('hood', -2.5, 1.15, 'red', None), ('sheet', -1.15, 1.5, 'mauve', 'indigo'), ('hood', .30, 1.25, 'brown', 'ochre'),
         ('hood', 2.85, 1.15, 'indigo', None), ('trousers', 3.6, 1.05, 'ochre', None), ('hood', 4.35, 1.05, 'mauve', 'red')]]
    n = 0
    for i, ((a, c, b), row) in enumerate(zip(all_, rows)):
        a, c, b = (np.array(q) for q in (a, c, b))
        f = unit((b - a) * [1, 0, 1])
        back = i % 2 == 0                                         # some look at the house, some away from it
        turn = math.atan2(-f[2], f[0]) + (math.pi if back else 0)
        for what, x, s, dye, more in row:
            n += 1
            u, v = (a, c) if x < c[0] else (c, b)
            t = (x - u[0]) / (v[0] - u[0])
            m = sag(u, v, t)
            slope = (sag(u, v, t + .02) - sag(u, v, t - .02))[1] / np.linalg.norm((v - u)[[0, 2]] * .04)
            q = Bag(400 + n)
            o = (0, 0, 0)
            if what == 'hood':
                hh.hood_on_line(q, o, dye, 0, s, n, trim=more)
            elif what == 'sheet':
                hh.sheet(q, o, s, 1.12 + .08 * (n % 3), dye, 0, n, bands=((.07, .13, more), (.16, .175, more)), cell=.07)
            elif what == 'towel':
                hh.towel(q, o, s, .80 + .08 * (n % 3), dye, 0, n, bands=((.05, .075, more), (.09, .10, more)))
            elif what == 'shirt':
                hh.shirt(q, o, dye, 0, n, s, pegs=True, wall=False, trim=more)
            elif what == 'trousers':
                hh.trousers(q, o, dye, 0, n, s)
            elif what == 'sock':
                hh.sock(q, o, dye, 0, n, s)
            else:
                hh.mitten(q, o, dye, 0, n, s, left=bool(n % 2))
            w = np.eye(4)
            w[1, 0] = slope * (-1 if back else 1)                 # the line runs downhill, and what hangs on it with it
            g = Bag(1)
            g.take(q, place(m, turn) @ w)
            items.append((g, unit(np.cross(f, UP)), float(m[1])))


def by_the_door(items, sign, wall):
    m = v3(*sign)
    q = Bag(500)
    turn = math.atan2(.91, .42)
    hh.hood_on_line(q, m - UP * .06, 'sage', turn, 1.5, 7, trim='ochre', pegs=False)
    for k, (e, far) in enumerate(((-.24, -1), (.06, 1))):         # two cords from the iron arm to its hem
        w = m - UP * .06 + v3(.42, 0, -.91) * far * .29
        q.tube(q.bend([m + v3(0, .06, e), (m + v3(0, .06, e) + w) / 2 - UP * .01, w], 4), .009, 6, 'rope')
    items.append((q, v3(1, 0, 0), float(m[1])))
    for k, (x, dye, s) in enumerate(((.70, 'pumpkin', .92), (1.06, 'indigo', 1.2))):
        q = Bag(510 + k)
        hh.hood(q, (x, 1.93, wall + .055), dye, 0, s, 3 + k, trim=(None, 'ochre')[k])
        items.append((q, v3(0, 0, 1), 1.93))


def lies(items, o):
    """tied up, thrown in or fallen down on the way"""
    b = Bag(700)
    m = place(o['barrow'][:3], o['barrow'][3])
    q = Bag(701)
    y = .476
    for k, (x, z, yy, r, t, knot) in enumerate(((-.17, -.24, y, .185, 'brown', 'ochre'), (.17, -.20, y, .175, 'indigo', None), (-.10, .20, y, .20, 'ochre', 'brown'), (.02, -.02, y + .235, .175, 'red', None))):
        hh.bundle(q, (x, yy, z), r, t, k * 1.3 + .4, k, knot)
    hh.over_edge(q, (.375, .735, .22), .40, .52, 'sage', math.pi / 2, 4, lies=.40, deep=.36, bands=((.05, .075, 'ochre'),))
    b.take(q, m)
    e = v3(*o['front'])                                           # what is still to do, beside the trough
    hh.heap(b, e + UP * .13, .27, 'ochre', 21, high=.20), hh.heap(b, e + v3(.05, .24, -.03), .21, 'mauve', 22, high=.12), hh.heap(b, e + v3(-.07, .27, .07), .17, 'sage', 23, high=.10)
    e = v3(*o['stone'])                                           # wet and beaten, on the sloping stone
    hh.heap(b, e + v3(.05, 0, -.14), .20, 'red', 24, high=.12), hh.heap(b, e + v3(-.05, .0, .20), .17, 'indigo', 25, high=.10)
    e = v3(*o['bench'])
    hh.heap(b, e + UP * .06, .19, 'brown', 26, high=.14), hh.heap(b, e + v3(.02, .13, .02), .15, 'red', 27, high=.09)
    e = v3(*o['lines'])
    hh.heap(b, e + UP * .12, .28, 'indigo', 28, high=.19), hh.heap(b, e + v3(.05, .22, .04), .21, 'red', 29, high=.12)
    for k, ((x, y, z), t) in enumerate(zip(o['fell'], ('red', 'ochre', 'mauve'))):
        if k == 0:
            hh.hood_lying(b, (x, y + .004, z), t, 2.1, .85, 2, side=True, trim='ochre')
        elif k == 1:
            hh.mitten(b, (x, y + .012, z), t, .8, 3, 1.1, pegged=False)
        else:
            hh.sock(b, (x, y + .012, z), t, 2.4, 4, 1.1, pegged=False)
    items.append((b, None, 0.))


def wheel(w):
    """a noria: the water pushes the boards, the jars bring up what the washer needs"""
    q = Bag(600)
    ax = v3(1, 0, 0)
    n = 9
    R, half = w['r'], w['wide'] / 2
    d = lambda a: v3(0, math.cos(a), math.sin(a))
    q.tube([(-.62, 0, 0), (.66, 0, 0)], .065, 8, 'dark', wob=.06)
    q.lathe([(.001, -half - .01), (.17, -half), (.18, half), (.001, half + .01)], 9, (0, 0, 0), 'dark', .02, 0, smooth=False, axis=ax)
    for s in (-1, 1):
        q.lathe([(R - .24, -.022), (R - .15, -.024), (R - .15, .024), (R - .24, .022), (R - .24, -.022)], 18, (s * (half - .03), 0, 0), 'warm', .006, 0, smooth=False, axis=ax)
        for k in range(n):
            a = TAU * (k + .25 * s) / n
            q.plank(d(a) * .14 + ax * s * (half - .055), d(a) * (R - .17) + ax * s * (half - .055), .075, .036, ax, 'grey', 1, 0, wob=.1)
    for k in range(n):
        a = TAU * k / n
        q.plank(d(a) * (R - .16) - ax * half, d(a) * (R - .16) + ax * half, .30, .024, np.cross(ax, d(a)), 'grey', 1, 0, wob=.1)
        # a jar, tied on with rope, its mouth the way it goes: it dips in below and empties itself above
        a += TAU / n * .5
        go = v3(0, -math.sin(a), math.cos(a))
        m = d(a) * (R - .15) + ax * .055
        q.lathe([(.001, -.13), (.055, -.125), (.085, -.05), (.082, .03), (.048, .085), (.062, .115), (.048, .115), (.036, .08), (.001, .06)], 7, m, 'clay', .03, .5, axis=unit(go + d(a) * .25))
        q.ring([m + (d(a) * math.cos(t) + ax * math.sin(t)) * .092 for t in np.linspace(0, TAU, 7)[:-1]], .011, 3, 'rope')
    q.soil(lambda p, f, t: (.55 * step(-.1, .8, SOFT(p, .3)) * step(.7, 1.3, np.hypot(p[:, 1], p[:, 2])), None), 'moss')
    return q


FAR = 7600                                                       # triangles, for a weak phone and for everybody from 13 m on


def main():
    from sdfkit import Glb
    kept = os.path.join(rw.OUT, 'yard.json')
    o = json.load(open(kept)) if '--kept' in sys.argv else json.loads(subprocess.run([sys.executable, '-c', ASK], cwd=ART, capture_output=True, text=True, check=True).stdout.strip().splitlines()[-1])
    items = []
    lines(items, o['lines']), by_the_door(items, o['sign'], o['lies']['wall']), lies(items, o['lies'])
    glb = Glb(2048)
    many = sum(q.size() for q, _, _ in items)
    for name in ('Yard_Near', 'Yard'):
        acc, off = [], 0
        for q, out, top in items:
            acc.append(made(q, out, top, None if name != 'Yard' else max(60, int(FAR * q.size() / many))) + (off,))
            off += len(acc[-1][0])
        put(glb, name, acc)
    put(glb, 'Wheel', [made(wheel(o['wheel']), None, 0.) + (0,)])
    glb.save(os.path.join(rw.OUT, 'yard.glb'))
    json.dump(o, open(kept, 'w'), separators=(',', ':'))


def made(q, out, top, goal=None):
    import make
    from thin import fairly, used
    p, u, t, bl, s = q.all()
    p, u, bl, t, s = fine(p, u, bl, t, s, 9.)
    v, uv, c, w, tri = rw.corners(p, u, bl, t, s, np.zeros(p.shape[:2] + (3,)))
    if goal:
        tri, _ = make.rougher(v, uv * .7, c, w, tri, goal)
    else:
        tri = np.asarray(fairly(v, uv * .5, np.concatenate([c, w[:, 1:]], 1) * .3, tri, .020, .045, .010)).reshape(-1, 3)
    tri, v, uv, c, w = used(tri, v, uv, c, w)
    c = np.array(c, float)
    c[:, :2] = folded_up(round_(v, tri)) * .5 + .5             # its real normal, because NORMAL says how it swings
    if out is None:
        n = np.zeros_like(v) + UP
    else:
        a = np.clip((top - v[:, 1]) / 2.5, 0, 1) * .9 * math.pi
        n = np.stack([np.sin(a) * out[0], np.cos(a), np.sin(a) * out[2]], 1)
    return v, n, uv, c, w, tri


def round_(v, tri):
    """a normal for each corner, over the seams of its picture too"""
    f = np.cross(v[tri[:, 1]] - v[tri[:, 0]], v[tri[:, 2]] - v[tri[:, 0]])
    _, one = np.unique(np.round(v * 1000).astype(np.int64), axis=0, return_inverse=True)
    n = np.zeros((one.max() + 1, 3))
    for k in range(3):
        np.add.at(n, one.reshape(-1)[tri[:, k]], f)
    n = n[one.reshape(-1)]
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)


def folded_up(n):
    """a direction in two numbers (octahedron)"""
    n = np.where(np.abs(n).sum(1, keepdims=True) < 1e-6, [[0., 1., 0.]], n)
    n = n / np.abs(n).sum(1, keepdims=True)
    return np.where(n[:, 1:2] >= 0, n[:, [0, 2]], (1 - np.abs(n[:, [2, 0]])) * np.where(n[:, [0, 2]] >= 0, 1, -1))


def put(glb, name, acc):
    v, n, uv, c, w, tri = (np.concatenate([a[i] + (a[6] if i == 5 else 0) for a in acc]) for i in range(6))
    glb.add(name, v, n, uv, tri, glb.material(name.lower()), colours=c, uv2=w)
    print('%-8s %6d triangles %6d corners' % (name, len(tri), len(v)))


if __name__ == '__main__':
    main()
