"""Whole animals for the turning spit: one distance function for the body, shared out among its parts as a butcher would. Every part is a
closed skin of its own and becomes an ordinary food when it comes off.
    python3 tools/art/animals.py SCANS_DIR game/animals [sheep ...]
    python3 tools/art/animals.py SCANS_DIR x look OUT_PREFIX [sheep]        quick pictures from seven sides
The bodies themselves are in animal_shapes.py.
Centimetres while modelling: Y up is the back, -Z the neck, zero is where the spit's bar goes through. No animal has a head.
The ribs of a side are odd in number, a leg has one round bone: in no cut there may be a cross."""
import json
import os
import sys

import numpy as np
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdfkit import Glb, bake, hexc, normals_of, occlusion, picture, step, unwrap  # noqa
from animal_shapes import ALL, Sized, L3, N1, N2, V, mirrored, mix  # noqa


# ------------------------------------------------------------ pictures
SCANS, OUT = (sys.argv + ['', ''])[1:3]
lum = lambda c: c @ [.3, .59, .11]
even = lambda q, k: q - ndimage.gaussian_filter(q, k, mode='wrap')


def grain_of(name, k):
    from scans import read
    q = even(lum(read(os.path.join(SCANS, name))), k)
    return q / q.std()


class Skin:
    """what the outside of a dressed animal looks like at every place of its body: dark red meat under a cream white skin of fat, bone where a leg ends.
    White and dark red side by side, hardly anything in between: fat that lets the meat shine through looks pink, and a pink animal is a pig"""
    def __init__(s):
        s.fibre, s.veins, s.fold = grain_of('wood_oiled-dark', 9), grain_of('leather_cracked', 14), grain_of('leather_wrinkled', 20)

    def tri(s, q, p, n, k):
        """a scan laid on from three sides, k: its pixels in a centimetre"""
        at = lambda a, b: ndimage.map_coordinates(q, [(b * k) % 1024, (a * k) % 1024], order=1, mode='grid-wrap')
        w = np.abs(n) ** 4
        w = w / w.sum(-1, keepdims=True)
        return at(p[:, 2], p[:, 1]) * w[:, 0] + at(p[:, 2] + 300, p[:, 0] + 90) * w[:, 1] + at(p[:, 0] + 500, p[:, 1] + 40) * w[:, 2]

    def __call__(s, a, p, n, dark, fat, bone):
        """fat: how much of it there is, about -1 to 1. bone: 1 where it is bare"""
        g, v, w = s.tri(s.fibre, p, n, 16), s.tri(s.veins, p, n, 14), s.tri(s.fold, p, n, 13)
        q = p / 100
        flesh = mix(hexc(a.FLESH[0]), hexc(a.FLESH[1]), L3(step(-1.7, 1.7, g * .8 + (N1.fbm(q, 22.) - .5) * 4)))
        f = fat + (N2.fbm(q + 3, 9., 3) - .5) * 1.9 + .20 * np.tanh(g * 1.2) + .05 * np.tanh(v)      # wide fields with frayed edges, no small spots: those look like stains
        sheet, thin = step(-.62, -.20, f), step(-1.5, -.6, f + .7 * np.tanh(g * 1.4)) * .30      # and where it thins out it lies in streaks along the meat
        tallow = mix(hexc(a.TALLOW[0]), hexc(a.TALLOW[1]), L3(step(-1.6, 1.6, v * .7 + w * .5)))
        c = mix(flesh, tallow, L3(np.maximum(sheet, thin)))
        ivory = mix(hexc(a.BARE[0]), hexc(a.BARE[1]), L3(step(-1.5, 1.5, w * .6 + v * .5)))
        c = mix(c, ivory, L3(bone))
        c = c * (1 - .35 * L3(np.exp(-((bone - .5) / .3) ** 2) * (bone > .02) * (bone < .98)))
        return c * L3(.52 + .48 * dark)


