"""The moving sea of step 3: layers of water on a globe, pushed by the wind and by their own weight. Used by s3_heat.py.

Way: a frictional geostrophic ocean with a little inertia, the kind of model used for long climate runs (GOLDSTEIN, CLIMBER-X), here on 1.4 degrees and 17 layers.
 - The weight of warm/cold and fresh/salt water gives the pressure at every depth; pressure, wind, the turning of the Earth and friction give the currents.
   So gyres, strong currents on the east sides of continents, cold water welling up where the wind drives the sea off the coast, and the slow overturning come out by themselves.
 - Mass is kept exactly: the height of the sea is solved so that what flows into a column flows out of it (one sparse matrix, factorised once; islands need nothing special).
 - Heat and salt are carried by a flux-limited scheme, mixed along layers of equal weight (Gent-McWilliams and Redi, both with the same number), a little across them.
 - The wind and cooling stir the top of the sea (Kraus-Turner), sunlight warms the upper tens of metres, heavy water sinks.
 - Eddies too small for the grid push the water along the steep edges of the continents (Neptune effect, Holloway 1992): friction pulls the currents to that flow instead of to rest. It brings the warm water to Norway.
 - Close to the equator the turning of the Earth no longer holds the flow: more friction there, and great waves that mix its top with the water north and south.
 - Coasts: each face between two cells knows from the fine map how wide and how deep the passage is, so Panama stays shut and Gibraltar open.
Arrays are [row from the SOUTH, layer from the top, column]. Times in seconds, lengths in metres, salt as the difference to 35."""
import numpy as np
from numba import njit, prange
from scipy.sparse import coo_matrix
from scipy.sparse.linalg import splu
from scipy.ndimage import label

R, OMEGA, G, RHO, CP = 6.371e6, 7.292e-5, 9.81, 1026., 3990.
DZ = np.array([10, 10, 11, 13, 17, 23, 32, 45, 65, 95, 140, 210, 320, 480, 700, 1000, 1300.])      # thickness of the layers, m
DAY = 86400.

FRICTION = 1 / (20. * DAY)     # 1/s    how fast a current dies when nothing drives it (more in the narrow cells near the poles)
SIDE = (3.e4, 2., 1.)         # m2/s, -, -   friction between currents side by side (eddies): makes the strong currents along the east sides of continents as narrow as the cells can hold; less near the poles, by this power of cos(latitude); how freely water slides along a coast (0 it sticks, 1 freely)
EDGE = 1.3e4                      # m      eddies push the water along the steep edges of the continents, shallow water on its right (left in the south): how strongly, as a length (Holloway 1992; Eby and Holloway 1994 took 3 to 12 km)
GLIDE = (.9, 6.)                # -, degrees   close to the equator eddies lie along it and hardly rub the currents from north and south: so much less of this friction there, how far (Large and others 2001). Without it there is no undercurrent, which feeds the upwelling with warm water from the west
FLOOR = (1e-3, 2.5e-3)          # m/s, -   friction at the sea floor: drag of .003 times the .3 m/s of tides and eddies; divided by the depth it is small in the deep and holds shallow seas fast; and the drag of the current itself, which grows with its speed and keeps narrow straits from running wild
WAIST = (11., 5.)             # -, degrees   so much more of it close to the equator, where the turning of the Earth doesn't hold the flow (Edwards and others 1998); how far from it
INERTIA = 5.                   # -      water is made this much more sluggish, so that longer steps are possible; the mean does not change
PUSH = (1.5, 20., 150.)        # -, m, m   the wind pushes the water down to this many times the depth it has stirred, at least, at most
ALONG = 600.                   # m2/s   mixing along layers of equal weight (eddies)
RIPPLE = (.5, 70., 3.)         # -, degrees, degrees   near the poles the grid cannot see currents that turn round from row to row: so much of such ripples is taken out in a step (none of anything wider), from which latitude on, over how many degrees. Without it they stir the cold fresh top of a polar sea away and its ice melts
WAVES = (4., 6., 120.)         # -, degrees, m   the currents at the equator break up into great waves, which bring warm water to the cold tongue from both sides: so much more mixing along there, how far from the equator, how deep
SHELF = (4., 60.)              # -, m   tides and storms stir shallow seas: so much more mixing along, fading with the depth
ACROSS = (1.5e-5, 1.2e-4)      # m2/s   mixing across them, near the top and in the deep
TEAR = 5.e-3                   # m2/s   mixing where currents slide over each other fast enough to tear the layers (Pacanowski and Philander 1981)
SLOPE = .004                   # -      steepest slope of these layers that is still followed
STIR = .6                      # -      how much of the wind's work goes into stirring the top (m0 of Kraus and Turner)
STIR_FADE = (.4, 15., 200.)     # -, m, m   how deep that work reaches: this share of the length (friction speed of the wind in the water) / (turning of the Earth), so deep in the hot belt, shallow in the summers of the north; at least, at most
BRINE = (.4, 6.)               # kg/m3, -   the salt that freezing sea ice leaves behind sinks in thin threads without stirring the top, down to where the water is this much heavier; most of it stays near there, by this power of the depth (Nguyen and others 2009)
SUN_DEEP = (.67, 1., 17.)       # clear water (Jerlov IB): share that stays at the top, its depth, depth of the rest in m


