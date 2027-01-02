"""Rain in the single valley and on the single slope (part of s5_water). Air and water are reckoned on cells of 78 km; here every 20 km cell gets its share.
Wetter: slopes the wind climbs, and high ground, where clouds hang low and drops have a short way down. Drier: the far side and the valleys between. What one cell gets more, its neighbours within `share_km` get less:
no drop is made or lost. Slopes are seen `drift_km` wide, because drops drift that far while they fall. The numbers were found with 11,600 rain stations of the Americas; there this comes nearer to them than the weather archive itself."""
import numpy as np
from scipy import fft
from scipy.ndimage import gaussian_filter1d
from scipy.special import erf
from world import *
from .s5_air import DAYS, grow, shrink


class Slopes:
    def __init__(s, w, knobs):
        s.k = k = knobs; s.land = w.get('land') > 0; h = (np.maximum(w.get('height'), 0) * s.land).astype('f4'); s.d, s.dx = w.cell()
        s.h = s.blur(h, k['drift_km']); s.gx = ((np.roll(s.h, -1, 1) - np.roll(s.h, 1, 1)) / (2000 * np.maximum(s.dx, 2)[:, None])).astype('f4')
        b = np.pad(s.h, ((1, 1), (0, 0)), mode='edge'); s.gy = ((b[:-2] - b[2:]) / (2000 * s.d)).astype('f4'); s.steep = np.hypot(s.gx, s.gy) + 1e-7; s.above = np.clip(k['high_wet'] * (s.h - s.blur(h, k['share_km'])) / 1000, -.7, 3)

    def blur(s, a, km):
        b = gaussian_filter1d(a, km / 2.355 / s.d, axis=-2, mode='nearest'); F = fft.rfft(b, axis=-1, workers=4); k = np.arange(F.shape[-1]) * 2 * np.pi / (2 * H * np.maximum(s.dx, 1))[:, None]
        return fft.irfft(F * np.exp(-.5 * (k * km / 2.355) ** 2).astype('f4'), W, axis=-1, workers=4).astype('f4')

    def rain(s, rain, X, u, v, storms, low):
        """rain (mm a month), X (see s5_air), wind and storms on cells of any size -> rain on grid f."""
        k = s.k; n = rain.shape[-2]; out = np.empty((12, H, W), 'f4')
        for m in range(12):
            P, x, a, b, t = (grow(y[m], H) for y in (rain, X, u, v, storms)); P = np.maximum(P, 0)
            g = (k['breeze'] + k['breeze_storm'] * t) * s.steep; q = (a * s.gx + b * s.gy) / g                                # mean of the wind up the slope, blowing now this way, now that
            lifted = g * (.39894 * np.exp(-.5 * q * q) + q * .5 * (1 + erf(q * .70711))) / low * 86400 * DAYS[m] * x * np.exp(-s.h / low)
            f = np.maximum(1 + np.minimum(k['slope_wet'] * lifted / np.maximum(P, 5), 1) + s.above, .3); f = np.where(s.land, P * f / s.blur(f, k['share_km']), P)
            for _ in range(2): f *= grow((rain[m] + 1e-3) / (shrink(f, n) + 1e-3), H)                                          # the 78 km cell keeps what it had
            out[m] = f
        return s.bend(np.maximum(out, 0), u, v)

    def bend(s, rain, u, v, most=12000., steps=6):
        """The wettest places on the Earth get about 12 000 mm a year. What goes over that is bent softly toward it, and the rest drifts on with the wind of its month and falls over the next 120 km, so no drop gets lost."""
        free = most / 4; rain = rain.astype('f4'); ball = np.cos(np.radians(lats(H))); a, b = (grow(x, H) for x in (u, v)) if (rain.sum(0) > most - free).any() else (0, 0)
        for turn in range(60):
            year = rain.sum(0); r, c = np.nonzero(year > (most if turn else most - free) + 1); over = year[r, c] - most
            if turn == 0: over = over + free * np.exp(-(over + free) / free)                            # once softly, then only what still stands over the top
            if not len(r): break
            gone = rain[:, r, c] * (over / year[r, c]); rain[:, r, c] -= gone; x, y = a[:, r, c], b[:, r, c]; z = np.maximum(np.hypot(x, y), 1e-6)
            for k in range(1, steps + 1):
                to = np.clip(np.rint(r - y / z * k).astype(int), 0, H - 1); m = np.arange(12)[:, None]; np.add.at(rain, (m, to, np.rint(c + x / z * k).astype(int) % W), gone / steps * ball[r] / ball[to])
        return rain
