"""How good step 7 is, beside the real soil map of the Earth.

python3 steps/s7_measure.py                the numbers, west (learned there) and east (never seen)
python3 steps/s7_measure.py picture X.png  ours beside the real one, and how well plants grow
The real map: out/share.npy and ground.npz of s7_earth.py (EARTH below). spot: how much of the square really is the soil we name. family: the same with soils that are alike taken together. mixture: how much of the mixture of soils
within 100 km is the same as in nature. Beside it what one gets without any knowledge (the same soils, as often, anywhere) and the best any map can get that names one soil a square."""
import os, sys
import numpy as np
from scipy.ndimage import gaussian_filter
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from world import *
from steps.s7_kinds import *
EARTH = os.environ.get('SOIL_REAL', f'{os.path.dirname(SHARED)}/offers/soil/earth'); md = ('nearest', 'wrap')
FAMILY = [('CR',), ('HS', 'GL', 'FL'), ('PZ', 'RT'), ('UM', 'CM', 'LV', 'PL'), ('NT', 'FR', 'AC', 'PT', 'LX'), ('CH', 'KS', 'PH'), ('VR',), ('AN',), ('SC', 'SN', 'GY', 'CL'), ('AR', 'RG'), ('LP',)]
fam = np.zeros(32, int)
for i, f in enumerate(FAMILY, 1): fam[[CODE[k] for k in f]] = i


def truth():
    """Share of every soil in every square (32, H, W), by our codes. Names of older maps that WRB 2022 has given up go to the nearest living one; made ground, rock and water are left out."""
    from steps.s7_earth import GROUPS
    s = np.load(f'{EARTH}/share.npy', mmap_mode='r'); Q = np.zeros((32, H, W), 'f4'); also = {'AL': 'AC', 'ST': 'PL'}
    for i, g in enumerate(GROUPS):
        g = also.get(g, g)
        if g in CODE and CODE[g] < 30: Q[CODE[g]] += s[i]
    n = Q.sum(0); return Q / np.maximum(n, 1e-6), n > 50


def mix(c, Q, ok, s=5):
    f = lambda a: gaussian_filter((a * ok).astype('f4'), s, mode=md); k = np.maximum(f(np.ones_like(ok, 'f4')), 1e-4); return sum(np.minimum(f(c == g), f(Q[g])) for g in range(1, 28)) / k


def measure(w, Q=None, ok=None):
    c = w.get('soil'); Q, ok = truth() if Q is None else (Q, ok); ok = ok & (c > 0) & (c < 30); A = np.broadcast_to(w.area()[:, None], c.shape); west = np.broadcast_to(lons(W)[None] < -30, c.shape); I, J = np.indices(c.shape, sparse=True); hit = Q[c, I, J]; kin = sum(Q[g] * (fam[c] == fam[g]) for g in range(1, 28)); best = Q.argmax(0); m = mix(c, Q, ok); mb = mix(best, Q, ok)
    for n, k in (('west', west & ok), ('east', ~west & ok)):
        a = A[k] / A[k].sum(); p = np.array([(a * Q[g][k]).sum() for g in range(32)]); pf = np.bincount(fam, p, 12); q = np.bincount(c[k], a, 32); av = lambda x: float((a * x[k]).sum())
        print(f'{n}: spot {av(hit):.3f} (no knowledge {(p * q).sum():.3f}, best {av(Q.max(0)):.3f})   family {av(kin):.3f} ({(pf * np.bincount(fam, q, 12)).sum():.3f})   mixture {av(m):.3f} (best {av(mb):.3f})   shares of the soils wrong by {50 * np.abs(p - q)[1:28].sum():.0f} % of the land')
    return Q, ok


def picture(w, path, Q, ok):
    from PIL import Image, ImageDraw
    pal = np.zeros((32, 3)); pal[0] = (24, 40, 66)
    for k, v in SOILS.items(): pal[k] = [int(v[2][i:i + 2], 16) for i in (0, 2, 4)]
    real = np.where(ok, Q.argmax(0), np.where(w.get('soil') > 0, 30, 0)); ims = [pal[c][50:880].astype('u1') for c in (w.get('soil'), real)]; im = Image.fromarray(np.concatenate(ims, 0)); im.save(path)


if __name__ == '__main__':
    w = World('earth'); Q, ok = measure(w)
    if len(sys.argv) > 2: picture(w, sys.argv[2], Q, ok)
