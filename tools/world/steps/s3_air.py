"""The air over the sea, for step 3: sun, clouds, heat. Used by s3_heat.py to know how much heat the sea gains or loses.

Two layers of air. The low one (1 km) is carried by the wind near the ground and takes its heat from what lies under it: so cold air runs off the continents in winter and draws heat out
of the warm currents off their east coasts. The free air above is mixed far and wide by storms, loses heat to space and decides where low cloud lies: under warm free air over cold water.
How light and heat rays pass through air and cloud, how cloud hangs on stability, sinking air and storms, and how rain hangs on damp, meeting winds and storms are fitted to the measured
atmosphere over the Americas and the seas around them (ERA5, 180 W to 30 W), then looked at on the other side. All air temperatures are brought down to the height of the sea (6 C a km).
Three brakes of nature keep the sea from running away: the air brings its dampness along from the sea upwind, so cold water loses less vapour; over the warmest seas tall clouds throw down cold dry air;
and the free air of the hot belt is as warm everywhere along the equator."""
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
from numba import njit, prange

SB, CPA, RHOA, LV = 5.67e-8, 1004., 1.2, 2.5e6
R, OMEGA = 6.371e6, 7.292e-5

WARM = 15.8                    # C       mean heat of the air at the height of the sea, whole world and year. The amount of greenhouse gas is set so that this comes out (Earth 1990 to 2019: 15.7; our land is a little too warm in summer, so .1 more for the sea to be right)
GAS_START = -10.               # W/m2    how much they hold back at the start, before that is found: about what it comes to with the plain wind, so that the first years are not too warm
CE, CH_ = 1.31e-3, 1.2e-3      # -       how easily damp and heat leave the sea (measured: 1.31, 1.2)
CHL = 9.0e-3                   # -       the same over land, for heat
CD = (1.03e-3, 1.86e-3)        # -       how hard the wind pulls the water: for the mean wind of the month, for what it changes from day to day (gusts pull hardest when they blow with the mean wind)
CD_NOW = 1.25e-3               # -       the same for the wind of a moment: for the stirring of the water
DAMP = (.79, .019, 0., .005, .018) # -  dampness of the air over the sea: always, for rain (log of 1 + mm a day), for every C the air is warmer than the sea, less for every m/s of changing wind, less for every C the sea is warmer than the sea the air comes from
FROM = 1.5e6                     # m       from how far the air brings its dampness
DAMP_LAND = (.728, .223, .362) # -       over land: always, for water in the ground (log of 1 + mm a day of the last weeks) when it is warm, less when it is warm (full from 15 C on)
SOIL = (.318, .216, 45.)       # -, -, days   share of the net light that wet and dry ground use up as vapour: always, for water in the ground; how long rain stays in it
LOSE = (292., 2.66, 41.7, 13.8, 1.09)   # W/m2    heat rays to space: air high up at 18 C (brought down), for every C, less for cloud, less for the root of the rain (high cold cloud), less for every C above 23
ALBEDO = (.143, .136, .3)      # -, -, mm a day   light thrown back by land: always, where it is dry; how dry
CLOUD_LAND = (.005, .035, .807)        # -  cloud over land: always, for the root of the rain, for the dampness of the air
LOW = 5.0e5                        # J/m2K   heat in the low air (400 m)
DEEP = .4                      # 1/C     over a warmer sea the low air grows deeper, so much for every degree, and brings that much more of the cold from where it came
FREE = 4.9e6                   # J/m2K   heat in the free air
MIX_LOW = (8.5e5, 2., 3.)      # m2/s, -, -   mixing by storms, low air: where the wind varies by 6 m/s from day to day; it grows with this power of it; at most so many times
MIX_FREE = (9.0e7, 2.6e6, 7.0e6)       # m2/s    the same, free air: hot belt, where great overturning winds even out everything; storms of the middle latitudes; beyond 55 degrees
BELT = (16.2, .21)              # degrees, -   half the width of the hot belt, and how far it goes with the sun
EVEN = (26., 1.)               # degrees, days    near the equator nothing holds differences of heat in the free air: waves even them out along the latitude; half the width of this belt, how long it takes
LIFT = (1.95, 45.)              # W/m2K   exchange between the two layers: always, and for every degree the low air is too warm to lie still
STEP_UP = -1.3                  # C       by how much the free air (brought down) is warmer when the two are at rest
COOL = (7., -.5, 2.4, 9.)         # W/m2    what the low air loses by its own rays and by cold air that comes down: always, for showers (log of 1 + mm a day), for every m/s of changing wind (storms), for every C the sea is warmer than 29 (tall clouds throw down cold dry air: the brake that keeps the warmest seas near 30 C)
SOAK = (.176, .0077, .036)     # -       share of the sunlight that air takes up: always, for damp, for cloud
CLOUD = (.489, .0146, -.0031, .0116, .1435, .017) # -  cloud over the sea: always, for every C by which the air high up is warmer than the sea, less for sinking air (1e-6/s), for storms (m/s), for the root of the rain (mm a day), less for every C of a warm sea
ICE_WHITE = (.72, .61)         # -       share of light thrown back by sea ice: cold, melting
GUST = (.58, 3.43, .39, .36, .30)      # m/s    how much the wind varies from day to day: everywhere, for storms (root of the day to day change of pressure, hPa), for showers (log of 1 + mm of rain a day), for every degree the sea is warmer than the air, less for every m/s of steady wind
GUST_LAND = .45                # -       so much of it over land, where the ground is rough
LEE = (.7, 2.0e5)              # -, m    storms blow weaker over the sea close to land: times exp(-this times the share of land around), how far around. Measured: the same on both halves of the Earth
GUST_FIRST = (-.52, .46, 6.4, 1.16, .39)   # m/s   the same while nobody has worked out the storms yet: everywhere, for every degree the belt of free air changes over 1000 km, for the turning of the Earth (times sin(latitude)), for showers, less for every C the free air is warmer (calm, times sin(latitude))


