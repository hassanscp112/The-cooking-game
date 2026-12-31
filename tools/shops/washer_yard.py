"""What moves outside the washer's house: the hoods and sheets on the lines behind it, the hood that is its sign, and the water wheel with its clay jars.
Kit and paint of room_washer.py; the lines stand where tools/art/village/house_washer.py puts them. In the house's own frame.
python washer_yard.py      [--kept]     -> game/village/washer/yard.glb. --kept: the lines are where they were (asking takes 40 s)"""
import json
import math
import os
import subprocess
import sys

import numpy as np

import room_washer as rw
from hand import SOFT, TAU, UP, Bag, fine, step, unit, v3
from room_washer import N_, cloth, hood, mitten, pegs

ART = os.path.join(rw.HERE, '..', 'art', 'village')
ASK = 'import json, house_washer as h; r = lambda q: [float(x) for x in q]; print(json.dumps(dict(lines=[[r(p) for p in l] for l in h.lines()], wheel=h.WHEEL, sign=r(h.SIGN))))'


def sag(a, b, t, s=.13):
    return a + (b - a) * t - UP * s * math.sin(math.pi * t)


def hung(items, one):
    c = Bag(300 + len(items))
    one(c)
    items.append((c, one.out, one.top))


def lines(items, all_):
    """whose washing it is one can tell from what hangs beside each other. Nothing hangs where one walks through (x 1.05 to 2.35)"""
    HOOD, SHEET, SMALL, TOWEL, MITT = 'hood', 'sheet', 'small', 'towel', 'mitten'
    # (what, where along x, size, colour, more)
    rows = [
        [(HOOD, -4.75, 1.05, 'red', 'ochre'), (HOOD, -4.05, .95, 'indigo', None), (HOOD, -3.35, 1.1, 'brown', 'red'), (SHEET, -2.05, 1.55, 'sage', 'ochre'),
         *[(SMALL, -.95 + .40 * k, .50 + .035 * k, q, None) for k, q in enumerate(('pumpkin', 'mauve', 'indigo', 'ochre'))],
         (TOWEL, 2.78, .55, 'undyed', 'red'), (HOOD, 3.45, 1.0, 'mauve', None), (HOOD, 4.15, 1.12, 'ochre', 'brown'), (TOWEL, 4.80, .5, 'indigo', 'undyed')],
        [(SHEET, -4.35, 1.75, 'indigo', 'undyed'), *[(MITT, -3.10 + .24 * k, 1.05, q, None) for k, q in enumerate(('red', 'brown', 'sage', 'ochre', 'indigo'))],
         (HOOD, -1.35, 2.05, 'sage', 'brown'), (HOOD, .25, 1.0, 'pumpkin', None), (HOOD, 2.95, .95, 'red', None), (SHEET, 4.25, 1.5, 'ochre', 'red')],
        [(TOWEL, -4.75, .6, 'red', 'undyed'), (HOOD, -4.0, 1.1, 'indigo', 'ochre'), (HOOD, -3.2, .9, 'sage', None), (HOOD, -2.5, 1.0, 'red', None), (SHEET, -1.15, 1.6, 'mauve', 'indigo'), (HOOD, .30, 1.1, 'brown', 'ochre'),
         (HOOD, 2.85, 1.0, 'indigo', None), (HOOD, 3.6, 1.08, 'ochre', None), (HOOD, 4.35, .92, 'mauve', 'red')]]
    for i, ((a, c, b), row) in enumerate(zip(all_, rows)):
        a, c, b = (np.array(q) for q in (a, c, b))
        f = unit(b - a)
        f = unit(v3(f[0], 0, f[2]))
        out = unit(np.cross(UP, f)) * (1 if i % 2 else -1)          # some look at the house, some away from it
        for k, (what, x, s, dye, more) in enumerate(row):
            u, v = (a, c) if x < c[0] else (c, b)
            m = sag(u, v, (x - u[0]) / (v[0] - u[0])) - UP * .012
            q = Bag(400 + i * 20 + k)
            al = f if out @ np.cross(f, UP) > 0 else -f
            if what in (HOOD, SMALL):
                hood(q, m, al, out, s, dye, seed=i * 31 + k, cols=6 if s < 1.5 else 8, rows=8 if s < 1.5 else 11, trim=more)
                pegs(q, m, f, .20 * s)
            elif what == SHEET:
                cloth(q, m, al, out, s, 1.32 + .1 * (k % 3), dye, i * 7 + k, 7, 6, more), pegs(q, m, f, s * .46)
            elif what == TOWEL:
                cloth(q, m, al, out, s, .85 + .1 * (k % 3), dye, i * 7 + k, 4, 5, more), pegs(q, m, f, s * .40)
            else:
                mitten(q, m, al, out, s, dye), pegs(q, m, f, .0)
            items.append((q, out, float(m[1])))


def by_the_door(items, sign):
    m = v3(*sign)
    q = Bag(500)
    hood(q, m - UP * .06, (.42, 0, -.91), (.91, 0, .42), 1.25, 'sage', seed=77, cols=10, rows=11, trim='ochre')
    q.tube([m + v3(0, .06, -.24), m + v3(.10, -.05, -.22)], .012, 4, 'rope'), q.tube([m + v3(0, .06, .06), m + v3(-.10, -.05, .22)], .012, 4, 'rope')
    items.append((q, v3(1, 0, 0), float(m[1])))
    for k, (x, dye, s) in enumerate(((.70, 'pumpkin', .74), (1.06, 'indigo', 1.))):
        q = Bag(510 + k)
        p = v3(x, 1.93, 3.8 + .06 + .13 * s)
        hood(q, p, (1, 0, 0), (0, 0, 1), s, dye, True, 80 + k, 9, 9)
        items.append((q, v3(1, 0, 0), 1.93))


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


def main():
    from sdfkit import Glb
    kept = os.path.join(rw.OUT, 'yard.json')
    o = json.load(open(kept)) if '--kept' in sys.argv else json.loads(subprocess.run([sys.executable, '-c', ASK], cwd=ART, capture_output=True, text=True, check=True).stdout.strip().splitlines()[-1])
    items = []
    lines(items, o['lines']), by_the_door(items, o['sign'])
    glb = Glb(2048)
    acc, off = [], 0
    for q, out, top in items:
        acc.append(made(q, out, top) + (off,))
        off += len(acc[-1][0])
    put(glb, 'Yard', acc)
    put(glb, 'Wheel', [made(wheel(o['wheel']), None, 0.) + (0,)])
    glb.save(os.path.join(rw.OUT, 'yard.glb'))
    json.dump(o, open(kept, 'w'), separators=(',', ':'))


def made(q, out, top):
    p, u, t, bl, s = q.all()
    p, u, bl, t, s = fine(p, u, bl, t, s, 9.)
    v, uv, c, w, tri = rw.corners(p, u, bl, t, s, np.zeros(p.shape[:2] + (3,)))
    v, uv, c, w, tri = rw.thin_(v, uv, c, w, tri, .005)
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
    n = n / np.abs(n).sum(1, keepdims=True)
    return np.where(n[:, 1:2] >= 0, n[:, [0, 2]], (1 - np.abs(n[:, [2, 0]])) * np.where(n[:, [0, 2]] >= 0, 1, -1))


def put(glb, name, acc):
    v, n, uv, c, w, tri = (np.concatenate([a[i] + (a[6] if i == 5 else 0) for a in acc]) for i in range(6))
    glb.add(name, v, n, uv, tri, glb.material(name.lower()), colours=c, uv2=w)
    print('%-8s %6d triangles %6d corners' % (name, len(tri), len(v)))


if __name__ == '__main__':
    main()
