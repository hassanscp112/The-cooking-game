"""The very green land: a deep valley between walls three hundred metres high, with waterfalls that come apart on the way down, a river, meadows and old trees.
Real place it was looked at from: the valley of Lauterbrunnen in Switzerland."""
import time

import numpy as np
from scipy import ndimage

import clouds
import landkit as kit
from landbuild import Land, clump, sprite, wall
from landkit import CELL_FAR, CELL_NEAR, FAR, NEAR, N, at, carve, curve, finer, join_tables, line_far, noise, nooks, rain, rim, slide, smin, stamp, step, strew, table, thin_more, unit
from plants import Cards, Sheet, fewer_cards, flowers, grass_tuft, green_spruce, leaf_clump, leafy_tree, spruce_bough

SCANS = '/mnt/project-files/cc0/scans'
T0 = time.time()
say = lambda *a: print('%5.1f s' % (time.time() - T0), *a, flush=True)
land = Land('green')

# ------------------------------------------------------------ where the walls stand
line1 = lambda z, long, seed, o=3: noise(np.stack([np.asarray(z, float), 0 * np.asarray(z, float)], -1), long, seed, o)
axis = lambda z: 46 * np.sin((z + 200) / 520) + 26 * line1(z, 700, 2)
RIGHT = lambda z: axis(z) + 262 + 74 * line1(z, 430, 3) + 26 * line1(z, 130, 4) - 40 * step(-900, -1500, z)
LEFT = lambda z: axis(z) - 292 - 80 * line1(z, 470, 5) - 26 * line1(z, 140, 6) + 40 * step(-900, -1500, z)
TOP_R = lambda z: 318 + 70 * line1(z, 420, 7) + 26 * line1(z, 110, 8)
TOP_L = lambda z: 296 + 80 * line1(z, 460, 9) + 28 * line1(z, 120, 10)

p = table(FAR)
x, z = p[..., 0], p[..., 1]
zs = z[:, 0]
e_r, e_l = x - RIGHT(zs)[:, None], LEFT(zs)[:, None] - x
head = (-1600 - z) * .8 + 60 * noise(p, 300, 11, 3)
back = (z - 620) * .55 + 70 * noise(p, 260, 12, 3)
e = np.maximum(e_r, e_l)
cliff = e > 13
top = np.where(e_r > e_l, TOP_R(zs)[:, None], TOP_L(zs)[:, None])
talus = lambda e, p: 66 * step(-165, 6, e) ** 1.9 * (.72 + .5 * noise(p, 120, 13, 3)) + 7 * step(-120, 0, e) * noise(p, 26, 14, 3)
floor_ = 3.2 + 2.4 * noise(p, 130, 15, 3) + talus(e, p)
warp = np.stack([x + 130 * noise(p, 600, 21, 3), z + 130 * noise(p, 600, 22, 3)], -1)
crest = noise(warp, 640, 23, 6, .52, kind='crest')
high = top + 8 + .16 * np.maximum(e, 0) + (650 * crest + 90 * noise(p, 230, 24, 4)) * step(90, 900, e) ** 1.25


def peak(cx, cz, tall, wide, seed, edges=3, turn=0.):
    d = warp - np.array([cx, cz])
    r = np.hypot(d[..., 0], d[..., 1])
    s = .5 + .5 * np.cos((np.arctan2(d[..., 1], d[..., 0]) + turn) * edges + 1.4 * noise(p, 380, seed, 3))
    q = np.minimum(r / (wide * (.66 + .5 * s ** 1.5)), 1)
    return tall * (1 - q) ** 1.35 * (1 + .2 * q)


end = np.maximum(peak(140, -2010, 1180, 900, 31, 3, .4), np.maximum(peak(-520, -1900, 820, 760, 32, 4), peak(760, -1800, 760, 760, 33, 3, 1.)))
end = end * (.66 + .5 * noise(warp, 380, 34, 6, .55, kind='crest'))
h = np.where(cliff, high, floor_)
h = np.maximum(h, end * step(-1050, -1650, z) + 30 * step(-1300, -1600, z))
h = np.maximum(h, (120 * step(0, 500, back) + 60 * noise(p, 240, 35, 4) * step(0, 300, back)) * (back > 0))
hard = np.where(cliff & (e > 40), 0., 1.) * (z > -1500)
h = rain(h, CELL_FAR, 260000, hard, 3, carries=2.4, bites=.3, steps=80)
rough = step(60, 300, e) + step(-1300, -1600, z)
h += (16 * noise(warp, 105, 25, 5, .55, kind='crest') - 6) * np.clip(rough, 0, 1) * (h > 60)
say('land', h.max())