def coarse(height, land, n):
    """Coarse cells and the passages between them out of the fine map. -> depth (n, 2n) [0 = land], ax, ay (n, layers, 2n): share of the east and of the north side that is open."""
    sea = (land == 0)[::-1]; z = np.maximum(-height[::-1], 27.) * sea                 # shallow water counts as 27 m: three layers
    f = height.shape[0] // n; m = 2 * n; zc = np.cumsum(DZ); mid = zc - DZ / 2
    main = np.zeros(sea.shape, bool); depth = np.zeros((n, m))
    for j in range(n):
        for i in range(m):
            b = sea[j * f:j * f + f, i * f:i * f + f]
            if not b.any(): continue
            lab, k = label(b)
            if k > 1: b = lab == np.bincount(lab.ravel())[1:].argmax() + 1
            if b.mean() < .3: continue
            main[j * f:j * f + f, i * f:i * f + f] = b; depth[j, i] = max(z[j * f:j * f + f, i * f:i * f + f][b].mean(), 27.)
    zz = z * main
    e = np.minimum(zz[:, f - 1::f], np.roll(zz, -1, 1)[:, f - 1::f])                       # depth of the passage for every fine row
    ax = (e.reshape(n, f, 1, m) > mid[None, None, :, None]).mean(1)
    q = np.zeros((n * f, m * f)); q[:-1] = np.minimum(zz[:-1], zz[1:]); q = q[f - 1::f]
    ay = (q.reshape(n, 1, m, f) > mid[None, :, None, None]).mean(-1)
    k = np.maximum((depth[..., None] > mid).sum(-1), (depth > 0) * 3)                          # shelves have at least three layers
    wet = np.arange(len(DZ))[None, :, None] < k[:, None, :]
    shelf = np.arange(len(DZ))[None, :, None] < 3
    for a, w2, full in ((ax, np.roll(wet, -1, 2), None), (ay, np.concatenate([wet[1:], np.zeros_like(wet[:1])]), None)):
        top = a[:, :1]; a[:] = np.where(shelf, np.maximum(a, top), a) * (wet & w2)
    return depth, k, ax.astype('f4'), ay.astype('f4')


@njit(cache=True)
def weight(t, s, z):                                            # kg/m3 above 1000 (Winton and Sarachik 1993), with the greater softness of cold water under pressure
    return 28. - .0559 * t + .7968 * s - .0063 * t * t + 3.7315e-5 * t * t * t - 2.5e-5 * t * z * (z > 0)


@njit(parallel=True, fastmath=True, error_model='numpy', cache=True)
def press(T, S, K, P, dz):
    n, l, m = T.shape
    for j in prange(n):
        for i in range(m):
            p = 0.; last = 0.
            for k in range(K[j, i]):
                z = 0.
                r = weight(T[j, k, i], S[j, k, i], z) - 27.; h = dz[k]
                p += G / RHO * .5 * (last * (dz[k - 1] if k else 0.) + r * h); last = r
                P[j, k, i] = p


@njit(parallel=True, fastmath=True, error_model='numpy', cache=True)
def push(P, U, V, tx, ty, ax, ay, K, dx, dy, fcu, fcv, ru, rv, mu, mv, hmix, top, lo, hi, much, side, slip, drag, wk, GX, GY, IX, IY):
    """What drives the water at every face: slope of the pressure, wind, and the swing it still has."""
    n, l, m = P.shape
    for j in prange(n):                                              # the push fades downwards and ends where the stirred water ends
        for i in range(m):
            d = min(max(much * hmix[j, i], lo), hi); below = 1.
            for k in range(l): x = max(1. - top[k + 1] / d, 0.); x *= x; wk[j, k, i] = (below - x) / (top[k + 1] - top[k]) / RHO; below = x
    for j in prange(n):
        xx = min(side[j], .1 * mu[j] * dx[j] ** 2) / dx[j] ** 2; xy = side[j] / dy ** 2
        for k in range(l):
            for i in range(m):
                a = i + 1 if i + 1 < m else 0; b = i - 1 if i else m - 1; u = U[j, k, i]; v = V[j, k, i]; iu = mu[j] - min(drag[j, i] * abs(u), .5 * mu[j]); iv = mv[j] - min(drag[j, i] * abs(v), .5 * mv[j]); IX[j, k, i] = iu * u; IY[j, k, i] = iv * v
                GX[j, k, i] = (-(P[j, k, a] - P[j, k, i]) / dx[j] + .5 * (tx[j, i] * wk[j, k, i] + tx[j, a] * wk[j, k, a]) + iu * u + xx * (U[j, k, a] + U[j, k, b] - 2. * u) + xy * ((U[j + 1, k, i] if j + 1 < n and ax[j + 1, k, i] > 0 else slip * u) + (U[j - 1, k, i] if j and ax[j - 1, k, i] > 0 else slip * u) - 2. * u)) if ax[j, k, i] > 0 else 0.
                GY[j, k, i] = (-(P[j + 1, k, i] - P[j, k, i]) / dy + .5 * (ty[j, i] * wk[j, k, i] + ty[j + 1, i] * wk[j + 1, k, i]) + iv * v + xx * ((V[j, k, a] if ay[j, k, a] > 0 else slip * v) + (V[j, k, b] if ay[j, k, b] > 0 else slip * v) - 2. * v) + xy * (V[j + 1, k, i] + (V[j - 1, k, i] if j else 0.) - 2. * v)) if ay[j, k, i] > 0 else 0.


