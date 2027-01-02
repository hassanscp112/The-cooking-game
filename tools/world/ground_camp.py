"""Good places for a camp on made ground: where a traveller with a horse and cart would stop for the night.

    python3 ground_camp.py LAND [n=5] [apart=900] [room=16] [on=1] [also=x,z/x,z] [into=FOLDER]      LAND: a folder of ground_land.py or of ground.py

What makes a good place, all measured on the ground itself: a round of flat, dry ground (room: its half width in metres; 16 holds our full camp of 22 x 27 m); water near enough to carry a bucket, over a bank one can walk down, but not so near or so low
that a flood comes into the tents; a cart can come there from most of the land; something to look at: water, far hills, a wide piece of land below; and not in the bottom of a hole, where the cold air lies.
on: only on this land of the world (the number in steps/s8_kinds.py; 1 is the green forest). Salt water counts for the view, not for the bucket. If the land has a shore, the last place is the best one by the sea.
also: places of one's own choice, shown after the others
It writes camp.json and, for every place, a picture towards its best view (camp_1.png ...: above with the eyes of somebody who stands 14 m behind the fire, below from 75 m high; the yellow round is the camp, 28 m wide) and camp.png, the land with the places."""
import json, os, sys
import numpy as np
from numba import njit
from scipy import ndimage
from ground_way import CELL, STEPS, _walk, land, rough, told, find

EYE = 1.7


@njit(cache=True)
def _seen(z, wet, i, j, eye, cell, far):
    """along 72 directions: how much land is seen, how much water, how high the skyline stands (tangent), how far one sees"""
    n, m = z.shape; out = np.zeros((72, 4))
    for k in range(72):
        a = k * np.pi / 36; di, dj = -np.cos(a), np.sin(a); top = -9.; h = z[i, j] + eye
        for s in range(2, int(far / cell)):
            p, q = int(round(i + di * s)), int(round(j + dj * s))
            if p < 0 or q < 0 or p >= n or q >= m: break
            d = s * cell; t = (z[p, q] - h) / d
            if t >= top:
                top = t; w = cell * d * (np.pi / 36); out[k, 3] = d
                if wet[p, q]: out[k, 1] += w
                else: out[k, 0] += w
        out[k, 2] = top
    return out


