#!/usr/bin/env python3
"""Everything the grey ride draws and stands on, as few raw tables for the graphics card and for the feet.   pack.py LAND_NPZ LAND_FOLDER WORLD_FOLDER PLACES.json OUT_DIR
  near.bin    6657 x 6657, a point every metre: height as two bytes, low and high (LOW + v / 65535 * SPAN)
  steep.bin   3328 x 3328, every 2 m: how the ground rises to the east and to the south, -2 to 2, a byte each
  wet.bin     3328 x 3328, every 2 m: level of the water, two bytes like near.bin, 0 0: none. It reaches a little under the banks, so that the bank itself draws the shore
  trees0..3   1664, 832, 416, 208 wide: a tree for each square of 4, 8, 16, 32 m: where in it (x, z), how high (v / 6 m, 0: none), rank * 64 + kind * 16 + luck. Each table keeps the highest of four
  roof.bin    1664 x 1664, every 4 m: how high the crowns stand there (v / 6 m), how much of the ground they cover, water, road
  far.bin     2401 x 2401, every 4 m: height or water level, two bytes; water; wood. Begins 1472 m before the land
  world.bin   the same out of the map of the whole world, every 36.62 m, far enough that what lies beyond is under the edge of the round world
  sheet       see sheet.py"""
import json, os, sys
import numpy as np, numba as nb
from scipy import ndimage as ni
NPZ, LAND, WORLD, PLACES, OUT = sys.argv[1:6]; os.makedirs(OUT, exist_ok=True)
LOW, SPAN = -40., 360.; FLOW, FSPAN = -60., 1100.
f = np.load(NPZ); z, water, damp = f['z'].copy(), f['water'], f['damp']; P = json.load(open(PLACES)); wet = np.isfinite(water); rng = np.random.default_rng(8)
def two(a, lo, span): v = np.clip(np.round((a - lo) / span * 65535), 0, 65535).astype('<u2'); return np.stack([v & 255, v >> 8], -1).astype('u1')

# ---- the road is cut and heaped into the ground; on bridges the ground stays as it is
road = np.array(P['road']); on = np.ones(len(road), bool)
for b in P['bridges']: on[b['a'] + 1:b['b']] = False
mark = np.zeros(z.shape, np.int32); i, j = np.round(road[:, 1]).astype(int), np.round(road[:, 0]).astype(int); k = np.flatnonzero(on); mark[i[k], j[k]] = k + 1
d, (a, b) = ni.distance_transform_edt(mark == 0, return_indices=True); w = P['road_wide'] / 2; way = mark[a, b] - 1; t = np.clip((d - w - .3) / (1.5 + 2.2 * np.minimum(np.abs(road[way, 2] - z), 4)), 0, 1); t = t * t * (3 - 2 * t); near = d < 14; z = np.where(near & ~wet, road[way, 2] * (1 - t) + z * t, z); is_road = np.clip((w + .8 - d) / .8, 0, 1)
lev = np.where(wet, water, 0)
z = np.where(wet, np.minimum(z, water - .08), z)
# ---- water: level under the banks too, 6 m, where the bank is higher than it
e, (a, b) = ni.distance_transform_edt(~wet, return_indices=True); lv = water[a, b]; dry_by = e > 0; z = np.where(dry_by & (e < 1.5), np.maximum(z, lv + .03), z); ok = wet | ((e < 6) & (z > lv))
bad = (e < 6) & ~wet & (z <= lv); ok &= ~ni.binary_dilation(bad, iterations=2) | wet
W = np.where(ok, lv, np.nan)
# ---- under a bridge the earth stays under the planks (only for feet and picture: the trees are counted on the land as it was)
g = z.copy()
for b in P['bridges']:
    u = np.arange(b['a'], b['b'] + .01, .25); c = np.stack([np.interp(u, np.arange(len(road)), road[:, k_]) for k_ in range(3)], 1); x0, y0 = np.floor(c[:, :2].min(0)).astype(int) - 5; x1, y1 = np.ceil(c[:, :2].max(0)).astype(int) + 6
    yy, xx = np.mgrid[y0:y1, x0:x1]; far = np.hypot(xx[..., None] - c[:, 0], yy[..., None] - c[:, 1]); n = far.argmin(-1); far = far.min(-1); inside = np.minimum(u[n] - b['a'], b['b'] - u[n])
    most = c[n, 2] - .05 - .40 * np.clip(inside / 1.5, 0, 1) + .8 * np.maximum(far - 2.3, 0); g[y0:y1, x0:x1] = np.where((far < 4) & (inside > .3), np.minimum(g[y0:y1, x0:x1], most), g[y0:y1, x0:x1])