@njit(parallel=True, fastmath=True, error_model='numpy', cache=True)
def smooth(C, o, share):
    """Takes out what changes its sign from row to row (fourth difference across the rows). o: open faces."""
    n, l, m = C.shape
    for k in prange(l):
        d = np.zeros((n, m))
        for j in range(n):
            if share[j] == 0 and (j == 0 or share[j - 1] == 0) and (j == n - 1 or share[j + 1] == 0): continue
            for i in range(m):
                if o[j, k, i] > 0: d[j, i] = (C[j + 1, k, i] - C[j, k, i] if j + 1 < n and o[j + 1, k, i] > 0 else 0.) + (C[j - 1, k, i] - C[j, k, i] if j and o[j - 1, k, i] > 0 else 0.)
        for j in range(n):
            if share[j] == 0: continue
            for i in range(m):
                if o[j, k, i] > 0: C[j, k, i] -= share[j] / 16. * ((d[j + 1, i] - d[j, i] if j + 1 < n and o[j + 1, k, i] > 0 else 0.) + (d[j - 1, i] - d[j, i] if j and o[j - 1, k, i] > 0 else 0.))


@njit(parallel=True, fastmath=True, error_model='numpy', cache=True)
def turn(GX, GY, IX, IY, U, V, ax, ay, fcu, fcv, ru, rv):
    """Push and turning of the Earth give the flow. (Each face takes the mean of the open ones of the four faces across it; for the swing IX, IY of all four, as a wall stands still: else the swing would grow without end in narrow straits.)"""
    n, l, m = GX.shape
    for j in prange(n):
        for k in range(l):
            for i in range(m):
                a = i + 1 if i + 1 < m else 0; b = i - 1 if i else m - 1
                if ax[j, k, i] > 0:
                    c = (ay[j, k, i] > 0) * 1. + (ay[j, k, a] > 0); g = GY[j, k, i] + GY[j, k, a]; s = IY[j, k, i] + IY[j, k, a]
                    if j: c += (ay[j - 1, k, i] > 0) * 1. + (ay[j - 1, k, a] > 0); g += GY[j - 1, k, i] + GY[j - 1, k, a]; s += IY[j - 1, k, i] + IY[j - 1, k, a]
                    g = (g - s) / c + .25 * s if c > 0 else 0.
                    U[j, k, i] = (ru[j, i] * GX[j, k, i] + fcu[j] * g) / (ru[j, i] * ru[j, i] + fcu[j] * fcu[j])
                else: U[j, k, i] = 0.
                if ay[j, k, i] > 0:
                    c = (ax[j, k, i] > 0) * 1. + (ax[j, k, b] > 0) + (ax[j + 1, k, i] > 0) + (ax[j + 1, k, b] > 0)
                    g = GX[j, k, i] + GX[j, k, b] + GX[j + 1, k, i] + GX[j + 1, k, b]; s = IX[j, k, i] + IX[j, k, b] + IX[j + 1, k, i] + IX[j + 1, k, b]
                    g = (g - s) / c + .25 * s if c > 0 else 0.
                    V[j, k, i] = (rv[j, i] * GY[j, k, i] - fcv[j] * g) / (rv[j, i] * rv[j, i] + fcv[j] * fcv[j])
                else: V[j, k, i] = 0.


@njit(cache=True)
def matrix(ax, ay, K, dx, dxv, dy, fcu, fcv, ru, rv, dz):
    """What a bump of the sea's height does to what flows into every column: rows, columns, values."""
    n, l, m = ax.shape; I = [0]; J = [0]; X = [0.]
    for j in range(n):
        for i in range(m):
            if K[j, i] == 0: continue
            a = (i + 1) % m; b = (i - 1) % m; me = j * m + i; other = j * m + a; north = (j + 1) * m + i
            own = 0.; c0 = 0.; c1 = 0.; c2 = 0.; c3 = 0.
            d = ru[j, i] ** 2 + fcu[j] ** 2
            for k in range(l):
                if ax[j, k, i] <= 0: continue
                q = ax[j, k, i] * dy * dz[k]; own += q * ru[j, i] / d
                o = ((ay[j, k, i] > 0) * 1., (ay[j, k, a] > 0) * 1., (ay[j - 1, k, i] > 0) * 1. if j else 0., (ay[j - 1, k, a] > 0) * 1. if j else 0.); c = sum(o)
                if c > 0: c0 += q * fcu[j] / d * o[0] / c; c1 += q * fcu[j] / d * o[1] / c; c2 += q * fcu[j] / d * o[2] / c; c3 += q * fcu[j] / d * o[3] / c
            if own > 0:                                   # flow through the east side: out of me, into the other
                for w, r, e in ((own / dx[j], me, other), (c0 / dy, me, north), (c1 / dy, other, north + a - i), (c2 / dy, me - m, me), (c3 / dy, other - m, other)):
                    if w == 0: continue
                    for row, sg in ((me, 1.), (other, -1.)):
                        I.append(row); J.append(r); X.append(sg * w); I.append(row); J.append(e); X.append(-sg * w)
            if j + 1 < n and K[j + 1, i] > 0:
                own = 0.; c0 = 0.; c1 = 0.; c2 = 0.; c3 = 0.; d = rv[j, i] ** 2 + fcv[j] ** 2
                for k in range(l):
                    if ay[j, k, i] <= 0: continue
                    q = ay[j, k, i] * dxv[j] * dz[k]; own += q * rv[j, i] / d
                    o = ((ax[j, k, i] > 0) * 1., (ax[j, k, b] > 0) * 1., (ax[j + 1, k, i] > 0) * 1., (ax[j + 1, k, b] > 0) * 1.); c = sum(o)
                    if c > 0: c0 -= q * fcv[j] / d * o[0] / c; c1 -= q * fcv[j] / d * o[1] / c; c2 -= q * fcv[j] / d * o[2] / c; c3 -= q * fcv[j] / d * o[3] / c
                if own > 0:
                    for w, r, e in ((own / dy, me, north), (c0 / dx[j], me, other), (c1 / dx[j], j * m + b, me), (c2 / dx[j + 1], north, (j + 1) * m + a), (c3 / dx[j + 1], (j + 1) * m + b, north)):
                        if w == 0: continue
                        for row, sg in ((me, 1.), (north, -1.)):
                            I.append(row); J.append(r); X.append(sg * w); I.append(row); J.append(e); X.append(-sg * w)
    return np.array(I), np.array(J), np.array(X)