RIVER = curve([(150, 700), (120, 470), (92, 330), (98, 258), (74, 200), (90, 146), (66, 92), (86, 34), (58, -28), (74, -96), (40, -160), (52, -232), (20, -330), (60, -470), (10, -640), (40, -820), (-20, -1000), (10, -1250), (-10, -1500)], 2.)
WAY = curve([(-44, 262), (-36, 214), (-22, 172), (-10, 132), (6, 96), (4, 52), (-18, 6), (-32, -48), (-22, -108), (4, -168), (6, -262)], 1.)
WAY2 = curve([(6, -262), (-10, -380), (20, -520), (-20, -700)], 4.)
df, sf_, _ = line_far(p, RIVER)
bed = lambda d, w: 1 - step(w - 2.2, w + 5.5, d)
h = np.where(~cliff, h * (1 - bed(df, 7.)) - 1.6 * bed(df, 7.), h)
h = np.where(~cliff & (df > 13), np.maximum(h, .9), h)

# ------------------------------------------------------------ the ground one walks on
far = h
near = finer(np.where(cliff, floor_, h))                      # up to the wall's foot it is the slope of fallen stones, what is behind comes later
q = table(NEAR)
d, s, side = line_far(q, WAY)
dr, sr, _ = line_far(q, RIVER)
near_e = finer(e)
near = np.maximum(near, .6)
near += .55 * noise(q, 17, 41, 3) + 1.3 * noise(q, 46, 42, 3) * step(4, 20, d) + .16 * noise(q, 3.2, 43, 3) * step(1.5, 3.5, d)
near += step(-90, -10, near_e) * (1.6 * noise(q, 9, 44, 3, kind='lump'))
soft = ndimage.gaussian_filter(near, 10)
near = near + (soft - near) * step(6, 1.5, d)
near -= (.16 * step(1.9, .8, d) - .10 * np.exp(-((d - 2.2) / .5) ** 2) + .07 * np.exp(-((d - .75) / .22) ** 2))
w = 6.2 + 1.8 * noise(np.stack([sr, 0 * sr], -1), 40, 45, 2)
bank = step(w + 4.5, w - 1.5, dr)
near = near * (1 - bank) + (-1.05 - .35 * noise(q, 6, 46, 3)) * bank
near = np.where((dr > w + 6), np.maximum(near, .55), near)
k = rim(NEAR, 40.)
near = near * k + finer(np.where(cliff, floor_, h)) * (1 - k)
# behind the walls the near ground goes up like the far one, hidden by them
near = np.where(near_e > 14, finer(far), near)
far, near = join_tables(far, near)
floor_t = np.where(cliff, floor_, far)
land.floor_at = lambda xz: np.where(np.abs(xz).max(1) < NEAR / 2 - 1, at(np.where(near_e > 13, finer(floor_), near), xz, NEAR), at(floor_t, xz, FAR))
say('near')

# ------------------------------------------------------------ the walls
FALLS = [('r', -96, 10., .12), ('l', -300, 7., .42), ('r', -560, 13., .71), ('l', -830, 12., .33), ('r', -1040, 13., .9), ('l', -1290, 15., .6), ('l', 118, 5., .25)]


def rock(seed, falls):
    def push(s, y, top):
        a = np.stack([s, y], -1)
        big = 30 * noise(a * [1, .34], 190, seed, 3)
        ribs = 15 * noise(a * [1, .16] + 3 * noise(a, 60, seed + 1, 2)[..., None], 62, seed + 2, 4, .5, kind='crest')
        ledge = (y + 15 * noise(a * [1, .3], 170, seed + 3, 3)) / (46 + 14 * noise(a * [1, 0], 500, seed + 4, 1))
        f = ledge - np.floor(ledge)
        steps = 7.5 * (np.floor(ledge) + step(.0, .16, f))     # each layer stands back a little from the one under it
        fine = 3.4 * noise(a, 21, seed + 5, 4, .55, kind='lump') + 1.6 * noise(a * [1, .4], 7, seed + 6, 3)
        d = big + ribs + fine - steps * .72 - 10 * step(.80, 1., y / top) ** 2
        for z0, w in falls:                                    # behind falling water the rock is hollow, and at the rim it has a mouth
            q = np.exp(-((s - z0) / (w * 1.9 + 9)) ** 2)
            d = d - q * (9 * step(1., .93, y / top) + 5 * step(.9, .3, y / top))
        return d
    return push


