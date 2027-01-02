#!/usr/bin/env python3
"""Where things stand on the first land of World 8, for the grey ride: the village as boxes of the real houses' size, the camp, the road village - camp - sea bay with its plank bridges,
and the six places one can jump to.   places.py LAND_NPZ GAME TOOLS_WORLD OUT.json
  LAND_NPZ: z, water, damp of the whole land, a point every metre (pack.py makes it). GAME: the repository, for the real village. TOOLS_WORLD: tools/world of the world system (ground_way.py).
x, z: metres from the land's north-west corner."""
import json, struct, sys
import numpy as np
from scipy import ndimage as ni
NPZ, GAME, TW, OUT = sys.argv[1:5]; sys.path.insert(0, TW)
import ground_way as gw
CAMP, VILLAGE, BAY = (2518, 4898), (1278, 3634), (5110, 5354)
ROAD = 3.0                                                     # m wide
f = dict(np.load(NPZ)); z, water = f['z'], f['water']; wet = np.isfinite(water); deep = np.where(wet, water - z, 0)
at = lambda a, x, y: a[np.clip(np.round(y).astype(int), 0, 6655), np.clip(np.round(x).astype(int), 0, 6655)]

# ---- the real houses: how wide, deep and high each is in its own frame, out of the finished village
L = json.load(open(f'{GAME}/tools/art/village/layout.json')); b = open(f'{GAME}/game/assets/village/village.glb', 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; J = json.loads(b[20:20 + n]); blob = b[28 + n:]
def points(name):
    m = next(k for k in J['nodes'] if k.get('name') == name); a = J['accessors'][J['meshes'][m['mesh']]['primitives'][0]['attributes']['POSITION']]; v = J['bufferViews'][a['bufferView']]
    s = v.get('byteStride', 12); raw = np.frombuffer(blob, 'u1', a['count'] * s, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, s)[:, :12]; return np.ascontiguousarray(raw).view('<f4').reshape(-1, 3)
rot = lambda p, t: np.stack([p[..., 0] * np.cos(t) + p[..., 1] * np.sin(t), -p[..., 0] * np.sin(t) + p[..., 1] * np.cos(t)], -1)      # (x, z) by rotation.y = t
houses = []
for h in L['houses'] + [dict(name='oven', at=L['oven']['at'], turn=L['oven']['turn'], high=L['oven']['high'])]:
    p = points('Oven' if h['name'] == 'oven' else 'House_' + h['name']); q = rot(p[:, [0, 2]] - h['at'], -np.radians(h['turn'])); up = p[:, 1] - h['high']
    wall = np.abs(up - 1.2) < .7; lo, hi = np.percentile(q[wall], 4, 0), np.percentile(q[wall], 96, 0); roof = up > 2.2; a, c = np.percentile(q[roof], .5, 0), np.percentile(q[roof], 99.5, 0)
    houses.append(dict(name=h['name'], at=h['at'], turn=h['turn'], walls=[*lo, *hi], roof=[*a, *c], eaves=float(np.percentile(up[roof & ((np.abs(q - (a + c) / 2) > .46 * (c - a)).any(1))], 30)), top=float(np.percentile(up, 99.7))))
mid = np.array([113., 54.]); street = np.array([p for p in L['road'] if 52 < p[0] < 172], float)

# ---- where the village lies: the turn and the place where every house stands dry and nearly level, the street too
slope = np.hypot(*np.gradient(ni.gaussian_filter(z, 3))); far_wet = ni.distance_transform_edt(~wet)
best = None
for t in np.radians(np.arange(0, 360, 10)):
    for dx in range(-130, 131, 13):
        for dz in range(-130, 131, 13):
            o = np.array(VILLAGE) + (dx, dz); c = o + rot(np.array([h['at'] for h in houses]) - mid, t); s = o + rot(street - mid, t); d = at(far_wet, *c.T); e = at(far_wet, *s.T)
            if d.min() < 15 or e.min() < 7: continue
            cost = at(slope, *c.T).mean() * 300 + at(slope, *s.T).mean() * 200 + np.hypot(dx, dz) * .05 + max(d.min() - 25, 0) * .4      # by the river, not far from it
            if best is None or cost < best[0]: best = (cost, t, o)
cost, t, o = best; print('village turned by', round(np.degrees(t)), 'at', o, 'cost', round(cost, 1))
street = o + rot(street - mid, t)
for h in houses:
    h['at'] = (o + rot(np.array(h['at']) - mid, t)).round(2).tolist(); h['turn'] = round(float((h['turn'] + np.degrees(t)) % 360), 1); x0, z0, x1, z1 = h['walls']; g = np.stack(np.meshgrid(np.linspace(x0, x1, 9), np.linspace(z0, z1, 9)), -1).reshape(-1, 2); q = np.array(h['at']) + rot(g, np.radians(h['turn'])); y = at(z, *q.T); h['floor'] = round(float(y.max()) + .12, 2); h['foot'] = round(float(y.min()) - .4, 2)
    for k in ('walls', 'roof', 'eaves', 'top'): h[k] = np.round(h[k], 2).tolist()
    print(h['name'], h['at'], 'walls', h['walls'], 'eaves', h['eaves'], 'top', h['top'], 'ground differs by', round(h['floor'] - h['foot'] - .52, 2))

# ---- the road. Houses are in nobody's way, and the camp's clearing neither
g = dict(f); block = np.zeros_like(z, bool)
for h in houses: block[int(h['at'][1]) - 9:int(h['at'][1]) + 10, int(h['at'][0]) - 9:int(h['at'][0]) + 10] = True
yy, xx = np.ogrid[:6656, :6656]; block |= (xx - CAMP[0]) ** 2 + (yy - CAMP[1]) ** 2 < 12 ** 2
g['water'] = np.where(block, z + 9, water)                       # as if there were deep water: the search keeps away
by_camp = None
for a in np.radians(np.arange(0, 360, 15)):                      # it comes by 16 m beside the camp's middle, where the ground is best
    p = np.array(CAMP) + 16 * np.array([np.cos(a), np.sin(a)]); v = at(slope, *p) * 50 + (at(far_wet, *p) < 10) * 9
    if by_camp is None or v < by_camp[0]: by_camp = (v, p)
by_camp = by_camp[1]; ends = [street[0], street[-1]]; r = gw.rough(g); r = (r[0], r[1], np.where(r[2] > .05, np.maximum(r[2], 2.6), 0), r[3]); cell = lambda p: np.array((int(p[1] / 4), int(p[0] / 4)))
def ways(start, *to):
    T, back = gw._walk(*r, gw.STEPS, cell(start), 4); m = T.shape[1]; out = []
    for b in to:
        e = cell(b); p = e[0] * m + e[1]; w = []
        while p >= 0: w.append((p % m * 4 + 2., p // m * 4 + 2.)); p = back[p // m, p % m]
        out.append((float(T[e[0], e[1]]), np.array(w)))         # from `to` back to the start
    return out
sea_off = ni.distance_transform_edt(~(wet & (np.abs(water) < .01))); q = np.argwhere((sea_off > 13) & (sea_off < 17) & (slope < .12) & (z > .8) & (far_wet > 9)); q = q[np.hypot(q[:, 1] - BAY[0], q[:, 0] - BAY[1]).argmin()]; bay = np.array([q[1], q[0]], float)      # the road ends where one sees the bay
west, east, sea = ways(by_camp, *ends, bay); way = west      # it comes in between the butcher and the bridge keeper, as in the real village
full = np.concatenate([street[::-1][:-1], way[1][1:-2], sea[1][::-1][1:]])
d = np.r_[0, np.cumsum(np.hypot(*np.diff(full, axis=0).T))]; s = np.arange(0, d[-1], 1.0); p = np.stack([ni.gaussian_filter1d(np.interp(s, d, full[:, k]), 6, mode='nearest') for k in (0, 1)], 1); s = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]; u = np.arange(0, s[-1], 1.0); p = np.stack([np.interp(u, s, p[:, k]) for k in (0, 1)], 1)
# ---- bridges: where water on the road is deeper than half a metre, and every brook whose bed is sunk in: planks from bank to bank
y = ni.map_coordinates(z, p[:, ::-1].T, order=1); dp = ni.map_coordinates(ni.maximum_filter(deep, 3), p[:, ::-1].T, order=0); lab, k = ni.label(ni.binary_closing(np.pad(dp > .05, 8), np.ones(9))[8:-8]); bridges = []; keep = np.ones(len(p), bool)
for i in range(1, k + 1):
    j = np.flatnonzero(lab == i)
    if dp[j].max() < .35: continue                               # a ford
    a, c = max(j[0] - 4, 0), min(j[-1] + 4, len(p) - 1); lev = np.nanmax(np.where(at(wet, *p[j].T), at(water, *p[j].T), -99)); bridges.append([a, c, float(lev)])
m = []
for q in sorted(bridges):
    if m and q[0] - m[-1][1] < 8: m[-1][1] = q[1]; m[-1][2] = max(m[-1][2], q[2])
    else: m.append(q)
# the road's own height: smooth along, even across; before a bridge it climbs to the planks
yr = y.copy()
for a, c, lev in m: yr[a:c + 1] = np.maximum(np.interp(np.arange(a, c + 1), [a, c], [y[a], y[c]]), lev + .8)
yr = ni.gaussian_filter1d(yr, 7, mode='nearest'); out = []
for a, c, lev in m:
    if c > len(p) - 4: continue
    a0, c0 = a, c
    while (yr[a] < lev + .25 or at(far_wet, *p[a]) < 2) and a > max(a0 - 6, 0): a -= 1
    while (yr[c] < lev + .25 or at(far_wet, *p[c]) < 2) and c < min(c0 + 6, len(p) - 1): c += 1
    top = np.maximum(np.interp(np.arange(a, c + 1), [a, c], [yr[a], yr[c]]), lev + .55); span = np.arange(a, c + 1); arch = np.interp(span, [a, a + min(6, (c - a) / 3), c - min(6, (c - a) / 3), c], [yr[a], max(top.max(), lev + .9), max(top.max(), lev + .9), yr[c]]); yr[a:c + 1] = arch; out.append(dict(a=int(a), b=int(c), level=round(lev, 2), top=round(float(arch.max()), 2), long=int(c - a)))
for i in range(1, len(yr)): yr[i] = max(yr[i], yr[i - 1] - .15)            # nothing steeper than 15 in 100: before a high bridge the road is heaped up
for i in range(len(yr) - 2, -1, -1): yr[i] = max(yr[i], yr[i + 1] - .15)
g1 = np.abs(np.gradient(yr)); print('road', len(p), 'm; slope 50 90 99 100 %:', np.percentile(g1, [50, 90, 99, 100]).round(3), '; bridges', out)
ic = int(np.argmin(np.hypot(*(p - CAMP).T))); iv = len(street); print('village to camp by road', ic - iv // 2, 'm, camp to bay', len(p) - ic, 'm')
# ---- the jumps. A hill from which one sees far, the north coast, the deep wood
zs = ni.gaussian_filter(z, 4); hill = None
for x in range(3000, 5200, 40):
    for q in range(3900, 6200, 40):
        if zs[q, x] < 60 or slope[q, x] > .28: continue
        v = zs[q, x] - zs[max(q - 260, 0):q + 260:20, max(x - 260, 0):x + 260:20].mean() + .25 * zs[q, x]
        if hill is None or v > hill[0]: hill = (v, x, q)
coast = ni.distance_transform_edt(~(wet & (np.abs(water) < .01))); north = None
for x in range(3600, 6500, 20):
    for q in range(300, 1500, 20):
        if 14 < coast[q, x] < 40 and slope[q, x] < .16 and z[q, x] > 1.2:
            v = -slope[q, x] * 30 + min(z[q, x], 9) * .25 - abs(x - 4700) * .002
            if north is None or v > north[0]: north = (v, x, q)
road_far = np.ones_like(z, bool); road_far[np.round(p[:, 1]).astype(int), np.round(p[:, 0]).astype(int)] = False; road_far = ni.distance_transform_edt(road_far); wood = None
for x in range(2200, 4400, 40):
    for q in range(2200, 4400, 40):
        if slope[q, x] < .12 and far_wet[q, x] > 120:
            v = road_far[q, x] - np.hypot(x - 3000, q - 3000) * .2
            if wood is None or v > wood[0]: wood = (v, x, q)
json.dump(dict(camp=[*CAMP], village=o.round(1).tolist(), street=street.round(2).tolist(), houses=houses, road=[[round(float(v), 2) for v in (*a, b)] for a, b in zip(p, yr)], road_wide=ROAD, bridges=out, at_camp=ic, bay=p[-1].round(1).tolist(), hill=hill[1:], north=north[1:], wood=wood[1:]), open(OUT, 'w')); print('hill', hill, 'north', north, 'wood', wood)