@njit(parallel=True, fastmath=True, error_model='numpy', cache=True)
def gather(U, V, ax, ay, dxv, dy, dz, out):
    n, l, m = U.shape
    for j in prange(n):
        for i in range(m):
            s = 0.; b = i - 1 if i else m - 1
            for k in range(l):
                s += dz[k] * (dy * (U[j, k, i] * ax[j, k, i] - U[j, k, b] * ax[j, k, b]) + dxv[j] * V[j, k, i] * ay[j, k, i] - (dxv[j - 1] * V[j - 1, k, i] * ay[j - 1, k, i] if j else 0.))
            out[j, i] = s


@njit(parallel=True, fastmath=True, error_model='numpy', cache=True)
def addslope(E, GX, GY, ax, ay, dx, dy):
    n, l, m = GX.shape
    for j in prange(n):
        for k in range(l):
            for i in range(m):
                a = i + 1 if i + 1 < m else 0
                if ax[j, k, i] > 0: GX[j, k, i] -= (E[j, a] - E[j, i]) / dx[j]
                if ay[j, k, i] > 0: GY[j, k, i] -= (E[j + 1, i] - E[j, i]) / dy


@njit(parallel=True, fastmath=True, error_model='numpy', cache=True)
def upward(U, V, ax, ay, K, dxv, dy, dz, area, Wz):
    """Speed of the water upwards through the top of every cell."""
    n, l, m = U.shape
    for j in prange(n):
        for i in range(m):
            w = 0.; b = i - 1 if i else m - 1
            for k in range(K[j, i] - 1, -1, -1):
                w -= dz[k] / area[j] * (dy * (U[j, k, i] * ax[j, k, i] - U[j, k, b] * ax[j, k, b]) + dxv[j] * V[j, k, i] * ay[j, k, i] - (dxv[j - 1] * V[j - 1, k, i] * ay[j - 1, k, i] if j else 0.))
                Wz[j, k, i] = w
            Wz[j, 0, i] = 0.


@njit(fastmath=True, error_model='numpy', cache=True)
def face(up, me, to, c):                                       # value at a side, from the cells behind it, with van Leer's limiter; c: how much of a cell flows through in one step
    d = to - me; u = me - up
    if d * u <= 0 or c >= 1: return me
    return me + (1. - c) * d * u / (d + u)


@njit(fastmath=True, error_model='numpy', cache=True)
def calm(w, a, b, dt): q = .5 * min(a, b) / dt; return min(max(w, -q), q)


