"""The kitten of the camp: Scrapshift's tiny calico, whose screen is gone. It put its head into a small milk jug and never took it out again.
Its face is now the dark in the jug's mouth, where the game draws thin white lines, as in every hood here (no living face).
    python3 kitten.py SCANS OUT_DIR                 (Python with bpy 5.2, numpy, pillow; about 20 seconds)
    SCANS: the folder with the CC0 photo scans; OUT_DIR gets kitten.glb and kitten.png
Body, bones and clips stay as they were approved: 1_tiny_kitten in the project files, cats/from-scrapshift/ (not in this public repository). Metres; in here +Y is forward and +Z up."""
import math
import os
import sys

import bpy                       # before bmesh, which comes with it
import bmesh
import numpy as np
from mathutils import Vector as V
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, 'tools', 'art'))
from scans import Scan  # noqa: E402

SCANS, OUT = sys.argv[1:3]
LOAF = '--loaf' in sys.argv      # the other idea: a round loaf that it nibbled hollow
SRC = os.environ.get('CATS', '/mnt/project-files/cats/from-scrapshift') + '/1_tiny_kitten'
S = 256                          # one half of the picture, dots. Left the fur, right the jug
FUR_KEEPS = .52                  # so much of the fur's triangles stay

# ------------------------------------------------------------ the jug, turned about an axis that points where the kitten looks
MID = V((0, 0, .1315))           # its axis
N = 22
# (how far forward, how wide), from the closed end at the nape to the lip
OUTER = [(.0500, .0000), (.0500, .0190), (.0530, .0300), (.0620, .0395), (.0760, .0448), (.0900, .0452), (.1030, .0425), (.1130, .0392),
         (.1205, .0384), (.1262, .0408), (.1300, .0432), (.1322, .0428), (.1328, .0402)]
INNER = [(.1310, .0376), (.1240, .0356), (.1130, .0358), (.0960, .0390), (.0900, .0000)]
LIP = len(OUTER) - 1
CHIP = 6.4                       # a piece is out of the lip here: which of the N corners
HANDLE = [(.1180, .0375), (.1190, .0520), (.1120, .0640), (.0980, .0690), (.0830, .0650), (.0730, .0540), (.0700, .0405)]
HANDLE_TURN = math.radians(180 - 8)          # on its left cheek: the curled up kitten lies on its right one
THICK = .0052
if LOAF:
    OUTER = [(.0440, .0000), (.0445, .0200), (.0500, .0350), (.0610, .0455), (.0760, .0508), (.0910, .0516), (.1050, .0496), (.1160, .0468),
             (.1235, .0435), (.1275, .0412), (.1290, .0392)]
    INNER = [(.1272, .0350), (.1225, .0328), (.1130, .0335), (.0960, .0380), (.0900, .0000)]
    LIP = len(OUTER) - 1
    HANDLE = []
SQUASH = (1.05, .93) if LOAF else (1., 1.)       # a loaf is wider than high


def round_at(k):
    a = 2 * math.pi * k / N
    return math.cos(a), math.sin(a)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


bpy.ops.wm.open_mainfile(filepath=os.path.join(SRC, 'source/kitten.blend'))
body, rig = bpy.data.objects['Body'], bpy.data.objects['KittenRig']
me = body.data


def wide_at(y):
    return np.interp(y, [p[0] for p in OUTER[1:]], [p[1] for p in OUTER[1:]], left=0, right=0)


# ------------------------------------------------------------ the fur: away with the screen, its rim and all that is hidden in the jug
bm = bmesh.new()
bm.from_mesh(me)
layer = bm.verts.layers.deform.active
ears = {body.vertex_groups[n].index for n in ('ear_l', 'ear_r')}


def hidden(v):
    if any(k in ears and w > .02 for k, w in v[layer].items()):
        return False
    d = math.hypot(v.co.x / SQUASH[0], (v.co.z - MID.z) / SQUASH[1])
    return .066 < v.co.y and d < wide_at(min(v.co.y, .125)) - .005


gone = [f for f in bm.faces if f.material_index or all(hidden(v) for v in f.verts)]
bmesh.ops.delete(bm, geom=gone, context='FACES')
bmesh.ops.triangulate(bm, faces=bm.faces)
bm.to_mesh(me)
bm.free()
print('fur', len(me.polygons), 'after taking away', len(gone))
bpy.context.view_layer.objects.active = body
for o in bpy.context.scene.objects:
    o.select_set(o == body)
