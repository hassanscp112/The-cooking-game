"""The sea of every land that has one: how the swell from the west reaches each spot of its coast. One call in a land's builder:

    import sea
    sea.lay(land, far, near, high=1.6, long=58.)

It reads the two tables of heights (what lies under y = 0 is the bed of the sea) and writes sea_near.bin and sea_far.bin beside the land, 513 x 513 half floats, four each:
  how deep it is (m, under 0: how high the land), metres to the shoreline (under 0: on land), how much later the swell comes than it would over open water (m, since it
  runs slower where it is shallow and round every headland), and how much of it arrives (1 open sea, 0 still water behind a reef or in a deep bay).
The game's side is lands/sea/sea.gd."""
import json
import os

import numpy as np
from numba import njit
from scipy import ndimage

from landkit import CELL_FAR, FAR, N, NEAR, step, table

M = 513


@njit(cache=True)
def _travel(slow, land, cell, wx, wz):
    """how far the front of a wave has run to each point: the shortest way over the water, where every metre counts `slow` times. wx, wz: which way it comes in (not over land)"""
    n = slow.shape[0]
    t = np.full((n, n), 1e9)
    half = (n - 1) * cell / 2
    for i in range(n):
        for j in range(n):
            if (j == 0 or i == 0 or i == n - 1) and not land[i, j]:
                t[i, j] = (j * cell - half) * wx + (i * cell - half) * wz
    for r in range(3):
        for way in range(4):
            for a in range(n):
                i = a if way % 2 == 0 else n - 1 - a
                for b in range(n):
                    j = b if way < 2 else n - 1 - b
                    if land[i, j]:
                        continue
                    u = min(t[i, j - 1] if j > 0 else 1e9, t[i, j + 1] if j < n - 1 else 1e9)
                    v = min(t[i - 1, j] if i > 0 else 1e9, t[i + 1, j] if i < n - 1 else 1e9)
                    f = slow[i, j] * cell
                    if abs(u - v) >= f:
                        q = min(u, v) + f
                    else:
                        q = .5 * (u + v + np.sqrt(2 * f * f - (u - v) ** 2))
                    if q < t[i, j]:
                        t[i, j] = q
    return t


@njit(cache=True)
def _arrives(land, deep, high, cell, slope):
    """what is left of the swell: it runs in from the west, spreads sideways into the lee of rocks, and breaks where the water is not deep enough for it"""
    n = land.shape[0]
    a = np.ones((n, n), np.float64)
    k = min(.24, cell * .012)
    for j in range(1, n):
        for i in range(n):
            u = i - slope                                       # it does not come in quite straight
            i0 = int(np.floor(u))
            f = u - i0
            p = a[min(max(i0, 0), n - 1), j - 1] * (1 - f) + a[min(max(i0 + 1, 0), n - 1), j - 1] * f
            o = a[max(i - 1, 0), j - 1] + a[min(i + 1, n - 1), j - 1]
            q = p + k * (o - 2 * p)
            if land[i, j]:
                q = 0.
            else:
                most = deep[i, j] * .62 / high                  # a wave higher than about two thirds of the water under it falls over
                if q > most:
                    q = max(q - (q - most) * min(cell / 14., 1.), 0.)
            a[i, j] = q
    return a


def small(a, wide):
    """513 points across, soft enough for that"""
    k = (a.shape[0] - 1) // (M - 1)
    return (ndimage.uniform_filter(a, k, mode='nearest') if k > 1 else a)[::k, ::k]


def shore(deep, cell):
    """metres to the shoreline, less than 0 on land"""
    wet = deep > 0
    return (ndimage.distance_transform_edt(wet) - ndimage.distance_transform_edt(~wet)) * cell - np.where(wet, .5, -.5) * cell


