"""What hides inside the oven, its roof and its things and gives them their shade in the village's own reckoning: a few plain shapes, everywhere a hand deep under the skin one sees."""
import json
import os

import numpy as np

import hood
import masonry
import things


def grid(P, closed=False):
    a, b = P.shape[:2]
    t = []
    for i in range(a - 1):
        for j in range(b - 1):
            t += [P[i, j], P[i + 1, j], P[i + 1, j + 1], P[i, j], P[i + 1, j + 1], P[i, j + 1]]
    return np.array(t)


def turned(rings, x=0., z=0., n=12):
    a = np.linspace(0, 2 * np.pi, n + 1)
    return grid(np.stack([np.stack([x + r * np.sin(a), 0 * a + y, z + r * np.cos(a)], -1) for r, y in rings], 0))


def block(frame, lo, hi):
    c = [np.array(things.on(frame, x, y, z)) for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])]
    out = []
    for q in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
        out += [c[q[0]], c[q[1]], c[q[2]], c[q[0]], c[q[2]], c[q[3]]]
    return np.array(out)


def save(path):
    th = np.linspace(-np.pi, np.pi, 25)
    mid = lambda s: hood.top(th, np.full_like(th, s)) - hood.normal(th, np.full_like(th, s)) * hood.thick(s) * .5
    all_ = [grid(np.stack([mid(s) for s in (.03, .35, .7, .985)]))]
    D = masonry.DOME
    all_.append(turned([(1.80, -.1), (1.80, .86), (1.40, .9), (1.38, 1.4), (1.05, 1.9), (.5, 2.2), (.01, 2.26)], 0, -.08))
    all_.append(turned([(.20, 2.), (.16, 5.4)], 0, masonry.FLUE, 6))
    for kind, line, rad in hood.tubes():
        if kind == 'post':
            r = rad.min() * .6
            a = np.linspace(0, 2 * np.pi, 6)
            all_.append(grid(np.stack([np.stack([q[0] + r * np.sin(a), 0 * a + q[1], q[2] + r * np.cos(a)], -1) for q in line])))
    t = things.polar(*things.TABLE)
    q = things.polar(*things.TROUGH)
    b = (things.BENCH[0][0], things.BENCH[0][2], np.radians(things.BENCH[1]))
    all_ += [block(t, (-.88, .74, -.24), (.88, .79, .24))] + [turned([(.12, 0), (.12, .74)], *np.array(things.on(t, k, 0, 0))[[0, 2]], 6) for k in (-.58, .60)]
    all_ += [block(f, (-.72, .36, -.12), (.72, .44, .12)) for f in (q, b)]
    all_.append(block((0, -3.02, 0), (-.80, .02, -.15), (.80, .48, .15)))
    all_ += [turned([(.17, 0), (.17, .34), (.01, .36)], x, z, 6) for x, z in things.SACKS]
    x, z, _ = things.polar(*things.TUB)
    all_.append(turned([(.15, 0), (.15, .24), (.01, .25)], x, z, 6))
    stops = [[0, 0, 1.92, None]] + [[x, 2.02, .27, None] for x in (-.75, -.25, .25, .75)]
    for a in np.linspace(masonry.SEAT[0] + .12, masonry.SEAT[1] - .12, 5):          # the warm seat: one may step on it
        stops.append([2.16 * np.sin(a), 2.16 * np.cos(a), .32, .46])
    stops += [[line[0][0], line[0][2], .17, None] for kind, line, _ in hood.tubes() if kind == 'post']
    stops += [[*np.array(things.on(t, k, 0, 0))[[0, 2]], .31, None] for k in (-.65, -.2, .25, .7)]
    stops += [[*np.array(things.on(q, k, 0, 0))[[0, 2]], .24, None] for k in (-.5, 0, .5)]
    stops += [[*np.array(things.on(b, k, 0, 0))[[0, 2]], .20, .46] for k in (-.55, -.18, .18, .55)]
    stops += [[x, z, .24, .55] for x, z in things.SACKS]
    stops += [[x, z, .27, None], [*things.polar(*things.PAIL)[:2], .15, .28], [*things.polar(*things.BASKET)[:2], .27, .30]]
    stops += [[k, -3.02, .22, .66] for k in np.linspace(-.8, .8, 6)]
    num = lambda a: np.round(np.asarray(a, float), 3).tolist()
    json.dump(dict(note='made by make.py', core=num(np.concatenate(all_).ravel()), stops=[[*num(s[:3]), s[3]] for s in stops], smoke=[0, masonry.CHIMNEY + .03, masonry.FLUE], lamp=[0, 1.3, 2.6]), open(path, 'w'))
    print('core', sum(map(len, all_)) // 3, 'triangles,', len(stops), 'stops')