NET, LIGHT, SH, LH, EV, MELT, THROUGH, RAIN, CLOUDS, SPEED, HS, HC, E_, UP, CHILL, GUSTS = range(16)


@njit(fastmath=True, error_model='numpy', cache=True)
def vapour(t): return 6.112 * np.exp(17.67 * t / (t + 243.5))             # hPa


@njit(parallel=True, fastmath=True, error_model='numpy', cache=True)
def low_air(T, N, hs, hc, Tf, u, v, wall, dx, dxv, dy, dt, LOW, lift0, lift1, up, cool, mix, deep):
    """One step of the low air. hs: W/m2K exchange with the ground, hc: that times the heat of the ground. (The air's memory is stretched by self.slow, the balance stays the same.)"""
    n, m = T.shape
    for j in prange(n):
        for i in range(m):
            most = .12 * dx[j] ** 2 / dt / deep[j, i]; cap = .45 * dx[j] / dt / deep[j, i]
            e = i + 1 if i + 1 < m else 0; b = i - 1 if i else m - 1; t = T[j, i]; M = mix[j, i]
            ue = min(max(.5 * (u[j, i] + u[j, e]), -cap), cap); uw = min(max(.5 * (u[j, i] + u[j, b]), -cap), cap)
            q = -(min(ue, 0.) * (T[j, e] - t) + max(uw, 0.) * (t - T[j, b])) / dx[j]
            q += (min(.5 * (M + mix[j, e]), most) * wall[j, i] * (T[j, e] - t) + min(.5 * (M + mix[j, b]), most) * wall[j, b] * (T[j, b] - t)) / dx[j] ** 2
            if j + 1 < n: vn = .5 * (v[j, i] + v[j + 1, i]); q += -min(vn, 0.) * (T[j + 1, i] - t) / dy + .5 * (M + mix[j + 1, i]) / dy ** 2 * (T[j + 1, i] - t) * min(wall[j, i], wall[j + 1, i]) * dxv[j] / dx[j]
            if j: vs = .5 * (v[j, i] + v[j - 1, i]); q += -max(vs, 0.) * (t - T[j - 1, i]) / dy + .5 * (M + mix[j - 1, i]) / dy ** 2 * (T[j - 1, i] - t) * min(wall[j, i], wall[j - 1, i]) * dxv[j - 1] / dx[j]
            x = lift0 + lift1 * min(max(t + up - Tf[j, i], 0.), 4.)
            a = dt / LOW
            N[j, i] = (t + dt * q * deep[j, i] + a * (hc[j, i] + x * (Tf[j, i] - up) - cool[j, i])) / (1. + a * (hs[j, i] + x))


