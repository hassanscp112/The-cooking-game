"""Makes the real Earth's layers out of the raw files (already done, they lie in SHARED/earth/real):   python3 earth.py RAWFOLDER
Heights: Terrarium tiles (public elevation-tiles-prod). Climate: ERA5 by month, mean of 1990-2019 (public weatherbench2). Biomes: Ecoregions 2017 (public teow2016). Also `mirror`, the Earth with east and west exchanged."""
import os, sys
import numpy as np
from scipy.ndimage import map_coordinates, distance_transform_edt, label, uniform_filter
from world import *

R = sys.argv[1] + '/'; OUT = SHARED + '/earth/real/'; os.makedirs(OUT, exist_ok=True)
days = np.array([31, 28.25, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31])[:, None, None]


def grid(a, lat0, dlat, dlon, n, m):
    """a[..., lat, lon] with lon beginning at 0 east, onto n x m of ours"""
    Y, X = np.meshgrid(np.clip((lats(n) - lat0) / dlat, 0, a.shape[-2] - 1), (lons(m) % 360) / dlon + 1, indexing='ij')
    return np.stack([map_coordinates(np.pad(b, ((0, 0), (1, 2)), mode='wrap'), [Y, X], order=1) for b in a])

def keep(name, a): a = np.asarray(a); assert np.isfinite(a).all(), name; np.save(OUT + name, a.astype(LAYERS[name][3])); print(name, a.shape, round(float(a.min()), 2), round(float(a.mean()), 2), round(float(a.max()), 2))

def fill(a, good):
    i = distance_transform_edt(~np.pad(good, ((0, 0), (200, 200)), mode='wrap'), return_distances=False, return_indices=True); p = np.pad(a, ((0, 0), (200, 200)), mode='wrap'); return p[tuple(i)][:, 200:-200]

z = np.load(R + 'height.npy'); b = np.load(R + 'biome.npy').copy(); realm = np.load(R + 'realm.npy').copy()
b[b == 99] = 15; b[-1] = b[-2]; realm[-1] = realm[-2]; b[(b == 11) & (lats(H) < -61)[:, None] & (z > 200)] = 15
part, n = label(b == 0); size = np.bincount(part.ravel()); sea = np.zeros(n + 1, bool)
for i in range(1, n + 1):
    if size[i] < 12 or i == size[1:].argmax() + 1: sea[i] = True; continue
    sea[i] = z[part == i].mean() < 60 and not (abs(lats(H)[np.where(part == i)[0].mean().astype(int)] - 41.5) < 8 and 48 < lons(W)[np.where(part == i)[1].mean().astype(int)] < 63)      # all but lakes, the Caspian and the Aral
land = np.where(b > 0, 1, np.where(sea[part], 0, 2)).astype('u1')
z = np.where((land == 0) & (z > -1), -1, z); z = np.where((land == 1) & (z < .5) & (z > -25), .5, z)
keep('height', z); keep('land', land); keep('biome', b); keep('realm', realm)

e = lambda v: np.load(R + f'era_{v}.npy'); g = lambda a: grid(a, -89.6484375, .703125, .703125, CH, CW)
u, v = g(e('10m_u_component_of_wind')), g(e('10m_v_component_of_wind')); keep('wind', np.stack([u, v], 1)); keep('pressure', g(e('mean_sea_level_pressure')) / 100)
s = e('sea_surface_temperature') - 273.15; i = e('sea_ice_cover'); ok = np.isfinite(s).all(0)
keep('sst', g(np.stack([fill(np.nan_to_num(x), ok) for x in s]))); keep('ice', np.clip(g(np.stack([fill(np.nan_to_num(x), np.isfinite(i).all(0)) for x in i])), 0, 1))
t = np.load(R + 'fine_2m_temperature.npy') - 273.15; rain = np.load(R + 'fine_total_precipitation_24hr.npy') * 1000
up = np.maximum(z, 0) * (land > 0); rough = uniform_filter(up, (3, 3), mode=('nearest', 'wrap'))                 # what ERA5 took for the ground
tf = grid(t, 90, -.25, .25, H, W); keep('temp', tf - 6.0 * (up - rough) / 1000); keep('air', to_c(tf + 6.0 * rough / 1000)); rf = np.maximum(grid(rain, 90, -.25, .25, H, W), 0) * days; keep('rain', rf); keep('rain_rough', to_c(rf))
m = SHARED + '/mirror/'; os.makedirs(m, exist_ok=True)
for name in ('height', 'land'): np.save(m + name, np.load(OUT + name + '.npy')[:, ::-1])