m = body.modifiers.new('fewer', 'DECIMATE')
m.ratio = FUR_KEEPS
m.use_collapse_triangulate = True
while body.modifiers[0] != m:
    bpy.ops.object.modifier_move_up(modifier=m.name)
bpy.ops.object.modifier_apply(modifier=m.name)
print('fur now', len(me.polygons))
for i, u in enumerate(me.uv_layers[0].data):
    u.uv = (u.uv.x * .5, u.uv.y)

# ------------------------------------------------------------ the jug's shape. Its picture lies unrolled in the right half: round it goes along u
P, F, UV, KIND = [], [], [], []                  # corners, faces, picture places of every face corner, what it is (0 outside, 1 inside, 2 handle)


def lathe(line, v0, v1, kind, shift):
    long = np.concatenate([[0], np.cumsum([math.dist(a, b) for a, b in zip(line, line[1:])])])
    rows = []
    for i, (y, r) in enumerate(line):
        row = []
        for k in range(N):
            c, s = round_at(k)
            f = 0.
            if LOAF:                                                     # torn, not cut: no two places of its mouth are alike
                t = 2 * math.pi * k / N
                torn = math.sin(3 * t + 1) * .5 + math.sin(5 * t + 2.2) * .35 + math.sin(8 * t + .4) * .3
                edge_ = [.25, .7, 1.][i - LIP + 2] if kind == 0 and i >= LIP - 2 else [1., .8, .4][i] if kind == 1 and i < 3 else 0.
                y, r = y + .0026 * torn * edge_, r * (1 + .035 * math.sin(5 * t + 1.1 + (.9 if kind else 0.)) * edge_)
                r *= 1 + .022 * math.sin(2 * t + 1.7) + .014 * math.sin(4 * t + i * .8)
            elif kind == 0 and i >= LIP - 3 or kind == 1 and i <= 1:     # the piece that broke off
                d = abs((k - CHIP + N / 2) % N - N / 2)
                f = max(0., 1.1 - d) * [.35, .8, 1., 1.][max(0, i - LIP + 3)] if kind == 0 else max(0., 1.1 - d) * [1., .5][i]
            wob = 1 + .010 * math.sin(3 * 2 * math.pi * k / N + .7) + .008 * math.sin(2 * 2 * math.pi * k / N + 2 + i * .5)
            P.append(V((c * r * wob * (1 - .03 * f) * SQUASH[0], y - .0085 * f, MID.z + s * r * wob * (1 - .03 * f) * SQUASH[1])))
            row.append(len(P) - 1)
        rows.append(row)
    for i in range(len(line) - 1):
        for k in range(N):
            q = [rows[i][k], rows[i][(k + 1) % N], rows[i + 1][(k + 1) % N], rows[i + 1][k]]
            va, vb = v0 + (v1 - v0) * long[i] / long[-1], v0 + (v1 - v0) * long[i + 1] / long[-1]
            uv = [(k / N, va), ((k + 1) / N, va), ((k + 1) / N, vb), (k / N, vb)]
            if line[i][1] == 0:
                q, uv = q[1:], uv[1:]
            elif line[i + 1][1] == 0:
                q, uv = q[:3], uv[:3]
            F.append(q)
            UV.append([(u * .97 + .015 + shift, v) for u, v in uv])
            KIND.append(kind)


lathe(OUTER, .30, .985, 0, 0)
lathe([OUTER[-1]] + INNER, .155, .285, 1, 0)

side, ahead = V((math.cos(HANDLE_TURN), 0, math.sin(HANDLE_TURN))), V((0, 1, 0))
rows = []
for i, (y, r) in enumerate(HANDLE):
    a, b = HANDLE[max(0, i - 1)], HANDLE[min(len(HANDLE) - 1, i + 1)]
    way = (side * (b[1] - a[1]) + ahead * (b[0] - a[0])).normalized()
    out = way.cross(side.cross(ahead)).normalized()
    up = side.cross(ahead).normalized()
    fat = THICK * (1.25 if i in (0, len(HANDLE) - 1) else 1.)
    row = []
    for k in range(6):
        w = 2 * math.pi * (k + .5) / 6
        P.append(MID + side * r + ahead * y + out * (math.cos(w) * fat * .8) + up * (math.sin(w) * fat * 1.1))
        row.append(len(P) - 1)
    rows.append(row)