@njit(parallel=True, fastmath=True, error_model='numpy', cache=True)
def free_air(T, N, src, damp, u, v, K, Kv, dx, dxv, dy, dt, FREE):
    n, m = T.shape
    for j in prange(n):
        kx = min(K[j], .2 * dx[j] ** 2 / dt); cap = .45 * dx[j] / dt
        for i in range(m):
            e = i + 1 if i + 1 < m else 0; b = i - 1 if i else m - 1; t = T[j, i]; U = min(max(u[j, i], -cap), cap); V = v[j, i]
            q = -(min(U, 0.) * (T[j, e] - t) + max(U, 0.) * (t - T[j, b])) / dx[j] + kx / dx[j] ** 2 * (T[j, e] + T[j, b] - 2 * t)
            if j + 1 < n: q += -min(V, 0.) * (T[j + 1, i] - t) / dy + Kv[j] / dy ** 2 * (T[j + 1, i] - t) * dxv[j] / dx[j]
            if j: q += -max(V, 0.) * (t - T[j - 1, i]) / dy + Kv[j - 1] / dy ** 2 * (T[j - 1, i] - t) * dxv[j - 1] / dx[j]
            a = dt / FREE
            N[j, i] = (t + dt * q + a * src[j, i]) / (1. + a * damp[j, i])


