"""Step 3: heat, seasons and sea currents. Makes sst, ice, current, tide, and sky.json for the game. Needs height, land and, when there is one, wind.

How it works, in short:
 1. The sun: the Earth's own path and lean give the light above the air for every latitude and day (`sun`).
 2. The air (s3_air.py): two layers, carried by the wind, warmed by sea and land, losing heat to space. Clouds, damp and storms decide how much heat the sea takes in or gives away.
 3. The sea (s3_sea.py): 17 layers of moving water with heat and salt. Warm currents, cold coasts, gyres and the slow overturning are not drawn in, they follow from wind, sun and the shape of the land.
 4. Sea ice: freezes when the water is at -1.8 C, grows thicker from below, melts, drifts with wind and water; salt goes into the water when it freezes.
 5. The three run together until they agree, then the mean of the last year is written. That takes few years, because the deep sea, which needs centuries, starts cold as it is on a planet with ice at its poles.
 6. Tides (s3_tide.py): the pull of moon and sun on the real shape of the sea.
`first` runs before there is any wind, with a plain one by latitude; `run` goes on from its sea with the wind of step 4. If step 4 has rain (rain_rough) and storms, they are used too; else both are a guess out of damp, meeting winds and differences of heat.
Sizes of all knobs stand at the head of the three files, each with its meaning; they were set on the Americas only."""
import heapq, os, sys, time
import numpy as np
from numba import njit, prange
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from world import *
import s3_sea, s3_air
from s3_sky import orbit, sunlight, sun, sky, MONTHS, MID, LEAN

YEARS = (2, 4, 6)              # years    how long sea and air run until they agree: first round without real wind, later round that goes on from it, all at once from nothing. On the real Earth with its real wind the error is 2.1 C after the first round, then 1.6, 1.55, 1.50 after 1, 2, 3 years more
KEEP = 1                       # years    the last ones, of which the mean is taken
ROWS = 128                     # cells    from pole to pole in the sea (1.4 degrees)
FREEZE = -1.8                  # C        sea water freezes
NEW_ICE = .7                   # m        thickness of new ice
OPENS = .15                    # -        melting ice gets thinner, but also smaller: so much of its area goes for each share of its thickness that goes (Hibler 1979: .5 for ice of every thickness; thick ice melts mostly from above and below, a tenth to a quarter from the sides)
QUIET = .95                    # -        gusts and waves stir the sea so much less where it is covered by ice (the sea model NEMO offers the same: the stirring fades with the open share). With .7 warm water from below ate the ice of a polar sea without land
TOUCH = 250.                   # W/m2K    heat that water gives to the ice above it
DRIFT = (.018, 20.)            # -, degrees   ice goes with this share of the wind, turned aside by the Earth's turning
CAP = .7                       # -        the sea's top starts this much fresher in the cold belts. With 1.1 the ice reaches too far, with .4 half of the southern ice is lost: the sea turns over there
ABYSS, UNDER = 1., 8.          # C        the deep water at the start; the water right under the top outside the cold belts (it fades into the other within 1100 m)
POLAR = (-2.7, 74., 3.)        # C, degrees, degrees   the deep sea at the poles is that much colder than ABYSS, from which latitude on, over how many degrees: it is filled by the water that sinks there. With a warm deep sea a pole without land thaws for decades
CALM = 5.5                     # m/s      the plain wind on the equator, from the east
ALONG_COAST = (4., 1200.)       # m/s, km  the plain wind in the dry belts blows toward the equator along the west sides of continents, so strongly, so far out (the great highs over the seas lie with their east side there)
WARM_TOP = 80.                 # m        at the start the water is as warm as its top down to here: the warm belt must not begin with a cold sea close below, it would take many years to get rid of it
THICK = 4.                     # m        ice as thick as this does not let itself be pushed together any more
ICE_HEAT = 917 * 3.34e5        # J/m3