def grassy(seed):
    def green(s, y, top, n):
        a = np.stack([s, np.broadcast_to(y, s.shape)], -1)
        return step(.42, .72, n[..., 1] + .22 * noise(a, 30, seed, 3)) + step(.97, 1.0, y / top)
    return green


Z0 = 512.
zr = Z0 - np.arange(0, 2049.)
base_r = np.stack([RIGHT(zr), zr], 1)
zl = Z0 - 2048 + np.arange(0, 2049.)
base_l = np.stack([LEFT(zl), zl], 1)
push_r = rock(60, [(Z0 - f[1], f[2]) for f in FALLS if f[0] == 'r'])
push_l = rock(80, [(f[1] - Z0 + 2048, f[2]) for f in FALLS if f[0] == 'l'])
away = lambda base: lambda s, y: np.clip(.0052 * np.hypot(base[np.clip(np.round(s).astype(int), 0, 2048), 0], base[np.clip(np.round(s).astype(int), 0, 2048), 1] - 60), 1.3, 9)
pics = wall(land, 'wall_r', base_r, TOP_R(zr), push_r, grassy(66), 0, tol=away(base_r))
pics += wall(land, 'wall_l', base_l, TOP_L(zl), push_l, grassy(86), 4, tol=away(base_l))
land.pile('reliefs.png', pics)
say('walls', sum(v for k_, v in land.tris.items() if k_.startswith('wall')))

# ------------------------------------------------------------ falling water, its spray, and clouds on the walls
fv, fn, fuv, fc, ft, k0 = [], [], [], [], [], 0
veils = []
g = np.random.default_rng(3)
for which, z0, w, luck in FALLS:
    base, tops, push, s0 = (base_r, TOP_R(zr), push_r, Z0 - z0) if which == 'r' else (base_l, TOP_L(zl), push_l, z0 - Z0 + 2048)
    i = int(round(s0))
    b, al = base[i], unit(base[min(i + 6, 2048)] - base[max(i - 6, 0)])
    o = np.array([al[1], -al[0]])
    top_ = tops[i]
    d0 = push(np.array([[float(s0)]]), np.array([[top_ * .985]]), np.array([[top_]]))[0, 0]
    foot = b + o * (d0 + 12)
    ground = float(land.floor_at(foot[None])[0])
    rows = np.arange(0, top_ - ground + 6, 7.)
    for j, fall in enumerate(rows):
        c = b + o * (d0 + 1.2 + 11 * (1 - np.exp(-fall / 55)))
        ww = w * (.62 + 1.25 * (fall / 300) ** .8)
        for u in np.linspace(-.5, .5, 5):
            q_ = c + al * u * ww + o * (.5 - abs(u)) * 2.
            fv.append([q_[0], top_ * .985 - fall, q_[1]])
            fn.append([o[0], 0, o[1]])
            fuv.append([u + .5, fall])
            fc.append([luck, step(0, 14, fall) * .7 + .3, 1, np.clip(top_ - fall - ground, 0, 400) / 400])
        if j:
            a_ = k0 + (j - 1) * 5
            for m in range(4):
                ft += [[a_ + m, a_ + m + 1, a_ + m + 6], [a_ + m, a_ + m + 6, a_ + m + 5]]
    k0 += len(rows) * 5
    for j in range(7):
        hh = g.uniform(26, 60) * (.6 + w / 20)
        veils.append([foot[0] + o[0] * g.uniform(0, 34) + al[0] * g.normal(0, 13), ground + hh * g.uniform(.12, .42), foot[1] + o[1] * g.uniform(0, 34) + al[1] * g.normal(0, 13), hh * g.uniform(1.2, 2.), hh, g.random(), g.uniform(.45, .85), 1])
