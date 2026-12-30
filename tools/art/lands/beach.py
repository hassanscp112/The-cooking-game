"""The warm coast: pale coral sand, coconut palms, a clear shallow lagoon behind a reef, old coral stone with an arch, and a creek full of mangroves.
Real place it was looked at from: Zanzibar (beaches of Nungwi, mangroves of Jozani and Chwaka bay). The sea lies towards -x, sea level is y = 0."""
import os
import sys
import time

import numpy as np
from scipy import ndimage

import beach_plants as grow
import beach_things as things
import beach_tiles
import clouds
import sea
from landbuild import Land, clump, sprite
from landkit import CELL_FAR, CELL_NEAR, FAR, N, NEAR, at, curve, finer, join_tables, line_far, noise, rim, stamp, step, strew, table, thin_more, unit
from plants import fewer_cards, leafy_tree

CC0 = '/mnt/project-files/cc0/'
T0 = time.time()
say = lambda *a: print('%5.1f s' % (time.time() - T0), *a, flush=True)
land = Land('beach')
if not os.path.exists(land.file('tiles.png')) or os.path.getmtime(land.file('tiles.png')) < os.path.getmtime(beach_tiles.__file__):
    beach_tiles.build(land.file('tiles.png'))

# ------------------------------------------------------------ the shoreline, the land on its right hand (+x)
SHORE = curve([(-460, -2150), (-420, -1800), (-620, -1500), (-330, -1180), (-130, -820), (-60, -560), (-116, -420), (-70, -320), (-40, -252), (-6, -214), (6, -176), (-6, -140), (-20, -108), (-20, -64), (-20, -22), (-30, 28), (-44, 70),
               (-66, 104), (-88, 122), (-84, 136), (-50, 137), (-14, 131), (26, 130), (62, 142), (80, 168), (66, 200), (24, 222), (-24, 231), (-66, 233), (-100, 242), (-112, 268), (-122, 330), (-170, 460), (-130, 640), (-230, 920), (-450, 1180), (-400, 1500), (-620, 2150)], 3.)
CREEK = curve([(-150, 188), (-108, 184), (-70, 176), (-34, 184), (0, 172), (34, 180), (60, 168), (92, 160), (130, 172)], 1.)
WAY = curve([(262, 58), (214, 46), (166, 58), (120, 40), (78, 34), (44, 26), (18, 30), (4, 52), (-14, 84), (-34, 108), (-38, 128), (-26, 146), (-6, 156), (6, 178), (-2, 200), (-28, 210), (-58, 206)], 1.)
BOARDS = (WAY[:, 1] > 126) & (WAY[:, 0] < 40)                  # from here on it goes over the mud on planks
RAG = things.Rag([(12, -182), (-18, -172), (-48, -160), (-82, -156), (-112, -164)], lambda s: 12.5 + 3.5 * np.sin(s * 7) - 7 * step(.80, 1.0, s), 11, 3.9, arch=((-50, -160), (.10, 1.), 5.2, 3.1))
ISLES = [things.Rag([(-128, -58), (-118, -50)], 7.2, 31, 3.3), things.Rag([(-158, 28), (-150, 34)], 4.6, 41, 2.6), things.Rag([(-104, -108), (-97, -104)], 5.0, 51, 2.9), things.Rag([(-190, -122), (-181, -118)], 5.6, 61, 3.0)]
BANK = np.array([-152., 96.])


_z = np.linspace(-2300, 2300, 1151)
_o = np.argsort(SHORE[:, 1])
_xs = ndimage.minimum_filter1d(np.interp(_z, SHORE[_o, 1], SHORE[_o, 0]), 60)
_xr = ndimage.gaussian_filter1d(np.minimum(-226., _xs - 165.), 22, mode='nearest')


def reef_x(z):
    """where the reef lies"""
    return np.interp(z, _z, _xr) + 12 * np.sin(z / 74.) + 6 * np.sin(z / 31. + 2)


def shape(p):
    """the land's height at places (.., 2), and how far from the shoreline they lie (land positive)"""
    x, z = p[..., 0], p[..., 1]
    d, s_, side = line_far(p, SHORE)
    e = -side * d
    # the sand: a face that the waves climb, a low crest, a shallow dip, then the grove
    n1 = noise(p, 60, 3, 3)
    face = 9.5 + 3 * n1
    up = 1.25 * step(0, face, e) ** .92 + .34 * step(face * .7, face * 1.5, e) - .22 * step(face * 1.4, face * 2.6, e)
    up = up + 1.0 * step(24, 62, e) * (1 + .5 * noise(p, 38, 4, 2)) + 3.2 * step(60, 170, e) + 9 * step(120, 330, e) * (1 + .5 * noise(p, 150, 5, 3))
    hills = np.maximum(e - 260, 0)
    up = up + (hills * .055 + 60 * step(300, 1500, e)) * (.75 + .9 * noise(p, 520, 6, 4)) + 14 * noise(p, 170, 7, 4) * step(280, 700, e)
    # under the water: a shelf of sand with bars, coral ground, the reef, then the deep
    D = np.maximum(-e, 0)
    down = -.105 * np.minimum(D, 5) - .42 * step(5, 34, D) - .45 * step(30, 120, D) + .42 * noise(p, 42, 8, 3) * step(16, 50, D) + .10 * noise(p * [1, .45], 11, 9, 2) * step(8, 24, D)
    r = x - reef_x(z)                                          # beyond the reef: negative
    gap = np.exp(-((z - 58) / 15) ** 2)
    wall = np.exp(-(r / 11) ** 2)
    down = down * (1 - .85 * wall * (1 - gap)) + .08 * wall * noise(p, 6, 13, 3, kind='lump') - .75 * gap * step(60, 10, r) * step(40, 90, D)
    deep = np.maximum(-r - 6, 0)
    down = down - 3.2 * step(4, 40, deep) - 16 * step(30, 220, deep) - 26 * step(160, 900, deep) * (1 + .4 * noise(p, 300, 14, 2))
    h = np.where(e > 0, up, down)
    # a bank of bare sand out in the lagoon
    b = np.linalg.norm((p - BANK) * [1., .62], axis=-1) + 3 * noise(p, 16, 15, 2)
    h = np.maximum(h, np.where(e < 0, -1.2 + 1.98 * step(40, 4, b) ** .8, -99))
    # the creek between the mangroves: flats that fall dry, a channel, muddy banks
    dc, sc, _ = line_far(p, CREEK)
    basin = step(-128, -92, x + 6 * noise(p, 30, 16, 2)) * step(122, 134, z) * step(246, 236, z) * (e < 3)
    flats = -.20 + .22 * noise(p, 13, 17, 3) + .10 * noise(p, 4, 18, 2, kind='lump')
    w = 5.5 - 2.8 * step(60, 200, sc)
    flats = flats - (1.05 + .2 * noise(p, 9, 19, 2)) * step(w + 4.5, w - 2, dc)
    h = h * (1 - basin) + np.where(e < 3, flats, h) * basin
    inland = step(78, 86, x) * (np.abs(z - 165) < 40) * (x < 300)
    h = h - (np.maximum(h, 0) + .75) * step(w + 5, w - 1.5, dc) * inland * step(150, 118, x)
    return h, e, basin, r