def places(f, n=5, apart=900., room=16., only=None, also=()):
    r = rough(f); z, side, deep, damp = r; h, w = z.shape; wide = lambda a, m, how: how(a, footprint=np.hypot(*np.mgrid[-int(m // CELL):int(m // CELL) + 1, -int(m // CELL):int(m // CELL) + 1]) * CELL <= m, mode='nearest')
    water = deep > .04; slope = np.hypot(*side); fall = wide(z, room, ndimage.maximum_filter) - wide(z, room, ndimage.minimum_filter); ok = (wide(water.astype('u1'), room + 4, ndimage.maximum_filter) == 0) & (fall < 2 * room * .07)
    big = ndimage.label(water, np.ones((3, 3)))[0]; size = np.bincount(big.ravel()); core = ndimage.distance_transform_edt(water) * CELL > 70; salt = water & (ndimage.distance_transform_edt(~core) * CELL < 80) & (z + deep < .6) if core.any() else water & False; real = water & ~salt & (size[big] * CELL ** 2 > 600); d, (a, b) = ndimage.distance_transform_edt(~real, return_indices=True); d = d * CELL; level = ndimage.maximum_filter(np.where(real, z + deep, -1e3), 3)[a, b]; over = z - level         # m above the water one would fetch
    ok &= (d > room + 8) & (d < 150) & (over > .9) & (damp < .75); rim = 50; ok[:rim] = ok[-rim:] = False; ok[:, :rim] = ok[:, -rim:] = False
    if only is not None: ok &= only[:h, :w]
    if not ok.any(): return [], r
    mid = np.argwhere(ok); t, _ = _walk(*r, STEPS, mid[np.argmin(np.hypot(*(mid - np.array(z.shape) / 2).T))], CELL); reach = np.isfinite(t) & (t < 2.5 * np.hypot(h, w) * CELL / 1.2); ok &= reach
    hollow = ndimage.gaussian_filter(z, 120 / CELL) - z                                                                          # m below the land around
    near = np.exp(-(np.maximum(d - 45, 0) / 45) ** 2) * np.exp(-(np.maximum(over - 5, 0) / 4) ** 2) * np.clip((over - .6) / 1.0, .2, 1); flat = np.exp(-(fall / (2 * room * .045)) ** 2) * np.clip((.8 - damp) / .25, .1, 1); base = np.where(ok, near * flat * np.exp(-np.clip(hollow - 6, 0, None) / 10), 0)
    shore = ndimage.distance_transform_edt(~salt) * CELL; broad = 2 * CELL * ndimage.maximum_filter(ndimage.distance_transform_edt(real), int(60 // CELL) * 2 + 1)
    top = ndimage.maximum_filter(base, int(60 // CELL)) == base; c = np.argwhere(top & (base > np.where(shore <= 400, .1, .25) * base.max())); c = c[np.argsort(-base[tuple(c.T)], kind='stable')]; by = shore[tuple(c.T)] <= 400; own = np.array([(int(q[1] // CELL), int(q[0] // CELL)) for q in also], int).reshape(-1, 2); c = np.r_[own, c[:600], c[600:][by[600:]][:200]]; k = 2; zz = z[::k, ::k]; ww = water[::k, ::k] & (size[big][::k, ::k] * CELL ** 2 > 4000); rows = []
    for e, (i, j) in enumerate(c):
        l = np.linspace(0, 1, max(int(d[i, j]), 2)); path = ndimage.gaussian_filter1d(ndimage.map_coordinates(f['z'], [(i + (a[i, j] - i) * l + .5) * CELL, (j + (b[i, j] - j) * l + .5) * CELL], order=1, mode='nearest'), 1.5); bank = float(np.abs(np.gradient(path)[:-4]).max()) if len(path) > 8 else 0.; base[i, j] *= np.exp(-(max(bank - .2, 0) / .35) ** 2)               # a steep bank is a bad way with a full bucket
        s = _seen(np.ascontiguousarray(zz), np.ascontiguousarray(ww), i // k, j // k, EYE + z[i, j] - zz[i // k, j // k], CELL * k, 3500.); lake = s[:, 1].sum(); see = s[:, 0].sum(); arc = np.convolve(np.r_[s[:, 3], s[:12, 3]] + 400 * (np.r_[s[:, 1], s[:12, 1]] > 200), np.ones(13) / 13, 'valid'); best = int((np.convolve(np.r_[s[-6:, 1], s[:, 1], s[:6, 1]], np.ones(13), 'valid').argmax()) if shore[i, j] <= 400 else arc.argmax() + 6) % 72          # by the sea one looks at the sea
        v = .35 + .3 * min(np.sqrt(see / 1.2e6), 1) + .35 * min(np.sqrt(lake / 6e4), 1); rows.append((base[i, j] * v, i, j, best * 5, see / 1e4, lake / 1e4, s[:, 3].max(), bank, e < len(own)))
    rows.sort(key=lambda q: -q[0]); out = []
    rows = [q for q in rows if not q[-1]] + [q for q in rows if q[-1]]
    for v, i, j, look, see, lake, far, bank, mine in rows:
        if len(out) >= n and not mine: continue
        if not mine and len(out) == n - 1 and salt.any() and min(shore[o['cell']] for o in out) > 400 and shore[i, j] > 400 and any(shore[q[1], q[2]] <= 400 for q in rows): continue           # the last place is kept for the best one by the sea
        if mine or all(np.hypot(i - o['cell'][0], j - o['cell'][1]) * CELL > apart for o in out): out.append(dict(good=round(float(v), 2), x=int(j * CELL + CELL / 2), z=int(i * CELL + CELL / 2), height=round(float(z[i, j]), 1), falls=round(float(fall[i, j]), 2), water_away=round(float(d[i, j])), water_wide=round(float(broad[a[i, j], b[i, j]])), sea_away=round(float(shore[i, j])) if salt.any() and shore[i, j] < 1500 else None, above_water=round(float(over[i, j]), 1), bank=round(bank, 2), look=int(look), land_seen_ha=round(float(see)), water_seen_ha=round(float(lake), 1), sees_as_far_as=round(float(far)), cell=(int(i), int(j)), water_at=(int(b[i, j] * CELL + 2), int(a[i, j] * CELL + 2))))
    return out, r


def main(a):
    from ground_look import colours, picture, view
    from PIL import Image, ImageDraw
    from world import World
    from steps.s8_kinds import KINDS
    o = dict(x.split('=') for x in a if '=' in x); folder = [x for x in a if '=' not in x][0]; to = o.get('into', folder); os.makedirs(to, exist_ok=True); f = land(folder); K = None
    if os.path.exists(f'{folder}/land.json'):
        L = json.load(open(f'{folder}/land.json')); K = World(L['world']).get('kind'); at = lambda x, z: K[((L['box'][1] + z) / 146).astype(int), ((L['box'][0] + x) / 146).astype(int) % K.shape[1]]
    X, Z = np.meshgrid(f['X'][CELL // 2::CELL], f['Z'][CELL // 2::CELL]); P, r = places(f, int(o.get('n', 5)), float(o.get('apart', 900)), float(o.get('room', 16)), at(X, Z) == int(o['on']) if 'on' in o else None, [tuple(map(float, q.split(','))) for q in o['also'].split('/')] if 'also' in o else ())
    if K is not None:
        for p in P: p['land'] = KINDS.get(int(at(np.array(p['x']), np.array(p['z']))), ('?',))[0]
    c = colours(dict({k: v[::2, ::2] for k, v in f.items() if getattr(v, 'ndim', 0) == 2}, dx=2.)); im = picture(np.moveaxis(c[0], 0, -1)); D = ImageDraw.Draw(im); h, w = f['z'].shape
    for i, p in enumerate(P):
        e = np.array([p['x'], p['z']], float); u = np.radians(p['look']); q = e + 60 * np.array([np.sin(u), -np.cos(u)]); back = e - 14 * np.array([np.sin(u), -np.cos(u)]); x0, z0 = np.clip(e - 2400, 0, None).astype(int); s = np.s_[z0:int(e[1]) + 2400, x0:int(e[0]) + 2400]; g = {n: v[s] for n, v in f.items() if getattr(v, 'ndim', 0) == 2}; g.update(dx=1., X=f['X'][s[1]], Z=f['Z'][s[0]])
        c = colours(g); here = np.hypot(g['X'][None] - e[0], g['Z'][:, None] - e[1]) < 14; c[0][:, here] = c[0][:, here] * np.array([1.25, 1.1, .7])[:, None]; page = Image.new('RGB', (1280, 1440)); up = e - 150 * np.array([np.sin(u), -np.cos(u)])
        page.paste(view(g, back, q, fov=75, over=1, far=3300., size=(1280, 720), ready=c), (0, 0)); page.paste(view(g, up, (*(e + 30 * np.array([np.sin(u), -np.cos(u)])), p['height']), fov=65, over=1, far=3300., size=(1280, 720), ready=c, up_=75.), (0, 720)); page.save(f'{to}/camp_{i + 1}.png'); D.ellipse([*(e / 2 - 14), *(e / 2 + 14)], fill=(240, 200, 90)); D.line([*(e / 2), *(e / 2 + 60 * np.array([np.sin(u), -np.cos(u)]))], fill=(240, 200, 90), width=6); D.text(tuple(e / 2 + 16), str(i + 1), fill=(255, 255, 255), font_size=54); print(json.dumps({k: v for k, v in p.items() if k != 'cell'}))
    im.save(f'{to}/camp.png'); json.dump([{k: v for k, v in p.items() if k != 'cell'} for p in P], open(f'{to}/camp.json', 'w'), indent=1)


if __name__ == '__main__': main(sys.argv[1:])