land.shape('falls', np.array(fv), np.array(fn), np.array(ft), 'fall', np.array(fc), np.array(fuv))
for base, tops in ((base_r, TOP_R(zr)), (base_l, TOP_L(zl))):
    for j in range(13):
        i = int(np.clip(g.uniform(.12, .98) * 2048, 0, 2048))
        al = unit(base[min(i + 6, 2048)] - base[max(i - 6, 0)])
        o = np.array([al[1], -al[0]])
        c = base[i] + o * g.uniform(28, 60)
        hh = g.uniform(34, 74)
        veils.append([c[0], tops[i] * g.uniform(.52, 1.0), c[1], hh * g.uniform(3., 5.6), hh, g.random(), g.uniform(.6, 1.), 0])
land.told['veils'] = np.round(np.array(veils, float), 3).tolist()

# ------------------------------------------------------------ the river
rv, rc, rt = [], [], []
al = unit(np.gradient(RIVER, axis=0))
o = np.stack([-al[:, 1], al[:, 0]], 1)
cols = np.array([-1., -.7, -.35, 0, .35, .7, 1.])
wild = noise(np.stack([np.arange(len(RIVER)) * 2., np.zeros(len(RIVER))], -1), 46, 47, 3)
for i, r in enumerate(RIVER):
    for u in cols:
        rv.append([*(r + o[i] * u * 13)[[0]], 0., (r + o[i] * u * 13)[1]])
        m = abs(u)
        rc.append([np.clip(1 - m * 1.35, 0, 1) * .85, np.clip(.16 + .55 * wild[i] + .30 * (m > .3) * (m < .8), 0, .75), 0, 1])
m = len(cols)
i = np.arange((len(RIVER) - 1) * m).reshape(-1, m)[:, :-1].ravel()
rt = np.concatenate([np.stack([i, i + 1, i + m + 1], 1), np.stack([i, i + m + 1, i + m], 1)])
rv = np.array(rv)
w_ = np.cross(rv[rt[:, 1]] - rv[rt[:, 0]], rv[rt[:, 2]] - rv[rt[:, 0]])
if w_[:, 1].sum() < 0:
    rt = rt[:, ::-1]
land.shape('river', rv, np.tile([0, 1., 0], (len(rv), 1)), rt, 'river', np.array(rc))

# ------------------------------------------------------------ what lies where. far: wood, snow, lush grass, rock. near: way, lush grass, stones, moss and earth
slope = lambda h, c: np.hypot(*np.gradient(h, c))
sl = slope(far, CELL_FAR)
wood_n = noise(p, 210, 51, 4)
woods = np.where(cliff, step(.05, .30, wood_n + .15) * step(620, 470, far + 60 * noise(p, 150, 52, 3)), step(-112, -58, e + 34 * wood_n) * step(1., .8, sl))
woods *= step(.95, .75, sl)
snow = step(640, 860, far + 90 * noise(p, 120, 53, 4)) * step(1.5, .9, sl)
lies_far = np.dstack([woods * step(250, 420, np.hypot(x, z)), snow, .5 + .5 * noise(p, 90, 54, 3), step(.85, 1.35, sl + .5 * noise(p, 60, 55, 4)) * step(300, 420, far)])
dw = finer(np.where(cliff, 1., woods))
edge = step(w + 7, w + 1, dr)
wood_near = step(-105, -62, near_e + 26 * noise(q, 90, 56, 3)) * (near_e < 9)
lies_near = np.dstack([step(2.1, .9, d) * (.80 + .5 * noise(q, 2.2, 57, 3)) - .5 * np.exp(-(d / .34) ** 2) * (noise(q, 7, 58, 2) > -.1),
                       np.clip(.42 + .75 * noise(q, 13, 59, 3), 0, 1),
                       np.maximum(edge * (.75 + .5 * noise(q, 4, 60, 3)), step(-46, -6, near_e) * (.45 + .6 * noise(q, 11, 61, 3))),
                       wood_near * (.72 + .4 * noise(q, 8, 62, 3))])

