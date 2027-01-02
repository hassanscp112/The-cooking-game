"""What the page "Pick your world" needs of a world: its big picture, the forest's surroundings from close, the names of the lands, and a small table to ask what a spot is like.
    PAINTED=MAP.png python3 show.py NAME OUTDIR [row column]"""
import json, os, sys
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt as D, gaussian_filter as G
from world import *
import first, globe, paint
from steps.s8_kinds import KINDS

KM = 300 / W


def names(k, x0, y0, least, apart, most, each=3, soft=0):
    """[(longitude, latitude, room in km, name)] of the widest lands in a cut of the map that begins at column x0, row y0"""
    put = []; Y, X = np.ogrid[:k.shape[0], :k.shape[1]]
    for v in np.unique(k[k > 0]):
        if int(v) not in KINDS: continue
        on = k == v; on = G(on.astype('f4'), soft) > .5 if soft else on; d = D(np.pad(on, 1))[1:-1, 1:-1]
        for _ in range(each):
            i = int(d.argmax()); y, x = divmod(i, k.shape[1]); deep = float(d[y, x] * KM)
            if deep < least: break
            put.append((deep, (x0 + x + .5) % W / W * 360 - 180, 90 - (y0 + y + .5) / H * 180, KINDS[int(v)][0].split(',')[0])); d = np.where(np.hypot(Y - y, X - x) * KM < apart, 0, d)
    return [[round(a, 2), round(b, 2), round(d, 1), t] for d, a, b, t in sorted(put, reverse=True)[:most]]


def show(name, out, at=None, big=None, km=40):
    w = World(name); os.makedirs(out, exist_ok=True); r, c, g = (*at, 1) if at else first.spots(w, 1)[0]; lon, lat = (c + .5) / W * 360 - 180, 90 - (r + .5) / H * 180
    full = big or paint.paint(w); full.save(f'{out}/{name}.jpg', quality=86); near = paint.near(w, r, c, km); n = int(round(km / 300 * W / 2)) * 2; near.resize((2048, 2048), Image.LANCZOS).save(f'{out}/{name}-near.jpg', quality=86)
    R = globe.ready(big.filename, max(-35, min(35, lat * .55)), 860) if big is not None and hasattr(big, 'filename') else None
    if R: ball = Image.fromarray(globe.frame(R, lon)); s = 880; ball.crop(((ball.width - s) // 2, (ball.height - s) // 2, (ball.width + s) // 2, (ball.height + s) // 2)).resize((220, 220), Image.LANCZOS).save(f'{out}/{name}-ball.jpg', quality=88)
    land = w.get('land'); k = np.where(land == 1, w.get('kind'), 0).astype(int); p = paint.Part(w, r, c, n); nk = np.where(p.get('land') == 1, p.get('kind'), 0).astype(int)
    T = w.get('temp').astype('f4'); P = w.get('rain').astype('f4'); z = w.get('height'); h = lambda a: a[1::4, 1::4]; cut = lambda a: a if a.shape[-1] == 512 else h(a)
    cold, warm = (cut(f(0)) for f in (T.min, T.max)); rain = cut(P.sum(0)); kk = h(np.where(land == 0, 0, np.where(land == 2, 255, w.get('kind')))); up = h(np.maximum(z, 0)) / 8
    a = np.stack([kk, np.clip(cold + 100, 0, 255), np.clip(warm + 100, 0, 255)], -1).round().astype('u1'); b = np.stack([np.clip(rain / 25, 0, 255), np.clip(up / 5, 0, 255), (P.argmax(0) if P.shape[-1] == 512 else h(P.argmax(0))) * 20], -1).round().astype('u1')
    Image.fromarray(np.hstack([a, b])).save(f'{out}/{name}-table.png')
    share = {KINDS[int(v)][0].split(',')[0]: round(float((k == v).sum() / (k > 0).sum() * 100), 1) for v in np.unique(k[k > 0]) if int(v) in KINDS}
    return dict(id=name, forest=[round(lon, 3), round(lat, 3)], row=int(r), col=int(c), score=round(float(g), 2), window=[round((c - n // 2) / W * 360 - 180, 4), round(90 - (r - n // 2) / H * 180, 4), round(n / W * 360, 4)], near=names(nk, c - n // 2, r - n // 2, 1.3, 14, 14, 2), lands=names(k, 0, 0, 2.6, 36, 44, 4, 7), share=dict(sorted(share.items(), key=lambda q: -q[1])[:12]), land=round(float((land == 1).mean() * 45000)), high=round(float(z.max() / 8)), around=first.around(w, r, c))


if __name__ == '__main__':
    a = sys.argv; big = os.environ.get('PAINTED'); d = show(a[1], a[2], tuple(int(v) for v in a[3:5]) or None, Image.open(big) if big else None); json.dump(d, open(f'{a[2]}/{a[1]}.json', 'w')); print({k: v for k, v in d.items() if k not in ('around', 'lands')})