def coat(a, sk, name, p, n, dark):
    if hasattr(a, 'coat'):                                   # it has a skin of its own: a fish
        return a.coat(sk, name, p, n, dark)
    c = sk(a, p, n, dark, *a.fat(name, p, n))
    tie = a.cord(name, p)
    if tie is not None:
        c = mix(c, mix(hexc('#5d4426'), hexc('#b8925c'), L3(tie[1])) * L3(.6 + .4 * dark), L3(tie[0]))
    cut = a.raw(name, p, n)
    if cut is None:
        return c
    on, d, bone, rim = (*cut, 1.15, 2.9)[:4]
    w = sk.tri(sk.veins, p, n, 14)
    m = mix(hexc('#6a211b'), hexc('#933b2f'), L3(step(-1.7, 1.7, w)))
    m = mix(m, hexc('#efe4cb'), L3(step(rim, rim + .35, d + .25 * np.tanh(w))))      # a rim of fat all round
    return mix(c, bone_in(m, d, bone, name in ('leg', 'shoulder') and not hasattr(a, 'BREAST')), L3(on))


def disc(n=256, k=1.06):
    y, x = np.meshgrid(np.linspace(-k, k, n), np.linspace(-k, k, n), indexing='ij')
    return x, y, np.hypot(x, y)


def flesh_in(sk, X, Y, scale=230, lift=0., red=('#74241f', '#9c3f34')):
    at = lambda q, a, b: ndimage.map_coordinates(q, [b % 1024, a % 1024], order=1, mode='grid-wrap')
    v = at(sk.veins, 300 + X * scale, 420 + Y * scale)
    g = at(sk.fold, 90 + X * scale, 700 + Y * scale)
    c = mix(hexc(red[0]), hexc(red[1]), L3(step(-1.7, 1.7, g * .7 + v * .35 + lift)))
    fat = mix(hexc('#d2bc98'), hexc('#efe2c6'), L3(step(-1.5, 1.5, v)))
    return c, fat, v


def bone_in(c, d, r, sawn=False):
    """one round bone: d how far from its middle, r its radius. A pale ring, dark marrow. The sawn end of a shank is nearly all pale: red in a ring it looks at you"""
    c = mix(c, hexc('#74332a'), L3(step(r * 1.45, r * 1.05, d) * .5))
    c = mix(c, hexc('#e2cfa6'), L3(step(r * 1.08, r * .96, d)))
    if sawn:
        return mix(c, hexc('#b58e63'), L3(step(r * .50, r * .28, d)))
    c = mix(c, hexc('#9c5a3c'), L3(step(r * .62, r * .50, d)))
    return mix(c, hexc('#7a3226'), L3(step(r * .40, r * .1, d) * .7))


def inside(kind, sk, info):
    X, Y, s = disc()
    bird = kind in BIRDS and 'bird' in info
    c, fat, v = flesh_in(sk, X, Y, red=('#cb9c7c', '#e2bf9e') if bird else ('#74241f', '#9c3f34'))
    if bird:                                                 # pale, long fibres, one round bone, its yellow skin all round
        c = mix(c, fat, L3(step(1.2, 2.4, v + .5 * np.sin(X * 5 + 3 * np.sin(Y * 3))) * .5))
        c = mix(c, hexc('#ecd08a'), L3(step(.90, .97, s + .02 * v)))
        x, y, r = dict(breast=(0, -.56, .13), leg=(.02, .05, .17), wing=(0, .04, .20))[kind]
        return bone_in(c, np.hypot(X - x, Y - y), r)
    if kind == 'tail':
        c = mix(fat, hexc('#d8b98c'), L3(step(.4, 1.8, np.abs(v)) * .5))
        return mix(c, hexc('#b98a63'), L3(step(.93, 1.0, s) * .5))
    if kind == 'ribs':
        # X: through the wall, Y: from the neck to the loin
        t, k = info['thick'], info['long']                   # centimetres from the middle to the edge of the picture
        line = np.exp(-((X - .30 - .10 * np.sin(Y * 7)) / .10) ** 2) * .8
        c = mix(c, fat, L3(np.clip(step(.62, .80, X + .05 * v) + line * step(-.6, .6, v), 0, 1) * .9))
        for i in range(info['ribs']):
            z = ((i + .5) / info['ribs'] * 2 - 1) * info['span']
            c = bone_in(c, np.hypot((X + .16) * t, (Y - z) * k), .78)
        return c
    b = dict(leg=(.10, -.06, .150), shoulder=(-.04, .05, .165), neck=(0, .10, .21), saddle=(0, .34, .17))[kind]
    # muscles lie side by side with thin lines of fat between them. The lines bend and end before they meet
    def seam(x0, y0, x1, y1, bend, w=.030):
        d = np.array([x1 - x0, y1 - y0])
        long = np.hypot(*d)
        d = d / long
        t = ((X - x0) * d[0] + (Y - y0) * d[1]) / long
        o = -(X - x0) * d[1] + (Y - y0) * d[0] - bend * np.sin(np.clip(t, 0, 1) * np.pi) + .018 * np.sin(t * 17)
        return np.exp(-(o / w) ** 2) * step(-.02, .10, t) * step(1.02, .90, t)
    # never more than two of them, and never one straight across from the other: three round a bone are a cross with a lost arm
    lines = dict(leg=[(-.12, .12, -.62, .74, .10), (.12, -.26, .80, -.52, .14)],
                 shoulder=[(-.24, .10, -.86, .34, .10), (.10, -.16, .50, -.80, .12)],
                 neck=[(-.26, .20, -.72, .66, .10), (.24, -.02, .84, -.40, .14)],
                 saddle=[(-.24, .26, -.92, -.04, -.20), (.20, .44, .62, .80, .10)])[kind]
    m = np.maximum.reduce([seam(*q) for q in lines])
    c = mix(c, fat, L3(np.clip(m * 1.1, 0, 1) * (.75 + .25 * np.tanh(v))))
    c = mix(c, fat, L3(step(1.9, 2.9, v) * .4))
    c = mix(c, fat, L3(step(.90, .97, s + .02 * v + .02 * np.sin(np.arctan2(Y, X) * 3 + 1)) * .9))
    return bone_in(c, np.hypot(X - b[0], Y - b[1]), b[2])


