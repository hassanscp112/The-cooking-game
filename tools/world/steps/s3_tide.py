"""Tides, for step 3: the pull of moon and sun on the real shape of the sea. Makes the layer tide (m between low and high water at spring tide).

Way: Laplace's tidal equations for a thin sheet of water on the turning globe. Each tide is a wave with a known beat, so nothing has to be stepped through time: for every beat one large
set of equations gives height and time of the high water everywhere at once (as in Egbert and Erofeeva's models). Four beats: moon and sun twice a day (M2, S2), and once a day (K1, O1).
 - Friction at the bottom grows with the square of the flow, so the set is solved a few times until flow and friction agree (Lorentz' way).
 - Over rough deep ground the tide loses strength to waves inside the sea (Jayne and St. Laurent 2001).
 - The water's own pull and the bending of the sea floor are taken in as a tenth (Accad and Pekeris 1978), the giving way of the solid Earth as the known factors.
First on 0.7 degrees until the friction is right, then on 0.35 degrees, where bays and narrow seas swing the tide up."""
import numpy as np
from numba import njit
from scipy.sparse import coo_matrix, diags
from scipy.sparse.linalg import splu

G, R, OMEGA = 9.81, 6.371e6, 7.292e-5
#          degrees an hour, pull in m, how much of it is left on the solid Earth that gives way too, times a day
WAVES = {'M2': (28.984104, .242334, .693, 2), 'S2': (30., .112841, .693, 2), 'K1': (15.041069, .141565, .736, 1), 'O1': (13.943036, .100514, .695, 1)}
BOTTOM = .003                  # -       friction at the bottom
INSIDE = 1.7                   # -       strength of the loss to waves inside the sea
OWN = .1                       # -       the water's own pull and the bending of the sea floor under it
SHALLOW = 8.                   # m       no cell counts as shallower
OPEN = .35                     # -       a cell is sea when so much of it is


@njit(cache=True)
def sheet(Hu, Hv, ru, rv, dx, dxv, dy, fu, fv):
    """What flows out of every cell for a hill of water in every cell: rows, columns, values. Each side takes the mean slope of the four sides across it for the turning of the Earth."""
    n, m = Hu.shape; most = n * m * 40; I = np.empty(most, np.int32); J = np.empty(most, np.int32); X = np.empty(most, np.complex64); q = 0
    for j in range(n):
        for i in range(m):
            a = (i + 1) % m; b = (i - 1) % m; me = j * m + i; east = j * m + a; north = me + m
            if Hu[j, i] > 0:
                r = ru[j, i]; d = r * r + fu[j] ** 2; w = Hu[j, i] * dy; c0, c1 = Hv[j, i] > 0, Hv[j, a] > 0; c2, c3 = (Hv[j - 1, i] > 0, Hv[j - 1, a] > 0) if j else (False, False); c = max(c0 * 1 + c1 + c2 + c3, 1); t = w * fu[j] / d / c / dy
                for on, v, lo, hi in ((True, w * r / d / dx[j], me, east), (c0, t, me, north), (c1, t, east, east + m), (c2, t, me - m, me), (c3, t, east - m, east)):
                    if on:
                        for row, s in ((me, 1.), (east, -1.)):
                            I[q] = row; J[q] = lo; X[q] = s * v; I[q + 1] = row; J[q + 1] = hi; X[q + 1] = -s * v; q += 2
            if Hv[j, i] > 0:
                r = rv[j, i]; d = r * r + fv[j] ** 2; w = Hv[j, i] * dxv[j]; c0, c1, c2, c3 = Hu[j, i] > 0, Hu[j, b] > 0, Hu[j + 1, i] > 0, Hu[j + 1, b] > 0; c = max(c0 * 1 + c1 + c2 + c3, 1); t = -w * fv[j] / d / c
                for on, v, lo, hi in ((True, w * r / d / dy, me, north), (c0, t / dx[j], me, east), (c1, t / dx[j], j * m + b, me), (c2, t / dx[j + 1], north, east + m), (c3, t / dx[j + 1], north - i + b, north)):
                    if on:
                        for row, s in ((me, 1.), (north, -1.)):
                            I[q] = row; J[q] = lo; X[q] = s * v; I[q + 1] = row; J[q + 1] = hi; X[q + 1] = -s * v; q += 2
    return I[:q], J[:q], X[:q]


