"""Every narrow water of a land as a line: which way it runs, how it bends, where it rushes. The camp's brook had that by hand from ../floor/wood.py, here it is the same rule for all.

    python3 brooks.py LAND.npz OUT.npz          # LAND.npz: z, water, flow of the whole land, a number a metre (ground.py)

OUT: P (x, z every metre along), RUN (which way), turn (how it bends, + to the right), half (metres to its bank), line (number of the line), along (metres from its spring),
and by squares of 2 m: bend, rush, run."""
import sys, time
import numpy as np, numba as nb
from scipy import ndimage as nd
from scipy.spatial import cKDTree
from skimage.morphology import skeletonize
t0 = time.time(); say = lambda *a: print("%5.1f s" % (time.time() - t0), *a, flush=True)
BROAD = 13.                                                  # wider than twice this it is a lake or the sea
f = np.load(sys.argv[1]); z, water = f["z"], f["water"]; n = z.shape[0]
wet = np.isfinite(water) & (water > z - .02)
half = nd.distance_transform_edt(wet).astype("f4")
core = nd.distance_transform_edt(~(half > BROAD)) < BROAD + 2  # the broad waters, given back their width
bone = skeletonize(wet) & ~core; say("bones", bone.sum())


@nb.njit
def count(b):
    n = b.shape[0]; o = np.zeros(b.shape, np.int8)
    for i in range(1, n - 1):
        for j in range(1, n - 1):
            if b[i, j]:
                o[i, j] = b[i - 1:i + 2, j - 1:j + 2].sum() - 1
    return o


@nb.njit
def trace(b, c):
    """lines from end to end or from fork to fork"""
    n = b.shape[0]; done = np.zeros(b.shape, np.bool_); I, J, L = [0], [0], [-1]; k = 0
    for turn in range(2):
        for i in range(1, n - 1):
            for j in range(1, n - 1):
                if not b[i, j] or done[i, j] or (turn == 0 and c[i, j] == 2):
                    continue
                for a in range(-1, 2):
                    for e in range(-1, 2):
                        y, x = i + a, j + e
                        if (a == 0 and e == 0) or not b[y, x] or done[y, x] or (turn == 0 and c[y, x] != 2):
                            continue
                        I.append(i); J.append(j); L.append(k); py, px = i, j
                        while True:
                            I.append(y); J.append(x); L.append(k)
                            if c[y, x] != 2:
                                break
                            done[y, x] = True; found = False
                            for straight in (1, 2):
                                for u in range(-1, 2):
                                    for v in range(-1, 2):
                                        if abs(u) + abs(v) != straight or found: continue
                                        q, r = y + u, x + v
                                        if b[q, r] and not done[q, r] and not (q == py and r == px) and max(abs(q - i), abs(r - j)) > 0:
                                            found = True; ny, nx = q, r
                            if not found:
                                break
                            py, px, y, x = y, x, ny, nx
                        k += 1
                done[i, j] = True
    return np.array(I[1:]), np.array(J[1:]), np.array(L[1:])


I, J, L = trace(bone, count(bone)); say("lines", L.max() + 1)
ok = np.isfinite(water); near = nd.distance_transform_edt(~ok, return_distances=False, return_indices=True); level = nd.gaussian_filter(water[near[0], near[1]], 2); del near
P, RUN, TURN, HALF, LINE, ALONG, RIFF, LEVEL = [], [], [], [], [], [], [], []
unit = lambda v: v / np.maximum(np.hypot(*v.T), 1e-9)[:, None]
k = 0
for a, b in zip(np.searchsorted(L, np.arange(L.max() + 1)), np.r_[np.searchsorted(L, np.arange(1, L.max() + 1)), len(L)]):
    p = np.c_[J[a:b], I[a:b]] + .5
    if len(p) < 14:
        continue
    l = level[I[a:b], J[a:b]]; e = max(3, len(l) // 6)
    if l[:e].mean() < l[-e:].mean():
        p = p[::-1]
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]; u = np.arange(0, s[-1], 1.)
    p = np.stack([nd.gaussian_filter1d(np.interp(u, s, p[:, q]), 3.5, mode="nearest") for q in (0, 1)], 1)
    r = unit(np.gradient(p, axis=0)); t = nd.gaussian_filter1d(r[:, 0] * np.gradient(r[:, 1]) - r[:, 1] * np.gradient(r[:, 0]), 4)
    w = half[p[:, 1].astype(int).clip(0, n - 1), p[:, 0].astype(int).clip(0, n - 1)]; h = level[p[:, 1].astype(int).clip(0, n - 1), p[:, 0].astype(int).clip(0, n - 1)]
    steep = -np.gradient(nd.gaussian_filter1d(h, 4)); keep = []
    for q in np.flatnonzero(np.diff(np.sign(t)) != 0):       # shallow between two bends, deep in them
        if (not keep or q - keep[-1] > 16 + 2 * w[q]) and w[q] < 9:
            keep.append(q)
    q = np.zeros(len(p)); q[keep] = 1
    P.append(p); RUN.append(r); TURN.append(t); HALF.append(w); LINE.append(np.full(len(p), k)); ALONG.append(np.arange(len(p))); RIFF.append(q); LEVEL.append(np.clip(steep, 0, 1)); k += 1
P, RUN, TURN, HALF, LINE, ALONG, RIFF, STEEP = (np.concatenate(v).astype("f4") for v in (P, RUN, TURN, HALF, LINE, ALONG, RIFF, LEVEL))
say("brooks", k, "metres", len(P), "riffles", int(RIFF.sum()), "steepness 50 90 99 %", np.percentile(STEEP, [50, 90, 99]).round(3))
# how much it rushes along the line: round each riffle, and wherever it falls fast
rush1 = np.zeros(len(P), "f4")
for q in np.flatnonzero(RIFF):
    a, b = max(q - 12, 0), min(q + 13, len(P)); g = np.exp(-((np.arange(a, b) - q) / 3.6) ** 2) * (LINE[a:b] == LINE[q]); rush1[a:b] = np.maximum(rush1[a:b], g)
rush1 = np.maximum(rush1, np.clip((STEEP - .02) / .05, 0, 1))
g = np.argwhere(nd.binary_dilation(wet[::2, ::2] & ~core[::2, ::2], iterations=5)); q = g[:, ::-1] * 2. + 1
d, i = cKDTree(P).query(q, distance_upper_bound=26, workers=-1); ok = np.isfinite(d); g, q, d, i = g[ok], q[ok], d[ok], i[ok]; ok = d < HALF[i] + 9; g, q, i = g[ok], q[ok], i[ok]
side = -np.sign((q[:, 0] - P[i, 0]) * RUN[i, 1] - (q[:, 1] - P[i, 1]) * RUN[i, 0])
m = n // 2; bend, rush, run = np.zeros((m, m), "f4"), np.zeros((m, m), "f4"), np.zeros((m, m, 2), "f4")
bend[g[:, 0], g[:, 1]] = TURN[i] * side; rush[g[:, 0], g[:, 1]] = rush1[i]; run[g[:, 0], g[:, 1]] = RUN[i]
np.savez(sys.argv[2], P=P, RUN=RUN, turn=TURN, half=HALF, line=LINE, along=ALONG, riffle=RIFF > 0, rush1=rush1, bend=bend, rush=rush, run=run); say("saved")