# ------------------------------------------------------------ parts
AROUND, ALONG = 16, 8                                        # the net of places that brown, the same numbers as in animal.gd


def closed(f, lo, hi, cell, tris):
    """a closed skin with about so many triangles. Blender takes them away more evenly than sdfkit.mesh does where a body was cut flat"""
    import bpy
    from skimage import measure
    lo, hi = V(*lo) - cell * V(.37, .41, .43), V(*hi)          # never a flat cut right on the net: that leaves slivers
    n = np.ceil((hi - lo) / cell).astype(int) + 1
    ax = [lo[i] + np.arange(n[i]) * cell for i in range(3)]
    v, t, _, _ = measure.marching_cubes(f(np.stack(np.meshgrid(*ax, indexing='ij'), -1)).astype(np.float32), 0., spacing=(cell,) * 3)
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    k, who = connected_components(coo_matrix((np.ones(len(t) * 2), (t[:, [0, 1]].ravel(), t[:, [1, 2]].ravel())), shape=(len(v),) * 2), directed=False)
    if k > 1:                                                # crumbs beside it
        t = t[who[t[:, 0]] == np.bincount(who).argmax()]
    me = bpy.data.meshes.new('m')
    me.from_pydata((v + lo).tolist(), [], t.tolist())
    me.update()
    for much in (1, .985, 1.015, .97, 1.03, .955, 1.045):    # once in a while it pinches a fold shut and leaves an open edge: then a few triangles more or less
        ob = bpy.data.objects.new('m', me)
        bpy.context.collection.objects.link(ob)
        d = ob.modifiers.new('d', 'DECIMATE')
        d.ratio = tris * much / len(t)
        d.use_collapse_triangulate = True
        e = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
        w = np.array([x.co[:] for x in e.vertices])
        q = np.array([x.vertices[:] for x in e.polygons])
        bpy.data.objects.remove(ob)
        edge = np.sort(np.concatenate([q[:, [0, 1]], q[:, [1, 2]], q[:, [2, 0]]]), axis=1)
        if (np.unique(edge, axis=0, return_counts=True)[1] == 2).all():
            break
    else:
        print('  NOT CLOSED: does it reach the end of its box?')
    for _ in range(3):                                       # settle back on the true surface
        w = w - normals_of(f, w) * np.clip(f(w), -.4, .4)[:, None]
    return w, q


def frame(z, up=(0, 1, 0)):
    z = V(*z) / np.linalg.norm(z)
    x = np.cross(up, z)
    x /= np.linalg.norm(x)
    return np.stack([x, np.cross(z, x), z], 1)               # its columns are the part's own axes