@njit(parallel=True, fastmath=True, error_model='numpy', cache=True)
def carry(C, U, V, Wz, ax, ay, K, dx, dxv, dy, dz, area, dt, khs, waves, FX, FY, new):
    """Carries heat or salt with the flow. Water that rises or sinks through more than half a layer in one step is left to `column`, which does that part implicitly."""
    n, l, m = C.shape
    for j in prange(n):
        most = .2 * dx[j] ** 2 / dt
        for k in range(l):
            for i in range(m):
                a = i + 1 if i + 1 < m else 0
                if ax[j, k, i] > 0:
                    u = U[j, k, i]
                    if u >= 0:
                        b = i - 1 if i else m - 1; x = face(C[j, k, b] if ax[j, k, b] > 0 else C[j, k, i], C[j, k, i], C[j, k, a], u * dt / dx[j])
                    else:
                        b = a + 1 if a + 1 < m else 0; x = face(C[j, k, b] if ax[j, k, a] > 0 else C[j, k, a], C[j, k, a], C[j, k, i], -u * dt / dx[j])
                    FX[j, k, i] = ax[j, k, i] * dy * (u * x - min(.5 * (khs[j, i] + khs[j, a]) + waves[j, k], most) * (C[j, k, a] - C[j, k, i]) / dx[j])
                else: FX[j, k, i] = 0.
                if ay[j, k, i] > 0:
                    v = V[j, k, i]
                    if v >= 0: x = face(C[j - 1, k, i] if j and ay[j - 1, k, i] > 0 else C[j, k, i], C[j, k, i], C[j + 1, k, i], v * dt / dy)
                    else: x = face(C[j + 2, k, i] if j + 2 < n and ay[j + 1, k, i] > 0 else C[j + 1, k, i], C[j + 1, k, i], C[j, k, i], -v * dt / dy)
                    FY[j, k, i] = ay[j, k, i] * dxv[j] * (v * x - (.5 * (khs[j, i] + khs[j + 1, i]) + waves[j, k]) * (C[j + 1, k, i] - C[j, k, i]) / dy)
                else: FY[j, k, i] = 0.
    for j in prange(n):
        for k in range(l):
            for i in range(m):
                if k >= K[j, i]: continue
                b = i - 1 if i else m - 1
                q = dz[k] * (FX[j, k, b] - FX[j, k, i] - FY[j, k, i] + (FY[j - 1, k, i] if j else 0.))
                wt = calm(Wz[j, k, i], dz[k - 1], dz[k], dt) if k else 0.; wb = calm(Wz[j, k + 1, i], dz[k], dz[k + 1], dt) if k + 1 < K[j, i] else 0.      # through the top, through the bottom
                if k: q -= area[j] * wt * (face(C[j, k + 1, i] if k + 1 < K[j, i] else C[j, k, i], C[j, k, i], C[j, k - 1, i], wt * dt / dz[k]) if wt > 0 else face(C[j, k - 2, i] if k > 1 else C[j, k - 1, i], C[j, k - 1, i], C[j, k, i], -wt * dt / dz[k - 1]))
                if k + 1 < K[j, i]: q += area[j] * wb * (face(C[j, k + 2, i] if k + 2 < K[j, i] else C[j, k + 1, i], C[j, k + 1, i], C[j, k, i], wb * dt / dz[k + 1]) if wb > 0 else face(C[j, k - 1, i] if k else C[j, k, i], C[j, k, i], C[j, k + 1, i], -wb * dt / dz[k]))
                new[j, k, i] = C[j, k, i] + dt * q / (area[j] * dz[k])


