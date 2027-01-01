"""What a plant feels of the climate: a few numbers for every spot on land, out of temp, rain and height. Used by s8_life.
Heat by day is drawn straight between the middles of the months. Thirst of the air (pet) after Priestley and Taylor 1972: sun by latitude and month, clouds guessed from the rain."""
import math
import numpy as np, numba as nb

MID = np.array([15.5, 45., 74.5, 105., 135.5, 166., 196.5, 227.5, 258., 288.5, 319., 349.5]); DAYS = np.array([31, 28.25, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31])
LAPSE = 6.0                     # C a km, as everywhere in this folder


@nb.njit(parallel=True, cache=True)
def _days(T, P, lat, up, MID, DAYS):
    """T, P (12, n) -> warm days (above 5 C), heat sum above 5 C, the same at the height of the sea, pet of the year"""
    n = T.shape[1]; out = np.zeros((4, n), np.float32)
    for c in nb.prange(n):
        ph = lat[c] * math.pi / 180; pres = math.exp(-max(up[c], 0.) / 8434.); lift = LAPSE * max(up[c], 0.) / 1000
        for d in range(365):
            x = d + .5; k = 0
            while k < 12 and MID[k] <= x: k += 1
            a, b = (k - 1) % 12, k % 12; ma = MID[a] - (365 if k == 0 else 0); mb = MID[b] + (365 if k == 12 else 0); f = (x - ma) / (mb - ma)
            t = T[a, c] * (1 - f) + T[b, c] * f; p = P[a, c] / DAYS[a] * (1 - f) + P[b, c] / DAYS[b] * f
            out[0, c] += t > 5; out[1, c] += max(0., t - 5); out[2, c] += max(0., t + lift - 5)
            if t <= -10: continue
            dec = -.4091 * math.cos(2 * math.pi * (d + 10) / 365); near = 1 + .033 * math.cos(2 * math.pi * d / 365)
            h = math.acos(min(1., max(-1., -math.tan(ph) * math.tan(dec))))
            top = 118.08 / math.pi * near * (h * math.sin(ph) * math.sin(dec) + math.cos(ph) * math.cos(dec) * math.sin(h))      # MJ/m2 a day above the air
            clear = .85 - .5 * (1 - math.exp(-p / 3))                                                                           # share of sunny hours
            net = .77 * (.25 + .5 * clear) * (1 + 2.67e-5 * max(up[c], 0.)) * top - (.2 + .8 * clear) * (107 - t) * .0864
            s = 4098 * .6108 * math.exp(17.27 * t / (t + 237.3)) / (t + 237.3) ** 2
            out[3, c] += max(0., 1.26 * s / (s + .0665 * pres) * net / (2.501 - .00236 * t))
    return out


def feel(T, P, lat, up):
    """{name: value for every spot}. T (12, n) in C, P (12, n) in mm a month, lat in degrees, up in m."""
    T, P, up = np.asarray(T, 'f4'), np.asarray(P, 'f4'), np.maximum(np.asarray(up, 'f4'), 0); X = {}
    X['warm_days'], X['heat'], X['heat_sea'], X['pet'] = _days(T, P, np.asarray(lat, 'f8'), up, MID, DAYS)
    X['mean'], X['cold'], X['hot'] = T.mean(0), T.min(0), T.max(0); X['swing'] = X['hot'] - X['cold']
    X['rain'] = P.sum(0); X['moist'] = X['rain'] / np.maximum(X['pet'], 50)                            # rain against thirst
    X['no_dry'] = P.min(0) - (100 - X['rain'] / 25)                                                    # Koeppen: above 0 the driest month doesn't hurt a forest
    X['wet3'] = np.sort(P, 0)[-3:].sum(0)
    s = np.argsort(T, 0, kind='stable'); hot, cold = np.take_along_axis(P, s[9:], 0), np.take_along_axis(P, s[:3], 0)
    X['summer'] = hot.sum(0); X['summer_dry'] = np.log((cold.max(0) + 3) / (hot.min(0) + 3))            # above 0: the winter is the wet time
    X['warm_rain'] = np.take_along_axis(P, s[6:], 0).sum(0) / np.maximum(X['rain'], 1); X['lift'] = LAPSE * up / 1000
    return X
