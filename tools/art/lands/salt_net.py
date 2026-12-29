"""The plates of a salt crust and the ridges where they press against each other, as one picture that goes on over its edges (net.png).
Nowhere do four plates meet, and no two corners come so close that they look like it: that would be a cross. `corners` measures it, the builder stops if it fails.
r: how high the crust stands (0 to 1 is 0 to HIGH), g and b: which way it slopes, a: a number for each plate."""
import os

import numpy as np
from numba import njit, prange
from PIL import Image
from scipy import ndimage
from scipy.spatial import Voronoi, cKDTree

WIDE = 40.                                                     # metres the picture covers: `net_wide` in game/lands/salt/crust.gdshaderinc
HIGH = .075
LEAST = .30                                                    # the shortest ridge between two corners, measured in plates


def nine(p):
    return np.concatenate([p + [i * WIDE, j * WIDE] for i in (0, -1, 1) for j in (0, -1, 1)])


def ridges(p):
    """every ridge: its two plates, its two corners"""
    n = len(p)
    v = Voronoi(nine(p))
    a, b, c, d = [], [], [], []
    for (i, j), r in zip(v.ridge_points, v.ridge_vertices):
        if (i < n or j < n) and -1 not in r:
            a.append(i); b.append(j); c.append(v.vertices[r[0]]); d.append(v.vertices[r[1]])
    return np.array(a), np.array(b), np.array(c), np.array(d), v.points


def plates(many, seed):
    """places of the plates: evenly but not alike, and pulled about until no ridge is too short"""
    g = np.random.default_rng(seed)
    p = g.random((many, 2)) * WIDE
    size = WIDE / np.sqrt(many)
    for k in range(7):                                         # each into the middle of its plate, not all the way
        q = nine(p)
        t = cKDTree(q)
        s = g.random((many * 260, 2)) * WIDE
        i = t.query(s)[1]
        off = s - q[i]
        i = i % many
        w = np.maximum(np.bincount(i, minlength=many), 1)
        p = (p + .72 * np.stack([np.bincount(i, off[:, 0], many), np.bincount(i, off[:, 1], many)], 1) / w[:, None]) % WIDE
    p = (p + g.normal(0, .10 * size, p.shape)) % WIDE
    for k in range(1500):
        a, b, c, d, q = ridges(p)
        long = np.linalg.norm(c - d, axis=1)
        bad = long < LEAST * size * 1.03
        if not bad.any():
            print('plates', many, 'pulled', k, 'times')
            return p
        a, b = a[bad], b[bad]                                  # the two plates that hardly touch come closer: their ridge grows
        way = q[b] - q[a]
        way /= np.linalg.norm(way, axis=1, keepdims=True)
        push = (LEAST * size * 1.12 - long[bad])[:, None] * .22 * way
        move = np.zeros_like(p)
        np.add.at(move, a % many, push)
        np.add.at(move, b % many, -push)
        p = (p + np.clip(move, -.12 * size, .12 * size)) % WIDE
    raise SystemExit('salt_net: four plates still meet somewhere')


def corners(p):
    """how long the shortest ridge is, in plates"""
    a, b, c, d, _ = ridges(p)
    return np.linalg.norm(c - d, axis=1).min() / (WIDE / np.sqrt(len(p)))


def soft(n, long, seed, o=4):
    """noise that goes on over the edges"""
    g = np.random.default_rng(seed)
    out, a = 0, 1.
    for k in range(o):
        s = long / WIDE * n / 2.5 / 2 ** k
        q = ndimage.gaussian_filter(g.standard_normal((n, n)), max(s, .4), mode='wrap')
        out = out + a * q / q.std()
        a *= .5
    return out / out.std()


def net(n=1024, many=250, seed=4):
    p = plates(many, seed)
    size = WIDE / np.sqrt(many)
    least = corners(p)
    print('shortest ridge %.2f of a plate' % least)
    if least < LEAST:
        raise SystemExit('salt_net: a cross in the crust')
    k = (np.arange(n) + .5) / n * WIDE
    x, z = np.meshgrid(k, k)
    x = x + .085 * soft(n, 1.7, 11, 4)                         # no ridge runs straight
    z = z + .085 * soft(n, 1.7, 12, 4)
    q = nine(p)
    d, i = cKDTree(q).query(np.stack([x, z], -1).reshape(-1, 2), k=2)
    to = np.linalg.norm(q[i[:, 0]] - q[i[:, 1]], axis=1)
    edge = ((d[:, 1] ** 2 - d[:, 0] ** 2) / (2 * to)).reshape(n, n)
    mine, other = (i[:, 0] % many).reshape(n, n), (i[:, 1] % many).reshape(n, n)
    g = np.random.default_rng(seed + 1)
    luck = g.permutation(many) / many
    rough, crumbs, wide_ = soft(n, .35, 13, 3), soft(n, .10, 14, 2), soft(n, 5., 15, 3)
    fat = np.clip(1 + .30 * wide_, .45, 1.8)                    # some ridges are strong, some hardly there
    over = np.where(luck[mine] > luck[other], 1., .55)         # one plate rides up on the other
    crest = np.exp(-(edge / (.060 * fat)) ** 2) * (.80 + .24 * rough + .16 * crumbs)
    lip = np.exp(-edge / (.17 * fat)) * over * .55
    dish = -.10 * np.clip(edge / (.5 * size), 0, 1) ** 1.5
    pocks = np.maximum(soft(n, .28, 16, 3) - 1.25, 0) * .16 * np.clip(edge / .25, 0, 1)
    h = (crest * .62 + lip * .55) * fat ** .7 + pocks + .012 * rough + .10 + dish
    h = np.clip(ndimage.gaussian_filter(h, .55, mode='wrap'), 0, 1)
    cell = WIDE / n
    gz = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * HIGH / (2 * cell)
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * HIGH / (2 * cell)
    out = np.stack([h, np.clip(gx * .9 + .5, 0, 1), np.clip(gz * .9 + .5, 0, 1), luck[mine]], -1)
    return (out * 255 + .5).astype(np.uint8)


def save(path):
    note, told = '/tmp/lands_salt_net.txt', open(__file__).read()
    if os.path.exists(path) and os.path.exists(note) and open(note).read() == told:
        return                                                 # the same as last time
    Image.fromarray(net(), 'RGBA').save(path)
    open(note, 'w').write(told)


if __name__ == '__main__':
    import sys
    import time
    t = time.time()
    a = net()
    print('%.1f s' % (time.time() - t))
    Image.fromarray(a, 'RGBA').save(sys.argv[1] + '/net.png')
    f = a.astype(float) / 255
    s = np.array([-.75, .45])
    lit = .62 + .16 * (f[..., 3] - .5) - ((f[..., 1] - .5) * s[0] + (f[..., 2] - .5) * s[1]) * 1.1 + .22 * (f[..., 0] - .1)
    b = np.clip(lit, 0, 1)
    b = np.concatenate([np.concatenate([b, b[:, :300]], 1), np.concatenate([b[:300], b[:300, :300]], 1)], 0)
    Image.fromarray((b * 255).astype(np.uint8)).save(sys.argv[1] + '/net_lit.png')