p = table(FAR)
x, z = p[..., 0], p[..., 1]
far, e_far, basin_f, reef_f = shape(p)
q = table(NEAR)
near, e, basin, reef = shape(q)
d, s, side = line_far(q, WAY)
dc, sc, _ = line_far(q, CREEK)
near += np.where(e > 6, .20 * noise(q, 9, 41, 3) * step(8, 20, e) + .07 * noise(q, 2.4, 43, 2) * step(12, 24, e), 0)
road = np.clip(at(ndimage.gaussian_filter(near, 12), q, NEAR), .55, None)
on_sand = ~(BOARDS[np.clip(np.round(s).astype(int), 0, len(WAY) - 1)])
k = step(5.5, 1.6, d) * on_sand
near = near + (road - near) * k * .85
near -= (.085 * np.exp(-((d - .78) / .24) ** 2) - .03 * np.exp(-((d - 1.35) / .3) ** 2)) * on_sand * step(1.0, 1.4, near)
CAMP = np.array([6., 8.])                                     # flat ground for the cart, under the palms
dk = np.linalg.norm((q - CAMP) * [1, .8], axis=-1)
near = near + (1.62 - near) * step(17, 8, dk) * .9
rag = RAG.plan(q)                                              # the stone's foot: sand banked up against it, and the land behind it as high as its top
climb = step(-10, 16, q[..., 0] + 5 * noise(q, 14, 44, 2)) * step(9, -7, rag)
near = near * (1 - climb) + np.maximum(near, 3.5 + .3 * noise(q, 8, 45, 2)) * climb
under = np.linalg.norm((q - np.array(RAG.arch[0])) * [1 / 7.5, 1 / 17.], axis=-1)
near = np.maximum(near, np.where(rag < 14, .34 * step(1.3, .3, under) + .10 * noise(q, 3, 46, 2) - 1.4 * step(.6, 1.3, under), -9))      # a dry floor under the arch
for i in ISLES:                                                # and shoals round the islets
    near = np.maximum(near, -1.5 + 1.1 * step(9, -1, i.plan(q)))
kr = rim(NEAR, 30.)
near = near * kr + finer(far) * (1 - kr)
far, near = join_tables(far, near)
land.floor_at = lambda xz: np.where(np.abs(xz).max(1) < NEAR / 2 - 1, at(near, xz, NEAR), at(far, xz, FAR))
say('land', near.min(), near.max())

# ------------------------------------------------------------ old coral turned to stone
hidden = np.zeros((N, N), bool)
stand = near.copy()
rag_top = RAG.top(q)
for name, one, (off0, off1, off2), until in [('rag', RAG, (.06, .16, .42), [26, 120, 9000])] + [('isle%d' % i, o, (.05, .14, .36), [20, 90, 9000]) for i, o in enumerate(ISLES)]:
    lods = one.made(.42 if name == 'rag' else .34, (off0, off1, off2))
    mid = np.array([*one.line.mean(0), 0])[[0, 2, 1]] + [0, 1.5, 0]
    land.lone(name, mid, [[(v, n, t, 'rag', c)] for v, n, t, c in lods], until)
    pl = one.plan(q)
    top = one.top(q)
    if name == 'rag':
        hole = np.linalg.norm((q - np.array(RAG.arch[0])) * [1 / 6.0, 1 / 30.], axis=-1) < 1
        stand = np.where((pl < -.4) & ~hole & (top > near), top, stand)
        hidden |= (pl < -3.5) & ~hole & (top > near + .8)
    else:
        stand = np.where(pl < -.4, top, stand)
        hidden |= pl < -3.2
    say(name, [len(l[2]) for l in lods])

# ------------------------------------------------------------ what lies where
slope = lambda h, c: np.hypot(*np.gradient(h, c))
grove = step(16, 60, e + 13 * noise(q, 17, 51, 3))             # where leaves have fallen on the sand for long
forest = step(66, 130, e + 26 * noise(q, 34, 52, 3))
track = step(1.75, .9, d) * on_sand
soil = np.clip(.80 * grove * step(.18, .50, noise(q, 7, 53, 3)) + forest, 0, 1) * (1 - .55 * track * (1 - forest)) * (dk > 0)
low = np.clip(step(.12, .50, noise(q, 11, 54, 3) + .30 * noise(q, 4, 55, 2)) * step(14, 30, e) * step(150, 90, e) * .0 + .55 * forest * step(-.2, .4, noise(q, 9, 56, 3)), 0, 1) * step(1.4, 2.6, d) * (1 - .75 * step(13, 8, dk))
beds = step(.02, .30, noise(q * [1, .7], 46, 57, 3) + .22 * noise(q, 9, 58, 2)) * step(16, 34, -e) * step(-.35, -.6, near) * step(-6, 14, reef) * (1 - basin)
beds = np.maximum(beds, step(16, 4, np.abs(reef)) * step(.35, -.1, noise(q, 7, 59, 3)) * (e < 0) * .9)
mud = np.clip(basin * step(6, -1, e) + step(12, 4, dc) * (q[..., 0] > 70) + .75 * basin * step(9, 2, e), 0, 1)
lies_near = np.dstack([soil * (1 - mud), low * (1 - mud), beds * (1 - mud), mud])
ef = e_far
woods = step(70, 150, ef + 40 * noise(p, 90, 61, 3)) * step(1.2, .9, slope(far, CELL_FAR))
lies_far = np.dstack([np.clip(.3 * step(16, 70, ef) + step(50, 130, ef + 30 * noise(p, 60, 62, 3)), 0, 1), woods * step(420, 760, np.hypot(x, z)), np.maximum(step(.05, .3, noise(p * [1, .7], 60, 63, 3)) * step(20, 60, -ef) * step(-20, 30, reef_f), step(16, 4, np.abs(reef_f)) * step(.35, -.1, noise(p, 7, 59, 3)) * (ef < 0) * .9), np.maximum(basin_f, 0) * (ef < 3)])
for i in (0, 2, 3):                                            # at the rim of the fine land the same lies as beyond it
    lies_near[..., i] = lies_near[..., i] * kr + at(lies_far[..., i], q, FAR) * (1 - kr)
say('what lies where')