# ------------------------------------------------------------ what grows
sheet = Sheet(4, 4)
sheet.paste(0, 0, leaf_clump(SCANS, 'leaves_beech', 1, sat=.62, bright=(.38, .78), tint=(.86, 1., .58), size=.25))
sheet.paste(1, 0, leaf_clump(SCANS, 'leaves_oak-green', 2, many=30, sat=.72, bright=(.34, .72), tint=(.90, 1.02, .62), size=.28))
sheet.paste(2, 0, leaf_clump(SCANS, 'leaves_beech', 3, many=26, sat=.55, bright=(.46, .92), tint=(.92, 1.02, .56), size=.28))
pine = [(44, 62, 38), (36, 52, 34), (54, 74, 42), (30, 44, 30), (62, 82, 48)]
sheet.cell(3, 0, spruce_bough(pine))
lush = [(74, 98, 40), (60, 84, 36), (88, 112, 46), (52, 74, 34), (100, 122, 54), (68, 90, 44)]
sheet.cell(0, 1, grass_tuft(lush, 46, .86, .34))
sheet.cell(1, 1, grass_tuft(lush, 40, .96, .24, heads=[(132, 126, 84), (118, 108, 74), (140, 134, 96)]))
sheet.cell(2, 1, grass_tuft([(64, 86, 38), (50, 72, 34), (78, 100, 44)], 34, .66, .55, wide=2))
sheet.cell(3, 1, spruce_bough([(50, 70, 40), (40, 58, 36), (62, 84, 46)]))
stem = (72, 92, 44)
sheet.cell(0, 2, flowers([(206, 172, 60), (216, 184, 74), (190, 154, 50)], stem, (70, 94, 40), .74, 11))
sheet.cell(1, 2, flowers([(206, 204, 190), (194, 194, 178)], stem, (64, 88, 40), .95, 7, 'umbel'))
sheet.cell(2, 2, flowers([(116, 84, 148), (132, 98, 160), (98, 74, 134)], stem, (62, 86, 42), .90, 7, 'spike'))
sheet.cell(3, 2, flowers([(168, 74, 92), (150, 62, 82), (184, 96, 110)], stem, (66, 90, 40), .66, 10))
pic = sheet.done()
land.picture('plants.png', pic, True)
say('leaves')
pics_, sizes = [], []


def tree(name, one, few_part, bigger, paint='bark', offs=(None, .10)):
    """trunk and leaves in two finenesses, and the picture for far away"""
    v, n, c, t = one['v'], one['n'], one['c'], one['t']
    lv, ln, luv, lc, lt = one['leaves']
    land.shape(name + '_0', v, n, t, paint, c, one['uv'], kind=True)
    land.shape(name + '_l0', lv, ln, lt, 'leaves', lc, luv, kind=True)
    if few_part:
        t1, v1, n1, c1, u1 = kit.thin.used(kit.thin.thinner(v, one['uv'], c, t, .12, crumbs=True), v, n, c, one['uv'])
        land.shape(name + '_1', v1, n1, t1, paint, c1, u1, kind=True)
        fv_, fn_, fu_, fc_, ft_ = fewer_cards(one['leaves'], few_part, bigger)
        land.shape(name + '_l1', fv_, fn_, ft_, 'leaves', fc_, fu_, kind=True)
    big = max(lv[:, 1].max(), np.abs(lv[:, [0, 2]]).max() * 2)
    pics_.append(sprite([(v / big, n, t, np.full(len(v), .02)), (lv / big, ln, lt, lc[:, 0] * .9 + .1, luv)], .5, 128, pic))
    sizes.append(big)


b = [sheet.box(i, 0) for i in range(3)]
tree('maple0', leafy_tree(201, 17., 17.5, [b[0], b[2]], .52, 19, 15, 2.5), .36, 1.62)
tree('maple1', leafy_tree(202, 14.5, 13., [b[1], b[2]], .42, 16, 14, 2.2), .36, 1.62)
tree('maple2', leafy_tree(203, 9.5, 7.6, [b[0], b[1]], .24, 11, 12, 1.7, fork=.26), .36, 1.6)
bb = [sheet.box(3, 0), sheet.box(3, 1)]
tree('fir0', green_spruce(211, 21., .155, bb, 19, 6), .42, 1.45, 'trunk')
tree('fir1', green_spruce(212, 15., .175, bb, 16, 6), .42, 1.45, 'trunk')
pics_ += [clump(pics_[:5], 1, 8, .56), clump(pics_[3:5] * 2 + pics_[:3], 2, 11, .56), clump(pics_[:3], 3, 7, .5)]
land.picture('trees.png', np.concatenate([np.concatenate(pics_[:4], 1), np.concatenate(pics_[4:8], 1)], 0), True)
sizes = np.array(sizes + [34., 36., 32.])
say('trees')