def plain_wind(land, n):
    """A wind by latitude only, for the first round: trade winds, westerlies, weak east winds at the poles; the warm belts follow the sun a little, winter blows harder. Only a weak wind on the equator: a stronger one would draw cold water up in all oceans, and the first real winds would then grow round a cold equator and never find the way back. (12, 2, n, 2n), rows from the south."""
    la = (np.arange(n) + .5) * 180 / n - 90; out = np.zeros((12, 2, n, 2 * n)); a, s = np.abs(la), np.sign(la); hill = lambda x, top, wide: np.exp(-((x - top) / wide) ** 2)
    d = None; far = np.zeros((n, 2 * n)); km = 40075 / (2 * n) * np.cos(np.radians(la))
    for i in range(4 * n - 1, -1, -1): d = np.where(land[:, i % (2 * n)] > .5, 0, (d if i < 4 * n - 1 else np.full(n, 1e9)) + km); far[:, i % (2 * n)] = d            # km to the next land in the east
    for m in range(12):
        lean = np.degrees(orbit(MID[m])[0]); b = la - .22 * lean; c = np.abs(b); winter = 1 - .35 * np.sin(np.radians(la)) * lean / LEAN
        out[m, 0] = ((-5.8 * hill(c, 16, 8) - CALM * hill(b, 0, 10) + 5.5 * hill(a, 50, 11) - 1.2 * hill(a, 75, 8)) * winter)[:, None]
        out[m, 1] = ((-np.sign(b) * 2.6 * hill(c, 13, 8) * np.minimum(c / 6, 1) + s * hill(a, 45, 9) - 1.2 * s * hill(a, 72, 9)) * winter)[:, None] - ALONG_COAST[0] * (s * hill(a, 25, 11))[:, None] * np.exp(-far / ALONG_COAST[1])
    return out * np.where(land > .5, .5, 1)


@njit(cache=True)
def mouths(h):
    """For every cell of land the cell of sea (below 0) where its water ends. The ground is filled from the sea upwards, lowest places first (Barnes and others 2014)."""
    n, m = h.shape; end = np.full(n * m, -1, np.int64); heap = [(np.float32(0.), np.int64(0))]; heap.pop()
    for j in range(n):
        for i in range(m):
            if h[j, i] < 0:
                end[j * m + i] = j * m + i
                for dj, di in ((0, 1), (0, -1), (1, 0), (-1, 0)):
                    if 0 <= j + dj < n and h[j + dj, (i + di) % m] >= 0: heapq.heappush(heap, (np.float32(-1.), np.int64(j * m + i))); break
    while len(heap):
        z, c = heapq.heappop(heap); j, i = divmod(c, m)
        for dj in (-1, 0, 1):
            for di in (-1, 0, 1):
                a = j + dj; b = (i + di) % m
                if 0 <= a < n and end[a * m + b] < 0: end[a * m + b] = end[c]; heapq.heappush(heap, (max(h[a, b], z), np.int64(a * m + b)))
    return np.maximum(end, 0)


@njit(parallel=True, fastmath=True, error_model='numpy', cache=True)
def drift(C, H, UI, VI, K, dx, dxv, dy, dt, new, thick):
    """Ice goes with its flow; where it is thick it stops being pushed together."""
    n, m = C.shape
    for j in prange(n):
        for i in range(m):
            if K[j, i] == 0: new[j, i] = 0.; continue
            a = i + 1 if i + 1 < m else 0; b = i - 1 if i else m - 1; q = 0.
            def_ = .25 * dx[j] / dt
            for o, s in ((a, 1.), (b, -1.)):
                if K[j, o] == 0: continue
                u = .5 * (UI[j, i] + UI[j, o]); u = min(max(u, -def_), def_); out = s * u
                f = max(0., 1. - (H[j, o] if out > 0 else H[j, i]) / thick); q -= out * f * (C[j, i] if out > 0 else C[j, o]) / dx[j]
            if j + 1 < n and K[j + 1, i] > 0:
                out = .5 * (VI[j, i] + VI[j + 1, i]); f = max(0., 1. - (H[j + 1, i] if out > 0 else H[j, i]) / thick); q -= out * f * (C[j, i] if out > 0 else C[j + 1, i]) * dxv[j] / (dx[j] * dy)
            if j and K[j - 1, i] > 0:
                out = -.5 * (VI[j, i] + VI[j - 1, i]); f = max(0., 1. - (H[j - 1, i] if out > 0 else H[j, i]) / thick); q -= out * f * (C[j, i] if out > 0 else C[j - 1, i]) * dxv[j - 1] / (dx[j] * dy)
            new[j, i] = C[j, i] + dt * q


