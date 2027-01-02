"""A whole land of many squares, made in pieces that fit together without a step (the first land is 13 x 13 squares, 6.6 km).

    python3 ground_land.py WORLD ROW COL [n=13] [seed=7] [to=FOLDER] [at=X,Z] [only=X,Z] [piece=3] [hands=2] [beside=FOLDER,FOLDER] [soil=no]

Valleys and rivers are found once for the whole land (`land.pkl`, some minutes), because a river must not change its mind between two pieces. After that every piece of about 3 x 3 squares
gets its small forms, soil and damp by itself, in about half a minute, whenever it is wanted: only=X,Z makes again the one piece that holds square X, Z of the land (0, 0 is in the north-west).
Every piece lies in a folder X_Z of its own and is read with ground_squares.Made(folder), like a single spot; its far table is cut out of the land's (`far.npz`). Pieces that touch are made one after the other, and the later one
leans on the earlier one, so that they are the same to the last digit where they meet. at=X,Z: the number of the land's first square in the world, instead of the place in its middle.
land.png is the whole land from above, land.json tells the steps between the pieces and the time."""
import json, os, pickle, subprocess, sys, time
import numpy as np
from scipy import ndimage
import ground_spot as gs, ground_squares as gq
from ground import CELL, ROCKS, finish, grow, sunk
from ground_rivers import Rivers
from ground_top import TOP, dress
from world import World, MINE

MARGIN, ROUND_IT = 192, 1408                                    # m: what a piece knows of its neighbours; far land round the land, for the far tables of its outer pieces
KEEP = ('z', 'fixed', 'floor', 'X', 'Z', 'dx')


def parts(n, piece):
    """first square and number of squares of every piece along one side"""
    k = max(1, int(round(n / piece))); a = np.linspace(0, n, k + 1).round().astype(int); return list(zip(a[:-1].tolist(), np.diff(a).tolist()))