@njit(parallel=True, fastmath=True, error_model='numpy', cache=True)
def column(T, S, T2, S2, Wz, ax, ay, K, dx, dy, dz, dt, kh, smax, kv, tear, U, V, sun, heat, salt, brine, jump, power, us3, stir, fade, absorb, hmix):
    """Everything that happens up and down: eddies along slanted layers, slow mixing, sun and cold at the top, wind stirring, sinking."""
    n, l, m = T.shape
    for j in prange(n):
        a_ = np.empty(l); b_ = np.empty(l); c_ = np.empty(l); d_ = np.empty(l); e_ = np.empty(l); k3 = np.empty(l + 1); ft = np.zeros(l + 1); fs = np.zeros(l + 1); be_ = np.zeros(l + 1)
        for i in range(m):
            N = K[j, i]
            if N == 0: continue
            e = i + 1 if i + 1 < m else 0; b = i - 1 if i else m - 1; z = 0.; k3[0] = 0.; ft[0] = fs[0] = 0.
            for k in range(1, N):
                z += dz[k - 1]; h = .5 * (dz[k - 1] + dz[k]); tm = .5 * (T[j, k - 1, i] + T[j, k, i])
                al = -.0559 - .0126 * tm + 1.11945e-4 * tm * tm - 2.5e-5 * z; be = .7968
                tz = (T[j, k - 1, i] - T[j, k, i]) / h; sz = (S[j, k - 1, i] - S[j, k, i]) / h; rz = al * tz + be * sz; rz = min(rz, -1e-7)
                tx = sx = ty = sy = 0.
                for q in (k - 1, k):
                    if ax[j, q, i] > 0: tx += T[j, q, e] - T[j, q, i]; sx += S[j, q, e] - S[j, q, i]
                    if ax[j, q, b] > 0: tx += T[j, q, i] - T[j, q, b]; sx += S[j, q, i] - S[j, q, b]
                    if ay[j, q, i] > 0: ty += T[j + 1, q, i] - T[j, q, i]; sy += S[j + 1, q, i] - S[j, q, i]
                    if j and ay[j - 1, q, i] > 0: ty += T[j, q, i] - T[j - 1, q, i]; sy += S[j, q, i] - S[j - 1, q, i]
                x = max(dx[j], 4e4); tx *= .25 / x; sx *= .25 / x; ty *= .25 / dy; sy *= .25 / dy
                lx = -(al * tx + be * sx) / rz; ly = -(al * ty + be * sy) / rz; q2 = lx * lx + ly * ly
                f = kh * min(1., z / 100.) * (1. if q2 < smax * smax else smax * smax / q2)
                ft[k] = -f * 2. * (lx * tx + ly * ty); fs[k] = -f * 2. * (lx * sx + ly * sy)           # upwards
                du = .5 * (U[j, k - 1, i] + U[j, k - 1, b] - U[j, k, i] - U[j, k, b]) / h; dv = .5 * (V[j, k - 1, i] - V[j, k, i] + (V[j - 1, k - 1, i] - V[j - 1, k, i] if j else 0.)) / h
                ri = max(-G / RHO * rz, 0.) / (du * du + dv * dv + 1e-10)
                k3[k] = f * q2 + kv[k] + tear / (1. + 5. * ri) ** 2 * (1. / (1. + 5. * ri))
            k3[N] = 0.; ft[N] = fs[N] = 0.; z = 0.
            if brine[j, i] > 0:                                                                  # how deep the salt of new ice sinks
                r0 = weight(T[j, 0, i], S[j, 0, i], 0.) + jump; last = r0 - jump; D = 0.; z = .5 * dz[0]
                for k in range(1, N):
                    h = .5 * (dz[k - 1] + dz[k]); r = weight(T[j, k, i], S[j, k, i], 0.)
                    if r > r0: D = z + h * (r0 - last) / (r - last); break
                    last = r; z += h
                if D == 0: D = z + .5 * dz[N - 1]
                z = 0.
                for k in range(N): z += dz[k]; be_[k + 1] = min(z / D, 1.) ** power
                be_[N] = 1.
            for k in range(N):                                                                   # implicit, so any strength of mixing is fine
                lo = dt * k3[k] / (.5 * (dz[k - 1] + dz[k])) / dz[k] if k else 0.; hi = dt * k3[k + 1] / (.5 * (dz[k] + dz[k + 1])) / dz[k] if k + 1 < N else 0.
                src = sun[j, i] * (absorb[k] - (absorb[k + 1] if k + 1 < N else 0.))
                d = T2[j, k, i] + dt / dz[k] * (ft[k + 1] - ft[k] + src / (RHO * CP)); s = S2[j, k, i] + dt / dz[k] * (fs[k + 1] - fs[k] + brine[j, i] * (be_[k + 1] - be_[k]))
                if k == 0: d += dt / dz[0] * heat[j, i] / (RHO * CP); s += dt / dz[0] * salt[j, i]
                den = 1. + lo + hi; wt = Wz[j, k, i] - calm(Wz[j, k, i], dz[k - 1], dz[k], dt) if k else 0.; wb = Wz[j, k + 1, i] - calm(Wz[j, k + 1, i], dz[k], dz[k + 1], dt) if k + 1 < N else 0.
                den += dt / dz[k] * (max(wt, 0.) + max(-wb, 0.)); lo += dt / dz[k] * max(-wt, 0.); hi += dt / dz[k] * max(wb, 0.)
                if k: den -= lo * c_[k - 1]; d += lo * d_[k - 1]; s += lo * e_[k - 1]
                c_[k] = hi / den; d_[k] = d / den; e_[k] = s / den
            for k in range(N - 2, -1, -1): d_[k] += c_[k] * d_[k + 1]; e_[k] += c_[k] * e_[k + 1]
            # the top: wind and sinking water mix it downwards as far as their work reaches
            t = d_[0]; s = e_[0]; h = dz[0]; k = 1; fd = fade[j, i]; work = dt * stir * us3[j, i]                     # m3/s3 * s
            while k < N:
                r = weight(t, s, 0.); r2 = weight(d_[k], e_[k], 0.); dr = r2 - r
                need = .5 * G / RHO * dr * h * dz[k]                                              # work to mix the next layer in (per density, m3/s2)
                have = work * np.exp(-h / fd)
                if need <= have:
                    t = (t * h + d_[k] * dz[k]) / (h + dz[k]); s = (s * h + e_[k] * dz[k]) / (h + dz[k])
                    if need > 0: work -= need * np.exp(h / fd)
                    else: work -= .15 * need                                                       # a part of the fall of cold water helps to dig deeper
                    h += dz[k]; k += 1
                else:
                    q = have / need; w = q * dz[k] * h / (h + dz[k])                                 # only a part of the next layer
                    dt_ = d_[k] - t; ds_ = e_[k] - s; t += w * dt_ / h; s += w * ds_ / h; d_[k] -= w * dt_ / dz[k]; e_[k] -= w * ds_ / dz[k]; h += q * dz[k]; break
            hmix[j, i] = h
            for q in range(k): d_[q] = t; e_[q] = s
            for q in range(k, N - 1):                                                            # further down: only what is heavier on top of lighter
                zq = 0.
                if weight(d_[q], e_[q], zq) > weight(d_[q + 1], e_[q + 1], zq) + 1e-5:
                    p = q; hh = dz[q]; t = d_[q]; s = e_[q]; r = q + 1
                    while r < N and weight(t, s, zq) > weight(d_[r], e_[r], zq): t = (t * hh + d_[r] * dz[r]) / (hh + dz[r]); s = (s * hh + e_[r] * dz[r]) / (hh + dz[r]); hh += dz[r]; r += 1
                    for g in range(p, r): d_[g] = t; e_[g] = s
            for k in range(N): T[j, k, i] = d_[k]; S[j, k, i] = e_[k]