def south(a, n):
    """From a layer (rows from the north) to n rows from the south, means."""
    a = np.asarray(a, 'f8')[..., ::-1, :]; k = a.shape[-2] // n; return a.reshape(a.shape[:-2] + (n, k, 2 * n, k)).mean((-3, -1))


def between(x, day):
    p = (day / 365.25 * 12 - .5) % 12; a = int(p); t = p - a; return x[a] * (1 - t) + x[(a + 1) % 12] * t


class Both:
    """Sea, air and ice together."""
    def __init__(self, w, n=ROWS, tell=print, windy=True):
        self.w, self.n, self.tell = w, n, tell; has = lambda a: windy and w.has('wind') and w.has(a); height, land = w.get('height'), w.get('land'); self.sea = S = s3_sea.Sea(height, land, n)
        self.wet = S.wet; dry = ~S.wet; up = south(to_c(np.maximum(height, 0) * (land > 0)), n); self.air = s3_air.Air(dry, up * dry, n)
        self.wind = south(w.get('wind'), n) if has('wind') else plain_wind(dry, n)
        if has('wind'): q = to_c(land == 0) ** 2 + 1e-9; self.wind = np.where(S.wet, south(w.get('wind') * q, n) / south(q, n), self.wind)              # the sea feels the wind over water, not the one among hills
        self.rain = south(w.get('rain_rough'), n) / (MONTHS[:, None, None]) if has('rain_rough') else None
        self.storms = np.maximum(south(w.get('storms'), n), 0) if has('storms') else None
        self.A, self.V = np.zeros((n, 2 * n)), np.zeros((n, 2 * n)); self.area = S.area[:, None] * np.ones((1, 2 * n)); self.day = 0.
        phi = np.degrees(S.phi); a = np.abs(phi); self.lat = phi[:, None]; top = np.interp(np.abs(phi), [0, 10, 20, 30, 40, 50, 60, 70, 90], [27.5, 27.5, 25.5, 21.5, 15.5, 8.5, 3, -1, -1.7])        # a first guess
        deep = ABYSS + POLAR[0] / (1 + np.exp(-(a - POLAR[1]) / POLAR[2])); mid = (UNDER - deep) / (1 + np.exp((a - 50) / 4.)) + np.minimum(top - deep, 0) / (1 + np.exp(-(a - 50) / 4.))                          # the slow warmth under the top: as far as the winds press it down, not in the polar seas
        S.T[:] = np.where(np.arange(S.T.shape[1])[None, :, None] < S.K[:, None, :], deep[:, None, None] + mid[:, None, None] * np.exp(-S.z[None, :, None] / 1100.) + (top - deep - mid)[:, None, None] * np.exp(-np.maximum(S.z - WARM_TOP, 0)[None, :, None] / (150 + 300 * np.exp(-((a - 28) / 13) ** 2))[:, None, None]), 0)
        cap = .7 * np.exp(-((a - 25) / 12) ** 2) - CAP / (1 + np.exp(-(a - 52) / 5))                            # salt at the start: much sun and little rain at 25 degrees, a fresh cover on the cold seas
        S.S[:] = np.where(S.T != 0, cap[:, None, None] * np.exp(-S.z / 250.)[None, :, None] - .1, 0); self.A[:] = self.wet * (a > 74)[:, None] * .9; self.V[:] = self.A * 1.5
        # where the rivers of every land cell end
        from scipy.ndimage import distance_transform_edt, gaussian_filter
        from scipy.sparse import coo_matrix
        p = n // 2; q = distance_transform_edt(np.pad(dry, ((0, 0), (p, p)), mode='wrap'), return_distances=False, return_indices=True); near = (q[0][:, p:-p] * 2 * n + (q[1][:, p:-p] - p) % (2 * n)).ravel()
        h = np.where(land == 0, -1., height)[::-1].astype('f4'); k = h.shape[0] // n; end = mouths(h); Y, X = np.divmod(np.arange(h.size), h.shape[1]); a_ = Y // k * 2 * n + X // k; Y, X = np.divmod(end, h.shape[1]); z_ = near[Y // k * 2 * n + X // k]
        k = (h.ravel() >= 0) & dry.ravel()[a_]; self.rivers = coo_matrix((np.ones(k.sum()), (z_[k], a_[k])), (dry.size, dry.size)).tocsr(); self.rivers = self.rivers.multiply(1 / np.maximum(np.asarray(self.rivers.sum(0)), 1)).tocsr()
        self.smooth = lambda a: gaussian_filter(a, 2., mode=('nearest', 'wrap')); self.near = np.maximum(self.smooth(self.wet * 1.), .05)
        self.keeps = np.minimum(S.depth / 60., 1); self.gasmean = []; self.hold = self.air.gas; self.pools = S.pool; self.poolarea = np.maximum(np.bincount(S.pool.ravel(), self.area.ravel()), 1)

    def step(self):
        S, a, wet = self.sea, self.air, self.wet; dt = S.dt; day = self.day
        if day % 5 == 0: a.month(*between(self.wind, day), *(None if x is None else between(x, day) for x in (self.rain, self.storms)))
        if day % 1 == 0:
            s, _, mu = sunlight(self.lat, day); H = self.V / np.maximum(self.A, .05); t = np.where(wet, S.T[:, 0], a.Tb); a.step(86400., t, self.A, H, s, mu); self.gasmean.append(a.mean)
            if len(self.gasmean) > 365: x = a.warm - np.mean(self.gasmean[-365:]); self.hold = np.clip(self.hold + .012 * x, -60, 60); a.gas = self.hold + 4 * x        # the thermostat
            # fresh water: what falls is what rose
            E = np.where(wet, (1 - self.A) * np.maximum(a.lh, 0), 0) / s3_air.LV; El = np.where(wet, 0, a.ev) / s3_air.LV; r = a.rain / 86400; r = r * ((E + El) * self.area).sum() / (r * self.area).sum()
            run = (self.rivers @ ((r - El) * ~wet * self.area).ravel()).reshape(wet.shape) / self.area; run = self.smooth(run) / self.near * wet; run *= ((r - El) * ~wet * self.area).sum() / ((run * self.area).sum() or 1)
            fw = (E - r - run) * wet; fw -= (np.bincount(self.pools.ravel(), (fw * self.area).ravel()) / self.poolarea)[self.pools] * wet; self.fresh = 35. * fw / 1000
        A, V = self.A, self.V
        # heat under the ice, freezing and melting
        melt = TOUCH * np.maximum(S.T[:, 0] - FREEZE, 0) * A * (A > .001); melt = np.minimum(melt, V * ICE_HEAT / dt + 1e-9)
        grow = (A * (a.through - a.melt_top) - melt) * dt / ICE_HEAT; grow = np.maximum(grow, -V)
        new = np.maximum(FREEZE - S.T[:, 0], 0) * wet * s3_sea.DZ[0] * s3_sea.RHO * s3_sea.CP / ICE_HEAT; S.T[:, 0] = np.where(wet, np.maximum(S.T[:, 0], FREEZE), 0)       # open water that got colder than that freezes
        salt = .92 * 30. * np.minimum(grow, 0) / dt; brine = .92 * 30. * (np.maximum(grow, 0) + new) / dt; off = brine * (1 - self.keeps); brine = brine - off
        salt = self.fresh + salt + (np.bincount(self.pools.ravel(), (off * self.area).ravel()) / self.poolarea)[self.pools] * wet     # brine of shallow seas runs off along the floor
        S.step(a.tx * (1 - .3 * A), a.ty * (1 - .3 * A), a.sun * (1 - A) * wet, np.where(wet, (1 - A) * a.net - melt, 0), salt, brine, a.us3 * (1 - QUIET * A))
        V = V + grow; A = np.where(grow < 0, A * (1 + OPENS * grow / np.maximum(V - grow, 1e-3)), A)
        V = V + new; A = A + (1 - A) * np.minimum(new / NEW_ICE, 1); A = np.where(A * .1 > V, V / .1, A)
        q = np.radians(DRIFT[1]) * np.sign(self.lat); c, d = np.cos(q) * DRIFT[0], np.sin(q) * DRIFT[0]; ui, vi = S.U[:, 0] + c * a.u + d * a.v, S.V[:, 0] + c * a.v - d * a.u
        H = V / np.maximum(A, .15); g = (S.K, S.dx, S.dxv, S.dy, dt); N1, N2 = np.empty_like(V), np.empty_like(V); drift(V, H, ui, vi, *g, N1, THICK); drift(A, H, ui, vi, *g, N2, THICK)
        s3_air.group(N1, S.dx, 5e4); s3_air.group(N2, S.dx, 5e4); self.V = np.maximum(N1, 0) * wet; self.A = np.clip(N2, 0, .995) * wet * (self.V > .005); np.clip(S.S, -25, 8, out=S.S); self.ui = ui
        self.day += dt / 86400

    def run(self, years, keep, every=None):
        t = time.time(); n = self.n; names = ('sst', 'ice', 'u', 'v', 'air', 'net', 'mix', 'cloud', 'free'); out = {k: np.zeros((12, n, 2 * n)) for k in names}; cnt = np.zeros(12)
        for k in range(int(round(years * 365.25 * 86400 / self.sea.dt))):
            self.step(); y = self.day / 365.25
            if y > years - keep and self.day % 1 == 0:
                m = min(np.searchsorted(np.cumsum(MONTHS), self.day % 365.25, 'right'), 11); S, a = self.sea, self.air; cnt[m] += 1; U, V = S.U[:, 0], S.V[:, 0]; v2 = V.copy(); v2[1:] += V[:-1]
                for x, b in zip(names, (S.T[:, 0], self.A, .5 * (U + np.roll(U, 1, 1)), .5 * v2, a.Tb, a.net + a.sun, S.hmix, a.cloud, a.fine(a.Tf))): out[x][m] += b
            if every and (k + 1) % int(round(every * 365.25 * 86400 / self.sea.dt)) == 0:
                S = self.sea; W = self.area * self.wet; self.tell(f'year {y:5.1f}  sea {(S.T[:, 0] * W).sum() / W.sum():.2f} C  air {np.mean(self.gasmean[-365:]):.2f} C  gas {self.air.gas:.1f}  ice {(self.A * self.area)[n // 2:].sum() / 1e12:.1f} N {(self.A * self.area)[:n // 2].sum() / 1e12:.1f} S mill km2   {time.time() - t:.0f} s', flush=True)
        return {k: v / np.maximum(cnt, 1)[:, None, None] for k, v in out.items()}