@njit(cache=True)
def speed(E, Hu, Hv, ru, rv, dx, dy, fu, fv):
    """The flow through the sides that belongs to the heights E."""
    n, m = E.shape; A = np.zeros((n, m), np.complex64); B = np.zeros((n, m), np.complex64); U = np.zeros((n, m), np.complex64); V = np.zeros((n, m), np.complex64)
    for j in range(n):
        for i in range(m):
            if Hu[j, i] > 0: A[j, i] = -G * (E[j, (i + 1) % m] - E[j, i]) / dx[j]
            if Hv[j, i] > 0: B[j, i] = -G * (E[j + 1, i] - E[j, i]) / dy
    for j in range(n):
        for i in range(m):
            a = (i + 1) % m; b = (i - 1) % m
            if Hu[j, i] > 0:
                s = B[j, i] + B[j, a]; c = (Hv[j, i] > 0) * 1 + (Hv[j, a] > 0)
                if j: s += B[j - 1, i] + B[j - 1, a]; c += (Hv[j - 1, i] > 0) * 1 + (Hv[j - 1, a] > 0)
                U[j, i] = (ru[j, i] * A[j, i] + fu[j] * s / max(c, 1)) / (ru[j, i] ** 2 + fu[j] ** 2)
            if Hv[j, i] > 0:
                s = A[j, i] + A[j, b] + A[j + 1, i] + A[j + 1, b]; c = (Hu[j, i] > 0) * 1 + (Hu[j, b] > 0) + (Hu[j + 1, i] > 0) + (Hu[j + 1, b] > 0)
                V[j, i] = (rv[j, i] * B[j, i] - fv[j] * s / max(c, 1)) / (rv[j, i] ** 2 + fv[j] ** 2)
    return U, V


def halves(j, i):
    """An order in which a set of equations on a map is solved quickly: the map is cut in halves again and again, the cuts come last (George's nested dissection)."""
    out = []; todo = [(np.flatnonzero(i == 0), None)]; rest = np.flatnonzero(i > 0); todo = [('last', todo[0][0]), ('cut', rest)]
    while todo:
        kind, c = todo.pop()
        if kind == 'last' or len(c) < 40: out.append(c); continue
        a = j[c] if np.ptp(j[c]) > np.ptp(i[c]) else i[c]; h = int(np.median(a)); todo += [('last', c[a == h]), ('cut', c[a > h]), ('cut', c[a < h])]
    return np.concatenate(out)


class Sheet:
    def __init__(self, depth, rough, n):
        """depth: m, 0 on land, rows from the south. rough: m, unevenness of the sea floor."""
        m = 2 * n; self.n, self.m = n, m; self.wet = depth > 0; D = np.where(self.wet, np.maximum(depth, SHALLOW), 0); p = np.pi / n; phi = (np.arange(n) + .5) * p - np.pi / 2; pv = phi + p / 2
        side = lambda a, b: np.where((a > 0) & (b > 0), .5 * np.minimum(a, b) + .25 * (a + b), 0); N = np.zeros_like(D); N[:-1] = D[1:]; self.Hu, self.Hv = side(D, np.roll(D, -1, 1)), side(D, N)
        c, cv = np.cos(phi), np.maximum(np.cos(pv), 0); self.dx, self.dxv, self.dy = R * c * p, R * cv * p, R * p; self.fu, self.fv = 2 * OMEGA * np.sin(phi), 2 * OMEGA * np.sin(pv)
        k = np.where(D > 500, INSIDE * .5 * 2 * np.pi / 1e4 * rough ** 2 * 5.24e-3 * np.exp(-D / 1300.) / np.maximum(D, 1), 0)                                   # 1/s
        self.ku, self.kv = .5 * (k + np.roll(k, -1, 1)), k; self.bu, self.bv = np.full((n, m), 1e-5) * (self.Hu > 0), np.full((n, m), 1e-5) * (self.Hv > 0)
        self.lam = (np.arange(m) + .5) * p - np.pi; self.phi = phi; c = np.flatnonzero(self.wet.ravel()); self.cells = c[halves(*np.divmod(c, m))]; self.area = np.repeat(self.dx * self.dy, m)[self.cells]

    def wave(self, name):
        """Height of one tide everywhere, as complex numbers: size, and time of the high water. Also its flow."""
        rate, pull, left, d = WAVES[name]; w = np.radians(rate) / 3600; ru, rv = 1j * w + self.ku + self.bu + 1e-6, 1j * w + self.kv + self.bv + 1e-6; g = (self.Hu, self.Hv, ru, rv, self.dx, self.dxv, self.dy, self.fu, self.fv)
        I, J, X = sheet(*g); N = self.n * self.m; k = np.full(N, -1, 'i4'); k[self.cells] = np.arange(len(self.cells)); L = coo_matrix((X.astype('c16'), (k[I], k[J])), (len(self.cells),) * 2).tocsc() * G
        eq = (pull * left * (np.cos(self.phi) ** 2 if d == 2 else np.sin(2 * self.phi))[:, None] * np.exp(1j * d * self.lam)[None]).ravel()[self.cells]
        A = (L * (1 - OWN) + diags(1j * w * self.area)).tocsc(); s = 1 / np.sqrt(np.abs(A.diagonal())); S = diags(s)
        x = s * splu((S @ A @ S).tocsc(), permc_spec='NATURAL', diag_pivot_thresh=.001, options=dict(SymmetricMode=True)).solve(s * (L @ eq)); E = np.zeros(N, 'c16'); E[self.cells] = x; E = E.reshape(self.n, self.m)
        drive = np.zeros(N, 'c16'); drive[self.cells] = (1 - OWN) * x - eq; return E, *speed(drive.reshape(self.n, self.m), self.Hu, self.Hv, ru, rv, self.dx, self.dy, self.fu, self.fv)

    def rub(self, U, V, mix=.6):
        """Friction that goes with this flow."""
        u, v = np.abs(U) ** 2, np.abs(V) ** 2; vu = .25 * (v + np.roll(v, -1, 1)); vu[1:] += .25 * (v + np.roll(v, -1, 1))[:-1]; uv = .25 * (u + np.roll(u, 1, 1)); uv[:-1] += .25 * (u + np.roll(u, 1, 1))[1:]
        f = lambda s, H: np.where(H > 0, 8 / (3 * np.pi) * BOTTOM * np.sqrt(s) * 1.15 / np.maximum(H, 1), 0); a, b = f(u + vu, self.Hu), f(v + uv, self.Hv)               # the other tides run too: 15 % more
        self.bu, self.bv = self.bu * (1 - mix) + a * mix, self.bv * (1 - mix) + b * mix


