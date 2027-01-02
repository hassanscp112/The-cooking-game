"""Is our weather the Earth's?   python3 -m steps.s5_proof [OUT.png]        (after s5_weather has run on 'earth')
Compares fog, thunder, dust and snowstorms with the days counted at weather stations (NOAA's GSOD and ISD, 1981 to 1995; stations that don't report the weather are left out),
and great tropical storms with the tracks of 1990 to 2019 (NOAA's TC PRIMED). West is the Americas, where the numbers were found; east is the test."""
import os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import map_coordinates
from world import *
from .s5_sky import DAYS

TRUTH = [os.path.join(SHARED, 'earth/real/weather_truth.npz'), os.path.join(os.path.dirname(SHARED), 'offers/weather/truth.npz')]
RAMP = {'fog': ('10202e', '2f5d73', '7fb0bb', 'e4eee8'), 'thunder': ('171a33', '4a3f7a', 'c2694f', 'ffdf80'), 'dust': ('16202a', '6b4a33', 'c98a3f', 'ffe0a0'), 'blizzard': ('122033', '3b6a94', '9cc7de', 'ffffff'), 'cyclone': ('10202e', '27686b', '7fc08a', 'fff3a8')}
MOST = {'fog': 120, 'thunder': 150, 'dust': 100, 'blizzard': 60, 'cyclone': 60}                                         # days (storms: % of years) at the bright end


def truth(): return np.load(next(p for p in TRUTH if os.path.exists(p)))
def at(a, p):
    n, m = a.shape[-2:]; y = (90 - p[:, 0]) / 180 * n - .5; x = ((p[:, 1] + 180) % 360) / 360 * m + 1.5
    return np.stack([map_coordinates(np.pad(np.asarray(b, 'f4'), ((0, 0), (2, 2)), mode='wrap'), [np.clip(y, 0, n - 1), x], order=1) for b in a])
def year(p, ok=None): ok = np.isfinite(p) if ok is None else ok; d = DAYS[:, None]; return (np.where(ok, p, 0) * d).sum(0) / np.maximum((ok * d).sum(0), 1) * 365


def numbers(w, t=None, tell=True):
    """{layer: {west, east: (likeness of the months, of the year, of the year's logarithm, ours days, real days)}}"""
    t = truth() if t is None else t; out = {}
    for n in ('fog', 'thunder', 'dust', 'blizzard'):
        p = t[n + '_at']; y = t[n].T; ok = np.isfinite(y) & (t[n + '_days'].T > 0); a = at(w.get(n), p) / 100; out[n] = {}
        for part, q in (('west', p[:, 1] < -30), ('east', p[:, 1] >= -30)):
            m = ok & q; full = m.sum(0) >= 10; A, B = year(a, m)[full], year(np.nan_to_num(y), m)[full]; c = lambda u, v: float(np.corrcoef(u, v)[0, 1]); out[n][part] = (c(a[m], y[m]), c(A, B), c(np.log(A + 2), np.log(B + 2)), float(A.mean()), float(B.mean()), int(full.sum()))
    r = 1 - np.exp(-t['cyclone']); a = to_c(w.get('cyclone')) / 100; lat = np.abs(lats(CH)) < 50; out['cyclone'] = {}
    for part, q in (('west', lons(CW) < -30), ('east', lons(CW) >= -30)):
        g = lambda x: x[:, lat][:, :, q].ravel(); yr = lambda x: 1 - np.prod(1 - x, 0, keepdims=True); c = lambda u, v: float(np.corrcoef(u, v)[0, 1]); out['cyclone'][part] = (c(g(a), g(r)), c(g(yr(a)), g(yr(r))), float('nan'), 100 * float(g(yr(a)).mean()), 100 * float(g(yr(r)).mean()), 0)
    if tell:
        for n, v in out.items():
            for part, (m, y_, l, A, B, c) in v.items(): print(f'{n:9} {part}: likeness of the months {m:.2f}, of the year {y_:.2f} (log {l:.2f}); ours {A:5.1f}, real {B:5.1f} {"days a year" if c else "% of years, mean"}' + (f'; {c} stations' if c else ''))
    return out


def paint(x, name):
    c = np.array([[int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in RAMP[name]], 'f4'); v = np.clip(np.asarray(x, 'f4') / MOST[name], 0, 1) ** .6 * (len(c) - 1); return np.stack([np.interp(v, np.arange(len(c)), c[:, i]) for i in range(3)], -1)


def picture(w, out, t=None, wide=1000):
    """Left ours, right the real Earth"""
    t = truth() if t is None else t; hi = wide // 2; names = ('fog', 'thunder', 'dust', 'blizzard', 'cyclone'); im = Image.new('RGB', (2 * wide + 12, (hi + 26) * len(names)), (12, 14, 18)); D = ImageDraw.Draw(im); land = w.get('land') > 0
    title = {'fog': 'fog, days a year', 'thunder': 'thunder, days a year', 'dust': 'dust and sandstorms, days a year', 'blizzard': 'snowstorms, days a year', 'cyclone': 'great tropical storm within 150 km, % of years'}
    edge = land ^ np.roll(land, 1, 1) | land ^ np.roll(land, 1, 0); small = lambda a: np.asarray(Image.fromarray(a.astype('u1')).resize((wide, hi), Image.BILINEAR)); rim = small(edge * 255)[..., None] / 255.
    for i, n in enumerate(names):
        y0 = i * (hi + 26); ours = w.get(n); a = (ours * DAYS[:, None, None]).sum(0) / 100 if n != 'cyclone' else 100 * (1 - np.prod(1 - ours / 100., 0)); a = paint(a, n)
        im.paste(Image.fromarray(np.clip(small(a) * (1 - .35 * rim) + 90 * .35 * rim, 0, 255).astype('u1')), (0, y0 + 22)); D.text((6, y0 + 5), title[n] + ': OURS', fill=(235, 235, 225)); D.text((wide + 18, y0 + 5), 'MEASURED ON THE EARTH', fill=(235, 235, 225))
        if n == 'cyclone': b = small(paint(100 * (1 - np.exp(-t['cyclone'].sum(0))), n).repeat(4, 0).repeat(4, 1)) * (1 - .35 * rim) + 90 * .35 * rim
        else: b = np.where(small(land * 255)[..., None] > 127, 34, 20) * np.ones(3) + rim * 40
        p = Image.fromarray(np.clip(b, 0, 255).astype('u1'))
        if n != 'cyclone':
            q = ImageDraw.Draw(p); d = year(t[n].T); o = np.argsort(d); c = paint(d, n).astype(int)
            for j in o: la, lo = t[n + '_at'][j]; x, y = (lo + 180) / 360 * wide, (90 - la) / 180 * hi; q.ellipse((x - 3, y - 3, x + 3, y + 3), fill=tuple(int(v) for v in c[j]))
        im.paste(p, (wide + 12, y0 + 22))
    im.save(out)


if __name__ == '__main__':
    w = World('earth', use='real'); numbers(w)
    if sys.argv[1:]: picture(w, sys.argv[1])