hero = np.array([(24., 132, 0), (-66, 146, 0), (-52, 78, 1), (32, 30, 0), (-58, -6, 1), (-46, 20, 2), (22, -62, 1), (-64, -70, 0), (30, -128, 2), (-40, -140, 1), (-78, 60, 2), (-90, 100, 1), (112, 60, 0), (118, 110, 1), (-14, 224, 2), (108, -20, 1), (-100, 10, 0)])
gap = 5.2 + 2.5 * step(0, .5, noise(q, 60, 63, 3))
places = strew(NEAR - 6, gap, np.clip(wood_near * step(5, 12, d) * step(w + 5, w + 9, dr), 0, 1), 11, 2.2)
lone = strew(NEAR - 20, 16., .30 * step(14, 24, d) * step(w + 5, w + 9, dr) * (near_e < -60) * step(.1, .4, noise(q, 70, 64, 3)), 12, .8)
places = np.concatenate([hero[:, :2], places, lone[np.linalg.norm(lone[:, None] - hero[None, :, :2], axis=-1).min(1) > 13]])
kind = g.choice(5, len(places), p=[.12, .22, .22, .24, .20])
kind[:len(hero)] = hero[:, 2]
size = g.uniform(.78, 1.16, len(places))
size[:len(hero)] = g.uniform(.95, 1.08, len(hero))
feet = np.column_stack([places[:, 0], at(near, places, NEAR) - .15, places[:, 1]])
gapf = 7.5 + np.clip((np.hypot(x, z) - 260) / 45, 0, 15)
fp = strew(FAR - 60, gapf, np.where((np.maximum(np.abs(x), np.abs(z)) > NEAR / 2) & (np.hypot(x, z) < 1000), woods * step(1000, 760, np.hypot(x, z)) * (np.abs(e - 4) > 9), 0), 13, 1.6)
ff = np.column_stack([fp[:, 0], at(far, fp, FAR) - .4, fp[:, 1]])
fk = np.where(g.random(len(fp)) < step(330, 520, np.hypot(fp[:, 0], fp[:, 1])), g.integers(5, 8, len(fp)), g.choice(5, len(fp)))
fs = g.uniform(.82, 1.2, len(fp))
say(len(places), 'trees near', len(fp), 'far')
for i, name in enumerate(('maple0', 'maple1', 'maple2', 'fir0', 'fir1')):
    j = kind == i
    land.crowd(name, feet[j], [[name + '_0', name + '_l0'], [name + '_1', name + '_l1']], [38, 110], size[j], seed=i, cell=32)
