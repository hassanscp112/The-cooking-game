"""Stand-ins (part of s5_water) for two layers of the winds' step, `wind_up` and `storms`, when a world doesn't have them yet. Rain gets clearly worse with them: numbers at the end of s5_water.py."""
import numpy as np
from scipy.ndimage import distance_transform_edt
from world import *


def _skin(a, bad, rounds=300):
    """Lays a smooth skin over the mountains, so that pressure under them doesn't count."""
    m = a.shape[-1] // 2; i = distance_transform_edt(np.pad(bad, ((0, 0), (m, m)), mode='wrap'), return_distances=False, return_indices=True)
    a = np.pad(a, ((0, 0), (0, 0), (m, m)), mode='wrap')[..., i[0], i[1]][..., m:-m]
    for _ in range(rounds): a = np.where(bad, .25 * (np.roll(a, 1, -1) + np.roll(a, -1, -1) + np.concatenate([a[..., :1, :], a[..., :-1, :]], -2) + np.concatenate([a[..., 1:, :], a[..., -1:, :]], -2)), a)
    return a


def guess_up(w, n=128):
    """Wind at 1500 and 3000 m from the pressure there, which is that of the ground less the weight of the air between (cold air is heavy). Turning and a little friction hold the balance;
    near the equator, where nothing turns, the wind near the ground is taken instead."""
    from .s5_air import Air, shrink, grow
    A = Air(w, n, dict(damp_height=2000., pass_height=5000.)); p0, t, low = shrink(w.get('pressure'), n) * 100, shrink(w.get('air'), n), shrink(w.get('wind'), n); t = np.where(t < -4, -4 + .45 * (t + 4), t); out = []
    for z, calm in ((1500, 1.1), (3000, .8)):
        bad = A.h > .6 * z; T = A.smooth(_skin(t, bad), 900) + 273.15 - .003 * z; p = A.smooth(_skin(p0, bad), 300) * np.exp(-9.81 * z / 287 / T); px, py = (x / p * 287 * (T - .003 * z) for x in A.slope(p)); e = 3e-5; d = e * e + A.f ** 2
        s = A.f ** 2 / (A.f ** 2 + (4e-5) ** 2); out.append(np.stack([s * (-e * px - A.f * py) / d + (1 - s) * calm * low[:, 0], s * (-e * py + A.f * px) / d + (1 - s) * calm * low[:, 1]], 1))
    return grow(np.stack(out, 1), CH)


def guess_storms(w, n=128):
    """Storms live on the difference of heat between south and north, where the Earth's turning is felt, and travel with the wind; land brakes them."""
    from .s5_air import Air, shrink, grow
    A = Air(w, n, dict(damp_height=2000., pass_height=5000.)); t = shrink(w.get('air'), n); x, y = A.slope(A.smooth(np.where(t < -4, -4 + .45 * (t + 4), t), 700)); L = shrink(w.get('land') > 0, n)
    return grow(.81 * A.smooth(np.hypot(x, y) * 1e6 * np.abs(A.f) / 1e-4 * (1 - .4 * L), 2000), CH)