# ------------------------------------------------------------ what grows
sheet = grow.sheet(CC0 + 'scans', CC0 + 'scans-rainforest')
pic = sheet.done() if hasattr(sheet, 'done') else sheet.a
land.picture('plants.png', pic, True)
pics, sizes = [], []


def kind(name, one, paint, leaf, straight=0., far_turn=.5):
    """a plant in two finenesses and as a picture. one: (wood, leaves, wood plain, leaves plain)"""
    (v, n, uv, t), l0, (v1, n1, uv1, t1), l1 = one
    col = lambda v: np.tile([.80, 0, 0, 1.], (len(v), 1))
    land.shape(name + '_0', v, n, t, paint, col(v), uv, kind=True)
    land.shape(name + '_1', v1, n1, t1, paint, col(v1), uv1, kind=True)
    for i, (lv, ln, lu, lc, lt) in enumerate((l0, l1)):
        land.shape('%s_l%d' % (name, i), lv, ln, lt, leaf, lc, lu, kind=True)
    lv, ln, lu, lc, lt = l0
    v, lv = v.copy(), lv.copy()
    if straight:                                               # its picture stands upright: the lean comes back in lands/beach/faraway.gdshader
        for a in (v, lv):
            a[:, 0] -= straight * np.clip(a[:, 1], 0, None)
    v, lv = v[:], lv[:]
    ground_ = v[:, 1] > -.3
    big = max(lv[:, 1].max(), np.abs(np.concatenate([lv, v])[:, [0, 2]]).max() * 2)
    pics.append(sprite([(v / big, n, t, np.full(len(v), .16)), (lv / big, ln, lt, lc[:, 0] * .85 + .15, lu)], far_turn, 128, pic))
    sizes.append(big)
    return big


PALMS = [('palm0', 14.0, 1.6, .4), ('palm1', 11.0, 5.0, .7), ('palm2', 8.2, 7.6, 1.0), ('palm3', 4.4, .5, .3)]
for i, (name, tall, lean, rise) in enumerate(PALMS):
    kind(name, grow.coconut(sheet, 71 + i, tall, lean, rise, 31 if tall > 5 else 19, 4.7 if tall > 5 else 3.6), 'palm', 'fronds', lean / tall)
MANG = [('mangrove0', dict(seed=81, tall=7.8, wide=7.2, stand=2.0, reach=2.5, roots=15)), ('mangrove1', dict(seed=82, tall=6.2, wide=6.0, stand=1.6, reach=2.1, roots=13)), ('mangrove2', dict(seed=83, tall=3.6, wide=3.4, stand=1.05, reach=1.25, roots=9, cards=72))]
for name, a in MANG:
    kind(name, grow.mangrove(sheet, **a), 'roots', 'mangroves')
kind('almond0', grow.almond(sheet, 91, 7.2, 9.0, -2.0), 'bark', 'leaves')
kind('screw0', grow.screwpine(sheet, 95), 'bark', 'leaves')
wood_boxes = [sheet.box('wood%d' % i) for i in range(3)]
for i, (seed, tall, wide, trunk) in enumerate(((301, 17., 14., .40), (302, 12., 11., .28))):
    one = leafy_tree(seed, tall, wide, wood_boxes, trunk, 16, 13, 2.6, .38)
    import thin
    t1, v1, n1, u1 = thin.used(thin.thinner(one['v'], one['uv'], one['c'], one['t'], .12, crumbs=True), one['v'], one['n'], one['uv'])
    t0, v0, n0, u0 = thin.used(thin.thinner(one['v'], one['uv'], one['c'], one['t'], .055, crumbs=True), one['v'], one['n'], one['uv'])
    kind('wood%d' % i, ((v0, n0, u0, t0), one['leaves'], (v1, n1, u1, t1), fewer_cards(one['leaves'], .36, 1.62)), 'bark', 'woods')
names = [n for n, *_ in PALMS] + [n for n, _ in MANG] + ['almond0', 'screw0', 'wood0', 'wood1']
num = {n: i for i, n in enumerate(names)}
pics += [clump([pics[num['wood0']], pics[num['wood1']], pics[num['almond0']]], 1, 9, .56)]
while len(pics) < 16:
    pics.append(pics[-1])
land.picture('trees.png', np.concatenate([np.concatenate(pics[i:i + 8], 1) for i in (0, 8)], 0), True)
sizes = np.array(sizes + [34.])
say('plants', {n: (land.tris[n + '_0'] + land.tris[n + '_l0'], land.tris[n + '_1'] + land.tris[n + '_l1']) for n in names})

g = np.random.default_rng(7)
clear = step(3.0, 4.6, d)                                      # nothing stands on the way
_, _, sd = line_far(q, SHORE)
gz, gx = np.gradient(ndimage.gaussian_filter(e, 8), CELL_NEAR)
to_sea = lambda xz: np.stack([-at(gx, xz, NEAR), -at(gz, xz, NEAR)], 1)
ok = (np.abs(q).max(-1) < NEAR / 2 - 6)
free = clear * step(1.0, 1.2, near) * ok * (dk > 9) * (rag > 4) * (dc > 9)


def spread(gap, much, seed, tries=1.4):
    return strew(NEAR, gap, np.clip(much, 0, 1), seed, tries)


put = {}                                                       # name: [places, yaw, size]


def plant(name, xz, yaw=None, size=None):
    n = len(xz)
    a = put.setdefault(name, [[], [], []])
    a[0].append(np.asarray(xz, float).reshape(-1, 2))
    a[1].append(g.random(n) * 6.283 if yaw is None else np.broadcast_to(yaw, n))
    a[2].append(g.uniform(.86, 1.14, n) if size is None else np.broadcast_to(size, n))


seaward = lambda xz, much=.4: (lambda o: np.arctan2(-o[:, 1], o[:, 0]) + g.normal(0, much, len(o)))(to_sea(xz))
hero = np.array([(-9, -8, 2), (-13, 17, 2), (-3, 24, 1), (13, -9, 1), (19, 4, 0), (17, 17, 0), (-8, -30, 1), (-10, -52, 2), (0, -44, 0), (-27, 50, 1), (-34, 78, 2), (-22, 68, 0), (9, 40, 1), (30, 12, 0), (32, 40, 0), (-52, 112, 2), (-64, 121, 1), (4, -78, 1), (-6, -92, 2), (26, -20, 0), (-2, -12, 3), (23, 26, 3)])
for i in range(4):
    m = hero[hero[:, 2] == i][:, :2]
    plant('palm%d' % i, m, seaward(m, .22), g.uniform(.94, 1.08, len(m)))
hd = np.min(np.linalg.norm(q[:, :, None] - hero[None, None, :, :2], axis=-1), -1)
free2 = free * (hd > 5.5)
row = spread(9.5, .55 * free2 * step(11, 15, e) * step(30, 24, e), 21)
o = g.random(len(row))
for i, (lo, hi) in enumerate(((0, .18), (.18, .60), (.60, 1.))):
    m = row[(o >= lo) & (o < hi)]
    plant('palm%d' % i, m, seaward(m))