def lay(land, far, near, high=1.6, long=58., comes=0., still_far=None, still_near=None, rocks=()):
    """high, long: metres of the usual swell, for where it breaks and how it slows down. comes: from how many degrees off west, over north, it runs in.
    still_...: tables of 0 to 1 that calm it by hand. rocks: (x, z, r) of what stands in the sea as a shape of its own and not in the tables"""
    a = np.radians(comes)
    wx, wz = np.cos(a), np.sin(a)
    deep_far, deep_near = -np.asarray(far, float), -np.asarray(near, float)
    for x, z, r in rocks:
        for d, wide in ((deep_far, FAR), (deep_near, NEAR)):
            p = table(wide)
            d[np.hypot(p[..., 0] - x, p[..., 1] - z) < r] = -3.
    dry = deep_far < .4
    k = 2 * np.pi / long
    slow = 1 / np.sqrt(np.tanh(k * np.clip(deep_far, .6, 200)))
    t = _travel(np.minimum(slow, 2.6), dry, CELL_FAR, wx, wz)
    p = table(FAR)
    late = t - (p[..., 0] * wx + p[..., 1] * wz)
    never = dry | (t > 1e8)
    q = ndimage.distance_transform_edt(never, return_distances=False, return_indices=True)       # goes on a little under the rocks, so that nothing jumps at their feet
    late = ndimage.gaussian_filter(late[q[0], q[1]], 1.5)
    much = _arrives(dry, deep_far, high, CELL_FAR, np.tan(a))
    much = np.where(never, 0, much)[q[0], q[1]]
    much = ndimage.gaussian_filter(much, 1.)
    seam = np.hypot(*np.gradient(late, CELL_FAR))              # where the swell from the two sides of a rock meets, their crests don't fit together: calm there
    much = much * step(1.5, .7, ndimage.gaussian_filter(ndimage.maximum_filter(seam, 3), 1.))
    if still_far is not None:
        much = much * (1 - still_far)
    i = (table(NEAR) / FAR + .5) * (N - 1)
    finer = lambda h: ndimage.map_coordinates(h, [i[..., 1], i[..., 0]], order=1, mode='nearest')
    much_near = finer(much) if still_near is None else finer(much) * (1 - still_near)
    for name, d, l, m, wide in (('far', deep_far, late, much, FAR), ('near', deep_near, finer(late), much_near, NEAR)):
        s = shore(d, wide / (N - 1))
        out = np.stack([small(np.clip(d, -60, 80), wide), small(np.clip(s, -400, 400), wide), small(l, wide), small(np.clip(m, 0, 1), wide)], -1)
        out.astype(np.float16).tofile(land.file('sea_%s.bin' % name))
    land.told['sea'] = dict(high=high, long=long, comes=comes)
    return late, much


def lace(path, n=256, seed=7):
    """foam as it lies on the water, for all lands (lands/sea/foam.png): r a net of torn rings, g wider and thinner, b long rags the wind has drawn, a ripples of the water itself.
    Never a line across another: the net is where the cells of a torn pattern meet, and there are always three"""
    from PIL import Image
    g = np.random.default_rng(seed)

    def net(many, warp):
        p = g.random((many, 2)) * n
        z, x = np.mgrid[:n, :n].astype(float)
        w = [ndimage.gaussian_filter(g.standard_normal((n, n)), 9, mode='wrap') for _ in range(2)]
        x = x + w[0] / w[0].std() * warp
        z = z + w[1] / w[1].std() * warp
        a = np.full((n, n), 1e9)
        b = a.copy()
        for q in p:
            d = np.hypot((x - q[0] + n / 2) % n - n / 2, (z - q[1] + n / 2) % n - n / 2)
            b = np.where(d < a, a, np.minimum(b, d))
            a = np.minimum(a, d)
        return b - a, a
    soft = lambda s, wx=None: (lambda k: (k - k.min()) / (k.max() - k.min()))(ndimage.gaussian_filter(g.standard_normal((n, n)), s if wx is None else (s, wx), mode='wrap'))
    even = lambda k: (np.argsort(np.argsort(k.ravel())) / (n * n - 1)).reshape(n, n)              # every grade of light as often as every other: a threshold is then a share of the ground
    e, _ = net(190, 3.)
    fine = even(-e / 9 + 1.4 * soft(3) + .8 * soft(14))
    e, _ = net(46, 6.)
    wide = even(-e / 16 + 1.1 * soft(2.4) + 1.0 * soft(20))
    rags = even(soft(1.3, 15) + .8 * soft(3., 30) + .25 * soft(1))
    k = sum(soft(s) * m for s, m in ((10, 1.), (5, .55), (2.4, .3), (1.2, .16)))
    Image.fromarray((np.dstack([fine, wide, rags, (k - k.min()) / (k.max() - k.min())]) * 255 + .5).astype(np.uint8), 'RGBA').save(path)
    open(path + '.import', 'w').write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=0\nmipmaps/generate=true\nprocess/fix_alpha_border=false\ndetect_3d/compress_to=0\n')


if __name__ == '__main__':
    lace(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../../game/lands/sea/foam.png'))
