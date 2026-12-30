"""The stream behind the cart: it comes down over small steps, stands in a pool where cooks fetch water, and runs off into the forest."""
import numpy as np
from scipy.spatial import ConvexHull  # noqa: F401

import layout as at
from kit import Shape, step, stone
from paving import slab

S0, S1 = max(.6, at._rock - 6.), at._mouth + .5


def skin():
    """the surface. Corner colour: shade, depth, foam, seen by the fire. Its picture runs with the stream: across, along, in metres"""
    s = Shape()

    def corners(p, foam):
        b, ws, pool = at.brim(p)
        y = at.level(ws)
        deep = np.clip((y - at.height(p, feet=False)) / .5, 0, 1)
        shade = .55 + .45 * step(.75, 1.7, at.near_trunk(p))
        along, across = at.stream.at(p)
        v = np.stack([p[:, 0], y, p[:, 1]], 1)
        return v, np.stack([across, along], 1), np.stack([shade, deep, foam, at.seen(v + [0, .03, 0])], 1)
    # the running part, with a row wherever a step begins or ends
    rows = list(np.arange(S0, at._in + .12, .45)) + list(np.arange(at._out - .10, S1, .45))
    for a, deep, long in at.FALLS + [at.SPRING]:
        rows = [r for r in rows if not a - .16 < r < a + long + .16] + [a - .02, a + long * .33, a + long * .66, a + long, a + long + .3]
    rows = np.array(sorted(r for r in rows if r <= at._in + .14 or r >= at._out - .12))
    lanes = np.array([-1., -.55, 0, .55, 1.]) * (at.L['stream_half'] * 1.3 + .16)
    foam = np.zeros(len(rows))
    for a, deep, long in at.FALLS + [at.SPRING]:
        big = deep > 2                                                  # the waterfall: white threads with dark water between them, and a splash where it lands
        foam = np.maximum(foam, step(a - .10, a + .05, rows) * step(a + long + (2.0 if big else .75), a + long + (.6 if big else .05), rows) * np.where(big & (rows < a + long * .9), .62, 1.))
    p = np.concatenate([at.stream.point(np.full(len(lanes), r), lanes) for r in rows])
    v, u, c = corners(p, np.repeat(foam, len(lanes)))
    n = len(lanes)
    t = []
    for i in range(len(rows) - 1):
        if rows[i] < at._sp < rows[i + 1]:
            continue
        for k in range(n - 1):
            a = i * n + k
            t += [[a, a + 1, a + n + 1], [a, a + n + 1, a + n]]
    t = np.array(t)
    up = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])[:, 1]
    s.mesh(v, np.where((up < 0)[:, None], t[:, ::-1], t), u, c)
    # the pool
    m = 26
    an = 2 * np.pi * np.arange(m) / m
    rings = [.35, .70, .92, 1.16]
    p = np.concatenate([[at.POOL[:2]]] + [np.stack([at.POOL[0] + np.cos(an) * at.POOL[2] * k, at.POOL[1] + np.sin(an) * at.POOL[3] * k], 1) for k in rings])
    v, u, c = corners(p, np.zeros(len(p)))
    v[:, 1] = at.LEVEL
    entry = at.stream.point(at._in + .1)
    c[:, 2] = .55 * step(.95, .25, np.hypot(*(p - entry).T))
    t = [[0, 1 + (k + 1) % m, 1 + k] for k in range(m)]
    for r in range(len(rings) - 1):
        for k in range(m):
            a, b, e = 1 + r * m + k, 1 + r * m + (k + 1) % m, m
            t += [[a, b, b + e], [a, b + e, a + e]]
    t = np.array(t)
    up = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])[:, 1]
    s.mesh(v, np.where((up < 0)[:, None], t[:, ::-1], t), u, c)
    return s


def stones():
    """boulders that make the steps, wet pebbles along the rim, the flat stone one kneels on and the two on the way to it"""
    s, g = Shape(), np.random.default_rng(8)
    wet = lambda y: lambda p, n: np.stack([(.50 + .50 * step(y - .02, y + .10, p[:, 1])), 0 * p[:, 0], np.full(3, step(.25, .8, n[1]) * .75 * (int(n[0] * 7 + n[2] * 5) % 3 > 0)), at.seen(p + n * .05)], 1)
    k = 0
    for a, deep, long in at.FALLS[:3] + at.FALLS[4:]:
        for d in (-.62, -.30, .34, .66):
            q = at.stream.point(a + long * .25 + g.normal() * .10, d + g.normal() * .05)
            w = .30 + .26 * g.random() + .16 * (abs(d) > .5)
            y = float(at.level(a))
            stone(s, np.array([q[0], y - (.10 if abs(d) > .5 else .16), q[1]]), np.array([w, w * .72, w * .8]), 500 + k, 2., wet(y - deep * .5), .22, 14)
            k += 1
    for i in range(400):
        an, r = g.random() * 6.28, 1 + .16 * g.random()
        q = np.array([at.POOL[0] + np.cos(an) * at.POOL[2] * r, at.POOL[1] + np.sin(an) * at.POOL[3] * r]) if i % 2 else at.stream.point(at._sp - 9 + 17 * g.random(), (.45 + .25 * g.random()) * (1 if g.random() < .5 else -1))
        b = at.brim([q])[0][0]
        if not -.10 < b < .16 or (at.DIP[0] - .35 < q[0] < at.DIP[1] + .35 and q[1] > at.DIP[2] - .7):
            continue
        w = .12 + .22 * g.random() ** 2
        y = float(at.level(at.brim([q])[1])[0])
        stone(s, np.array([q[0], float(at.height([q])[0]), q[1]]), np.array([w, w * .6, w * .8]), 600 + i, 2., wet(y), .3, 10)
        k += 1
        if k > 52:
            break
    x0, x1, z = at.DIP
    far = np.array([[x0 - .16, z + .33], [x0 - .22, z - .10], [x0 + .02, z - .25], [x1 - .05, z - .27], [x1 + .19, z - .12], [x1 + .22, z + .22], [x1 - .10, z + .40], [x0 + .20, z + .42]])
    flat(s, far, .022, .24, 77, .05)
    for i, (x, z, w) in enumerate(at.L['steps']):
        an = 2 * np.pi * np.arange(7) / 7 + i
        flat(s, np.array([x, z]) + np.stack([np.cos(an), np.sin(an) * .8], 1) * w / 2 * (1 + .12 * g.normal(size=(7, 1))), .032, .14, 80 + i, .035)
    return s


def flat(s, q, top, thick, seed, inset):
    v = np.stack([q[:, 0], np.full(len(q), top), q[:, 1]], 1)
    slab(s, v, v - [0, thick, 0], inset, seed, .90, 0., .10, at.seen(v + [0, .03, 0]))


def facts():
    """for the game: see Clearing.water_at"""
    r3 = lambda v: [round(float(x), 3) for x in v]
    line = np.arange(at._rock - 1.5, at._mouth + .6, .6)
    q = at.stream.point(line)
    return dict(pool=r3(at.POOL), level=at.LEVEL, half=at.L['stream_half'], line=[r3([x, z, y]) for (x, z), y in zip(q, at.level(line))],
                dip=r3([(at.DIP[0] + at.DIP[1]) / 2, .022, at.DIP[2]]), fall=r3([at.stream.point(at._in - .2)[0], at.LEVEL + .1, at.stream.point(at._in - .2)[1]]))
