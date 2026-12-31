"""Builds the inside of the beekeeper's house: shape (inside_bees.py), light (light.py), fewer triangles, out into game/village/bees/room.glb and room.json, and the picture
of comb and honey, comb.png.   python make_bees.py [--quick] [--only] [--comb]     --quick: little light. --only: without the plain room for weak phones. --comb: draws the picture anew
Corners carry the same as in the shops (make.py). What glows is honey: it takes its light from the third lamp, the one that is as orange as embers."""
import json
import os
import sys
import time

import numpy as np
from PIL import Image

import inside_bees as R
import light
import tiles
from hand import Bag, fine
from household import lights, wax
from make import corners, loose, rougher, seen, thin, used
from sdfkit import Glb

OUT = os.path.join(R.HERE, '..', '..', 'game', 'village', 'bees')
FAIR = .011                                                     # how far off a thing may be, as a share of its length (thin.py)
HORN, COAL = tiles.NAMES.index('horn'), tiles.NAMES.index('coal')


def comb_png(path):
    """five pages of 256 dots: comb full of honey, comb with its lids on, old empty comb, honey, wax. Nothing is photographed here, bees draw better than a scan"""
    n = 256
    g = np.random.default_rng(4)
    cw, rows = 16, 18                                           # cells to the row, rows to the page
    yy, xx = np.mgrid[0:n, 0:n] + .5
    best, who = np.full((n, n), 9e9), np.zeros((n, n), int)
    for j in range(-1, rows + 1):
        for i in range(-1, cw + 1):
            cx, cy = (i + .5 + .5 * (j % 2)) * n / cw, (j + .5) * n / rows
            d = np.maximum(np.abs(xx - cx) / (n / cw / 2), (np.abs(xx - cx) * .5 / (n / cw / 2) + np.abs(yy - cy) * .866 / (n / rows * .577)))
            k = d < best
            best[k], who[k] = d[k], (j % rows) * cw + (i % cw)
    noise = np.kron(g.random((128, 128)), np.ones((2, 2)))
    cell = g.random(cw * rows)[who]
    wall = best > .80
    cx = (xx / (n / cw)) % 1
    up = ((yy * rows / n) % 1)
    col = lambda r, g_, b: np.array([r, g_, b], float)
    pages = []
    # honey: deep and shiny, light comes in from the upper left
    h = col(.92, .56, .13) * (.62 + .5 * cell[..., None]) * (1.05 - .45 * best[..., None] ** 2)
    shine = (np.abs(best - .45) < .13) & (up < .42) & (cell > .25)
    h[shine] = col(1., .86, .46)
    h[wall] = (col(.90, .68, .30) * (.8 + .25 * noise[..., None]))[wall]
    pages.append(h)
    c = col(.84, .66, .36) * (.80 + .20 * cell[..., None]) * (1.04 - .16 * best[..., None] ** 3) * (.90 + .14 * noise[..., None])
    c[wall] = (col(.70, .50, .22) * (.85 + .2 * noise[..., None]))[wall]
    pages.append(c)
    e = col(.30, .185, .085) * (.35 + .75 * best[..., None] ** 2) * (.7 + .5 * cell[..., None])
    e[wall] = (col(.56, .38, .17) * (.8 + .3 * noise[..., None]))[wall]
    pages.append(e)
    big = np.kron(g.random((16, 16)), np.ones((16, 16)))
    pages.append(col(.84, .47, .10) * (.92 + .10 * big[..., None]))
    pages.append(col(.90, .74, .40) * (.86 + .14 * noise[..., None]))
    pile = (np.clip(np.concatenate(pages), 0, 1) * 255 + .5).astype('uint8')
    Image.fromarray(pile).save(path, optimize=True)
    open(path + '.import', 'w').write('[remap]\n\nimporter="2d_array_texture"\ntype="CompressedTexture2DArray"\n\n[params]\n\ncompress/mode=0\nmipmaps/generate=true\nslices/horizontal=1\nslices/vertical=%d\n' % len(pages))


def of_honey():
    """a bag that takes the names of its own five pages"""
    b = Bag(77)
    b_tris = b.tris

    def tris(p, u, tile, smooth=0, blend=None):
        t = (tile,) * 3 if isinstance(tile, str) else tuple(tile) + (tile[-1],) * (3 - len(tile))
        k = len(b.t)
        b_tris(p, u, ('wood',) * 3, smooth, blend)
        if len(b.t) > k:
            b.t[-1] = np.tile([R.HONEY.index(q) for q in t], (len(b.t[-1]), 1))
    b.tris = tris
    return b