@njit(parallel=True, fastmath=True, error_model='numpy', cache=True)
def join(C, K, group):
    """Near the poles the cells get narrow: there neighbours are taken together, so that long steps stay possible."""
    n, l, m = C.shape
    for j in prange(n):
        g = group[j]
        if g < 2: continue
        for k in range(l):
            for o in range(0, m, g):
                i = o
                while i < o + g:
                    if k >= K[j, i]: i += 1; continue
                    e = i; s = 0.
                    while e < o + g and k < K[j, e]: s += C[j, k, e]; e += 1
                    for q in range(i, e): C[j, k, q] = s / (e - i)
                    i = e


class Sea:
    def __init__(self, height, land, n=128, dt=DAY, turn=1.):
        self.n, self.m, self.dt = n, 2 * n, dt
        self.depth, self.K, self.ax, self.ay = coarse(height, land, n)
        self.wet = self.K > 0; l = len(DZ); dphi = np.pi / n
        phi = (np.arange(n) + .5) * dphi - np.pi / 2; pv = phi + dphi / 2; self.phi = phi
        self.dx, self.dxv, self.dy = R * np.cos(phi) * dphi, np.maximum(R * np.cos(pv) * dphi, 0), R * dphi
        self.area = self.dx * self.dy; self.ay[-1] = 0
        self.fu, self.fv = 2 * OMEGA * np.sin(phi) * turn, 2 * OMEGA * np.sin(pv) * turn
        slow = lambda d: np.maximum(INERTIA, 12. * dt ** 2 * (1 / d ** 2 + 1 / self.dy ** 2))                     # waves inside the sea (3.5 m/s) must not run further than a cell in one step
        self.mu, self.mv = slow(self.dx) / dt, slow(np.maximum(R * np.cos(pv) * dphi, 1e3)) / dt
        fr = lambda d, p: FRICTION * np.maximum(1, 5.5e4 / d) ** 2 * (1 + WAIST[0] * np.exp(-(np.degrees(p) / WAIST[1]) ** 2))
        side = lambda a: FLOOR[0] / np.maximum(np.minimum(self.depth, a), 27.)
        self.ru, self.rv = (fr(self.dx, phi) + self.mu)[:, None] + side(np.roll(self.depth, -1, 1)), (fr(np.maximum(self.dxv, 1e3), pv) + self.mv)[:, None] + side(np.roll(self.depth, -1, 0))
        top = np.concatenate([[0], np.cumsum(DZ)]); self.z = (top[1:] + top[:-1]) / 2
        self.top = top
        self.kv = ACROSS[0] + (ACROSS[1] - ACROSS[0]) * (.5 + np.arctan((top[:-1] - 2000) / 400) / np.pi)
        self.absorb = np.where(top < 1e-9, 1., (SUN_DEEP[0] * np.exp(-top / SUN_DEEP[1]) + (1 - SUN_DEEP[0]) * np.exp(-top / SUN_DEEP[2])))[:-1]
        self.group = np.clip(2 ** np.ceil(np.log2(np.maximum(5.5e4 / self.dx, 1))), 1, 64).astype('i8')
        for a in ('ax', 'ay'): setattr(self, a, getattr(self, a).astype('f8'))
        self.waves = ALONG * WAVES[0] * np.exp(-(np.degrees(phi) / WAVES[1]) ** 2)[:, None] * np.exp(-(self.z / WAVES[2]) ** 2); self.kh = ALONG * (1 + SHELF[0] * np.exp(-self.depth / SHELF[1]))
        self.rub = SIDE[0] * np.cos(phi) ** SIDE[1] * (1 - GLIDE[0] * np.exp(-(np.degrees(phi) / GLIDE[1]) ** 2)); self.ripple = RIPPLE[0] / (1 + np.exp(-(np.abs(np.degrees(phi)) - RIPPLE[1]) / RIPPLE[2])); self.ripple[self.ripple < .01] = 0; self.NX, self.NY = self.edge(); self.drag = FLOOR[1] / np.maximum(self.depth, 27.)
        shp = (n, l, self.m); self.T, self.S, self.U, self.V, self.W, self.P, self.GX, self.GY, self.T2, self.S2, self.FX, self.FY, self.wk, self.IX, self.IY = (np.zeros(shp) for _ in range(15))
        self.eta = np.zeros((n, self.m)); self.hmix = np.zeros((n, self.m)); self.div = np.zeros((n, self.m))
        # the sea's height: matrix, one cell of every basin held fast
        lab, k = label(self.wet); par = np.arange(k + 1)
        def root(a):
            while par[a] != a: a = par[a]
            return a
        for j in range(n):
            if lab[j, 0] and lab[j, -1]: par[root(lab[j, 0])] = root(lab[j, -1])
        self.basin = np.array([root(a) for a in range(k + 1)])[lab]
        I, J, X = matrix(self.ax, self.ay, self.K, self.dx, self.dxv, self.dy, self.fu, self.fv, self.ru, self.rv, DZ)
        N = n * self.m; A = coo_matrix((X, (I, J)), (N, N)).tocsr(); d = np.abs(A.diagonal()); big = d.max()
        lone = np.flatnonzero((d == 0) & self.wet.ravel())
        cells = np.flatnonzero(self.wet.ravel()); self.cells = cells
        A = A[cells][:, cells].tolil(); b = self.basin.ravel()[cells]
        from scipy.sparse.csgraph import connected_components
        k, c = connected_components(A.tocsr(), directed=False)                                # basins joined by water, not only by neighbouring cells
        self.pool = np.zeros(N, 'i4'); self.pool[cells] = c + 1; self.pool = self.pool.reshape(n, self.m)
        first = np.unique(c, return_index=True)[1]; A = A.tocsr()
        from scipy.sparse import diags
        q = np.zeros(len(cells)); q[first] = np.maximum(np.abs(A.diagonal()[first]), 1.); A = A + diags(q)
        self.lu = splu(A.tocsc(), permc_spec='MMD_AT_PLUS_A', options=dict(SymmetricMode=True), diag_pivot_thresh=.01)

    def edge(self):
        """Where the eddies would bring the water, if nothing else drove it: round every basin along the slope of its floor. Friction pulls the currents to that flow instead of to rest. -> the push at every face"""
        d = self.depth; east = lambda a: np.roll(a, -1, 1); north = lambda a: np.concatenate([a[1:], a[-1:] * 0])
        c = np.stack([d, east(d), north(d), north(east(d))]); flow = -(self.fv * EDGE ** 2)[:, None] * c.mean(0) * (c.min(0) > 0)                                  # m3/s between a corner and the coast
        su, sv = ((a * DZ[None, :, None]).sum(1) for a in (self.ax > 0, self.ay > 0)); south = np.concatenate([flow[:1] * 0, flow[:-1]])
        u = np.clip(-(flow - south) / self.dy / np.maximum(su, 50), -.3, .3) * (su > 0); v = np.clip((flow - np.roll(flow, 1, 1)) / np.maximum(self.dxv, 1e4)[:, None] / np.maximum(sv, 50), -.3, .3) * (sv > 0)
        U, V = (np.where(o > 0, a[:, None], 0.) for o, a in ((self.ax, u), (self.ay, v))); zero = np.zeros(U.shape); X, Y = np.zeros(U.shape), np.zeros(U.shape); two = np.zeros((self.n, self.m)); self.eu, self.ev = u, v
        push(zero, U, V, two, two, self.ax, self.ay, self.K, self.dx, self.dy, self.fu, self.fv, self.ru, self.rv, self.mu, self.mv, two, self.top, 1., 2., 1., self.rub, SIDE[2], two, zero.copy(), X, Y, zero.copy(), zero.copy())
        return self.ru[:, None] * U - X, self.rv[:, None] * V - Y

    def flow(self, tx, ty):
        """One step of the currents. tx, ty: push of the wind in N/m2."""
        smooth(self.U, self.ax, self.ripple); smooth(self.V, self.ay, self.ripple); press(self.T, self.S, self.K, self.P, DZ)
        push(self.P, self.U, self.V, tx, ty, self.ax, self.ay, self.K, self.dx, self.dy, self.fu, self.fv, self.ru, self.rv, self.mu, self.mv, self.hmix, self.top, PUSH[1], PUSH[2], PUSH[0], self.rub, SIDE[2], self.drag, self.wk, self.GX, self.GY, self.IX, self.IY); self.GX += self.NX; self.GY += self.NY
        turn(self.GX, self.GY, self.IX, self.IY, self.U, self.V, self.ax, self.ay, self.fu, self.fv, self.ru, self.rv)
        gather(self.U, self.V, self.ax, self.ay, self.dxv, self.dy, DZ, self.div)
        e = np.zeros(self.n * self.m); e[self.cells] = self.lu.solve(-self.div.ravel()[self.cells]); self.eta = e.reshape(self.n, self.m)
        addslope(self.eta, self.GX, self.GY, self.ax, self.ay, self.dx, self.dy)
        turn(self.GX, self.GY, self.IX, self.IY, self.U, self.V, self.ax, self.ay, self.fu, self.fv, self.ru, self.rv)
        upward(self.U, self.V, self.ax, self.ay, self.K, self.dxv, self.dy, DZ, self.area, self.W); join(self.W, self.K, self.group)           # cells that share their water rise and sink together

    def step(self, tx, ty, sun, heat, salt, brine, us3, move=True):
        """sun: light that enters the water, heat: everything else, W/m2 into the water. salt: salt * m/s into the top, brine: the same for the salt of freezing ice, which sinks. us3: wind's friction speed cubed, m3/s3."""
        if move: self.flow(tx, ty)
        a = (self.ax, self.ay, self.K)
        for C, D in ((self.T, self.T2), (self.S, self.S2)): carry(C, self.U, self.V, self.W, *a, self.dx, self.dxv, self.dy, DZ, self.area, self.dt, self.kh, self.waves, self.FX, self.FY, D); join(D, self.K, self.group)
        column(self.T, self.S, self.T2, self.S2, self.W, *a, self.dx, self.dy, DZ, self.dt, ALONG, SLOPE, self.kv, TEAR, self.U, self.V, sun, heat, salt, brine, *BRINE, us3, STIR, np.clip(STIR_FADE[0] * np.cbrt(us3) / np.abs(self.fu)[:, None], *STIR_FADE[1:]), self.absorb, self.hmix)
        join(self.T, self.K, self.group); join(self.S, self.K, self.group)