def whole(name, row, col, n, seed, to, at=None, tell=print):
    t0 = time.time(); w = World(name)
    if at: row, col = int((at[1] + n / 2) * 512 / CELL), int((at[0] + n / 2) * 512 / CELL)
    s, box = gs.of_world(w, row, col, n, at); R = Rivers(s, seed, 20000., water=s.water); g = grow(s, box, MARGIN, seed=seed, rivers=R, tell=tell); tell(f'valleys and rivers of the land: {time.time() - t0:.0f} s')
    b = finish(s, g, R, g['dx'], seed, only=True); X, Z = g['X'], g['Z']
    r = ROUND_IT; R2 = Rivers(s, seed, 20000., water=s.water); h = grow(s, (box[0] - r, box[1] - r, box[2] + r, box[3] + r), 64., finest=4., seed=seed, rivers=R2, tell=lambda t: None, knobs=dict(mesh=((24, 120, 1.), (12, 60, .8)), table=((4, 12, .2),)))
    i, j = (h['Z'] - Z[0]) / g['dx'], (h['X'] - X[0]) / g['dx']; near = ndimage.map_coordinates(ndimage.gaussian_filter(g['z'], 1.), np.meshgrid(i, j, indexing='ij'), order=1, mode='nearest'); d = np.maximum(np.maximum(box[0] - h['X'], h['X'] - box[2]), 0)[None] + np.maximum(np.maximum(box[1] - h['Z'], h['Z'] - box[3]), 0)[:, None]
    u = np.clip(1 - d / 150., 0, 1); deep, wet = sunk(s, h['z'], h['X'], h['Z'], seed); far = dict(z=(deep * (1 - u) + near * u).astype('f4'), water=wet, X=h['X'], Z=h['Z']); os.makedirs(to, exist_ok=True)
    told = dict(world=name, row=row, col=col, n=n, seed=seed, box=[float(v) for v in box], square=[int(box[0] // 512), int(box[1] // 512)], whole=round(time.time() - t0)); pickle.dump(dict(s=s, R=R, g={k: g[k] for k in KEEP}, b=b, far=far, told=told), open(f'{to}/land.pkl', 'wb')); tell(f'the whole land: {time.time() - t0:.0f} s'); return told


def one(to, i, j, sizes, made, tell=print):
    """the piece in row i, column j"""
    t0 = time.time(); L = pickle.load(open(f'{to}/land.pkl', 'rb')); t = L['told']; (z, a), (x, b) = sizes[i], sizes[j]; x0, z0 = t['box'][0] + x * 512, t['box'][1] + z * 512; box = [x0, z0, x0 + b * 512, z0 + a * 512]; s, seed = L['s'], t['seed']
    f = finish(s, L['g'], L['R'], 1., seed, lambda q: None, beds=L['b'], part=(box[0] - MARGIN, box[1] - MARGIN, box[2] + MARGIN, box[3] + MARGIN)); alone = f['z'].copy(); f = gq.beside(f, box, made)
    row, col = int((box[1] + box[3]) / 2 / CELL), int((box[0] + box[2]) / 2 / CELL); f = gq.beside(dress(World(t['world']), row, col, f, seed), box, made, which=TOP); 
    q = np.s_[MARGIN:-MARGIN, MARGIN:-MARGIN]; lean = float(np.abs(f['z'] - alone)[q].max())
    gq.save(f'{to}/{x}_{z}', f, None, dict(world=t['world'], row=row, col=col, n=max(a, b), high=a, wide=b, seed=seed, dx=1., margin=float(MARGIN), box=box, square=[t['square'][0] + x, t['square'][1] + z], rocks={k: v['name'] for k, v in ROCKS.items()}, leaned=round(lean, 3), seconds=round(time.time() - t0)))
    tell(f'piece {x}_{z}: {time.time() - t0:.0f} s, at most {lean:.2f} m moved to fit its neighbours')


def far_land(to, sizes):
    """the land and what lies round it, a point every 4 m, for the far tables of all pieces (`far.npz`). Where a piece is made it is that piece, seen from afar"""
    L = pickle.load(open(f'{to}/land.pkl', 'rb')); F, box = dict(L['far']), L['told']['box']; i0, j0 = int(round((box[1] - F['Z'][0]) / 4)), int(round((box[0] - F['X'][0]) / 4))
    F['z'] = F['z'].copy(); n, m = F['z'].shape; out = lambda a, lo, hi: np.maximum(np.maximum(lo - a, a - hi), 0); d = np.maximum(out(F['Z'], box[1], box[3])[:, None], out(F['X'], box[0], box[2])[None]); k = MARGIN // 4
    for z, a in sizes:
        for x, b in sizes:
            if not os.path.exists(f'{to}/{x}_{z}/ground.json'): continue
            h = ndimage.gaussian_filter(gq.Made(f'{to}/{x}_{z}').table('z'), 1.2)[::4, ::4]; i, j = i0 + z * 128 - k, j0 + x * 128 - k; i1, j1 = max(i, 0), max(j, 0); h = h[i1 - i:n - i, j1 - j:m - j]; q = np.s_[i1:i1 + h.shape[0], j1:j1 + h.shape[1]]
            edge = d[q] > 0; own = np.zeros(h.shape, bool); own[i + k - i1:i + k - i1 + a * 128 + 1, j + k - j1:j + k - j1 + b * 128 + 1] = True; u = np.clip(1 - d[q] / 150., 0, 1)
            F['z'][q] = np.where(edge, L['far']['z'][q] * (1 - u) + h * u, np.where(own, h, F['z'][q]))      # outside the land the far ground leans on the piece's margin, so no ledge stands at the land's edge
    np.savez_compressed(f'{to}/far.npz', **F)


def over(f, many, cell=32., up=40.):
    """hills from which much water and much land are seen: (eye, look at)"""
    k = int(cell / f['dx']); z = f['z'][::k, ::k].astype('f8'); wet = np.maximum(ndimage.maximum_filter(f['flow'] > 20, k)[::k, ::k] * 1., .12 * (sea := (np.isfinite(f['water']) & (f['water'] > f['z']))[::k, ::k])); n, m = z.shape; high = z - ndimage.gaussian_filter(z, 500 / cell); high[sea] = -9e9; high[:6], high[-6:], high[:, :6], high[:, -6:] = -9e9, -9e9, -9e9, -9e9
    I, J = np.unravel_index(np.argsort(-high.ravel(), kind='stable')[:len(z) * 4], z.shape); ways = np.arange(48) * np.pi / 24; see = np.zeros((len(I), 48)); block = np.full((len(I), 48), -9.)
    for d in range(4, 90):
        i, j = (np.round(a[:, None] + d * t(ways)[None]).astype(int) for a, t in ((I, np.sin), (J, np.cos))); ok = (i >= 0) & (j >= 0) & (i < n) & (j < m); i, j = np.clip(i, 0, n - 1), np.clip(j, 0, m - 1); e = (z[i, j] - z[I, J][:, None] - up) / (d * cell); seen = ok & (e >= block - .002); see += seen * (.35 + 2.5 * wet[i, j]) * min(1., 30 / d); block = np.where(ok, np.maximum(block, e), block)
    score = sum(np.roll(see, a, 1) for a in range(-3, 4)); out = []
    for _ in range(many):
        if score.max() <= 0: break
        a, b = np.unravel_index(score.argmax(), score.shape); x, y = J[a] * cell, I[a] * cell; out.append(((x, y), (x + 900 * np.cos(ways[b]), y + 900 * np.sin(ways[b]), z[I[a], J[a]] + up - 190))); score[np.hypot(I - I[a], J - J[a]) * cell < 1500] = -9
    return out


def joined(to, sizes, every=2):
    """the whole land from above and as birds see it, and the steps where pieces meet (how many seams, and the biggest step in m)"""
    from ground_look import colours, picture, view
    M = {(i, j): gq.Made(f'{to}/{x}_{z}') for i, (z, _) in enumerate(sizes) for j, (x, _) in enumerate(sizes) if os.path.exists(f'{to}/{x}_{z}/ground.json')}; n = sum(k for _, k in sizes) * 512; rows, step = {}, [0.]; m = MARGIN
    big = {k: np.zeros((n // every, n // every), 'f4') for k in ('z', 'water', 'bare', 'flow')}
    for (i, j), g in M.items():
        (z, a), (x, b) = sizes[i], sizes[j]
        for k in big: big[k][z * 512 // every:(z + a) * 512 // every, x * 512 // every:(x + b) * 512 // every] = g.table(k)[m:m + a * 512:every, m:m + b * 512:every]
        for other, mine, its in (((i, j + 1), np.s_[m:m + a * 512 + 1, m + b * 512], np.s_[m:m + a * 512 + 1, m]), ((i + 1, j), np.s_[m + a * 512, m:m + b * 512 + 1], np.s_[m, m:m + b * 512 + 1])):
            if other in M: step.append(float(np.abs(g.table('z')[mine] - M[other].table('z')[its]).max()))
    f = dict(big, dx=float(every), X=np.arange(n // every) * float(every), Z=np.arange(n // every) * float(every)); ready = colours(f); picture(np.moveaxis(ready[0], 0, -1)).save(f'{to}/land.png'); q = n // every // 4
    corner = min(((i, j) for i in (.1, .9) for j in (.1, .9)), key=lambda c: f['z'][int(c[0] * 3.9) * q:int(c[0] * 3.9) * q + q, int(c[1] * 3.9) * q:int(c[1] * 3.9) * q + q].mean()); places = [((corner[1] * n, corner[0] * n), ((1.1 - corner[1]) * .8 * n + .05 * n, (1.1 - corner[0]) * .8 * n + .05 * n), 420.)] + [(eye, look, 40.) for eye, look in over(f, 3)]
    for i, (eye, look, high) in enumerate(places): view(f, eye, look, up_=high, ready=ready, line=0, far=9000., fog=12000.).save(f'{to}/land_{i + 1}.png')
    return len(step) - 1, max(step)


def main(a):
    o = dict(x.split('=') for x in a if '=' in x); name, *place = [x for x in a if '=' not in x]; n, seed, hands = int(o.get('n', 13)), int(o.get('seed', 7)), int(o.get('hands', 2)); at = [int(v) for v in o['at'].split(',')] if 'at' in o else None
    row, col = [int(v) for v in place[:2]] if place else (0, 0); to = o.get('to', f'{MINE}/{name}/land/' + ('_'.join(map(str, at)) if at else f'{row}_{col}')); sizes = parts(n, int(o.get('piece', 3))); t0 = time.time(); others = [x for x in o.get('beside', '').split(',') if x]
    folder = lambda i, j: f'{to}/{sizes[j][0]}_{sizes[i][0]}'; round_ = lambda i, j: [folder(i + p, j + q) for p in (-1, 0, 1) for q in (-1, 0, 1) if (p or q) and 0 <= i + p < len(sizes) and 0 <= j + q < len(sizes) and os.path.exists(folder(i + p, j + q) + '/ground.json')]
    if 'do' in o: i, j = map(int, o['do'].split(',')); return one(to, i, j, sizes, others + round_(i, j))
    if not os.path.exists(f'{to}/land.pkl'): whole(name, row, col, n, seed, to, at)
    todo = [(i, j) for i in range(len(sizes)) for j in range(len(sizes))]
    if 'only' in o: x, z = map(int, o['only'].split(',')); todo = [(i, j) for i, j in todo if sizes[i][0] <= z < sum(sizes[i]) and sizes[j][0] <= x < sum(sizes[j])]
    for kind in ((0, 0), (0, 1), (1, 0), (1, 1)):              # pieces of one kind never touch, so some can be made at the same time
        now = [p for p in todo if (p[0] % 2, p[1] % 2) == kind and ('only' in o or not os.path.exists(folder(*p) + '/ground.json'))]
        while now:
            jobs = [subprocess.Popen([sys.executable, os.path.abspath(__file__), *a, f'do={i},{j}', f'to={to}'], env=dict(os.environ, NUMBA_NUM_THREADS=str(max(1, os.cpu_count() // hands)))) for i, j in now[:hands]]; now = now[hands:]
            for p in jobs:
                if p.wait(): sys.exit('a piece could not be made')
    far_land(to, sizes); k, most = joined(to, sizes); told = pickle.load(open(f'{to}/land.pkl', 'rb'))['told']; json.dump(dict(told, pieces=len(todo), seams=k, biggest_step=most, seconds=round(time.time() - t0)), open(f'{to}/land.json', 'w'), indent=1); print(f'{to}: {time.time() - t0:.0f} s, {k} seams, biggest step {most} m')
    from steps.s7_piece import land                             # soil, damp and sun know no pieces: once for the whole land
    if o.get('soil') != 'no' and all(World(told['world']).has(v) for v in ('temp', 'rain', 'height')): land(to)


if __name__ == '__main__': main(sys.argv[1:])