print('earth taken away under the bridges, m3:', round(float((z - g).sum())))
# ---- the water's level as the graphics card mixes it between its points: where it would stand over dry ground beside a brook, the ground is a little higher
S = W[::2, ::2]; S = np.pad(S, ((0, 1), (0, 1)), constant_values=np.nan); has = np.isfinite(S); S0 = np.where(has, S, 0); I, J = np.mgrid[:6656, :6656]; num = np.zeros(z.shape, 'f4'); den = np.zeros(z.shape, 'f4')
for a_, b_ in ((0, 0), (0, 1), (1, 0), (1, 1)):
    w_ = np.where(a_, (I % 2) * .5, 1 - (I % 2) * .5) * np.where(b_, (J % 2) * .5, 1 - (J % 2) * .5); i_, j_ = I // 2 + a_, J // 2 + b_; w_ = w_ * has[i_, j_]; num += w_ * S0[i_, j_]; den += w_
stands = np.where(den > 0, num / np.maximum(den, 1e-6), -99); over = ~wet & (stands > g - .02); print('dry metres with water over them:', over.sum(), ', how high, 50 90 100 %:', np.percentile((stands - g)[over], [50, 90, 100]).round(2), ', over 0.35 m:', int((over & (stands - g > .35)).sum())); g = np.where(over, np.maximum(g, np.minimum(stands + .03, g + .4)), g)
full = np.pad(g, ((0, 1), (0, 1)), 'edge'); two(full, LOW, SPAN).tofile(f'{OUT}/near.bin')
v = two(np.nan_to_num(W[::2, ::2], nan=LOW), LOW, SPAN); v.tofile(f'{OUT}/wet.bin')
m = g.reshape(3328, 2, 3328, 2).mean((1, 3)); gz, gx = np.gradient(m, 2.); np.clip(np.round(np.stack([gx, gz], -1) / 4 * 255 + 127.5), 0, 255).astype('u1').tofile(f'{OUT}/steep.bin')

# ---- where trees stand: nine tenths of the land, clearings about 60 m wide (steps/s9_ground.py, _wood: dry or stony ground, bog and steep rock are open first)
q = lambda a: a.reshape(1664, 4, 1664, 4).mean((1, 3)); z4, wet4, damp4 = q(z), q(wet.astype('f4')), q(damp); s4 = np.hypot(*np.gradient(ni.gaussian_filter(z4, 1), 4)); N = lambda width: (lambda a: a / a.std())(ni.gaussian_filter(rng.standard_normal((1664, 1664)), width / 8, mode='wrap'))
like = (np.clip(.5 + (damp4 - np.median(damp4)) * 1.2, 0, 1) - .5) - 1.2 * np.clip((damp4 - .85) / .12, 0, 1) * .5 - 2 * np.clip((np.degrees(np.arctan(s4)) - 36) / 10, 0, 1) + .55 * N(60) + .2 * N(15)
dry = wet4 < .01; cut = np.quantile(like[dry], .14); wood = np.clip(.5 + (like - cut) / .5, 0, 1) * dry
yy, xx = np.mgrid[:1664, :1664] * 4. + 2; off = lambda x, y: np.hypot(xx - x, yy - y)
free = np.minimum(off(*P['camp']) - 19, off(*P['hill']) - 46); free = np.minimum(free, off(*P['north']) - 12); free = np.minimum(free, off(*P['bay']) - 14)
for h in P['houses']: free = np.minimum(free, off(*h['at']) - 21)
free = np.minimum(free, q(np.minimum(d, 50)) - 3.4); free = np.minimum(free, q(np.minimum(e, 50)) - 1.5); wood = np.where(free > 0, wood, 0)
@nb.njit
def grow(wood, free, u, ox, oz):
    """every square of 4 m may carry one tree, seven of ten do: 435 on a hectare of closed wood. The strong ones first, each keeps the others out of its crown's middle"""
    n = wood.shape[0]; high = np.zeros((n, n)); who = np.argsort(-u.ravel())
    for s in who:
        i, j = s // n, s % n
        if wood[i, j] <= .35 or free[i, j] <= 0: continue
        x, z = (j + ox[i, j]) * 4, (i + oz[i, j]) * 4; big = 1e9; mid = 1e9
        for a in range(max(i - 2, 0), min(i + 3, n)):
            for b in range(max(j - 2, 0), min(j + 3, n)):
                if high[a, b] > 0:
                    d = np.hypot((b + ox[a, b]) * 4 - x, (a + oz[a, b]) * 4 - z)
                    if high[a, b] > 24: big = min(big, d)
                    elif high[a, b] > 13: mid = min(mid, d)
                    if d < 1.5: big = -1
        r = (u[i, j] * 977.13) % 1
        if big < 0: continue
        if big > 7.4: high[i, j] = 26 + 12 * r * r + 2 * r
        elif big > 3.4 and mid > 4.2: high[i, j] = 14 + 9 * r
        else: high[i, j] = 3.5 + 8.5 * r ** 1.6
    return high
