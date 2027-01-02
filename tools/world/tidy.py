"""The last look over a finished world: small patches that look like a plus in the maps of lands, rock, soil and land forms, in the glaciers, and in the ice and lakes of the 5 km ground are rounded off by one corner. Takes a minute, nothing has to be computed again.
    python3 tidy.py world7 [FOLDER]      changes the layers in FOLDER (default: where the world lies) and tells how many cells of each
biome and kind change together: the corner becomes the same land as the arm beside it, so every cell still has a kind that belongs to its biome."""
import os, sys
import numpy as np
from scipy.ndimage import gaussian_filter
import no_cross

SETS = (('kind', 'biome'), ('biome', 'kind'), ('rock',), ('soil',), ('form',))     # the first is looked through, the others get the same cell's value


def once(a, land, set_):
    """One round over all sets. a: {name: map}, changed in place. Gives how many cells of each"""
    done = {}; h, w = land.shape
    for names in SETS:
        if any(n not in a for n in names): continue
        m = a[names[0]]; n = 0
        for k in np.unique(m[land]):
            if k == 0: continue
            for r, c, s in no_cross.find((m == k) & land):
                if not (m[r:r + s, np.arange(c, c + s) % w] == k).all(): continue                 # gone already
                q = [(r + i, (c + j) % w) for i in (-1, s) for j in (-1, s) if 0 <= r + i < h and land[r + i, (c + j) % w] and (names[0], r + i, (c + j) % w) not in set_]
                if not q or any(0 <= r + i < h and land[r + i, (c + j) % w] and m[r + i, (c + j) % w] == k for i in (-1, s) for j in (-1, s)): continue
                t = max(q, key=lambda t: sum(m[min(max(t[0] + i, 0), h - 1), (t[1] + j) % w] == k for i in (-1, 0, 1) for j in (-1, 0, 1)))
                near = next(o for o in ((t[0], (t[1] + (1 if t[1] != (c + s) % w else -1)) % w), (r, c)) if m[o] == k)
                for x in names: a[x][t] = a[x][near]
                set_.add((names[0], *t)); n += 1                          # a cell changes once, or two shapes would hand it to and fro
        done[names[0]] = done.get(names[0], 0) + n
    return done


def tidy(a, land, rounds=8):
    total = {}; set_ = set()
    for _ in range(rounds):
        d = once(a, land, set_)
        for k, v in d.items(): total[k] = total.get(k, 0) + v
        if not any(d.values()): break
    return total


def corners(m, ok):
    """for every plus in mask m: cells of the corner block that fills best into what is around it, and the arm beside it. ok: cells that may be filled"""
    h, w = m.shape
    for r, c, s in no_cross.find(m):
        best = None
        for a in (r - s, r + s):
            for b in (c - s, c + s):
                if a < 0 or a + s > h: continue
                y, x = np.ix_(np.arange(a, a + s), np.arange(b, b + s) % w)
                if not (ok[y, x] | m[y, x]).all(): continue
                n = m[np.ix_(np.clip(np.arange(a - 1, a + s + 1), 0, h - 1), np.arange(b - 1, b + s + 1) % w)].sum()
                if best is None or n > best[0]: best = (n, y, x, (slice(a, a + s), np.arange(c, c + s) % w))
        if best: yield best[1:]


def ice(g, land, rounds=6):
    """Ice on land, thickness in m: fills one corner of every plus, of all ice and of the ice one can see from above. Changes g"""
    n = 0
    for _ in range(rounds):
        k = 0
        for t in (0, 30, 75, 150):
            for y, x, arm in list(corners(g > t, land & (g <= t))): g[y, x] = np.maximum(g[y, x], max(float(np.max(g[arm])), t + 1)); k += 1
        n += k
        if not k: break
    return n


def lakes(more, z, rounds=6):
    """Lakes on the 5 km ground, looked at as the painted picture shows them (10 km): one corner of every plus goes under water too. Changes more['lake'], more['level'] and the ground z"""
    l, lev = more['lake'], more['level']; n = 0; H, W = l.shape; half = lambda a: a.reshape(H // 2, 2, W // 2, 2).astype('f4').mean((1, 3)); dry = half(more['sea'] | (l > 0)) < .6
    for _ in range(rounds):
        k = 0
        for codes in ((1, 2), (3,), (1, 2, 3)):
            m = gaussian_filter(half(np.isin(l, codes)), .6, mode=('nearest', 'wrap')) > .42
            for y, x, arm in list(corners(m, dry & ~m)):
                a, b = np.arange(arm[0].start * 2, arm[0].stop * 2), np.unique(np.r_[arm[1] * 2, arm[1] * 2 + 1]); from_ = np.ix_(a, b); wet = np.isin(l[from_], codes)
                if not wet.any(): continue
                code, height = l[from_][wet][0], lev[from_][wet][0]
                for i in (0, 1):
                    for j in (0, 1): q = (y * 2 + i, x * 2 + j); f = (l[q] == 0) & ~more['sea'][q]; l[q] = np.where(f, code, l[q]); lev[q] = np.where(f, height, lev[q]); z[q] = np.where(f, np.minimum(z[q], height - 3), z[q])
                k += 1
        n += k
        if not k: break
    return n


if __name__ == '__main__':
    from world import *
    folder = sys.argv[2] if len(sys.argv) > 2 else os.path.dirname(World(sys.argv[1])._where('biome', '.npy')); get = lambda n: np.load(f'{folder}/{n}.npy')
    a = {n: get(n) for n in ('kind', 'biome', 'rock', 'soil', 'form') if os.path.exists(f'{folder}/{n}.npy')}; old = {n: m.copy() for n, m in a.items()}; land = get('land') > 0; t = tidy(a, land)
    for n, m in a.items():
        if (m != old[n]).any(): np.save(f'{folder}/{n}.npy', m)
    print(sys.argv[1], 'cells changed', {n: int((m != old[n]).sum()) for n, m in a.items()}, 'plus shapes left', {n: sum(len(no_cross.find((m == k) & land)) for k in np.unique(m[land]) if k) for n, m in a.items()})
    done = {}
    if os.path.exists(f'{folder}/glacier.npy'):
        g = get('glacier'); done['glacier'] = ice(g, land)
        if done['glacier']: np.save(f'{folder}/glacier.npy', g)
    if os.path.exists(f'{folder}/fine_more.npz'):
        more = dict(np.load(f'{folder}/fine_more.npz')); z = get('fine'); done['lakes'] = lakes(more, z)
        if 'ice' in more: done['ice'] = ice(more['ice'], ~more['sea'])
        if done['lakes']: np.save(f'{folder}/fine.npy', z)
        if done['lakes'] or done.get('ice'): np.savez_compressed(f'{folder}/fine_more.npz', **more)
    print(sys.argv[1], 'corners filled in', done)