inner = spread(8.2, free2 * step(26, 32, e) * step(165, 80, e) * (.62 + .5 * noise(q, 30, 64, 2)), 22)
o = g.random(len(inner))
for i, (lo, hi) in enumerate(((0, .56), (.56, .80), (.80, .80), (.80, 1.))):
    m = inner[(o >= lo) & (o < hi)]
    plant('palm%d' % i, m, seaward(m, 1.3))
taken = np.concatenate([hero[:, :2], row, inner])
near_taken = np.full((N, N), 99.)
ij = np.clip(((taken / NEAR + .5) * (N - 1)).round().astype(int), 0, N - 1)
mask = np.ones((N, N), bool)
mask[ij[:, 1], ij[:, 0]] = False
near_taken = ndimage.distance_transform_edt(mask) * CELL_NEAR
trees = spread(7.5 - 1.8 * step(100, 200, e), free * step(62, 125, e + 16 * noise(q, 26, 65, 2)) * step(3.2, 5, near_taken), 23, 2.)
o = g.random(len(trees))
plant('wood0', trees[o < .5])
plant('wood1', trees[o >= .5])
alm = spread(19., .60 * free * step(18, 24, e) * step(80, 50, e) * step(4, 6, near_taken), 24)
plant('almond0', alm, None, g.uniform(.72, 1.1, len(alm)))
plant('almond0', [(-8, 6)], 3.6, .92)
scr = spread(15., .55 * step(13, 17, e) * step(38, 26, e) * free * step(3, 4.5, near_taken), 25)
plant('screw0', scr)
# mangroves: the big ones back in the creek, small ones out in front, none in the channel or on the planks
db = np.where(BOARDS[np.clip(np.round(s).astype(int), 0, len(WAY) - 1)], d, 99.)
wet = np.clip(basin, 0, 1) * step(6.0, 7.6, dc) * step(3.0, 4.2, db) * (e < 4) * ok * (np.linalg.norm(q - WAY[-1] - [-3, 0], axis=-1) > 12)
back = step(-104, -70, q[..., 0])
man = spread(4.7 + 1.2 * noise(q, 25, 66, 2), wet * back, 26, 2.2)
o = g.random(len(man))
tall_ = at(step(10, 22, dc), man, NEAR)
plant('mangrove0', man[o < .40])
plant('mangrove1', man[(o >= .40) & (o < .82)])
plant('mangrove2', man[o >= .82])
out_ = spread(6.0, step(-150, -104, q[..., 0]) * step(140, 152, q[..., 1]) * step(232, 220, q[..., 1]) * step(-78, -100, q[..., 0]) * .42 * step(6.5, 8.5, dc) * (near > -.75) * (e < 0), 27)
plant('mangrove2', out_, None, g.uniform(.75, 1.3, len(out_)))
plant('mangrove1', [(-122, 158), (-128, 206), (-112, 221), (-106, 150), (-140, 172)])

floor_of = lambda xz: at(stand, xz, NEAR)
on_rock = np.zeros((N, N))
for i in [RAG, *ISLES]:
    on_rock = np.maximum(on_rock, step(-1.3, -2.6, i.plan(q)))