for i in range(len(HANDLE) - 1):
    for k in range(6):
        F.append([rows[i][k], rows[i][(k + 1) % 6], rows[i + 1][(k + 1) % 6], rows[i + 1][k]])
        UV.append([((i + a) / (len(HANDLE) - 1) * .96 + .02, .02 + .11 * (k + b) / 6) for a, b in ((0, 0), (0, 1), (1, 1), (1, 0))])
        KIND.append(2)

jm = bpy.data.meshes.new('Jug')
jm.from_pydata(P, [], F)
jm.uv_layers.new(name='Float2')
for p, uv in zip(jm.polygons, UV):
    p.use_smooth = True
    for l, (u, v) in zip(p.loop_indices, uv):
        jm.uv_layers[0].data[l].uv = (.5 + u * .5, v)
bm = bmesh.new()
bm.from_mesh(jm)
kinds = bm.faces.layers.int.new('kind')
bm.faces.ensure_lookup_table()
for f, k in zip(bm.faces, KIND):
    f[kinds] = k
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
bmesh.ops.recalc_face_normals(bm, faces=[f for f in bm.faces if f[kinds] != 2])
bmesh.ops.recalc_face_normals(bm, faces=[f for f in bm.faces if f[kinds] == 2])
bmesh.ops.triangulate(bm, faces=bm.faces)
bm.to_mesh(jm)
bm.free()
jug = bpy.data.objects.new('Jug', jm)
bpy.context.scene.collection.objects.link(jug)
g = jug.vertex_groups.new(name='head')
g.add(range(len(jm.vertices)), 1., 'REPLACE')
print('jug', len(jm.polygons))

# ------------------------------------------------------------ paint. Every dot of the right half knows its place in space
old = np.asarray(Image.open(os.path.join(SRC, 'kitten_fur.png')).convert('RGB'), float) / 255
sheet = np.zeros((S, S * 2, 3))


def spread(im, ok, times=8):
    """colours grow over the empty dots beside them, so that no seam shows"""
    im, ok = im.copy(), ok.copy()
    for _ in range(times):
        sum_, n = np.zeros_like(im), np.zeros(ok.shape)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            o = np.roll(ok, (dy, dx), (0, 1))
            sum_ += np.roll(im, (dy, dx), (0, 1)) * o[..., None]
            n += o
        new = ~ok & (n > 0)
        im[new] = sum_[new] / n[new][:, None]
        ok |= new
    return im, ok


def dots(mesh, size, x0, w):
    """for every dot of a part of the picture: which triangle, and where in space"""
    where, kind, normal = np.full((size, w, 3), np.nan), np.full((size, w), -1), np.zeros((size, w, 3))
    ks = mesh.attributes.get('kind')
    for p in mesh.polygons:
        t = np.array([mesh.uv_layers[0].data[l].uv for l in p.loop_indices]) * [size * 2, size] - [x0, 0]
        c = np.array([mesh.vertices[v].co for v in p.vertices])
        n = np.array([mesh.vertices[v].normal for v in p.vertices])
        lo, hi = np.floor(t.min(0)).astype(int), np.ceil(t.max(0)).astype(int) + 1
        x, y = np.meshgrid(np.arange(max(lo[0], 0), min(hi[0], w)), np.arange(max(lo[1], 0), min(hi[1], size)))
        if x.size == 0:
            continue
        d = np.linalg.det(np.array([t[1] - t[0], t[2] - t[0]]))
        if abs(d) < 1e-9:
            continue
        q = np.stack([x + .5, y + .5], -1) - t[0]
        b = (q[..., 0] * (t[2] - t[0])[1] - q[..., 1] * (t[2] - t[0])[0]) / d
        cc = (q[..., 1] * (t[1] - t[0])[0] - q[..., 0] * (t[1] - t[0])[1]) / d
        e = .02
        inside = (b >= -e) & (cc >= -e) & (b + cc <= 1 + e)
        yy, xx = size - 1 - y[inside], x[inside]
        bar = np.stack([1 - b - cc, b, cc], -1)[inside]
        where[yy, xx] = bar @ c
        normal[yy, xx] = bar @ n
        kind[yy, xx] = ks.data[p.index].value if ks else 0
    return where, kind, normal


at, _, _ = dots(me, 512, 0, 512)
fur, _ = spread(old, ~np.isnan(at[..., 0]), 10)
sheet[:, :S] = fur.reshape(S, 2, S, 2, 3).mean((1, 3))

