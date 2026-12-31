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
from make import corners, fairly, lengths, loose, seen, thin, used
from sdfkit import Glb

OUT = os.path.join(R.HERE, '..', '..', 'game', 'village', 'bees')
WEAK = (18000, 700, 1100)                                       # at most so many triangles for a weak phone: room, combs, wheel
FAIR = .0125                                                    # how far off a thing may be, as a share of its length (thin.py)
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


def sewn(v, x, tile, *more, near=.012):
    """where two pieces of the wall meet, each has lost other corners than its neighbour. A crack of a hair between them is a row of black dots, for the ink draws a line round every hole:
    so each corner on such a seam becomes one of both pieces. tile: which triangles are wall. Returns the triangles and all lists of corners"""
    all_ = [v, *more]
    rest, t = x[~tile], [list(map(int, q)) for q in x[tile]]
    at = lambda i: all_[0][i]
    n = 0
    for _ in range(40):
        key = lambda i: tuple(np.round(at(i) * 5000).astype(int))
        keys = {i: key(i) for q in t for i in q}
        edges = {}
        for k, q in enumerate(t):
            for j in range(3):
                e = frozenset((keys[q[j]], keys[q[(j + 1) % 3]]))
                edges.setdefault(e, []).append((k, j))
        free = [h[0] for e, h in edges.items() if len(h) == 1 and len(e) == 2]
        ends = {}
        for k, j in free:
            for i in (t[k][j], t[k][(j + 1) % 3]):
                ends[keys[i]] = i
        K, I = list(ends), np.array(list(ends.values()))
        P = all_[0][I]
        cut, new = {}, []
        for k, j in free:
            if k in cut:
                continue
            a, z = t[k][j], t[k][(j + 1) % 3]
            d = at(z) - at(a)
            L = np.linalg.norm(d)
            f = (P - at(a)) @ d / L ** 2
            off = np.linalg.norm(P - at(a) - f[:, None] * d, axis=1)
            ok = (f * L > .004) & (f * L < L - .004) & (off < near)
            for g in np.flatnonzero(ok):
                if K[g] in (keys[a], keys[z]):
                    ok[g] = False
            if ok.any():
                g = np.flatnonzero(ok)[np.argmin(np.abs(f[ok] - .5))]
                m = len(all_[0]) + len(new)
                new.append([P[g]] + [q[a] * (1 - f[g]) + q[z] * f[g] for q in all_[1:]])
                cut[k] = (j, m)
        if not cut:
            break
        n += len(cut)
        all_ = [np.concatenate([q, np.array([w[i] for w in new])]) for i, q in enumerate(all_)]
        out = []
        for k, q in enumerate(t):
            if k in cut:
                j, m = cut[k]
                a, z, o = q[j], q[(j + 1) % 3], q[(j + 2) % 3]
                out += [[a, m, o], [m, z, o]]
            else:
                out.append(q)
        t = out
    print('%-12s %6d corners sewn' % ('', n))
    return np.concatenate([rest, np.array(t, x.dtype)]), *all_


def bake(glb, tail, longest, rays, bounces, offs, goals):
    """the whole room once: shape, light, corners. tail '_Weak': for weak phones"""
    R.PLAIN[0] = wax.PLAIN[0] = tail != ''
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
    q = seen(p, b) | ((t[:, 0] == 0) & (np.hypot(p[..., 0], p[..., 2]).min(1) > R.IN - .16))      # the wall stays whole behind the boards too: a slit no eye finds here lets daylight in there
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
        V, UV, C, WW, X = thin(v, uv, col, w, tri, off, round_ if name == 'Room' and not tail else None, fair=.03 if tail else FAIR)
        if tail:
            for fair in (.035, .04, .045, .05, .055, .06, .065, .07):      # never all alike: that tears small things apart. What is still too much must be modelled plainer
                print('%14s%.3f %6d' % ('', fair, len(X)))
                if len(X) <= goal:
                    break
                small = lengths(V, X) < .55 if fair > .035 else np.zeros(len(X), bool)      # a jug has given all it can
                if small.all():
                    break
                X = np.concatenate([X[small], fairly(V, UV * .25, np.concatenate([C, WW[:, 1:]], 1) * [.20, .14, .10, .10, .20], X[~small], off * fair / .03, fair)])
            X, V, UV, C, WW = used(X, V, UV, C, WW)
        if name == 'Room':
            X, V, UV, C, WW = sewn(V, X, (WW[X[:, 0], 0].astype(int) % 64 == 0) & (np.hypot(V[X][..., 0], V[X][..., 2]).min(1) > R.IN - .16), UV, C, WW)
        if glb:
            glb.add(name + tail, V, np.zeros_like(V) + [0, 1, 0], UV, X, glb.material(wears), colours=C, uv2=WW)
        print('%-12s %6d made, %6d ever seen, %6d kept, %6d corners' % (name + tail, made, len(tri), len(X), len(V)))
        n += len(X)
    if glb:
        loose(b, glb, p, lamps, b.doors, 24 if rays < 60 else 64, 'Loose' + tail)
    print('%-12s %6d' % ('all' + tail, n), flush=True)
    return b, lamps


def main():
    quick = '--quick' in sys.argv
    if '--comb' in sys.argv or not os.path.exists(os.path.join(OUT, 'comb.png')):
        comb_png(os.path.join(OUT, 'comb.png'))
    t0 = time.time()
    glb = Glb(2048)
    if '--weak' in sys.argv:                                   # only to see its numbers
        return bake(None, '_Weak', 1.3, 24, 1, (.02, .02, .01), WEAK)
    b, lamps = bake(glb, '', .60 if quick else .36, *((24, 1) if quick else (128, 3)), (.009, .004, .003), (0, 0, 0))
    if '--only' not in sys.argv:
        bake(glb, '_Weak', 1.3, *((24, 1) if quick else (128, 3)), (.02, .02, .01), WEAK)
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