allp, alls, allk = np.concatenate([feet, ff]), np.concatenate([size * sizes[kind], fs * sizes[fk]]), np.concatenate([kind, fk])
in_ = np.arange(len(allp)) < len(feet)
cells_ = np.stack([allk % 4, allk // 4], 1)
land.crowd('far_trees_in', allp[in_], [[], ['sprite']], [110, 9000], alls[in_], 0., sprite=cells_[in_], paint='far_trees', cell=32)
land.crowd('far_trees', allp[~in_], [['sprite']], [9000], alls[~in_], 0., sprite=cells_[~in_], paint='far_trees', cell=256)

# ------------------------------------------------------------ grass, flowers, boulders, stones laid to a wall
meadow = step(1.5, 2.6, d) * step(w + .5, w + 3, dr) * (near_e < -40)


def tufts(name, boxes, wide, tall, cards=2, low=.42):
    k_ = Cards()
    for i in range(cards):
        a = np.pi * i / cards + .4
        k_.add((0, -.04, 0), np.array([np.cos(a), 0, np.sin(a)]) * wide, (0, tall, 0), boxes[i % len(boxes)], face=(0, 1, 0), col=(low, 0, 0, 1), top=(1, 1, 1, 1))
    v, n, uv, c, t = k_.got()
    land.shape(name, v, n, t, 'grass', c, uv, kind=True)


tufts('grass0', [sheet.box(0, 1), sheet.box(2, 1)], .46, .50)
tufts('grass1', [sheet.box(1, 1), sheet.box(0, 1)], .44, .78)
for i, tall in enumerate((.52, .92, .80, .46)):
    tufts('flower%d' % i, [sheet.box(i, 2)], .40, tall)
near_way = step(34, 8, d)
gg = strew(NEAR - 20, .62, meadow * near_way * (.55 + .45 * step(-.3, .2, noise(q, 9, 65, 3))), 21, .85)
gk = g.random(len(gg)) < .28 + .3 * noise(gg, 22, 66, 2)
up = lambda s_: np.column_stack([s_[:, 0], at(near, s_, NEAR), s_[:, 1]])
land.crowd('grass0', up(gg[~gk]), [['grass0']], [42], g.uniform(.7, 1.3, (~gk).sum()), seed=41, cell=12)
land.crowd('grass1', up(gg[gk]), [['grass1']], [42], g.uniform(.7, 1.25, gk.sum()), seed=42, cell=12)
for i, (much, long) in enumerate(((.62, 24), (.34, 30), (.30, 26), (.40, 20))):
    ff_ = strew(NEAR - 20, .85, meadow * near_way * much * step(.12, .42, noise(q, long, 70 + i, 3)), 31 + i, .55)
    land.crowd('flower%d' % i, up(ff_), [['flower%d' % i]], [46], g.uniform(.7, 1.25, len(ff_)), seed=51 + i, cell=12)
say(len(gg), 'tufts')
for i in range(3):
    flat = np.array([1.2, .85, 1.]) * [1, 1.3, .8][i]
    f = lambda p, i=i, flat=flat: np.maximum((np.linalg.norm(p / flat, axis=-1) - 1) * .7 + .32 * noise(p, 1.1, 90 + i, 3, kind='lump') + .03 * noise(p, .25, 95 + i, 2), -.5 - p[..., 1])
    v, n, t = carve(f, (-2, -.6, -2), (2, 1.7, 2), .07, .018)
    moss = step(.2, .75, n[:, 1] + .45 * noise(v, .6, 98 + i, 3))
    c = np.stack([.4 + .6 * nooks(f, v, n, .7, 4), moss, 0 * moss, 0 * moss + 1], 1)
    for j, off in enumerate((.02, .11)):
        t2, v2, n2, c2 = thin_more(v, n, c, t, off)
        land.shape('stone%d_%d' % (i, j), v2, n2, t2, 'boulder', c2, kind=True)
st = strew(NEAR - 20, 2.2, np.clip(.55 * step(w + 3, w, dr) * step(w - 3.5, w - 1, dr) + .10 * step(4, 9, d) * step(.15, .4, noise(q, 40, 67, 3)) + .45 * step(-60, -20, near_e) * (near_e < 6), 0, 1), 14, .8)
big_ = at(step(-90, -20, near_e), st, NEAR)
sk = g.choice(3, len(st))
for i in range(3):
    j = sk == i
    land.crowd('stone%d' % i, up(st[j]) - [0, .08, 0], [['stone%d_0' % i], ['stone%d_1' % i]], [20, 170], g.uniform(.25, .95, j.sum()) * (1 + 2.2 * big_[j] * g.random(j.sum())), seed=20 + i, cell=32)


def laid(seed, long=3.):
    """three metres of a wall of loose stones, laid without mortar"""
    g = np.random.default_rng(seed)
    b_ = []
    y, row = -.12, 0
    while y < .86:
        tall = g.uniform(.13, .21)
        for s_ in (-1, 1):
            x_ = -long / 2 - g.uniform(0, .2)
            while x_ < long / 2:
                ww = g.uniform(.18, .46)
                b_.append(((x_ + ww / 2, y + tall / 2, s_ * (.17 - .07 * y)), (ww / 2 - .012, tall / 2 - .006, .155 - .04 * y), g.normal(0, .10, 3)))
                x_ += ww
        y += tall
    for i in range(int(long / .3)):                            # flat ones on top, on their edges
        b_.append(((-long / 2 + .15 + i * .3 + g.normal(0, .03), y + .08, g.normal(0, .02)), (.13, .13 * g.uniform(.8, 1.3), .23), g.normal(0, .16, 3)))

    def f(p):
        o = np.full(p.shape[:-1], 9.)
        w_ = .022 * noise(p, .22, seed, 2)
        for c, r, a in b_:
            q_ = p - np.array(c)
            m_ = np.abs(q_[..., 0]) < r[0] + .3
            q_ = q_[m_]
            q_ = q_ + np.cross(np.broadcast_to(a, q_.shape), q_)
            k_ = np.abs(q_) - (np.array(r) - .045)
            o[m_] = np.minimum(o[m_], np.linalg.norm(np.maximum(k_, 0), axis=-1) + np.minimum(k_.max(-1), 0) - .045)
        return o + w_
    v, n, t = carve(f, (-long / 2 - .1, -.15, -.45), (long / 2 + .1, 1.3, .45), .038, .010)
    moss = step(.35, .8, n[:, 1] + .5 * noise(v, .5, seed, 3)) * .9
    return v, n, np.stack([.30 + .70 * nooks(f, v, n, .22, 4), moss, 0 * moss, 0 * moss + 1], 1), t


for i in range(2):
    v, n, c, t = laid(300 + i)
    for j, off in enumerate((.012, .045)):
        t2, v2, n2, c2 = thin_more(v, n, c, t, off)
        land.shape('laid%d_%d' % (i, j), v2, n2, t2, 'laid', c2, kind=True)
wp, wy, wl = [], [], []
al = unit(np.gradient(WAY, axis=0))
for a_, b_, s_ in ((6, 128, -1), (150, 236, 1), (262, 360, -1)):
    for m in np.arange(a_, b_, 2.86):
        i = int(m)
        c = WAY[i] + s_ * 3.5 * np.array([-al[i, 1], al[i, 0]])
        wp.append(c)
        wy.append(np.arctan2(-al[i, 1], al[i, 0]))
wp, wy = np.array(wp), np.array(wy)
e1 = np.stack([np.cos(wy), -np.sin(wy)], 1)
rise = (at(near, wp + e1, NEAR) - at(near, wp - e1, NEAR)) / 2
feet_ = up(wp) - [0, .04, 0]
half = g.random(len(wp)) < .5
for i in range(2):
    j = half == bool(i)
    land.crowd('laid%d' % i, feet_[j], [['laid%d_0' % i], ['laid%d_1' % i]], [24, 160], 1., wy[j], seed=61 + i, cell=32, rise=rise[j])
say('things')

# ------------------------------------------------------------ and write it all
top_near = near.copy()
ts = size * sizes[kind]
stamp(top_near, near, NEAR, places, ts * .93, ts * np.where(kind > 2, .33, .86))
stamp(top_near, near, NEAR, wp, np.full(len(wp), 1.1), np.full(len(wp), 2.2))
top_far = far.copy()
stamp(top_far, far, FAR, fp, fs * np.where(fk > 4, 17., sizes[fk] * .8), np.where(fk > 4, 24., 9.))
dist = np.maximum(np.hypot(x, z - 60) - 60, 40)
hid = np.where((e > 14) & (e < 60), 6, 1)
near_tol = np.clip(.022 + .0045 * np.maximum(d - 3, 0), .022, .5)
land.ground(far, near, .0048 * dist * hid, near_tol * np.where(near_e > 16, 60, 1))
say('triangles', land.tris['near'], land.tris['far'])
land.pictures(far, near, lies_far, lies_near, top_far, np.where(near_e > 13, np.maximum(top_near, finer(far)), top_near))
say('shade')
clouds.puffs(land.file('puffs.png'), low=1300, high=2700, cover=.60, long=2300, flat=.9, seed=31, dense=.007)
land.png_import('puffs.png')
clouds.horizon(land.file('horizon.png'), [(.92, .10, 6, .8), (.75, .075, 7, .7)], 25, 1.2)
land.png_import('horizon.png')
land.told['water'] = 0.
land.told['line'] = np.round(np.column_stack([WAY[:, 0], at(near, WAY, NEAR), WAY[:, 1]]), 2).tolist()
land.save(near)
say('done')