SS = 2
at, kind, nor = dots(jm, S * SS, S * SS, S * SS)
ok = kind >= 0
p = np.nan_to_num(at) - np.array(MID)
turn = np.arctan2(p[..., 2], p[..., 0])
far = np.hypot(p[..., 0], p[..., 2])
fwd = p[..., 1]


def noise(q, size, seed):
    """soft lumps in space"""
    q = q / size + seed * 17.3
    i = np.floor(q).astype(int)
    f = q - i
    f = f * f * (3 - 2 * f)
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                h = np.sin((i[..., 0] + dx) * 127.1 + (i[..., 1] + dy) * 311.7 + (i[..., 2] + dz) * 74.7 + seed) * 43758.5453
                h -= np.floor(h)
                out = out + h * (f[..., 0] if dx else 1 - f[..., 0]) * (f[..., 1] if dy else 1 - f[..., 1]) * (f[..., 2] if dz else 1 - f[..., 2])
    return out


glaze_scan = Scan(os.path.join(SCANS, 'glaze_worn-pot'), 1., 1., crop=(.27, .05, .47, .25))
clay_scan = Scan(os.path.join(SCANS, 'clay_fired-pot'), 1., 1., crop=(.0, .64, .55, .98))
along = turn / (2 * math.pi) * 3
grey = lambda c: c @ [.3, .59, .11]
gs = grey(glaze_scan.at(along, fwd / .09))
gs = gs / gs[ok].mean()
cs = clay_scan.at(along * .8, fwd / .10)
cs = cs / grey(cs)[ok].mean()

raw = np.array([.56, .47, .37]) * (np.repeat(grey(cs)[..., None], 3, -1) * .6 + .4)     # bare fired clay, paler and greyer than the fur beside it
green = np.array([.135, .36, .285])
lump = noise(p, .012, 1) * .6 + noise(p, .005, 2) * .4
glaze = green * (.74 + .42 * lump)[..., None] * (.80 + .20 * np.clip(gs, 0, 2.2))[..., None]
glaze = glaze * (1 + .35 * smooth(.62, .8, noise(p, .009, 3)))[..., None]                # where it ran together it is lighter
cream = np.array([.72, .66, .52]) * (.80 + .3 * lump)[..., None]
drip = .0660 - .010 * noise(np.stack([np.cos(turn), np.sin(turn), turn * 0], -1), .33, 4) - .0085 * smooth(.50, .85, noise(np.stack([np.cos(turn), np.sin(turn), turn * 0], -1), .11, 5))
c = np.where((fwd < drip)[..., None], raw, glaze)
edge = np.abs(fwd - drip)
c = c * (1 - .42 * np.exp(-(edge / .0011) ** 2) * (fwd >= drip))[..., None]              # the glaze ends in a thick dark bead
band = smooth(.0002, .0012, fwd - .1218 - .0022 * noise(np.stack([np.cos(turn), np.sin(turn), turn * 0], -1), .3, 6))      # its mouth was dipped in pale glaze. No line round the belly: with the handle it would make a cross
c = c * (1 - .35 * np.exp(-((fwd - .1222) / .0012) ** 2))[..., None]
c = c * (1 - band[..., None]) + cream * band[..., None]
lip = smooth(.1312, .1326, fwd + .0016 * (noise(p, .006, 7) - .5))                      # and is worn off the lip
c = c * (1 - lip[..., None]) + raw * .95 * lip[..., None]
a = (turn / (2 * math.pi) * N) % N
d = np.abs((a - CHIP + N / 2) % N - N / 2)
chip = (d < 1.0) & (fwd > .1165 + .006 * d + .002 * (noise(p, .004, 9) - .5))
c = np.where(chip[..., None], raw * 1.3, c)

# where the ears and the neck come through, the jug is broken: bare clay with a dark gap, a crack here and there
bvh = None
from mathutils.bvhtree import BVHTree  # noqa: E402
tag = {body.vertex_groups[n].index for n in ('ear_l', 'ear_r')}
ear = [any(k.group in tag and k.weight > .3 for k in v.groups) for v in me.vertices]
through = [q for q in me.polygons if any(ear[v] for v in q.vertices) or all(me.vertices[v].co.y < .070 for v in q.vertices)]
bvh = BVHTree.FromPolygons([v.co for v in me.vertices], [tuple(q.vertices) for q in through])
gap = np.full(kind.shape, 1.)
for y, x in zip(*np.nonzero(kind == 0)):
    hit = bvh.find_nearest(V(at[y, x]), .02)
    if hit[0] is not None:
        gap[y, x] = hit[3]