on_rock *= (stand > near + .5) | (rag < 0)
rb = spread(3.0, .85 * on_rock * step(-.15, .25, noise(q, 9, 91, 2)), 43)
plant('palm3', [(-124, -55), (-152, 31), (-101, -106)], None, [.9, .7, .8])
plant('palm2', [(-186, -120)], 2.6, .62)
top_near = np.maximum(near, stand)
palms = []                                                     # foot x, z, y, head x, z, y, how long its leaves are
for i, name in enumerate(names):
    if name not in put:
        continue
    xz, yaw, size = (np.concatenate(a) for a in put[name])
    y = floor_of(xz) if not name.startswith('mangrove') else np.maximum(at(near, xz, NEAR), -.45) * .5 - .02
    feet = np.column_stack([xz[:, 0], y - .05, xz[:, 1]])
    near_, far_, cell = (10, 44, 12) if name.startswith('mang') else (14, 62, 14) if name.startswith('wood') else (22, 80, 20)      # the mangroves' roots and the wood are dear
    land.crowd(name, feet, [[name + '_0', name + '_l0'], [name + '_1', name + '_l1']], [near_, far_], size, yaw, seed=i, cell=cell)
    land.crowd(name + '_far', feet, [[], ['sprite']], [far_, 9000], size * sizes[i], yaw, sprite=(i % 8, i // 8), paint='far_trees', cell=cell)
    tall = sizes[i] * size
    if name.startswith('palm'):                                # its shade is drawn frond by frond further down
        lean = PALMS[i][2] * size
        palms.append(np.column_stack([xz, y, xz + np.stack([np.cos(yaw), -np.sin(yaw)], 1) * lean[:, None], y + PALMS[i][1] * size, (4.7 if PALMS[i][1] > 5 else 3.6) * size]))
    else:
        stamp(top_near, near, NEAR, xz, tall * .93, tall * (.80 if 'wood' in name or 'mang' in name else .72))
say({n: sum(map(len, v[0])) for n, v in put.items()})

# far away: palms along every shore, the wood behind them
fm = np.maximum(np.abs(x), np.abs(z)) > NEAR / 2
gapf = 7.5 + np.clip((np.hypot(x, z) - 260) / 45, 0, 18)
fp = strew(FAR, gapf, np.where(fm & (far > .9) & (np.hypot(x, z) < 1250), np.clip(woods + .8 * step(14, 24, ef) * step(110, 80, ef), 0, 1) * step(1250, 900, np.hypot(x, z)), 0), 13, 1.6)
far_e = at(ef, fp, FAR)
fk = np.where(far_e < 95, g.choice([0, 0, 1, 2], len(fp)), np.where(g.random(len(fp)) < .22, 0, np.where(g.random(len(fp)) < step(330, 560, np.hypot(fp[:, 0], fp[:, 1])), 11, g.choice([num['wood0'], num['wood1']], len(fp)))))
fs = g.uniform(.85, 1.2, len(fp))
fy = np.arctan2(-at(-np.gradient(ndimage.gaussian_filter(ef, 3), CELL_FAR)[0], fp, FAR), at(-np.gradient(ndimage.gaussian_filter(ef, 3), CELL_FAR)[1], fp, FAR)) + g.normal(0, .5, len(fp))
ff = np.column_stack([fp[:, 0], at(far, fp, FAR) - .4, fp[:, 1]])
land.crowd('far_trees', ff, [['sprite']], [9000], fs * sizes[fk], fy, sprite=np.stack([fk % 8, fk // 8], 1), paint='far_trees', cell=256)
say(len(fp), 'trees far away')

# ------------------------------------------------------------ small green
up = lambda xz: np.column_stack([xz[:, 0], floor_of(xz), xz[:, 1]])


def flat(name, one, paint):
    v, n, uv, c, t = one
    land.shape(name, v, n, t, paint, c, uv, kind=True)


for i in range(2):
    a, b = grow.bush(sheet, 401 + i, (2.6, 1.9)[i], (1.35, 1.0)[i])
    flat('bush%d_0' % i, a, 'leaves')
    flat('bush%d_1' % i, b, 'leaves')
flat('creeper0', grow.flat_patch(sheet, 'creeper', 3.4, 5, .035, .07), 'creep')
flat('creeper1', grow.flat_patch(sheet, 'creeper2', 3.0, 6, .035, .06), 'creep')
flat('wrack0', grow.flat_patch(sheet, 'wrack', 1.0, 7, .025, .03), 'creep')
flat('grass0', grow.prism(sheet, ['grass', 'grass2', 'grass'], .56, .44, .72, spread=.12, out=.20), 'grass')
flat('grass1', grow.prism(sheet, ['grass2', 'grass', 'grass2'], .60, .56, .72, spread=.12, out=.22), 'grass')
flat('broad0', grow.prism(sheet, ['bigleaf'], 1.8, 1.5, spread=.10, out=.22), 'grass')
flat('sprout0', grow.prism(sheet, ['sprout'], .8, .95, spread=.03, out=.15), 'grass')
flat('weed0', grow.prism(sheet, ['seagrass'], .85, .50, spread=.24, out=.05), 'under')
ashore = np.array([(-7.5, 36.), (-13., 44.)])                   # two boats lie here: nothing grows through them
keel = np.minimum(*(np.linalg.norm(q - a, axis=-1) for a in ashore)) > 4.6
open_ = step(1.8, 2.8, d) * ok * (dk > 6.5) * (rag > 1) * (near > .95) * keel
bs = np.concatenate([rb, spread(5.2, open_ * step(13, 17, e) * step(44, 30, e) * step(.02, .28, noise(q, 22, 67, 2)) * step(1.6, 2.2, near_taken) * clear, 31)])
o = g.random(len(bs)) < .5
for i in range(2):
    m = bs[o == bool(i)]
    land.crowd('bush%d' % i, up(m) - [0, .10, 0], [['bush%d_0' % i], ['bush%d_1' % i]], [30, 210], g.uniform(.6, 1.25, len(m)), seed=61 + i, cell=32)
stamp(top_near, near, NEAR, bs, np.full(len(bs), 1.0), np.full(len(bs), 2.0))
cs = spread(2.3, open_ * step(9.5, 13, e) * step(40, 26, e) * step(.0, .22, noise(q, 19, 68, 2) + .12 * noise(q, 5, 69, 2)), 32)
o = g.random(len(cs)) < .5
nrm = lambda xz: np.stack([-at(np.gradient(near, CELL_NEAR)[1], xz, NEAR), -at(np.gradient(near, CELL_NEAR)[0], xz, NEAR)], 1)
for i in range(2):
    m = cs[o == bool(i)]
    land.crowd('creeper%d' % i, up(m), [['creeper%d' % i]], [80], g.uniform(.7, 1.25, len(m)), lean=np.clip(nrm(m), -.3, .3), seed=63 + i, cell=16)
gs = spread(.52, open_ * np.clip(step(13, 20, e) * step(74, 40, e) * step(.05, .45, noise(q, 9, 70, 3)) + .10 * step(40, 60, e) * step(140, 90, e), 0, 1) * step(70, 30, np.minimum(d, dk)), 33, .9)
o = g.random(len(gs)) < .5
for i in range(2):
    m = gs[o == bool(i)]
    land.crowd('grass%d' % i, up(m), [['grass%d' % i]], [44], g.uniform(.6, 1.25, len(m)), seed=65 + i, cell=12)
br = spread(1.7, open_ * step(.3, .6, soil) * step(58, 84, e + 10 * noise(q, 15, 71, 2)) * step(46, 22, d) * .85, 34)
land.crowd('broad0', up(br), [['broad0']], [62], g.uniform(.6, 1.3, len(br)), seed=67, cell=16)
stamp(top_near, near, NEAR, br, np.full(len(br), .8), np.full(len(br), 1.3))
flat('fallen', grow.lying(sheet, 'frond_dead', 1.5, 3.9), 'creep')
fl = spread(5.0, .75 * open_ * step(14, 20, e) * step(130, 90, e) * step(7, 3, near_taken), 37)
land.crowd('fallen', up(fl), [['fallen']], [70], g.uniform(.6, 1.05, len(fl)), lean=np.clip(nrm(fl), -.3, .3), seed=70, cell=16)
line_ = spread(1.05, step(1.0, .55, np.abs(near - 1.02 - .10 * noise(q, 24, 72, 2)) / .11) * (e > 0) * (e < 16) * ok * keel * (basin < .1) * step(-.35, .10, noise(q, 11, 73, 2)) * (rag > 1.5) * .8, 35)
land.crowd('wrack0', up(line_), [['wrack0']], [60], g.uniform(.7, 1.7, len(line_)), seaward(line_, .30) + np.pi / 2, lean=np.clip(nrm(line_), -.3, .3), seed=68, cell=16)
wg = spread(1.15, beds * step(-.45, -.62, near) * step(120, 60, np.hypot(q[..., 0] + 60, q[..., 1] - 10)) * .8, 36, 1.)
land.crowd('weed0', up(wg), [['weed0']], [28], g.uniform(.7, 1.3, len(wg)), seed=69, cell=16)
say(len(gs), 'tufts', len(cs), 'creepers', len(wg), 'sea grass', len(line_), 'weed')

# ------------------------------------------------------------ corals
cor = []
for i, (seed, what) in enumerate(((501, 'brain'), (502, 'table'), (503, 'lump'), (504, 'lump'))):
    for j, (v, n, t, c) in enumerate(things.coral_head(seed, what)):
        land.shape('coral%d_%d' % (i, j), v, n, t, 'coral%d' % i, c, kind=True)
flat('stag0', grow.prism(sheet, ['coral'], 1.3, .78, spread=.20, out=.10), 'under')
flat('stag1', grow.prism(sheet, ['coral2'], 1.2, .70, spread=.20, out=.10), 'under')
patch = np.clip(step(.06, .32, noise(q, 30, 74, 2)) * step(24, 40, -e) + 1.2 * step(12, 4, np.min([i.plan(q) for i in ISLES] + [rag + 1], 0)) * (e < -4), 0, 1) * (1 - basin) * step(-.62, -.80, near)
reefs = spread(2.5, .72 * patch * step(-8, 6, reef), 41)
ck = g.choice(6, len(reefs), p=[.17, .11, .20, .16, .20, .16])
room = -at(near, reefs, NEAR) - .22                            # none of them comes out of the water
for i in range(6):
    m = ck == i
    s_ = np.minimum(g.uniform(.45, 1.25, m.sum()), room[m] / (.95, .60, .92, .92, .78, .70)[i])
    f = up(reefs[m]) - [0, .05, 0]
    if i < 4:
        land.crowd('coral%d' % i, f, [['coral%d_0' % i], ['coral%d_1' % i]], [7, 44], s_, seed=71 + i, cell=32)
    else:
        land.crowd('stag%d' % (i - 4), f, [['stag%d' % (i - 4)]], [40], s_, seed=71 + i, cell=32)
crest = spread(3.6, step(13, 3, np.abs(reef + 2)) * step(20, 30, np.abs(q[..., 1] - 58)) * ok * .75, 42)      # the reef itself: lumps that just look out between two waves
land.crowd('coral2_reef', np.column_stack([crest[:, 0], np.full(len(crest), -.62), crest[:, 1]]), [['coral2_1']], [170], g.uniform(.8, 1.5, len(crest)), seed=79, cell=40, squash=.7)
say(len(reefs), 'corals')

# ------------------------------------------------------------ what people have left here, what the sea has brought
v, n, t, c, uv = things.boat(5)
land.shape('boat_0', v, n, t, 'boat', c, uv, kind=True)
v2, n2, t2, c2, uv2 = things.boat(6, 5.2, 1.25, .60, .44)
land.shape('boat_1', v2, n2, t2, 'boat', c2, uv2, kind=True)
for i, a in enumerate(((5, 6.4, 1.55, .72, .52, 2, 9), (6, 5.2, 1.25, .60, .44, 2, 9))):
    v, n, t, c, uv = things.boat(*a)
    land.shape('boat_%d_far' % i, v, n, t, 'boat', c, uv, kind=True)
for i, (xz, yaw, tilt) in enumerate(((ashore[0], 2.85, (.03, .10)), (ashore[1], 2.55, (-.02, -.12)))):
    land.crowd('boat_ashore%d' % i, up(xz[None]) + [0, (.70, .59)[i], 0], [['boat_%d' % i], ['boat_%d_far' % i]], [40, 320], 1., yaw, lean=np.array([tilt]), luck=np.array([[.2 + i * .4, .5]]), seed=1, cell=32)
for (bx, bz), a, l_ in zip(ashore, (2.85, 2.55), (3.0, 2.4)):    # their shade
    for k in np.linspace(-.9, .9, 25):
        stamp(top_near, near, NEAR, np.array([[bx + np.cos(a) * k * l_, bz - np.sin(a) * k * l_]]), [1.0 + .3 * k * k], [.8 * (1 - .5 * k * k)])
AFLOAT = np.array([(-41., 6., 1.9), (-49., 24., 2.3), (-60., 158., .4)])
land.told['boats'] = AFLOAT.tolist()
for (bx, bz, a), l_ in zip(AFLOAT, (3.2, 2.6, 2.6)):           # their shade on the bottom
    for k in np.linspace(-.86, .86, 27):
        stamp(top_near, np.zeros_like(near), NEAR, np.array([[bx + np.cos(a) * k * l_, bz - np.sin(a) * k * l_]]), [.42], [1.35 * (1 - .5 * k * k)])
v, n, t, c, uv = things.boards(3)
land.shape('boards0', v, n, t, 'plank', c, uv, kind=True)
v, n, t, c, uv = things.boards(4)
land.shape('boards1', v, n, t, 'plank', c, uv, kind=True)
b = np.nonzero(BOARDS)[0]
line_b = WAY[b[0]:]
deck = .92
bi = np.arange(1, len(line_b) - 1, 2.92)
bp = np.stack([np.interp(bi, np.arange(len(line_b)), line_b[:, i]) for i in (0, 1)], 1)
bt = unit(np.stack([np.interp(bi, np.arange(len(line_b)), np.gradient(line_b, axis=0)[:, i]) for i in (0, 1)], 1))
by = np.arctan2(-bt[:, 1], bt[:, 0])
o = np.arange(len(bp)) % 2
end = np.concatenate([bp[-1:] + bt[-1:] * 2.6 + np.array([[-bt[-1, 1], bt[-1, 0]]]) * j for j in (-1.45, 0, 1.45)])      # a wider place at its end, to sit and look
ends = np.concatenate([end, end + bt[-1:] * 2.92])
ey = np.full(len(ends), by[-1])
hb = np.full(len(bp), deck)
hb[:3] = np.maximum(at(near, bp[:3], NEAR) + .10, np.array([.80, .88, .92]))
for i in range(2):
    m = o == i
    xz, yy, hh = np.concatenate([bp[m], ends[i::2]]), np.concatenate([by[m], ey[i::2]]), np.concatenate([hb[m], np.full(len(ends[i::2]), deck)])
    land.crowd('boards%d' % i, np.column_stack([xz[:, 0], hh, xz[:, 1]]), [['boards%d' % i]], [170], 1., yy, seed=3 + i, cell=32)
all_b = np.concatenate([bp, ends])
for (bx, bz), a in zip(all_b, np.concatenate([by, ey])):       # one walks on them, and they throw a shade
    r = q - [bx, bz]
    u, w = r[..., 0] * np.cos(a) - r[..., 1] * np.sin(a), r[..., 0] * np.sin(a) + r[..., 1] * np.cos(a)
    m = (np.abs(u) < 1.6) & (np.abs(w) < .85)
    stand[m] = np.maximum(stand[m], deck)
    top_near[m] = np.maximum(top_near[m], deck)
w_, th, fr = things.roof(sheet)
RY, RP = -.25, np.array([15.5, -3.])
for nm, one, paint in (('roof_w', w_, 'bark'), ('roof_t', th, 'roof')):
    v, n, t, c, uv = one
    land.shape(nm, v, n, t, paint, c, uv, kind=True)
flat('roof_f', fr, 'leaves')
land.crowd('roof', up(RP[None]), [['roof_w', 'roof_t', 'roof_f'], ['roof_w', 'roof_t']], [60, 400], 1., RY, luck=np.array([[.4, .5]]), seed=1, cell=32)
stamp(top_near, near, NEAR, RP[None], [3.0], [5.2])
for i in range(2):
    for j, (v, n, t, c, uv) in enumerate(things.driftwood(601 + i, (4.6, 3.2)[i])):
        land.shape('drift%d_%d' % (i, j), v, n, t, 'drift', c, uv, kind=True)
dw = np.array([(-13.5, -14., .9, 0), (-9., -70., 2.0, 0), (-60., 104., .7, 0), (-22., 40., -.5, 1), (-12., -100., 1.3, 1), (-36., -148., .3, 0), (2., -128., 2.4, 1)])
for i in range(2):
    m = dw[dw[:, 3] == i]
    land.crowd('drift%d' % i, up(m[:, :2]) - [0, .03, 0], [['drift%d_0' % i], ['drift%d_1' % i]], [24, 160], 1., m[:, 2], seed=5 + i, cell=32)
for i, what in enumerate(('nut', 'shell', 'mussel', 'bit')):
    v, n, t, c = things.small(701 + i, what)
    land.shape(what, v, n, t, what, c, kind=True)
nutp = spread(6.5, .5 * open_ * step(9, 12, e) * step(70, 40, e) * step(9, 4, near_taken), 51)
land.crowd('nut', up(nutp), [['nut']], [46], g.uniform(.85, 1.1, len(nutp)), seed=81, cell=32)
spr = nutp[::7]
land.crowd('sprout0', up(spr) + [0, .06, 0], [['sprout0']], [70], g.uniform(.7, 1.3, len(spr)), seed=82, cell=32)
sh = spread(1.5, step(.35, .6, near) * step(1.35, 1.1, near) * (e > 0) * (e < 16) * (basin < .1) * ok * .30 + step(.5, .1, np.abs(near - 1.02) / .3) * (e > 0) * (e < 16) * (basin < .1) * ok * .35, 52)
o = g.choice(3, len(sh), p=[.22, .40, .38])
for i, what in enumerate(('shell', 'mussel', 'bit')):
    m = sh[o == i]
    land.crowd(what, up(m) - [0, .012, 0], [[what]], [26], g.uniform(.6, 1.25, len(m)), seed=83 + i, cell=16)
v, n, t, c = things.crab(711)
land.shape('crab', v, n, t, 'crab', c, kind=True)
v, n, t, c = things.fish()
land.shape('fish', v, n, t, 'fish', c, kind=True)
v, n, t, c, uv = things.far_sail(3)
land.shape('sail', v, n, t, 'sail', c, uv, kind=True)
v, n, t, c, uv = things.boat(7, 7.4, 1.6, .5, .5, 2, 9)
land.shape('sail_hull', v, n, t, 'boat', c, uv, kind=True)
sails = np.array([(-520., 330., 2.1), (-830., 96., 1.2), (-690., -260., 2.6)])
land.crowd('sails', np.column_stack([sails[:, 0], [.1, .1, .1], sails[:, 1]]), [['sail', 'sail_hull']], [9000], [1.25, 1.35, 1.3], sails[:, 2], seed=2, cell=0)
say('things')

# ------------------------------------------------------------ and write it all
dist = np.maximum(np.hypot(x, z) - 40, 40)
tol_far = np.where(far < -3, 3., np.where(np.abs(ef) < 14, .3 + .0016 * dist, .0060 * dist))
flat_ = np.clip(.020 + .0035 * np.maximum(np.minimum(d, dk) - 6, 0), .020, .30)
tol = np.where((near > -.5) & (near < 1.5) & (e > -12) & (basin < .5), np.minimum(flat_, .030), flat_)
tol = np.where(near < -.5, .13, tol)
tol = np.where(basin > .5, .07, tol)
land.ground(far, near, tol_far, tol, gone=hidden)
say('triangles', land.tris['near'], land.tris['far'])
top_near = np.maximum(top_near, stand)
hid = RAG.plan(q) < 0
land.pictures(far, near, lies_far, lies_near, None, top_near)


def palm_shade(them):
    """a crown of palm leaves throws a star and not a blot: every leaf's shade by itself, for the eight hours, into the shade pictures"""
    g = np.random.default_rng(8)
    a = (np.arange(11) * 2.399963)[None] + g.random((len(them), 1)) * 6.3 + g.normal(0, .12, (len(them), 11))
    f = np.linspace(.03, 1, 17)
    long = them[:, 6, None] * g.uniform(.86, 1.05, a.shape)
    out = np.sin(f * 1.45) / 1.45 * 1.02
    drop = .55 * np.sin(f * 2.2) - 1.5 * f ** 2.4
    pts = []
    for side in (-.24, .24):                        # and a leaf is this wide
        w = side * np.sin(np.pi * np.clip(f * .85 + .12, 0, 1)) ** .6 * 1.25
        px = them[:, 3, None, None] + np.cos(a)[..., None] * long[..., None] * out - np.sin(a)[..., None] * w
        pz = them[:, 4, None, None] + np.sin(a)[..., None] * long[..., None] * out + np.cos(a)[..., None] * w
        pts.append(np.stack([px, them[:, 5, None, None] + drop * long[..., None] / 4.7, pz], -1).reshape(-1, 3))
    u = np.linspace(0, 1, 60)[None, :, None]
    bow = u * (1 - .0) + 0 * u
    foot, head = them[:, [0, 2, 1]][:, None], them[:, [3, 5, 4]][:, None]
    stem = foot + (head - foot) * np.concatenate([u ** .8, u, u ** .8], -1)
    pts.append(stem.reshape(-1, 3))
    pts = np.concatenate(pts)
    from landkit import SHADE_MOST, SUN_STEPS, sun_to
    layers = []
    for w in SUN_STEPS:
        to = sun_to(w)
        y = at(near, pts[:, [0, 2]], NEAR)
        for _ in range(2):
            q_ = pts[:, [0, 2]] - to[[0, 2]] / to[1] * np.maximum(pts[:, 1] - y, 0)[:, None]
            y = at(near, q_.clip(-NEAR / 2, NEAR / 2), NEAR)
        s_ = np.zeros((N, N), np.float32)
        ij = np.round((q_ / NEAR + .5) * (N - 1)).astype(int)
        there = (ij >= 0).all(1) & (ij < N).all(1)
        s_[ij[there, 1], ij[there, 0]] = 1.7
        s_ = np.minimum(ndimage.gaussian_filter(s_, .75) * 1.5, 1.7)      # rounds off the steps of the table
        s_[s_ < .40] = 0
        layers.append((np.sqrt(s_ / SHADE_MOST) * 255 + .5).astype(np.uint8))
    return np.dstack(layers[:4]), np.dstack(layers[4:])


def arch_shade():
    """the heights of the shade know no roof one can walk under: what the arch's roof throws, for the eight hours"""
    from landkit import SHADE_MOST, SUN_STEPS, sun_to
    m = (RAG.plan(q) < -.8) & hole
    i, j = np.nonzero(m)
    out = []
    for w in SUN_STEPS:
        to = sun_to(w)
        s_ = np.zeros((N, N), np.float32)
        for h_ in np.arange(3.2, 12, .5):
            a = np.round(i - to[2] / to[1] * h_ / CELL_NEAR).astype(int)
            b = np.round(j - to[0] / to[1] * h_ / CELL_NEAR).astype(int)
            k = (np.abs(a - i) < 60) & (np.abs(b - j) < 60) & (a > 0) & (b > 0) & (a < N) & (b < N)
            s_[a[k], b[k]] = 2.6
        s_ = np.minimum(ndimage.gaussian_filter(ndimage.grey_closing(s_, 3), .75) * 1.3, 2.6) * (np.abs(near) < 3)
        out.append((np.sqrt(s_ / SHADE_MOST) * 255 + .5).astype(np.uint8))
    return np.dstack(out[:4]), np.dstack(out[4:])


for b_ in land.busy:
    b_.result()
from PIL import Image                                          # noqa: E402
for k_, one in zip('ab', [np.maximum(a, b) for a, b in zip(palm_shade(np.concatenate(palms)), arch_shade())]):
    f_ = land.file('shade_near_%s.png' % k_)
    Image.fromarray(np.maximum(np.asarray(Image.open(f_)), one)).save(f_, compress_level=7)
say('shade')
sea_bed = lambda h, r: np.where(r > -12., 3., h)               # the shared sea ends at the reef: inside it lies the lagoon's own sheet
sea.lay(land, sea_bed(far, reef_f), sea_bed(near, reef), high=1.1, long=54., comes=6.)
say('sea')
still = np.clip(basin + step(16, 2, dc) * (q[..., 0] > 70), 0, 1)
rocks = np.zeros((N, N))                                       # what the water beside them mirrors: how high the stones stand
for o_ in [RAG, *ISLES]:
    rocks = np.maximum(rocks, np.where((o_.plan(q) < -.2) & ~((o_ is RAG) & hole), o_.top(q), 0))
beside = ndimage.distance_transform_edt(rocks < .5) * CELL_NEAR < 18
still = np.where(still > 0, still, -np.where(rocks > .5, .02 + rocks * .1, .01 * beside))
np.dstack([near, e, still, reef])[::2, ::2].astype('<f2').tofile(land.file('shore.bin'))      # lands/beach/coast.gdshaderinc
np.dstack([far, e_far, np.clip(basin_f, 0, 1), reef_f])[::2, ::2].astype('<f2').tofile(land.file('shore_far.bin'))
# the sheet of water: fine rows where the swell stands up on the reef, wide ones in the still lagoon
rr = np.concatenate([np.arange(-17, 13, 2.5), [16, 21, 28, 37, 48, 66, 90, 120, 150, 185, 220, 260, 310, 370, 450]])
zz = np.concatenate([[-2040, -1800, -1400, -1100, -850, -680, -540, -440, -370, -320], np.arange(-288, 289, 9), [320, 370, 440, 540, 680, 850, 1100, 1400, 1800, 2040]])
R, Z = np.meshgrid(rr, zz)
X = R + reef_x(Z)
hw = np.where(np.maximum(np.abs(X), np.abs(Z)) < NEAR / 2 - 1, at(near, np.stack([X, Z], -1).reshape(-1, 2), NEAR).reshape(X.shape), at(far, np.stack([X, Z], -1).reshape(-1, 2).clip(-FAR / 2 + 1, FAR / 2 - 1), FAR).reshape(X.shape))
low_ = ndimage.minimum_filter(far, 5)
least = np.minimum(hw, at(low_, np.stack([X, Z], -1).reshape(-1, 2).clip(-FAR / 2 + 1, FAR / 2 - 1), FAR).reshape(X.shape))
own_ = ((X < -FAR / 2 + 20) | (np.abs(Z) > FAR / 2 - 20)).astype(float)
v = np.stack([X, 0 * X, Z], -1).reshape(-1, 3)
i = np.arange(len(v)).reshape(X.shape)
cut = lambda a: np.stack([a[:-1, :-1], a[:-1, 1:], a[1:, 1:], a[1:, :-1]], -1)
wet_ = (cut(least).min(-1) < .1) & ~((cut(own_).max(-1) > 0) & (cut(R).min(-1) > 150))
for part, (z0, z1) in enumerate(((-9999, -290), (-290, 0), (0, 290), (290, 9999))):
    k = cut(i)[wet_ & (cut(Z).mean(-1) > z0) & (cut(Z).mean(-1) < z1)]
    use, k2 = np.unique(k, return_inverse=True)
    k2 = k2.reshape(-1, 4)
    land.shape('lagoon%d' % part, v[use], np.tile([0., 1, 0], (len(use), 1)), np.concatenate([k2[:, [0, 2, 1]], k2[:, [0, 3, 2]]]), 'lagoon', None, np.stack([R, own_], -1).reshape(-1, 2)[use])
    say('water', len(k2) * 2)
clouds.puffs(land.file('puffs.png'), low=1100, high=1950, cover=.50, long=1700, flat=.8, seed=17, dense=.010)
land.png_import('puffs.png')
clouds.horizon(land.file('horizon.png'), [(.95, .012, 5, .4), (.9, .008, 7, .3)], 25, 9.)
land.png_import('horizon.png')
land.told['water'] = 0.
land.told['shoals'] = [[-36., -4., -.55, 34, 0], [-50., 34., -.70, 24, 1], [-58., -26., -.75, 36, 0], [-70., 4., -.80, 26, 1], [-92., -70., -.75, 34, 0], [-90., -84., -.65, 28, 1], [-96., -62., -.65, 26, 1],
                       [-42., -120., -.60, 24, 1], [-140., 60., -.6, 26, 0]]
cr = strew(NEAR, 6., np.clip(step(5, 8, e) * step(17, 12, e) * (basin < .1) * ok * (rag > 2) * step(60, 30, np.abs(q[..., 1] - 20)), 0, 1) * .8, 53, 1.4)
land.told['crabs'] = np.round(cr[:18], 2).tolist()
fl_ = np.concatenate([man[a_::2] + g.normal(0, 2.2, (len(man[a_::2]), 2)) for a_ in (0, 1, 0, 1)])
land.told['flies'] = np.round(np.column_stack([fl_[:, 0], g.uniform(1.2, 6.5, len(fl_)), fl_[:, 1]]), 2).tolist()
land.told['line'] = np.round(np.column_stack([WAY[:, 0], at(stand, WAY, NEAR), WAY[:, 1]]), 2).tolist()
land.told['spots'] = {'camp': [6., float(at(near, CAMP[None], NEAR)[0]), 8.], 'arch': [-50., .3, -160.], 'end': [float(ends[1, 0]), deck, float(ends[1, 1])], 'bank': [float(BANK[0]), .4, float(BANK[1])]}
land.save(stand)
say('done')
