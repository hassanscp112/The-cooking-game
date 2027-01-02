"""64 x 64 numbers in an order in which the first so many of them always lie as evenly as they can and never in rows (void and cluster, Ulichney 1993). What comes or goes dot by dot goes by
them: no grid can be seen, as there can with the usual table of 4 x 4. Prints them for globe.gd:   noise.py"""
import base64
import numpy as np
N, S = 64, 1.9
y, x = np.mgrid[:N, :N]; d = np.minimum(x, N - x) ** 2 + np.minimum(y, N - y) ** 2; G = np.exp(-d / (2 * S * S))
at = lambda k: np.roll(G, (k // N, k % N), (0, 1))
r = np.random.default_rng(3); on = np.zeros(N * N, bool); on[r.choice(N * N, N * N // 10, False)] = True
e = sum(at(k) for k in np.flatnonzero(on)).ravel()
while True:                                                  # the first tenth: take one from the tightest place and put it into the widest gap, until that is the same place
    c = np.argmax(np.where(on, e, -1e9)); on[c] = False; e -= at(c).ravel(); v = np.argmin(np.where(on, 1e9, e)); on[v] = True; e += at(v).ravel()
    if v == c: break
rank = np.zeros(N * N, int); first = on.copy(); e0 = e.copy()
for k in range(on.sum() - 1, -1, -1):
    c = np.argmax(np.where(on, e, -1e9)); on[c] = False; e -= at(c).ravel(); rank[c] = k
on, e = first, e0
for k in range(on.sum(), N * N):
    v = np.argmin(np.where(on, 1e9, e)); on[v] = True; e += at(v).ravel(); rank[v] = k
print(base64.b64encode((rank * 256 // (N * N)).astype('u1').tobytes()).decode())