rough = .0022 + .0034 * noise(p, .005, 11)
hole = smooth(.0009, .0, gap - rough)
c = c * (1 - hole[..., None]) + raw * 1.22 * hole[..., None]
c = c * (.30 + .70 * smooth(.0002, .0018, gap))[..., None]
for t0, y0, y1, bend, s in () if LOAF else ((-.75, .116, .0985, .10, 1.), (1.55, .100, .0790, -.16, 2.), (-2.2, .0720, .0900, .12, 3.)):      # cracks: none of them meets another line
    k = np.clip((fwd - min(y0, y1)) / abs(y1 - y0), 0, 1)
    mid = t0 + bend * k + .10 * (noise(np.stack([fwd, fwd * 0, fwd * 0], -1), .0045, 20 + s) - .5)
    on = np.abs((turn - mid + math.pi) % (2 * math.pi) - math.pi) * far < .00055
    on &= (fwd > min(y0, y1)) & (fwd < max(y0, y1)) & (kind == 0) & (gap > .004)
    c = np.where(on[..., None], c * .25, c)

if LOAF:
    crust_scan = Scan(os.path.join(SCANS, 'food_bread-crust'), 1., 1., crop=(.18, .22, .80, .70))
    crumb_scan = Scan(os.path.join(SCANS, 'food_bread-slices'), 1., 1., crop=(.07, .18, .40, .38))
    b = grey(crust_scan.at(turn / (2 * math.pi) * 2, fwd / .11))
    b = b / b[ok].mean()
    m_ = grey(crumb_scan.at(turn / (2 * math.pi) * 5, (fwd + far) / .05))
    m_ = m_ / m_[ok].mean()
    lump = noise(p, .016, 1) * .6 + noise(p, .006, 2) * .4
    brown = smooth(.35, .72, lump + .25 * smooth(.02, .05, p[..., 2]))                    # darkest on top, where the oven is hottest
    crust = np.array([.66, .37, .15]) * (1 - brown)[..., None] + np.array([.43, .19, .065]) * brown[..., None]
    crust = crust * (.45 + .55 * np.clip(b, .3, 1.7))[..., None]
    flour = smooth(.52, .74, noise(p, .011, 3)) * smooth(-.01, .03, p[..., 2]) * (.55 + .45 * noise(p, .0016, 4))
    crust = crust * (1 - .55 * flour)[..., None] + np.array([.80, .71, .56]) * (.55 * flour)[..., None]
    crumb = np.array([.80, .66, .43]) * (.45 + .55 * np.clip(m_, .3, 1.4))[..., None] * (.80 + .35 * noise(p, .0040, 8))[..., None]
    c = crust
    for off in (-.40, 0., .40):                                                           # where the baker's knife opened it: three curved lines side by side, never one across another
        mid = math.pi / 2 + off + 7. * (fwd - .092) + .5 * off * ((fwd - .092) / .02) ** 2 * .4
        across = np.abs((turn - mid + math.pi) % (2 * math.pi) - math.pi) * far
        ends = np.clip((fwd - .0820) / .010, 0, 1) * np.clip((.1130 - fwd) / .008, 0, 1) * smooth(.0055, .0085, gap)      # they end before the ears
        wide = .0030 * np.sqrt(np.clip(ends, 0, 1)) * (.8 + .4 * noise(p, .006, 12))
        in_ = smooth(1.05, .75, across / (wide + 1e-6)) * (ends > 0)
        edge = np.exp(-((across - wide) / .0007) ** 2) * (ends > .05)
        c = c * (1 - .45 * edge)[..., None]
        c = c * (1 - in_[..., None]) + (crumb * .92 + .04) * in_[..., None]
    hole = smooth(.0012, .0, gap - (.0010 + .0030 * noise(p, .005, 11)))                  # torn open round the ears and the neck
    c = c * (1 - hole[..., None]) + crumb * hole[..., None]
    c = c * (.35 + .65 * smooth(.0002, .0018, gap))[..., None]
    torn = smooth(.1262, .1280, fwd + .0022 * (noise(p, .005, 7) - .5)) * smooth(.0445, .0415, far)
    c = c * (1 - .35 * np.exp(-((torn - .5) / .25) ** 2))[..., None]
    c = c * (1 - torn[..., None]) + crumb * torn[..., None]
    c = np.where((kind == 1)[..., None], crumb, c)
