"""Builds the inside of the beekeeper's house: shape (room_bees.py), light (light.py), fewer triangles, out into game/village/bees/room.glb and room.json, and the picture
of comb and honey, comb.png.   python make_bees.py [--quick] [--comb]     --quick: little light. --comb: draws the picture anew
Corners carry the same as in the shops (make.py). What glows is honey: it takes its light from the third lamp, the one that is as orange as embers."""
import json
import os
import sys
import time

import numpy as np
from PIL import Image

import room_bees as R
import light
import tiles
from hand import Bag, fine
from make import corners, seen, thin
from sdfkit import Glb

OUT = os.path.join(R.HERE, '..', '..', 'game', 'village', 'bees')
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
    pages.append(col(.95, .58, .13) * (.94 + .08 * big[..., None]))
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


def main():
    quick = '--quick' in sys.argv
    if '--comb' in sys.argv or not os.path.exists(os.path.join(OUT, 'comb.png')):
        comb_png(os.path.join(OUT, 'comb.png'))
    t0 = time.time()
    b, c = R.room(), of_honey()
    drip = R.combs(c)
    R.pot(b, c, drip)
    b.marks |= c.marks
    p, u, t, bl, s = b.all()
    p, u, bl, t, s = fine(p, u, bl, t, s, .60 if quick else .36)
    cp, cu, ct, cb, cs = c.all()
    rays, bounces = (24, 1) if quick else (128, 3)
    lamps = b.lamps + [light.Lamp(b.marks['embers'][0] + R.UP * .16, .34, .12, 'ember')]
    l = light.shine(p, u, t, bl, s, lamps, b.doors, rays, bounces, more=cp)
    # honey: light goes into it and comes out again, deeper where it is older
    m = p.mean(1)
    k = t[:, 0] == HORN
    for at, r, half, old in R.JARS:
        q = k & (np.hypot(m[:, 0] - at[0], m[:, 2] - at[2]) < r) & (np.abs(m[:, 1] - at[1]) < half)
        got = l[q].sum(2).mean() if q.any() else 0
        l[q, :, 0] = l[q, :, 0] * .10 + .004 + .012 * (1 - old)
        l[q, :, 2] = (.05 + 1.2 * got) * (1.05 - .8 * old) * np.interp(p[q][..., 1] - at[1], [-half, half], [1.25, .75])
        l[q, :, 1] *= .10
    e = b.marks['embers'][0]
    q = ((t[:, 0] == COAL) | (t[:, 2] == HORN)) & (np.linalg.norm(m - e, axis=1) < .40)
    g = np.random.default_rng(5)
    l[q, :, 2] += .25 + 1.1 * np.clip(1 - np.hypot(p[q][..., 0] - e[0], p[q][..., 2] - e[2]) / .32, 0, 1) * g.uniform(.4, 1.3, (q.sum(), 1))
    lantern = b.marks['lamp_0'][0]
    q = k & (np.linalg.norm(m - lantern, axis=1) < .2)
    l[q] = (.16, 0, 0)
    full = len(p)
    q = seen(p, b)
    glb = Glb()
    v, uv, col, w, tri = corners(p[q], u[q], bl[q], t[q], s[q], l[q])
    v, uv, col, w, tri = thin(v, uv, col, w, tri, .006)
    glb.add('Room', v, np.zeros_like(v) + [0, 1, 0], uv, tri, glb.material('room'), colours=col, uv2=w)
    print('Room  %6d for the light, %6d ever seen, %6d left' % (full, q.sum(), len(tri)))
    # the combs: a cell is as wide as two fingers
    L = light.shine(cp, cu, ct * 0, cb, cs, lamps, b.doors, rays, 1, more=p)
    wet = np.isin(ct[:, 0], (0, 3))
    got = L.sum(2, keepdims=True)
    L[..., 2:] += np.where(wet[:, None, None], .030 + .75 * got, 0)
    L[..., :2] *= np.where(wet[:, None, None], .45, 1)
    v, uv, col, w, tri = corners(cp, cu * 1.7, cb, ct, cs, L)
    glb.add('Combs', v, np.zeros_like(v) + [0, 1, 0], uv, tri, glb.material('comb'), colours=col, uv2=w)
    print('Combs %6d' % len(tri))
    # what swings stands in the light of its place
    W = R.wheel()
    at = np.array(b.marks['wheel'][0])
    P, U, T, B, S = W.all()
    L = light.shine(P + at, U, T, B, S, lamps, b.doors, 48, 1, more=np.concatenate([p, cp]))
    v, uv, col, w, tri = corners(P, U, B, T, S, L)
    glb.add('Wheel', v, np.zeros_like(v) + [0, 1, 0], uv, tri, glb.material('room'), colours=col, uv2=w)
    print('Wheel %6d' % len(tri))
    glb.save(os.path.join(OUT, 'room.glb'))
    json.dump(dict(marks={k: [[round(float(x), 4) for x in a], round(d, 2)] for k, (a, d) in b.marks.items()}, solid=b.solid,
                   lamps=[dict(at=[round(float(x), 3) for x in q.at], power=float(q.power), kind=q.kind) for q in lamps], round=R.IN), open(os.path.join(OUT, 'room.json'), 'w'), separators=(',', ':'))
    print('%.0f s' % (time.time() - t0))


if __name__ == '__main__':
    main()