def floor(height, land, n):
    """Depth and unevenness on n rows from the south."""
    from scipy.ndimage import uniform_filter, label
    h = np.asarray(height, 'f8')[::-1]; sea = (land == 0)[::-1]; z = np.where(sea, np.maximum(-h, 1), 0); k = h.shape[0] // n; box = lambda a: a.reshape(n, k, 2 * n, k).mean((1, 3))
    q = np.where(sea, -h, 0); mean = uniform_filter(q, (3, 5), mode=('nearest', 'wrap')); var = uniform_filter(q * q, (3, 5), mode=('nearest', 'wrap')) - mean ** 2; rough = np.sqrt(np.maximum(var, 0)) * .5
    share = box(sea * 1.); deep = np.where(share >= OPEN, box(z) / np.maximum(share, .01), 0); lab, c = label(np.pad(deep > 0, ((0, 0), (n, n)), mode='wrap')); size = np.bincount(lab.ravel()); size[0] = 10 ** 9
    return np.where(size[lab][:, n:-n] < 80, 0, deep), np.sqrt(box(rough ** 2))                                                    # puddles cut off by the coarse map are no sea: they take the tide of the coast beside them


def grow(a, k=2): return np.repeat(np.repeat(a, k, 0), k, 1)


def threads(k):
    """How many threads the algebra below scipy may use. -> as many as before. The pieces here are small: with more than one they only wait for each other, minutes long when the machine is busy."""
    import ctypes, glob, os, scipy
    was = k
    for f in glob.glob(os.path.dirname(scipy.__file__) + '.libs/*openblas*'):
        try: q = ctypes.CDLL(f); was = q.scipy_openblas_get_num_threads(); q.scipy_openblas_set_num_threads(k)
        except (OSError, AttributeError): pass
    return was


def tides(height, land, rounds=5, tell=None):
    """-> range at spring tide on grid f (rows from the north), {wave: size in m} on the same grid."""
    from scipy.ndimage import distance_transform_edt, map_coordinates
    from concurrent.futures import ThreadPoolExecutor
    n = height.shape[0] // 4; was = threads(1); c = Sheet(*floor(height, land, n), n)
    for k in range(rounds):
        E, U, V = c.wave('M2'); c.rub(U, V, 1. if k < 1 else .6)
        if tell: tell(k, 'M2 mean', np.sqrt((np.abs(E[c.wet]) ** 2).mean()), 'largest', np.abs(E).max())
    F = Sheet(*floor(height, land, 2 * n), 2 * n); F.bu, F.bv = grow(c.bu * c.Hu) / np.maximum(F.Hu, 1), grow(c.bv * c.Hv) / np.maximum(F.Hv, 1); E, U, V = F.wave('M2'); F.rub(U, V, .8)
    with ThreadPoolExecutor(4) as ex: amp = dict(zip(WAVES, ex.map(lambda k: np.abs(F.wave(k)[0]), WAVES)))
    threads(was)
    p = 64; i = distance_transform_edt(~np.pad(F.wet, ((0, 0), (p, p)), mode='wrap'), return_distances=False, return_indices=True); H_ = height.shape[0]
    Y, X = np.meshgrid(np.clip((np.arange(H_) + .5) / 2 - .5, 0, 2 * n - 1), (np.arange(2 * H_) + .5) / 2 - .5 + p, indexing='ij')
    out = {k: map_coordinates(np.pad(v, ((0, 0), (p, p)), mode='wrap')[tuple(i)], [Y, X], order=1)[::-1] for k, v in amp.items()}
    return 2 * np.hypot(out['M2'] + out['S2'], out['K1'] + out['O1']), out
