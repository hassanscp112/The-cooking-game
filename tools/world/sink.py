"""Takes an island or a spit of land out of a finished world: every cell of it gets what the nearest open sea beside it has, in all maps of the 20 km grid and on the 5 km ground.
    python3 sink.py FOLDER row0 row1 col0 col1 [more boxes ...]       all land inside the boxes (20 km grid, ends included) goes under water. Changes the layers in FOLDER
Used where a coast by chance looks like a cross. Climate on the coarser grids stays as it is: the land was small."""
import json, os, sys
import numpy as np
from scipy.ndimage import distance_transform_edt, gaussian_filter


def near(bad, good, pad=60):
    """for every cell of bad: row and column of the nearest good one"""
    r, c = np.nonzero(bad); h, w = bad.shape; r0, r1 = max(r.min() - pad, 0), min(r.max() + pad + 1, h); cc = np.arange(c.min() - pad, c.max() + pad + 1) % w
    i = distance_transform_edt(~good[r0:r1][:, cc], return_distances=False, return_indices=True); y, x = i[:, r - r0, c - c.min() + pad]; return (r, c), (y + r0, cc[x])


def gone(folder, boxes, h, w):
    """what is told about the sunken places in life.json goes too: islands, river mouths with salmon"""
    p = f'{folder}/life.json'
    if not os.path.exists(p): return
    j = json.load(open(p)); inside = lambda la, lo: any(a - .6 <= (90 - la) * h / 180 - .5 <= b + .6 and c - .6 <= (lo + 180) * w / 360 - .5 <= d + .6 for a, b, c, d in boxes); n = {k: len(j.get(k, ())) for k in ('islands', 'salmon')}
    if 'islands' in j: j['islands'] = [i for i in j['islands'] if not inside(i['lat'], i['lon'])]
    if 'salmon' in j: j['salmon'] = [i for i in j['salmon'] if not inside(*i['mouth'])]
    json.dump(j, open(p, 'w'), ensure_ascii=False, indent=1); print('taken out of life.json:', {k: n[k] - len(j.get(k, ())) for k in n})


def sink(folder, boxes):
    land = np.load(f'{folder}/land.npy'); h, w = land.shape; box = np.zeros(land.shape, bool)
    for a, b, c, d in boxes: box[a:b + 1, c:d + 1] = True
    fine = dict(np.load(f'{folder}/fine_more.npz')); k = fine['sea'].shape[0] // h; big = box.repeat(k, 0).repeat(k, 1)
    to, of = near(box & (land > 0), (land == 0) & ~box); TO, OF = near(big & ~fine['sea'], fine['sea'] & ~big, 60 * k); H, W = big.shape; changed = []
    def level(a, inside):                                                 # the bed of the sea goes on over the place as if nothing had ever stood there, only its small bumps stay
        r, c = np.nonzero(inside); s = np.s_[r.min() - 2:r.max() + 3, c.min() - 2:c.max() + 3]; i = inside[s]; z = a[s].astype('f8'); rough = z - gaussian_filter(z, 2 * inside.shape[0] / 1024 ** 1); z[i] = z[~i].mean()
        for g in (32, 16, 8, 4, 2, 1):                                    # from coarse to fine, so that it settles fast
            for _ in range(400): y = (np.roll(z, g, 0) + np.roll(z, -g, 0) + np.roll(z, g, 1) + np.roll(z, -g, 1)) / 4; z[i] = y[i]
        z[i] = np.minimum(z[i] + np.clip(rough, -60, 60)[i] * .5, -30); a[s] = z.astype(a.dtype)
    for f in sorted(os.listdir(folder)):
        if not f.endswith('.npy'): continue
        a = np.load(f'{folder}/{f}')
        if f == 'fine.npy': a[TO] = a[OF]; level(a, big & (fine['sea'] | np.isin(np.arange(W * H).reshape(H, W), TO[0] * W + TO[1])))
        elif f == 'down.npy': a.reshape(h, w)[to] = -1
        elif a.shape[:2] == (h, w):
            a[to] = a[of]
            if f in ('height.npy', 'raw.npy'): level(a, box & ((land == 0) | (land > 0)))
        elif a.ndim == 3 and a.shape[1:] == (h, w): a[:, to[0], to[1]] = a[:, of[0], of[1]]
        else: continue
        np.save(f'{folder}/{f}', a); changed.append(f[:-4])
    for n, a in fine.items():
        if n == 'down': a[TO[0] * W + TO[1]] = -1
        elif a.shape == (H, W): a[TO] = a[OF]
    gone(folder, boxes, h, w); np.savez_compressed(f'{folder}/fine_more.npz', **fine); return len(to[0]), len(TO[0]), changed


if __name__ == '__main__':
    v = [int(a) for a in sys.argv[2:]]; n, m, c = sink(sys.argv[1], [v[i:i + 4] for i in range(0, len(v), 4)]); print(f'{n} cells of 20 km and {m} of 5 km went under water in', ', '.join(c))