inner = kind == 1
deep = smooth(.1255 if LOAF else .127, .1165, fwd)                                                         # inside: glaze that sinks into the dark
c = np.where(inner[..., None], c * (1 - deep)[..., None] ** 1.4 + np.array([.006, .006, .008]) * deep[..., None], c)
hand = kind == 2
c = np.where(hand[..., None], glaze * 1.05, c)
light = np.clip(.80 + .30 * nor[..., 2], .45, 1.1)                                      # a little shade painted in, as on everything here
c = np.clip(c * np.where(inner, 1., light)[..., None], 0, 1)
c, _ = spread(c, ok, 10)
sheet[:, S:] = c.reshape(S, SS, S, SS, 3).mean((1, 3))
Image.fromarray((sheet * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, 'kitten.png'))

# ------------------------------------------------------------ one mesh, with what the clothes' shader wants to know (r shade, b how much the face lights it)
for o, isjug in ((body, False), (jug, True)):
    m = o.data
    col = m.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER')
    m.color_attributes.active_color = col
    ks = m.attributes.get('kind')
    for q in m.polygons:
        for l, v in zip(q.loop_indices, q.vertices):
            y = m.vertices[v].co.y
            glow = float(smooth(.1100, .1310, y)) * .9 if isjug and ks.data[q.index].value < 2 else 0.
            col.data[l].color = (1., 0., glow, 1.)
one = bpy.data.materials.new('Kitten')
for o in (body, jug):
    o.data.materials.clear()
    o.data.materials.append(one)
    for q in o.data.polygons:
        q.material_index = 0
bpy.ops.object.select_all(action='DESELECT')
jug.select_set(True)
body.select_set(True)
bpy.context.view_layer.objects.active = body
bpy.ops.object.join()
body.name = 'Kitten'
body.data.name = 'Kitten'
for a in ('kind',):
    if body.data.attributes.get(a):
        body.data.attributes.remove(body.data.attributes[a])
bpy.data.actions.remove(bpy.data.actions['rig_test'])

# ------------------------------------------------------------ the jug is wider than the screen was: where it would sink into the floor, the head lies higher
head, scene = rig.pose.bones['head'], bpy.context.scene
rest = rig.data.bones['head'].matrix_local
pts = np.array([rest.inverted() @ V(q) for q in P])
rig.animation_data_create()
for act in bpy.data.actions:
    rig.animation_data.action = act
    if act.slots:
        rig.animation_data.action_slot = act.slots[0]
    head.location = (0, 0, 0)                    # or the lift of the clip before would still be there
    lift, was = {}, {}
    for f in range(int(act.frame_range[0]), int(act.frame_range[1]) + 1):
        scene.frame_set(f)
        w = np.array(head.matrix)
        z = (pts @ w[2, :3] + w[2, 3]).min()
        lift[f] = max(0., .0012 - z)
        was[f] = head.matrix.copy()              # all of them before the first key, or every lift would add to the one before
    if max(lift.values()) <= 0:
        continue
    print(act.name, 'jug lifted up to %.1f mm' % (1000 * max(lift.values())))
    for f, dz in lift.items():
        scene.frame_set(f)
        want = was[f].copy()
        want.translation.z += dz
        head.matrix = want
        head.keyframe_insert('location', frame=f)
rig.animation_data.action = None
head.location = (0, 0, 0)
print('all', len(body.data.polygons), 'triangles')
bpy.ops.object.select_all(action='DESELECT')
body.select_set(True)
rig.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'kitten.glb'), export_format='GLB', use_selection=True, export_apply=False,
                          export_yup=True, export_skins=True, export_animations=True, export_animation_mode='ACTIONS',
                          export_force_sampling=True, export_frame_step=1, export_anim_slide_to_zero=True, export_reset_pose_bones=True,
                          export_optimize_animation_size=True, export_def_bones=False, export_materials='EXPORT', export_image_format='NONE',
                          export_vertex_color='ACTIVE', export_all_vertex_colors=False)
if '--blend' in sys.argv:
    bpy.ops.wm.save_as_mainfile(filepath=sys.argv[sys.argv.index('--blend') + 1])