# One picture for the whole animal, and where on it each part has its own: twice as high as wide, the skin above, below at the left the inside.
# The free quarter beside the inside of a large one holds a small one
SHEETS = dict(shoulder=(0, 0, 256), ribs=(256, 0, 256), saddle=(512, 0, 256), leg=(768, 0, 256), neck=(128, 256, 128), tail=(384, 256, 128))
BIRDS = dict(breast=(0, 0, 256), leg=(128, 256, 128), wing=(256, 0, 128))


def build(a, glb, mat, sk):
    fs = a.parts()
    plan = a.PLAN
    done = {'kind': a.name, 'parts': []}
    low, high = np.full(3, 1e9), np.full(3, -1e9)            # of all of it
    sheets = a.SHEETS or (BIRDS if 'breast' in fs else SHEETS)
    sheet = np.zeros((512, max(x + w for x, _, w in sheets.values()), 3))
    every = []                                               # (name, side, function in the body's space)
    for name, (f, two) in fs.items():
        for side in ((1, -1) if two else (1,)):
            every.append((name, side, f if side > 0 else (lambda p, f=f: f(mirrored(p)))))
    for name, (f, two) in fs.items():
        q = plan[name]
        sx, sy, sw = sheets[name]
        B, o = frame(q['z']), V(*q['at'])
        v, t = closed(f, q['lo'], q['hi'], q.get('cell', .5), q['tris'])
        # both halves end on the very same plane, and so does every joint: no dark gap down its back
        if two:
            v[np.abs(v[:, 0]) < .28, 0] = 0
        for h in a.CUTS.values():
            off = a.along(v) - h
            v[:, 2] -= np.where(np.abs(off) < .28, off, 0)
        face = a.flat(name)                                  # and one that was cut off straight has a sharp edge there
        if face:
            off = (v - face[0]) @ face[1]
            v -= np.where(np.abs(off) < .45, off, 0)[:, None] * face[1]
        for sd in ((1, -1) if two else (1,)):
            low, high = np.minimum(low, (v * [sd, 1, 1]).min(0)), np.maximum(high, (v * [sd, 1, 1]).max(0))
        n = normals_of(f, v)
        others = [(i, g) for i, (m, sd, g) in enumerate(every) if not (m == name and sd == 1) and not (m == 'tail' and not a.TAIL_IN)]
        # triangles that look at a neighbour are cut flesh
        mid = v[t].mean(1)
        gap = np.array([g(mid) for _, g in others])
        way = np.stack([normals_of(g, mid) for _, g in others])[gap.argmin(0), np.arange(len(mid))]
        up_ = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
        up_ *= np.sign(np.einsum('ij,ij->i', up_, n[t[:, 0]]))[:, None]
        up_ /= np.maximum(np.linalg.norm(up_, axis=1, keepdims=True), 1e-9)
        cut = (gap.min(0) < .30) & (np.einsum('ij,ij->i', way, up_) < -.45)
        cut |= (a.whole(mid) < -1.9 * min(1, a.SEAM / 2.4)) & ~a.room(name, mid)     # deep in the body, but not the wall of its empty chest
        own_ = a.flesh(name, mid, up_)
        cut = cut if own_ is None else own_
        if face:
            on = np.abs((v - face[0]) @ face[1]) < .01
            cut = np.where(on[t].all(1), True, cut & ~((up_ @ face[1] > .2) & (a.whole(mid) > -.6)))      # no crumbs of it on the outside beside that edge
        m, idx, uv = unwrap(v, t[~cut], 4 if sw > 200 else 3, sw)
        P, N = v[m], n[m]
        U = np.stack([uv[:, 0], uv[:, 1] * .5], -1)
        if cut.any():
            e, at = np.unique(t[cut], return_inverse=True)
            g = np.cross(v[t[cut][:, 1]] - v[t[cut][:, 0]], v[t[cut][:, 2]] - v[t[cut][:, 0]])
            en = np.zeros((len(e), 3))
            for k in range(3):
                np.add.at(en, at.reshape(-1, 3)[:, k], g)
            en /= np.maximum(np.linalg.norm(en, axis=1, keepdims=True), 1e-9)
            if (np.einsum('ij,ij->i', en, n[e]) < 0).mean() > .5:
                en = -en
            idx = np.concatenate([idx, at.reshape(-1, 3) + len(P)])
            P, N, U = np.concatenate([P, v[e]]), np.concatenate([N, en]), np.concatenate([U, np.tile([-1., 0.], (len(e), 1))])
        tri = P[idx]
        if np.einsum('ij,ij->i', tri[:, 0], np.cross(tri[:, 1], tri[:, 2])).sum() < 0:
            idx = idx[:, ::-1]
        # picture
        whole = a.whole
        def paint(x):
            q_, k = x['p'], x['n'] / np.maximum(np.linalg.norm(x['n'], axis=-1, keepdims=True), 1e-9)
            return coat(a, sk, name, q_, k, x['o'])
        on = U[:, 0] > -.5
        occ = np.ones(len(P))
        occ[on] = occlusion(whole, P[on], N[on], a.SEAM)
        if name == 'ribs':                                   # the empty chest is no black hole
            occ = np.maximum(occ, a.ROOM)
        if name == 'shoulder':                               # its rims lie in the body, one sees them only when it is off: no shade of the body on them
            occ = np.maximum(occ, .82 * step(-.2, -.6, whole(P)))
        skin = bake((sw, sw), uv, idx[(U[idx][:, :, 0] > -.5).all(1)], dict(p=P, n=N, o=occ), paint)
        # its own space, metres
        own = lambda p: (p - o) @ B
        P1, N1_ = np.round(own(P) / 100, 6), N @ B
        # the line down its middle: from slices
        ax = q.get('axis', 2)
        lo, hi = P1[:, ax].min(), P1[:, ax].max()
        other = [k for k in range(3) if k != ax]
        spine, g0 = [], np.stack(np.meshgrid(*[np.linspace(P1[:, i].min() - .002, P1[:, i].max() + .002, 91) for i in other], indexing='ij'), -1)
        for h in np.linspace(lo, hi, 16):
            h = np.clip(h, lo + (hi - lo) * .03, hi - (hi - lo) * .03)
            c3 = np.zeros(g0.shape[:2] + (3,))
            c3[..., other[0]], c3[..., other[1]], c3[..., ax] = g0[..., 0], g0[..., 1], h
            hit = f(c3 * 100 @ B.T + o) < 0
            w = g0[hit]
            spine.append([*w.mean(0), 0] if len(w) else spine[-1])
            wide = V(*q.get('wide', (1, 1)))
            spine[-1][2] = float(np.percentile(np.linalg.norm((w - w.mean(0)) / wide, axis=1), 97) * 1.03) if len(w) else spine[-1][2]
        spine = np.array(spine)
        if ax == 1:                                          # a wall: the middle of its thickness, not of its curve
            spine[:, 1] = spine[:, 1].mean()
            spine[:, 2] = spine[:, 2].max()
            spine[:, 0] = ndimage.gaussian_filter1d(spine[:, 0], 1.0, mode='nearest')
        if 'most' in q:                                      # a tail that forks: its middle stays in the middle
            spine[-3:, 1] = spine[-4, 1]
            spine[:, 2] = np.minimum(spine[:, 2], q['most'])
        info = dict(thick=spine[:, 2].max() * 100 * q.get('wide', (1, 1))[0], long=spine[:, 2].max() * 100, ribs=a.RIBS, span=.93)
        if sheets is BIRDS:
            info['bird'] = True
        inner = a.inside(name, sk, info) if a.inside else inside(name, sk, info)
        sheet[sy:sy + sw, sx:sx + sw] = skin
        sheet[sy + sw:sy + 2 * sw, sx:sx + sw // 2] = np.asarray(ndimage.zoom(inner, (sw / 256, sw / 512, 1), order=1))
        # where it browns
        cells = net(P1, N1_, idx, spine, (lo, hi), ax, q.get('wide', (1, 1)), lambda p: p * 100 @ B.T + o, others)
        for side in ((1, -1) if two else (1,)):
            M = np.diag([side, 1., 1.])
            v2, n2, t2, B2, o2 = P1, N1_, idx, B, o
            me = name + ('_b' if side < 0 else '')
            if side < 0:                                     # the other side: the same, seen in a mirror that lies in its own space
                v2, n2, t2 = P1 * [-1, 1, 1], N1_ * [-1, 1, 1], idx[:, ::-1]
                B2, o2 = M @ B @ np.diag([-1., 1, 1]), M @ o
            glb.add('%s_%s' % (a.name.title(), me), v2, n2, U, t2, mat)
            z = v2[t2]
            vol = np.einsum('ij,ij->i', z[:, 0], np.cross(z[:, 1], z[:, 2])).sum() / 6
            flip = lambda w: [round(float(w[0] * side), 4), round(float(w[1]), 4), round(float(w[2]), 4)]
            sp = spine * [side, 1, 1]
            cover = [-1 if i < 0 else next(j for j, (m_, sd, _) in enumerate(every) if m_ == every[i][0] and sd == (every[i][1] * side if fs[every[i][0]][1] else 1)) for i in cells[2]]
            ang = [((AROUND // 2 - 1 - i) % AROUND) if side < 0 else i for i in range(AROUND)]       # in the mirror the places run the other way round
            pick = [j * AROUND + ang[i] for j in range(ALONG) for i in range(AROUND)]
            d = dict(name=me, model='%s_%s' % (a.name.title(), me), sheet=[round(k, 5) for k in (sx / sheet.shape[1], sy / 512, sw / sheet.shape[1], sw / 256)], axis=ax, wide=list(map(float, q.get('wide', (1, 1)))),
                     ends=[round(float(lo), 4), round(float(hi), 4)], volume=float('%.4g' % vol), spine=np.round(sp, 4).tolist(),
                     at=np.round(o2 / 100, 4).tolist(), basis=np.round(B2.T.reshape(-1), 5).tolist(), 
                     spot=np.round(cells[0][pick] * [side, 1, 1], 4).tolist(), face=np.round(cells[1][pick] * [side, 1, 1], 3).tolist(), cover=[cover[k] for k in pick])
            if 'joint' in q:                                 # the body of a bird has none: everything else hangs on it
                d['joint'], d['out'] = flip(own(V(*q['joint'])) / 100), flip(V(*q['out']) @ B)
            if 'bone' in q:
                d['bone'] = [flip(own(V(*w)) / 100) for w in q['bone']]
            done['parts'].append(d)
            print('%-11s %4d triangles, %4d points, %5.0f cm3, %s to %s' % (me, len(t2), len(v2), vol * 1e6, (v2.min(0) * 100).round(1), (v2.max(0) * 100).round(1)))
    if not a.ALIVE:
        core(a, glb, mat, sheet, low, high, bird=sheets is BIRDS)
    picture(os.path.join(OUT, a.name + '.png'), sheet)
    if a.ALIVE:
        alive(a, glb, mat, sk, low, high)
    done['lo'], done['hi'] = np.round(low / 100, 4).tolist(), np.round(high / 100, 4).tolist()
    with open(os.path.join(OUT, a.name + '.json'), 'w') as f:
        json.dump(done, f, separators=(',', ':'))
    print(a.name, 'weighs %.1f kg' % sum(p['volume'] * 1050 for p in done['parts']))


def core(a, glb, mat, sheet, low, high, bird):
    """what one sees between two parts of a whole raw one: not the straw behind it, but more of it, in the shade. Plain, from one spot of the picture"""
    deep = .4 if bird else 1.4
    f = lambda p: a.whole(p) + deep
    v, t = closed(f, low - .8, high + .8, .35 if bird else .6, 110 if bird else 300)
    n = normals_of(f, v)
    if np.einsum('ij,ij->i', v[t][:, 0], np.cross(v[t][:, 1], v[t][:, 2])).sum() < 0:
        t = t[:, ::-1]
    y, x = next((y, x) for y in range(504, -1, -8) for x in range(sheet.shape[1] - 8, -1, -8) if not sheet[y:y + 8, x:x + 8].any())      # nobody else's
    sheet[y:y + 8, x:x + 8] = (hexc(a.TALLOW[0]) * .7 + hexc(a.FLESH[0]) * .3) * .74
    glb.add(a.name.title() + '_core', v / 100, n, np.tile([(x + 4) / sheet.shape[1], (y + 4) / 512], (len(v), 1)), t, mat)
    print('core %d triangles' % len(t))


def alive(a, glb, mat, sk, low, high):
    """All of it once more in one skin, without joints, and with a picture of its own (NAME_whole.png): for an animal that is seen alive"""
    tris, wide = a.ALIVE
    v, t = closed(a.whole, low - .8, high + .8, .6, tris)
    n = normals_of(a.whole, v)
    m, idx, uv = unwrap(v, t, 4, wide)
    P, N = v[m], n[m]
    e = P[idx]
    if np.einsum('ij,ij->i', e[:, 0], np.cross(e[:, 1], e[:, 2])).sum() < 0:
        idx = idx[:, ::-1]

    def paint(x):
        return coat(a, sk, 'front', x['p'], x['n'] / np.maximum(np.linalg.norm(x['n'], axis=-1, keepdims=True), 1e-9), x['o'])
    skin = bake((wide, wide), uv, idx, dict(p=P, n=N, o=occlusion(a.whole, P, N, a.SEAM)), paint)
    glb.add(a.name.title() + '_whole', P / 100, N, uv, idx, mat)
    picture(os.path.join(OUT, a.name + '_whole.png'), skin)
    print('in one piece %d triangles, %d points' % (len(idx), len(P)))


def net(P, N, t, spine, ends, ax, wide, world, others):
    """so many places round it and along it: where each is, which way it looks, and which neighbour hides it"""
    g = np.random.default_rng(3)
    e = P[t]
    area = np.linalg.norm(np.cross(e[:, 1] - e[:, 0], e[:, 2] - e[:, 0]), axis=1)
    k = g.choice(len(t), 9000, p=area / area.sum())
    b = np.sqrt(g.random(9000))[:, None]
    c = g.random(9000)[:, None]
    bar = np.concatenate([1 - b, b * (1 - c), b * c], 1)
    p = np.einsum('ij,ijk->ik', bar, e[k])
    n = np.cross(e[k][:, 1] - e[k][:, 0], e[k][:, 2] - e[k][:, 0])
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    if (np.einsum('ij,ij->i', n, N[t[k][:, 0]]) < 0).mean() > .5:
        n = -n
    s = np.clip((p[:, ax] - ends[0]) / (ends[1] - ends[0]), 0, 1)
    other = [i for i in range(3) if i != ax]
    mid = np.stack([np.interp(s, np.linspace(0, 1, 16), spine[:, i]) for i in range(2)], -1)
    q = (p[:, other] - mid) / wide
    u = (np.arctan2(q[:, 1], q[:, 0]) / (2 * np.pi)) % 1
    i, j = (u * AROUND).astype(int) % AROUND, np.minimum((s * ALONG).astype(int), ALONG - 1)
    near = np.array([g_(world(p)) for _, g_ in others])
    who = np.where(near.min(0) < .5, np.array([w for w, _ in others])[near.argmin(0)], -1)
    spot, face, cover = np.zeros((ALONG * AROUND, 3)), np.zeros((ALONG * AROUND, 3)), np.full(ALONG * AROUND, -1)
    for c in range(ALONG * AROUND):
        m = (j == c // AROUND) & (i == c % AROUND)
        if not m.any():
            d = np.abs((u * AROUND - (c % AROUND + .5) + AROUND / 2) % AROUND - AROUND / 2) + 2 * np.abs(s * ALONG - (c // AROUND + .5))
            m = d <= np.sort(d)[8]
        free = who[m] < 0
        if free.mean() > .35:                                # some of it lies open: that is what browns
            m = m & (who < 0)
        else:
            cover[c] = np.bincount(who[m][~free]).argmax()
        spot[c] = p[m].mean(0)
        w = n[m].mean(0)
        face[c] = w / max(np.linalg.norm(w), 1e-9)
    return spot, face, cover


def cords(a, glb, mat):
    """what holds it on the bar: a cord round both shanks and the bar, three times side by side. Loops that lie next to each other and never cross"""
    from scipy.spatial import ConvexHull
    from solids import Part
    part = Part()
    r, sides = .46, 5
    for z, inside in a.CORDS:
        an = np.linspace(0, 2 * np.pi, 24, endpoint=False)
        q = np.concatenate([np.stack([x + np.cos(an) * (w + r), y + np.sin(an) * (w + r)], -1) for x, y, w in inside + [(0, 0, 1.7)]])
        q = q[ConvexHull(q).vertices]
        d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.roll(q, -1, 0) - q, axis=1))])
        n = 16
        s = np.linspace(0, d[-1], n + 1)[:-1]
        c = np.stack([np.interp(s, d, np.append(q[:, i], q[0, i])) for i in range(2)], -1)
        t = np.roll(c, -1, 0) - np.roll(c, 1, 0)
        out = np.stack([t[:, 1], -t[:, 0]], -1) / np.linalg.norm(t, axis=1, keepdims=True)
        for turn in range(3):
            P, U = np.zeros((n + 1, sides + 1, 3)), np.zeros((n + 1, sides + 1, 2))
            for i in range(n + 1):
                for k in range(sides + 1):
                    w = 2 * np.pi * (k % sides) / sides
                    P[i, k, :2] = c[i % n] + out[i % n] * np.cos(w) * r
                    P[i, k, 2] = z + (turn - 1) * 1.02 + np.sin(w) * r
                    U[i, k] = k / sides * .05 + .1 + .2 * turn, i / n * .9 + .05
            part.grid(P / 100, U, np.ones(P.shape[:2] + (4,)), flip=True)
    v, n_, u, t = np.concatenate(part.v), np.concatenate(part.n), np.concatenate(part.u), np.concatenate(part.t)
    glb.add('%s_Cords' % a.name.title(), v, n_, u, t, mat)
    print('cords %d triangles' % len(t))


def look(f, at, path, lo, hi, paint=None, w=640, h=300, wide=70.):
    """a quick picture of a distance function: at = the way one looks from"""
    at = V(*at) / np.linalg.norm(at)
    right = np.cross([0, 1, 0] if abs(at[1]) < .95 else [0, 0, 1], at)
    right /= np.linalg.norm(right)
    up = np.cross(at, right)
    mid = (V(*lo) + V(*hi)) / 2
    X, Y = np.meshgrid(np.linspace(-wide, wide, w), np.linspace(wide * h / w, -wide * h / w, h))
    P = mid + X[..., None] * right + Y[..., None] * up + at * 90
    t = np.zeros((h, w))
    on = np.ones((h, w), bool)
    for _ in range(60):
        d = f(P[on] - at * t[on][:, None])
        q = t[on] + np.where(d > .03, d * .85, 0)
        t[on] = q
        k = on.copy()
        k[on] = (d > .03) & (q < 180)
        on = k
    Q = P - at * t[..., None]
    hit = (t < 175)
    n = np.zeros(P.shape)
    n[hit] = normals_of(f, Q[hit], .1)
    c = np.zeros(P.shape) + .12
    base = V(.75, .62, .52) if paint is None else paint(Q[hit], n[hit])
    sun = V(-.4, .8, .5) / np.linalg.norm(V(-.4, .8, .5))
    lamp = right * .5 + at * .7 + up * .3
    c[hit] = base * (.25 + .55 * np.clip(n[hit] @ sun, 0, 1) + .35 * np.clip(n[hit] @ lamp, 0, 1))[:, None]
    picture(path, c)


if __name__ == '__main__' and len(sys.argv) > 3 and sys.argv[3] == 'look':
    s = Sized(ALL[sys.argv[5] if len(sys.argv) > 5 else 'sheep']())
    far = 26. if hasattr(s.a, 'BREAST') else 78.
    lo, hi = (-far * .3, -far * .28, -far * .86), (far * .3, far * .28, far)
    out = sys.argv[4]
    sk, fs = Skin(), s.parts()

    def paint(p, n):
        q = [(name, sd, (f if sd > 0 else (lambda p, f=f: f(mirrored(p))))(p)) for name, (f, two) in fs.items() for sd in ((1, -1) if two else (1,))]
        who = np.array([g for _, _, g in q]).argmin(0)
        o, c = occlusion(s.whole, p, n, s.SEAM), np.zeros(p.shape)
        for i, (name, _, _) in enumerate(q):
            m = who == i
            if m.any():
                c[m] = coat(s, sk, name, p[m], n[m], o[m])
        return c
    for name, at in dict(side=(1, .25, .0), top=(.02, 1, 0), rear=(.45, .75, .8), behind=(0, .5, 1), front=(.45, .7, -.8), ahead=(0, .6, -1), under=(.6, -.7, -.3)).items():
        look(s.whole, at, out + '_' + name + '.png', lo, hi, paint, wide=far)
    sys.exit()

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    skin = Skin()
    for a in (sys.argv[3:] or ALL):
        a = Sized(ALL[a]())
        glb = Glb()
        build(a, glb, glb.material('Animal'), skin)
        cords(a, glb, glb.material('Cords'))
        glb.save(os.path.join(OUT, a.name + '.glb'))