@njit(parallel=True, fastmath=True, error_model='numpy', cache=True)
def ground(dt, Tb, Tf, sst, far, ice, hice, S, mu, u, v, gust, div, rainin, land, up, thin, sinl, gas, Ts, Ti, snow, soil, o, stormy, knobs):
    """Light, heat rays, damp and heat at every spot of sea, ice and land. Fills the rows of o (names: OUT)."""
    d0, d1, d2, d3, d4, l0, l1, l2, e0, e1, e2, q0, q1, q2, CE, CH_, CHL, c0, c1, c2, c3, c4, c5, g3, g4, gl, white, white_wet, soak, soak_e, soak_c, v0, v1, v2, v3, v4, w0, w1, w2, k0, k1, k2, k5 = knobs; n, m = Tb.shape
    for j in prange(n):
        sl4 = sinl[j] ** 4
        for i in range(m):
            tb = Tb[j, i]; tf = Tf[j, i]; g = gust[j, i]; d = div[j, i]; w = sst[j, i]; isl = land[j, i] > .5; drop = .006 * up[j, i]; real = tb - drop; warm = min(max(real / 15., 0.), 1.)
            r = rainin[j, i]
            if r < 0: qa = .622 * .78 * vapour(min(tb, 40.)) / 1013.; r = max(qa * 1000. * (.076 + .0575 * min(max(-d, -3.), 6.) + .034 * min(max(g + 1.8, 1.4), 9.)), .05) * (.6 if isl else 1.)
            g = max(g + g3 * np.log(1. + r) + g4 * (min(max(w - tb, -3.), 8.) if stormy else -min(max(tf - tb, -3.), 15.) * abs(sinl[j])), .5); g *= gl if isl else 1.; U = np.sqrt(u[j, i] ** 2 + v[j, i] ** 2 + g * g)
            if isl: soil[j, i] += min(dt / (86400. * e2), 1.) * (r - soil[j, i]) if soil[j, i] >= 0 else r + 1.; lw = np.log(1. + soil[j, i]); rh = l0 + (l1 * lw - l2) * warm
            else: rh = d0 + d1 * np.log(1. + r) + d2 * min(max(tb - w, -6.), 3.) - d3 * g - d4 * min(max(w - far[j, i], -5.), 5.)
            e = min(max(rh, .2), .95) * vapour(min(tb, 40.)); re = np.sqrt(e); qa = .622 * e / 1013.
            if isl: C = min(max(q0 + q1 * np.sqrt(r) + q2 * rh, .1), .95)
            else: C = min(max(c0 + c1 * min(max((tf - 18. + 273.15) * 1.107 - (w + 273.15), 5.), 28.) - c2 * min(max(d, -4.), 4.) + c3 * g + c4 * np.sqrt(r) - c5 * w, .2), .95)
            clear = min(max(.9466 - .0269 * re - .0742 / (mu[j] + .1), .1), .9); down = S[j] * clear * min(max(1.105 - .555 * C, .3), 1.)
            ra, rb = (.389 - .0507 * re) - (.30 - .042 * re) * C * C, .3 * gas
            hi = RHOA * CPA * CH_ * U; lh = ev = 0.; melt_top = through = 0.
            if not isl:
                k = w + 273.15; ray = SB * k ** 4 * ra + 3.57 * SB * k ** 3 * (w - tb) - rb
                lh = max(RHOA * LV * CE * U * (.98 * .622 * vapour(w) / 1013. - qa), -20.); sh = hi * (w - tb); o[NET, j, i] = -lh - sh - ray; o[LIGHT, j, i] = down * (1. - (.05 + .042 * sl4)); o[SH, j, i] = sh
                t = Ti[j, i]; a = ice[j, i]; rayi = ray
                if a > 0:                                                # the ice's surface is as cold as the balance makes it
                    kc = 2. / max(hice[j, i] + .25, .25); ai = white_wet if t > -1.5 else white; tc = min(tb, 15.); k = t + 273.15
                    b0 = 4.2 + hi + kc; t += (down * (1. - ai) - (SB * k ** 4 * ra + 3.57 * SB * k ** 3 * (t - tc) - rb) - hi * (t - tc) + kc * (-1.8 - t)) / b0
                    if t > 0: melt_top = t * b0
                    t = min(max(t, -60.), 0.); through = kc * (-1.8 - t); k = t + 273.15; rayi = SB * k ** 4 * ra + 3.57 * SB * k ** 3 * (t - tb) - rb
                else: t = min(tb, 0.)
                Ti[j, i] = t; hs = hi; hc = hi * ((1. - a) * w + a * t); E = (1. - a) * lh; up_ = (1. - a) * ray + a * rayi
            else:
                o[NET, j, i] = -(SB * (Ts[j, i] + 273.15) ** 4 * ra + 3.57 * SB * (Ts[j, i] + 273.15) ** 3 * (Ts[j, i] - real) - rb)
                t = Ts[j, i]; hl = RHOA * CPA * CHL * .7 * U + 3.; sn = snow[j, i]
                al = w0 + w1 * np.exp(-soil[j, i] / w2) * (1. - sn / (sn + 15.)) + sn / (sn + 15.) * (.33 if real > -3 else .40) + .27 * min(sn / 1500., 1.)         # snow among trees and grass; old deep snow is a sheet of ice
                k = t + 273.15; gain = down * (1. - al) - (SB * k ** 4 * ra + 3.57 * SB * k ** 3 * (t - real) - rb); ev = min(max(e0 + e1 * lw, 0.), .9) * max(gain, 0.) * min(max((real + 5.) / 8., 0.), 1.)
                o[LIGHT, j, i] = down * (1. - al); b0 = 5. + hl; t = min(max(t + .7 * (gain - hl * (t - real) - ev) / b0, -75.), 60.)
                melt = min(t * b0 * dt / 3.34e5, sn) if t > 0 and sn > 0 else 0.; t -= melt * 3.34e5 / dt / b0; Ts[j, i] = t
                snow[j, i] = min(sn + r * dt / 86400. * min(max((1. - real) / 3., 0.), 1.) - melt, 3000.)
                hs = hl; hc = hl * (t + drop); E = ev; o[SH, j, i] = hl * (t - real); k = t + 273.15; up_ = SB * k ** 4 * ra + 3.57 * SB * k ** 3 * (t - real) - rb
            o[HS, j, i] = hs; o[HC, j, i] = hc; o[E_, j, i] = E; o[UP, j, i] = up_ + S[j] * thin[j, i] * (soak + soak_e * re + soak_c * C) - (v0 - v1 * 18. - v2 * C - v3 * min(np.sqrt(r), 4.) - v4 * max(tf - 23., 0.) - gas)
            o[LH, j, i] = lh; o[EV, j, i] = ev; o[MELT, j, i] = melt_top; o[THROUGH, j, i] = through; o[RAIN, j, i] = r; o[CLOUDS, j, i] = C; o[SPEED, j, i] = U; o[GUSTS, j, i] = g / gl if isl else g; o[CHILL, j, i] = k0 + k1 * np.log(1. + r) + k2 * g + (0. if isl else k5 * max(w - 29., 0.) * (1. - ice[j, i]))