def spread(a, wet):
    """From the sea's cells to grid c (rows from the north), smooth, land filled from the nearest sea. Near the poles, where narrow cells were taken together, each row is smoothed over the width of such a group."""
    from scipy.ndimage import distance_transform_edt, map_coordinates, uniform_filter1d, gaussian_filter1d
    a = np.array(a, 'f8'); k = a.shape[-2]; g = np.clip(2 ** np.ceil(np.log2(np.maximum(7e4 * 2 * k / (4.0075e7 * np.cos(np.radians((np.arange(k) + .5) * 180 / k - 90))), 1))), 1, k // 2).astype(int)
    for j in np.flatnonzero(g > 1):
        q = lambda x: uniform_filter1d(uniform_filter1d(x, g[j] + 1, mode='wrap'), g[j] + 1, mode='wrap'); a[..., j, :] = np.where(wet[j], q(a[..., j, :] * wet[j]) / np.maximum(q(wet[j] * 1.), 1e-9), a[..., j, :])
    polar = np.clip((np.abs((np.arange(k) + .5) * 180 / k - 90) - 55) / 15, 0, 1)[:, None]; q = lambda x: gaussian_filter1d(x, 1., axis=-2, mode='nearest'); a = np.where(wet, a + polar * (q(a * wet) / np.maximum(q(wet * 1.), 1e-9) - a), a)
    n = a.shape[-2]; p = n // 2; i = distance_transform_edt(~np.pad(wet, ((0, 0), (p, p)), mode='wrap'), return_distances=False, return_indices=True)
    Y, X = np.meshgrid(np.clip((np.arange(CH) + .5) * n / CH - .5, 0, n - 1), (np.arange(CW) + .5) * n / CH - .5 + p, indexing='ij')
    return np.stack([map_coordinates(np.pad(b, ((0, 0), (p, p)), mode='wrap')[tuple(i)], [Y, X], order=1)[::-1] for b in a.reshape(-1, n, 2 * n)]).reshape(a.shape[:-2] + (CH, CW))


STATE = dict(sea=('T', 'S', 'U', 'V'), air=('Tb', 'Tf', 'Ts', 'Ti', 'snow', 'soil'))

def keep(b, path):
    """Writes down how sea, air and ice stand, so that a later round can begin there."""
    np.savez(path, K=b.sea.K, A=b.A, V=b.V, gas=b.hold, **{o + k: getattr(getattr(b, o), k) for o, q in STATE.items() for k in q})


def go_on(b, path):
    """Begins where an earlier round ended. Where the coast has changed since then, the first guess stays. -> False if there is none for this land."""
    z = np.load(path) if os.path.exists(path) else None
    if z is None or z['K'].shape != b.sea.K.shape or ((z['K'] > 0) == b.wet).mean() < .97: return False
    K = z['K'] == b.sea.K; same = dict(sea=K[:, None], air=K)
    for o, q in STATE.items():
        for k in q: a = getattr(getattr(b, o), k); a[:] = np.where(same[o] if len(a) == b.n else True, z[o + k], a)
    b.A, b.V = np.where(K, z['A'], b.A), np.where(K, z['V'], b.V); b.hold = b.air.gas = float(z['gas']); return True


def closed(b, ice, name, beyond=86., parts=12):
    """Says whether ice closes both ends of the map: of every month and every 30 degrees of longitude beyond 86 degrees, the one with the least ice. Less gas does not close a pole that warm water reaches through a wide open sea: 1.5 C colder for the whole world gave a tenth more ice there and no closed edge. Such a world needs another shape, or it is left out."""
    phi = np.degrees(b.sea.phi); word = []
    for pole, q in (('north', phi > beyond), ('south', phi < -beyond)):
        q, a = np.flatnonzero(q), b.area * b.wet; k = np.array_split(np.arange(ice.shape[-1]), parts); x = [[(ice[m][q][:, i] * a[q][:, i]).sum() / a[q][:, i].sum() if b.wet[q][:, i].any() else 1. for i in k] for m in range(12)]
        m, i = np.unravel_index(np.argmin(x), (12, parts)); word.append(f'{pole} ' + ('land' if not b.wet[q].any() else f'{x[m][i]:.2f} (month {m + 1}, mean of that month {(ice[m][q] * a[q]).sum() / a[q].sum():.2f})'))
    print(f'ice beyond {beyond:.0f} degrees in {name}, emptiest month and place: ' + ', '.join(word), flush=True)


def write(w, b, o):
    closed(b, o['ice'], w.name); w.put('sst', spread(o['sst'], b.wet)); w.put('ice', np.clip(spread(o['ice'], b.wet), 0, 1)); w.put('current', spread(np.stack([o['u'], o['v']], 1), b.wet)); w.tell('sky', sky()); return b, o


def tide(w):
    import s3_tide
    t = time.time(); a, _ = s3_tide.tides(w.get('height'), w.get('land')); w.put('tide', a); print(f'tides {time.time() - t:.0f} s, up to {a.max():.1f} m', flush=True)


def first(w, years=YEARS[0]):
    """First round, without wind: short, enough for the first winds. How the sea stands is kept for `run`. The tides are made here, they need no wind."""
    tide(w); b = Both(w, windy=False); o = b.run(years, 1, every=1); keep(b, f'{MINE}/{w.name}/s3_state.npz'); return write(w, b, o)


def run(w, years=None, start=None):
    """Later round, with the winds of step 4: goes on from the sea that `first` or the last `run` left, if there is one for this land, and leaves its own for the next turn; else, or with start=False, from nothing. years: how long instead of YEARS."""
    b = Both(w); on = start is not False and go_on(b, f'{MINE}/{w.name}/s3_state.npz')
    if not (on and w.has('tide')): tide(w)
    o = b.run(years or YEARS[1 if on else 2], KEEP, every=1); keep(b, f'{MINE}/{w.name}/s3_state.npz'); return write(w, b, o)


if __name__ == '__main__': run(World(sys.argv[1] if len(sys.argv) > 1 else 'earth', use=sys.argv[2] if len(sys.argv) > 2 else 'real'))
