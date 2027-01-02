"""The last look over a finished world: small patches that look like a plus in the maps of lands, rock, soil, land forms and ice are rounded off by one corner cell. Takes seconds, nothing has to be computed again.
    python3 tidy.py world7 [FOLDER]      changes the layers in FOLDER (default: where the world lies) and tells how many cells of each
biome and kind change together: the corner becomes the same land as the arm beside it, so every cell still has a kind that belongs to its biome."""
import os, sys
import numpy as np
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


if __name__ == '__main__':
    from world import *
    folder = sys.argv[2] if len(sys.argv) > 2 else os.path.dirname(World(sys.argv[1])._where('biome', '.npy')); get = lambda n: np.load(f'{folder}/{n}.npy')
    a = {n: get(n) for n in ('kind', 'biome', 'rock', 'soil', 'form') if os.path.exists(f'{folder}/{n}.npy')}; old = {n: m.copy() for n, m in a.items()}; land = get('land') > 0; t = tidy(a, land)
    for n, m in a.items():
        if (m != old[n]).any(): np.save(f'{folder}/{n}.npy', m)
    print(sys.argv[1], 'cells changed', {n: int((m != old[n]).sum()) for n, m in a.items()}, 'plus shapes left', {n: sum(len(no_cross.find((m == k) & land)) for k in np.unique(m[land]) if k) for n, m in a.items()})