def fewer(b_):
    """round things with fewer sides, for the plain room"""
    k = {n: getattr(b_, n) for n in ('lathe', 'tube', 'ring')}
    few = lambda n: n if n < 7 else max(6, int(round(n * .42)))
    b_.lathe = lambda self, prof, n, *a, **q: k['lathe'](self, prof, few(n), *a, **q)
    b_.tube = lambda self, p, r, n, *a, **q: k['tube'](self, p, r, few(n), *a, **q)
    b_.ring = lambda self, p, r, n=6, *a, **q: k['ring'](self, p, r, max(4, n // 2), *a, **q)
    return k


def bake(glb, tail, longest, rays, bounces, offs, goals):
    """the whole room once: shape, light, corners. tail '_Weak': for weak phones"""
    R.PLAIN[0] = tail != ''
    was = fewer(Bag) if tail else {}
    b, c = R.room(), of_honey()
    drip = R.combs(c)
    R.pot(b, c, drip)
    W = R.wheel()
    for k, f in was.items():
        setattr(Bag, k, f)
    b.marks |= c.marks
    p, u, t, bl, s = b.all()
    p, u, bl, t, s = fine(p, u, bl, t, s, longest)
    cp, cu, ct, cb, cs = c.all()
    lamps = b.lamps + [light.Lamp(b.marks['embers'][0] + R.UP * .16, .20, .12, 'ember')]
    l = light.shine(p, u, t, bl, s, lamps, b.doors, rays, bounces, more=cp)
    m = p.mean(1)
    k = t[:, 0] == HORN
    e = b.marks['embers'][0]
    q = ((t[:, 0] == COAL) | (t[:, 2] == HORN)) & (np.linalg.norm(m - e, axis=1) < .40)
    g = np.random.default_rng(5)
    l[q, :, 2] += .25 + 1.1 * np.clip(1 - np.hypot(p[q][..., 0] - e[0], p[q][..., 2] - e[2]) / .32, 0, 1) * g.uniform(.4, 1.3, (q.sum(), 1))
    l = lights.glow(b, p, t, l)
    wax.glow(p, t, l, b.marks)
    q = seen(p, b)
    room = corners(p[q], u[q], bl[q], t[q], s[q], l[q])
    round_ = np.isin(s[q], b.fine)
    L = light.shine(cp, cu, ct * 0, cb, cs, lamps, b.doors, rays, 1, more=p)
    wet = np.isin(ct[:, 0], (0, 3))
    got = L.sum(2, keepdims=True)
    L[..., 2:] += np.where(wet[:, None, None], .010 + .16 * got, 0)
    L[..., :2] *= np.where(wet[:, None, None], .62, 1)
    q = seen(cp, b)
    hive = corners(cp[q], cu[q] * R.SCALE, cb[q], ct[q], cs[q], L[q])
    # what swings stands in the light of its place
    at = np.array(b.marks['wheel'][0])
    P, U, T, B, S = W.all()
    L = light.shine(P + at, U, T, B, S, lamps, b.doors, 48, 1, more=np.concatenate([p, cp]))
    wax.glow(P, T, L)
    hoop = corners(P, U, B, T, S, L)
    n = 0
    for name, made, (v, uv, col, w, tri), wears, off, goal in (('Room', len(p), room, 'room', offs[0], goals[0]), ('Combs', len(cp), hive, 'comb', offs[1], goals[1]), ('Wheel', len(P), hoop, 'room', offs[2], goals[2])):
        V, UV, C, WW, X = thin(v, uv, col, w, tri, off, round_ if name == 'Room' and not tail else None, fair=FAIR)
        if tail:
            X, fair = rougher(V, UV, C, WW, X, goal)
            X, V, UV, C, WW = used(X, V, UV, C, WW)
        glb.add(name + tail, V, np.zeros_like(V) + [0, 1, 0], UV, X, glb.material(wears), colours=C, uv2=WW)
        print('%-12s %6d made, %6d ever seen, %6d kept, %6d corners' % (name + tail, made, len(tri), len(X), len(V)))
        n += len(X)
    loose(b, glb, p, lamps, b.doors, 24 if rays < 60 else 64, 'Loose' + tail)
    print('%-12s %6d' % ('all' + tail, n), flush=True)
    return b, lamps


def main():
    quick = '--quick' in sys.argv
    if '--comb' in sys.argv or not os.path.exists(os.path.join(OUT, 'comb.png')):
        comb_png(os.path.join(OUT, 'comb.png'))
    t0 = time.time()
    glb = Glb(2048)
    b, lamps = bake(glb, '', .60 if quick else .36, *((24, 1) if quick else (128, 3)), (.009, .004, .003), (0, 0, 0))
    if '--only' not in sys.argv:
        bake(glb, '_Weak', .80, *((24, 1) if quick else (128, 3)), (.02, .02, .01), (15800, 700, 1100))
    glb.save(os.path.join(OUT, 'room.glb'))
    json.dump(dict(marks={k: [[round(float(x), 4) for x in a], round(d, 2)] for k, (a, d) in b.marks.items()}, solid=b.solid,
                   lamps=[dict(at=[round(float(x), 3) for x in q.at], power=float(q.power), kind=q.kind) for q in lamps], round=R.IN), open(os.path.join(OUT, 'room.json'), 'w'), separators=(',', ':'))
    # numbers of tiles must arrive as they are
    q = os.path.join(OUT, 'room.glb.import')
    if os.path.exists(q):
        w = open(q).read().replace('force_disable_compression=false', 'force_disable_compression=true')
        open(q, 'w').write(w)
    # the wall is round, and feet only know square rooms: so the room says itself where it ends (village_land.gd reads this)
    ring = []
    for k in range(22):
        a = R.DOOR + .22 + (R.TAU - .44) * (k + .5) / 22
        ring.append(['box', [round(float(np.cos(a) * (R.IN + .19)), 3), 1.3, round(float(np.sin(a) * (R.IN + .19)), 3)], [.58, 1.3, .16], round(float(np.pi / 2 - a), 4)])
    json.dump(dict(solid=b.solid + ring), open(os.path.join(R.HERE, '..', '..', 'game', 'shops', 'bees.json'), 'w'), separators=(',', ':'))
    print('%.0f s' % (time.time() - t0))


if __name__ == '__main__':
    main()