def group(a, dx, wide):
    """Narrow cells near the poles are taken together (means over 2, 4, 8 ... neighbours)."""
    m = a.shape[1]
    for j in range(a.shape[0]):
        g = int(min(2 ** np.ceil(np.log2(max(wide / dx[j], 1))), m // 4))
        if g > 1: a[j] = np.repeat(a[j].reshape(-1, g).mean(1), g)


class Air:
    """land: share of land (0 or 1) in every cell, up: height of the ground in m, rows from the south."""
    def __init__(self, land, up, n=128):
        self.n, self.m = n, 2 * n; self.land, self.up = land.astype('f8'), up.astype('f8')
        d = np.pi / n; phi = (np.arange(n) + .5) * d - np.pi / 2; self.phi = phi; self.dy = R * d
        self.dx, self.dxv = R * np.cos(phi) * d, np.maximum(R * np.cos(phi + d / 2) * d, 0); self.dxv[-1] = 0; self.area = np.cos(phi)[:, None] * np.ones((1, self.m)); self.area /= self.area.sum()
        self.sin = np.sin(phi)[:, None]; self.f = 2 * OMEGA * np.sin(phi)[:, None]
        h = np.maximum(up, np.roll(up, -1, 1)); self.wall = np.exp(-h / 1500.)                               # high ground keeps the low air of its two sides apart
        self.Tb = np.broadcast_to(30 * np.cos(phi)[:, None] ** 1.5 - 5 - 8 * self.sin ** 4, (n, self.m)).copy(); self.N = self.Tb.copy(); self.Ts = self.Tb.copy(); self.Ti = np.minimum(self.Tb, -2)
        k = n // 2; self.k = k; self.Tf = self.coarse(self.Tb) + STEP_UP; self.Nf = self.Tf.copy(); d2 = np.pi / k; p2 = (np.arange(k) + .5) * d2 - np.pi / 2
        self.dx2, self.dxv2, self.dy2 = R * np.cos(p2) * d2, np.maximum(R * np.cos(p2 + d2 / 2) * d2, 0), R * d2; self.dxv2[-1] = 0; self.f2 = 2 * OMEGA * np.sin(p2)[:, None]
        self.p2 = p2
        self.far = None; self.gas = GAS_START                                                                                    # W/m2 held back by greenhouse gas, found while it runs
        self.o = np.zeros((16, n, self.m)); self.none = np.full((n, self.m), -1.)
        near = gaussian_filter(self.land, (LEE[1] / self.dy, 0), mode='nearest'); near = np.stack([gaussian_filter(a, min(LEE[1] / d_, n / 4), mode='wrap') for a, d_ in zip(near, self.dx)])
        self.lee = np.where(self.land > .5, 1., np.exp(-LEE[0] * near))
        self.warm = WARM; self.slow = 3; self.thin = np.exp(-up / 8000.)
        self.soil = np.full((n, self.m), -1.)                                                              # water in the ground, as mm of rain a day
        self.snow = np.where((self.Tb - .006 * self.up < -8) & (self.land > .5), 1500., 0.)                # mm of water

    def coarse(self, a): return a.reshape(self.n // 2, 2, self.m // 2, 2).mean((1, 3))
    def fine(self, a):                                                                                    # 2 x 2 finer, smooth
        b = np.pad(a, ((1, 1), (0, 0)), mode='edge'); b = np.concatenate([b[:, -1:], b, b[:, :1]], 1)
        q = np.empty((2 * a.shape[0], b.shape[1])); q[0::2] = .75 * b[1:-1] + .25 * b[:-2]; q[1::2] = .75 * b[1:-1] + .25 * b[2:]
        r = np.empty((2 * a.shape[0], 2 * a.shape[1])); r[:, 0::2] = .75 * q[:, 1:-1] + .25 * q[:, :-2]; r[:, 1::2] = .75 * q[:, 1:-1] + .25 * q[:, 2:]
        return r

    def month(self, u, v, rain=None, storms=None):
        """New wind: what hangs on it alone."""
        self.u, self.v = u, v; dx = self.dx[:, None]; c = np.cos(self.phi)[:, None]
        d = (np.roll(u, -1, 1) - np.roll(u, 1, 1)) / (2 * dx) + np.gradient(v * c, axis=0) / self.dy / c
        self.div = np.clip(gaussian_filter(d, 1.5, mode=('nearest', 'wrap')) * 1e6, -6, 4)                  # air that sinks (+) or rises (-), 1e-6/s
        s = 86400 / self.dx[:, None]; x = np.arange(self.m)[None] - np.clip(u * s, -8, 8); y = np.arange(self.n)[:, None] - np.clip(v * 86400 / self.dy, -8, 8); self.back = np.stack([np.clip(y, 0, self.n - 1), x + 9]); self.near = 1 - np.exp(-(np.hypot(u, v) + .5) * 86400 / FROM)
        self.u2, self.v2 = self.coarse(u), self.coarse(v); self.rain_in = rain; self.storms = storms; self.vec = np.hypot(u, v)

    def step(self, dt, sst, ice, hice, S, mu):
        """dt: seconds. sst, ice (share), hice (m): the sea. S: mean sunlight of the day above the air by latitude (n,1), mu: mean height of the sun while it shines. Fills self.sun, self.net, ..."""
        Tf = self.fine(self.Tf); land = self.land
        g = np.abs(np.gradient(self.Tf.mean(1)))[:, None] / self.dy2 * 1e6                                    # C in 1000 km
        stormy = self.storms is not None; G = GUST if stormy else GUST_FIRST; o = self.o
        gust = G[0] + G[1] * np.sqrt(self.storms) * self.lee - G[4] * self.vec if stormy else self.fine((G[0] + G[1] * np.minimum(g, 15) + G[2] * np.abs(self.f2) / (2 * OMEGA)) * np.ones(self.Tf.shape))
        if self.far is None: self.far = np.where(land > .5, self.Tb, sst)
        self.far = map_coordinates(np.pad(self.far, ((0, 0), (9, 9)), mode='wrap'), self.back, order=1, mode='nearest'); self.far += np.where(land > .5, 0., self.near) * (sst - self.far)   # the sea that lies upwind
        ground(dt, self.Tb, Tf, sst, self.far, ice, hice, np.ravel(S), np.ravel(mu), self.u, self.v, gust, self.div, self.none if self.rain_in is None else self.rain_in, land, self.up, self.thin, self.sin.ravel(), self.gas, self.Ts, self.Ti, self.snow, self.soil, o, stormy, tuple(map(float, (*DAMP, *DAMP_LAND, *SOIL, *CLOUD_LAND, CE, CH_, CHL, *CLOUD, G[2] if stormy else G[3], G[3] if stormy else G[4], GUST_LAND if stormy else 1., *ICE_WHITE, *SOAK, *LOSE, *ALBEDO, *COOL))))
        self.net, self.sun, self.sh, self.lh, self.ev, self.melt_top, self.through, self.rain, self.cloud, self.speed = (o[k] for k in (NET, LIGHT, SH, LH, EV, MELT, THROUGH, RAIN, CLOUDS, SPEED)); U = self.speed; hs, hc, E, r = o[HS], o[HC], o[E_], self.rain
        # what the ground gives the low air
        before = self.Tb.copy(); deep = 1 + DEEP * np.clip(sst - self.Tb, 0, 8) * (land < .5); mix = MIX_LOW[0] * np.minimum((o[GUSTS] / 6.) ** MIX_LOW[1], MIX_LOW[2]); k = max(1, int(np.ceil(dt / self.slow / min(3600, 3.6e9 / (mix * deep).max())))); dtl = dt / self.slow / k
        for _ in range(k):
            low_air(self.Tb, self.N, hs, hc, Tf, self.u, self.v, self.wall, self.dx, self.dxv, self.dy, dtl, LOW, *LIFT, STEP_UP, o[CHILL], mix, deep); self.Tb, self.N = self.N, self.Tb
        group(self.Tb, self.dx, 7e4)
        # free air: gains from below, from rain and light, loses to space
        x = LIFT[0] + LIFT[1] * np.clip(self.Tb + STEP_UP - Tf, 0, 4)
        lost = hc - hs * self.Tb - x * (self.Tb + STEP_UP - Tf) - o[CHILL] - LOW * (self.Tb - before) * self.slow / dt                                       # winds that meet lift their warmth up: it goes where it rains
        rainheat = r * (((E + lost) * self.area).sum() / max((r * self.area).sum(), 1e-9))                   # all that rises as vapour falls as rain
        src = x * (self.Tb + STEP_UP) + o[CHILL] + rainheat + o[UP]; d = x + LOSE[1]
        T0 = 283.; L = 3000.; fr = self.f2 / (self.f2 ** 2 + 9e-10) * 9.81 * L / T0
        ut = -fr * np.gradient(self.Tf, axis=0) / self.dy2; vt = fr * (np.roll(self.Tf, -1, 1) - np.roll(self.Tf, 1, 1)) / (2 * np.maximum(self.dx2[:, None], 1e5))
        uu, vv = np.clip(self.u2 + ut, -25, 25), np.clip(.5 * self.v2 + vt, -10, 10)
        light = np.ravel(S); mid = np.degrees((light * self.phi * np.cos(self.phi)).sum() / (light * np.cos(self.phi)).sum())      # where the sun's warmth has its middle
        hot = lambda p: np.exp(-((np.degrees(p) - BELT[1] * mid) / BELT[0]) ** 4); self.K, self.Kv = (hot(q) * MIX_FREE[0] + (1 - hot(q)) * (MIX_FREE[1] + (MIX_FREE[2] - MIX_FREE[1]) / (1 + np.exp((55 - np.abs(np.degrees(q))) / 4))) for q in (self.p2, self.p2 + self.p2[1] / 2 - self.p2[0] / 2))
        s2, dd = self.coarse(src), self.coarse(d); k = max(1, int(np.ceil(dt / (2.2e10 / MIX_FREE[0]))))
        old = self.Tf.copy()
        for _ in range(k):
            free_air(self.Tf, self.Nf, s2, dd, uu, vv, self.K, self.Kv, self.dx2, self.dxv2, self.dy2, dt / k, FREE); self.Tf, self.Nf = self.Nf, self.Tf
        a2 = self.dx2[:, None] / self.dx2.sum() / self.Tf.shape[1]; self.Tf -= ((self.Tf - old - dt / FREE * (s2 - dd * self.Tf)) * a2).sum()                 # wind only moves heat, it makes none
        even = np.exp(-((np.degrees(self.p2) - BELT[1] * mid) / EVEN[0]) ** 4)[:, None] * (1 - np.exp(-dt / 86400 / EVEN[1])); self.Tf += even * (self.Tf.mean(1, keepdims=True) - self.Tf)
        group(self.Tf, self.dx2, 1.3e5)
        # push of the wind on the water, and stirring
        k = RHOA * (CD[0] * self.vec + CD[1] * np.sqrt(np.maximum(U * U - self.vec ** 2, 0))); self.tx, self.ty = k * self.u, k * self.v; self.us3 = (RHOA * CD_NOW * U * U / 1026) ** 1.5
        # thermostat
        self.mean = (self.Tb * self.area).sum()