ox, oz = rng.uniform(.04, .96, (2, 1664, 1664)); u = rng.random((1664, 1664)); high = grow(wood, free, u, ox, oz); chosen = rng.random((1664, 1664)) < .45; high = np.where((high > 13) | chosen, high, 0)      # so the count comes to 435
edge = np.clip(.55 + .45 * ni.distance_transform_edt(wood > .35) / 3, .55, 1); high = high * np.where(high > 13, edge, 1); ha = (wood > .9).sum() * 16 / 1e4
print('trees', (high > 0).sum(), ';', round(float((high[wood > .9] > 0).sum() / ha)), 'on a hectare of closed wood, of them over 24 m', round(float((high[wood > .9] > 24).sum() / ha)), ', 13 to 24 m', round(float(((high[wood > .9] > 13) & (high[wood > .9] <= 24)).sum() / ha)), '; wood covers', round(float((wood > .35)[dry].mean()), 3))
beech = ni.gaussian_filter(rng.standard_normal((1664, 1664)), 20); kind = np.where(high <= 13, 2, np.where(beech / beech.std() + .5 * rng.standard_normal((1664, 1664)) > .2, 1, 0)); luck = rng.integers(0, 16, (1664, 1664)); H = np.clip(np.round(high * 6), 0, 255); T = [dict(x=(np.arange(1664)[None] + ox) * 4, z=(np.arange(1664)[:, None] + oz) * 4, h=H, k=kind, l=luck)]; rank = [np.zeros((1664, 1664), int)]
for s in range(1, 4):
    o = T[-1]; n = 1664 >> s; g = o['h'].reshape(n, 2, n, 2).transpose(0, 2, 1, 3).reshape(n, n, 4); b = (g + o['l'].reshape(n, 2, n, 2).transpose(0, 2, 1, 3).reshape(n, n, 4) / 99).argmax(-1); I, J = np.mgrid[:n, :n] * 2; I, J = I + b // 2, J + b % 2; T.append({k: v[I, J] for k, v in o.items() if k != 'at'} | dict(at=(I, J)))
    for r in range(s):                                         # a tree that stands in this table as well knows it in all finer ones
        c, d_ = I, J
        for m_ in range(s - 1, r, -1): c, d_ = T[m_]['at'][0][c, d_], T[m_]['at'][1][c, d_]
        rank[r][c, d_] = s
    rank.append(np.full((n, n), s))
for s, o in enumerate(T):
    c = 4 << s; n = 1664 >> s; fx = (o['x'] / c - np.arange(n)[None]); fz = (o['z'] / c - np.arange(n)[:, None]); assert fx.min() >= 0 and fx.max() < 1; np.stack([fx * 255.99, fz * 255.99, o['h'], rank[s] * 64 + o['k'] * 16 + o['l']], -1).astype('u1').tofile(f'{OUT}/trees{s}.bin')
top = np.where(high > 20, high, 0); cover = ni.gaussian_filter((top > 0) * 1., 1.6) + 1e-3; canopy = ni.gaussian_filter(top, 1.6) / cover; cov = np.clip(ni.gaussian_filter((high > 9) * 1., 1.2) * 2.6, 0, 1) * np.clip(ni.uniform_filter((wood > .35) * 1., 3) * 1.2 - .2, 0, 1)
np.stack([np.clip(canopy * 6, 0, 255), cov * 255, q(wet.astype('f4')) * 255, q(is_road.astype('f4')) * 255], -1).round().astype('u1').tofile(f'{OUT}/roof.bin')

