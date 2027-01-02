#!/usr/bin/env python3
"""The map of the land for the grey ride, grey as well.   map.py LAND_NPZ LAND_FOLDER PLACES.json SMALL_DIR      (after squeeze.py)
  map.dat   1664 x 1664, every 4 m: hills in soft light from the north-west, wood a little darker than clearings, broad water dark
  sea.dat   416 x 416, every 16 m: how far it is to the open sea, metres, two bytes, low and high
  land.json gets `over`: for each bridge, whether the water under it is on the map. There the road on the map pauses, so that road and water never run across one another.
Brooks narrower than 7 m are left out: on a map this small they only make crossings."""
import json, sys
import numpy as np
from scipy import ndimage as ni
from PIL import Image
NPZ, LAND, PLACES, OUT = sys.argv[1:5]
f = np.load(NPZ); z, water = f['z'], f['water']; wet = np.isfinite(water); P = json.load(open(PLACES)); n = 1664
deep = ni.distance_transform_edt(wet); core = deep > 3.5; broad = ni.distance_transform_edt(~core) < 4.5; broad &= wet; lab, k = ni.label(broad, np.ones((3, 3))); size = np.bincount(lab.ravel()); size[0] = 0; broad = size[lab] > 2500
thick = ni.distance_transform_edt(~broad) < 3                  # a river stays a line on the small map
q = lambda a: a.reshape(n, 4, n, 4).mean((1, 3)); z4, w4 = q(z), q(thick.astype('f4')); roof = np.asarray(Image.open(f'{OUT}/roof.dat'))[..., 1] / 255.
s = ni.gaussian_filter(z4, 2.0); gz, gx = np.gradient(s, 4.); light = np.array([-.55, .62, -.55]); light /= np.linalg.norm(light); up = np.stack([-gx * 1.3, np.ones_like(gx), -gz * 1.3], -1); up /= np.linalg.norm(up, axis=-1, keepdims=True); lit = np.clip((up * light).sum(-1), 0, 1) / light[1]
tone = (.54 + .24 * np.clip(z4 / max(z4.max(), 1), 0, 1)) * (.35 + .65 * lit) * (1 - .22 * ni.gaussian_filter(roof, .8)); rgb = np.stack([tone] * 3, -1) * [1, 1, .97]; w4 = np.clip(w4, 0, 1)[..., None]; rgb = rgb * (1 - w4) + np.array([.085, .125, .165]) * w4
Image.fromarray((np.clip(rgb, 0, 1) * 255).round().astype('u1')).save(f'{OUT}/map.dat', 'PNG')
# ---- the open sea, also beyond the land
F = np.load(f'{LAND}/far.npz'); fz, fw = F['z'], F['water']; sea = (np.isfinite(fw) & (np.abs(np.nan_to_num(fw, nan=9)) < .01)) | (fz < 0) & ~np.isfinite(fw); near = wet & (np.abs(np.nan_to_num(water, nan=9)) < .01); sea[368:368 + n, 368:368 + n] = near[::4, ::4]
core = ni.distance_transform_edt(sea) * 4 > 40; lab, k = ni.label(core); size = np.bincount(lab.ravel()); size[0] = 0; core = size[lab] > 4000; sea &= ni.distance_transform_edt(~core) * 4 < 60; off = ni.distance_transform_edt(~sea) * 4
d = off[368:368 + n, 368:368 + n][2::4, 2::4]; v = np.clip(d.round(), 0, 65535).astype('<u2'); Image.fromarray(np.stack([v & 255, v >> 8], -1).astype('u1'), 'LA').save(f'{OUT}/sea.dat', 'PNG')
J = json.load(open(f'{OUT}/land.json')); R = np.array(P['road'])[:, :2].round().astype(int); J['over'] = [bool(broad[R[b['a']:b['b'] + 1, 1], R[b['a']:b['b'] + 1, 0]].any()) for b in P['bridges']]; json.dump(J, open(f'{OUT}/land.json', 'w'))
at = lambda p: int(d[min(int(p[1]) // 16, 415), min(int(p[0]) // 16, 415)]); print('bridges over water on the map:', J['over'], '; to the sea from', {k: at(P[k]) for k in ('camp', 'village', 'hill', 'bay', 'north', 'wood')}, '; water on the map', round(float(broad.mean()), 3))
on = broad[R[:, 1], R[:, 0]]; i = np.flatnonzero(on); print('road metres in mapped water away from a bridge:', sum(1 for a in i if not any(b['a'] - 2 <= a <= b['b'] + 2 for b in P['bridges'])))
