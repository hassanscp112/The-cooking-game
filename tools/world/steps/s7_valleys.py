"""Proof of s7_slopes.py on real valleys: does the forest stand where we say the ground is damp?

Heights: Copernicus 30 m. Forest: ESA WorldCover 2021, 10 m, seen from space. Both are free on Amazon's open data; reading them needs `pip install rasterio` (only for this proof, the world itself doesn't need it).
    python3 steps/s7_valleys.py              all places        python3 steps/s7_valleys.py mongolia,atlas
A place is a square of 18 km. shady, sunny: how much forest stands on slopes over 12 degrees that look away from the sun or to it. right order: the chance that a wooded spot is damper than an open one at the same height (.5 is a coin).
Forest also follows fire, axes and sheep, so .7 is much. The knobs of s7_slopes were set on the first eight (the Americas)."""
import math, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from world import *
from steps.s7_slopes import Ground, climate_at

PLACES = dict(front_range=(40.05, -105.42), idaho=(45.15, -114.45), okanagan=(49.25, -119.95), jemez=(35.95, -106.35), chile=(-33.15, -71.), montana=(46.9, -113.6), utah=(39.6, -111.3), argentina=(-41.1, -71.05),
              mongolia=(48.25, 107.), altai=(50.45, 87.3), valais=(46.25, 7.45), qilian=(38.45, 100.1), drakensberg=(-28.9, 29.1), atlas=(31.3, -7.75), spain=(37.05, -3.1), kyrgyz=(41.6, 73.9), crete=(35.3, 24.), buryatia=(51.2, 106.6))
KEEP = os.path.join(MINE, 'valleys'); KM, CELL = 18., 45.


def load(name):
    """Heights (m), share of forest and share of fields, houses, water, ice and bare rock in every cell."""
    p = f'{KEEP}/{name}.npz'
    if os.path.exists(p): return dict(np.load(p))
    import rasterio; from rasterio.windows import from_bounds; from rasterio.enums import Resampling
    la, lo = PLACES[name]; dy = KM / 111.2 / 2; dx = dy / math.cos(math.radians(la)); n = int(KM * 1000 / CELL); t, l = math.floor(la), math.floor(lo); la = min(max(la, t + dy + .002), t + 1 - dy - .002); lo = min(max(lo, l + dx + .002), l + 1 - dx - .002); box = (lo - dx, la - dy, lo + dx, la + dy)
    def read(url, n, how):
        with rasterio.Env(GDAL_DISABLE_READDIR_ON_OPEN='EMPTY_DIR'), rasterio.open('/vsicurl/' + url) as d: return d.read(1, window=from_bounds(*box, d.transform), out_shape=(n, n), resampling=how)
    ns, ew = lambda v: f"{'N' if v >= 0 else 'S'}{abs(v):02d}", lambda v: f"{'E' if v >= 0 else 'W'}{abs(v):03d}"; f = f'Copernicus_DSM_COG_10_{ns(t)}_00_{ew(l)}_00_DEM'; z = read(f'https://copernicus-dem-30m.s3.amazonaws.com/{f}/{f}.tif', n, Resampling.bilinear).astype('f4')
    c = read(f'https://esa-worldcover.s3.eu-central-1.amazonaws.com/v200/2021/map/ESA_WorldCover_10m_2021_v200_{ns(3 * (t // 3))}{ew(3 * (l // 3))}_Map.tif', 4 * n, Resampling.nearest); part = lambda k: np.isin(c, k).reshape(n, 4, n, 4).mean((1, 3)).astype('f4')
    os.makedirs(KEEP, exist_ok=True); d = dict(z=z, tree=part([10]), other=part([40, 50, 70, 80, 90, 0]), at=np.array([la, lo])); np.savez(p, **d); return d


def order(x, tree, band):
    won = of = 0.
    for k in np.unique(band):
        a, b = x[(band == k) & (tree > .7)], x[(band == k) & (tree < .3)]
        if min(len(a), len(b)) < 80: continue
        r = np.argsort(np.argsort(np.concatenate([a, b]) + 1e-6 * np.random.default_rng(1).random(len(a) + len(b)))); m = min(len(a), len(b)); won += m * (r[:len(a)].sum() - len(a) * (len(a) - 1) / 2) / (len(a) * len(b)); of += m
    return won / of if of else np.nan


def proof(w, name):
    d = load(name); la, lo = d['at']; sky = climate_at(w, int((90 - la) / 180 * H), int((lo + 180) / 360 * W)); g = Ground(d['z'], CELL, sky); grow = [m for m in range(12) if sky['temp'][m] > 4] or [6]; damp = np.mean([g.damp(m) for m in grow], 0)
    use = (d['other'] < .1) & ~g.is_water; use[:12] = use[-12:] = use[:, :12] = use[:, -12:] = False; away = g.north / np.maximum(g.slope, 1e-3) * (1 if la > 0 else -1); shady, sunny = (use & (g.angle > 12) & q for q in (away > .7, away < -.7)); s = use & (g.angle > 8); t = d['tree']
    return t[shady].mean(), t[sunny].mean(), damp[shady].mean(), damp[sunny].mean(), order(damp[s], t[s], (d['z'] // 150)[s])


if __name__ == '__main__':
    w = World('earth', 'real'); R = {}
    for n in (sys.argv[1].split(',') if len(sys.argv) > 1 else PLACES):
        a = R[n] = proof(w, n); print(f'{n:12} forest: shady {100 * a[0]:3.0f} %, sunny {100 * a[1]:3.0f} %   our damp: shady {a[2]:.2f}, sunny {a[3]:.2f}   right order {a[4]:.2f}', flush=True)