# ---- further out
F = np.load(f'{LAND}/far.npz'); fz, fw = F['z'].copy(), F['water']; fz[368:368 + 1664, 368:368 + 1664] = z[::4, ::4]; isw = np.isfinite(fw) | (fz < 0); top = np.where(isw, np.fmax(np.nan_to_num(fw, nan=0), fz), fz); sl = np.hypot(*np.gradient(ni.gaussian_filter(fz, 1.5), 4)); n_ = ni.gaussian_filter(rng.standard_normal(fz.shape), 7.5); n_ /= n_.std(); wf = np.clip(.5 + (n_ + 1.1) / .5, 0, 1) * ~isw * np.clip((.95 - sl) / .2, 0, 1)
wf = np.where(ni.distance_transform_edt(~isw) < 2, 0, wf); wf[368:368 + 1664, 368:368 + 1664] = cov
# a narrow brook is no wider than a dot out there, and its level would stand in the crowns: only broad water is water
np.concatenate([two(top, FLOW, FSPAN), np.stack([isw * 255, wf * 255], -1).round().astype('u1')], -1).tofile(f'{OUT}/far.bin')
c = 300000 / 8192; m = np.load(f'{WORLD}/fine_more.npz'); bx = json.load(open(f'{LAND}/land.json'))['box']; r0, c0 = int(bx[1] / c), int(bx[0] / c); R = 700; n = int(6656 / c) + 1; r1, c1 = max(r0 - R, 0), c0 - R; cols = np.arange(c1, c0 + n + R) % 8192; rows = np.arange(r1, r0 + n + R); G = np.load(f'{WORLD}/fine.npy', mmap_mode='r')[rows][:, cols] / 8.; sea = m['sea'][rows][:, cols]; lake = m['lake'][rows][:, cols] > 0; level = m['level'][rows][:, cols] / 8.
g4 = ni.zoom(fz[184:2217:1, 184:2217:1][::9, ::9], 1, order=1); print('world', G.shape, 'from', G.min(), 'to', G.max(), 'begins at', r1 * c - bx[1], c1 * c - bx[0])
land = ~sea; top = np.where(sea, 0, np.where(lake, np.maximum(level, 0), np.maximum(G, .5))); iw = sea | lake
biome = np.load(f'{WORLD}/biome.npy', mmap_mode='r'); bb = biome[np.clip(rows // 4, 0, 1023)][:, (cols // 4) % 2048] if biome.shape == (1024, 2048) else None; cover_ = np.array([0, .97, .75, .7, .86, .9, .85, .22, .05, .15, .06, .03, .35, .01, .9, 0, 0]); wo = (cover_[np.clip(bb, 0, 16)] if bb is not None else .8) * ~iw; wo = np.clip(ni.gaussian_filter(wo.astype('f4'), 2) + .12 * rng.standard_normal(wo.shape), 0, 1) * ~iw
np.concatenate([two(top, FLOW, FSPAN), np.stack([iw * 255, wo * 255], -1).round().astype('u1')], -1).tofile(f'{OUT}/world.bin')
json.dump(dict(low=LOW, span=SPAN, far_low=FLOW, far_span=FSPAN, world=dict(cols=int(G.shape[1]), rows=int(G.shape[0]), x=c1 * c - bx[0], z=r1 * c - bx[1], cell=c), box=bx, **{k: v for k, v in P.items()}), open(f'{OUT}/land.json', 'w'))
# how the far tables fit where they take over
X = (368 * 4 + np.array([-1400, 0, 3000, 6656 + 1300])); print({k: round(os.path.getsize(f'{OUT}/{k}') / 1e6, 1) for k in sorted(os.listdir(OUT))})
ys, xs = np.mgrid[20:2380:40, 20:2380:40]; wx = (xs * 4 - 1472 - (c1 * c - bx[0])) / c - .5; wz = (ys * 4 - 1472 - (r1 * c - bx[1])) / c - .5; dw = ni.map_coordinates(top.astype('f8'), [wz, wx], order=1) - np.maximum(fz[ys, xs], 0); print('world minus far land, middle and 90 %:', np.percentile(np.abs(dw), [50, 90, 99]).round(1), 'mean', dw.mean().round(2))
