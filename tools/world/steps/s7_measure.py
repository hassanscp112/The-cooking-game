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


def real_good(Q):
    """How well plants grow on the real ground: the same sum as for ours (s7_kinds.food), out of what was measured in the ground itself."""
    g = np.load(f'{EARTH}/ground.npz'); f = lambda n: np.nan_to_num(g[n].astype('f4'), nan=0.); roots = sum(Q[k] * HOLDS[k][10] for k in HOLDS); light = 1 - .7 * Q[2] - .4 * Q[1] - .3 * Q[18]      # peat, frozen moss and ash are light: a metre of them holds less than its weight in % says
    return food(f('ph'), f('sand'), f('clay'), f('coarse'), f('carbon') * light, f('cec') * light, f('teb') * light, f('lime'), f('salt'), f('sodium_low'), roots)


def how_good(w, Q, ok):
    r = real_good(Q); o = w.get('fertile').astype('f4'); ok = ok & (w.get('soil') > 0) & (w.get('soil') < 30); A = np.broadcast_to(w.area()[:, None], r.shape); west = np.broadcast_to(lons(W)[None] < -30, r.shape); wide = lambda a: gaussian_filter((a * ok).astype('f4'), 5, mode=md) / np.maximum(gaussian_filter(ok.astype('f4'), 5, mode=md), 1e-3)
    def same(a, b, k): x, y, v = a[k], b[k], A[k]; x, y = x - np.average(x, weights=v), y - np.average(y, weights=v); return (v * x * y).sum() / np.sqrt((v * x * x).sum() * (v * y * y).sum())
    print('how well plants grow, likeness to the real ground (1 = the same): ' + ', '.join(f'{n} {same(o, r, k & ok):.2f}, in the mean of 100 km {same(wide(o), wide(r), k & ok):.2f}' for n, k in (('west', west), ('east', ~west)))); return r


def picture(w, path, Q, ok, r):
    from PIL import Image, ImageDraw, ImageFont
    pal = np.zeros((32, 3)); pal[0] = (24, 40, 66); cut = slice(60, 850)
    for k, v in SOILS.items(): pal[k] = [int(v[2][i:i + 2], 16) for i in (0, 2, 4)]
    c, o = w.get('soil'), w.get('fertile'); real = np.where(ok, Q.argmax(0), np.where(c > 0, np.where(c == 31, 31, 30), 0)); ramp = np.array([[226, 214, 186], [196, 190, 112], [98, 146, 66], [22, 84, 34]], 'f4')
    def green(f, no): v = np.clip(f * 3.4, 0, 2.999); i = v.astype(int); q = ramp[i] + (ramp[i + 1] - ramp[i]) * (v - i)[..., None]; q[c == 0] = pal[0]; q[no] = pal[30]; q[c == 31] = pal[31]; return q
    S = 2048; h = 790; im = Image.new('RGB', (2 * S + 60, 2 * h + 430), (250, 248, 243)); d = ImageDraw.Draw(im); font = lambda s: ImageFont.truetype('DejaVuSans.ttf', s)
    for i, (a, t) in enumerate(((pal[c], 'Our soils, worked out from climate, rock, slope and time'), (pal[real], 'The real soils of the Earth (the commonest in every square)'), (green(o, (c >= 30)), 'How well plants grow on them: ours'), (green(r, ~ok & (c > 0)), 'How well plants grow: from what was measured in the real ground'))):
        x, y = 20 + (i % 2) * (S + 20), 70 + (i // 2) * (h + 70); im.paste(Image.fromarray(a[cut].astype('u1')), (x, y)); d.text((x + 6, y - 50), t, fill=(40, 36, 30), font=font(34))
    y = 2 * (h + 70) + 20
    for i, k in enumerate(k for k in SOILS if k < 31): x = 30 + (i % 7) * 585; yy = y + (i // 7) * 64; d.rectangle((x, yy, x + 56, yy + 42), fill=tuple(int(v) for v in pal[k]), outline=(90, 84, 76)); d.text((x + 68, yy + 4), SOILS[k][1], fill=(40, 36, 30), font=font(28))
    im.save(path)


if __name__ == '__main__':
    w = World('earth'); Q, ok = measure(w); r = how_good(w, Q, ok)
    if len(sys.argv) > 2: picture(w, sys.argv[2], Q, ok, r)
