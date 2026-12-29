"""The shape of the sunny hills: round hills with sharp creases between them, a chalk road that swings down one hill and up the next, clay that the rain has
cut into gullies, terraces for old olive trees, and which field lies where."""
import os
import pickle

import numpy as np
from scipy import ndimage
from scipy.spatial import cKDTree

import landkit as kit
from landkit import CELL_FAR, CELL_NEAR, FAR, NEAR, N, at, curve, finer, join_tables, line_far, noise, rain, rim, slide, smax, step, table, unit

# what a field is: the numbers stand in fields.png and in `kinds` of game/lands/looks/sunny.gd
MEADOW, WHEAT, STUBBLE, TURNED, LAVENDER, GROVE, FALLOW = range(7)
PITCH = {LAVENDER: 1.9, GROVE: 9.}                           # metres from row to row

WAY = curve([(6, 300), (2, 262), (10, 222), (4, 182), (-2, 150), (14, 128), (34, 113), (47, 98), (35, 83), (4, 80), (-28, 76), (-45, 62), (-33, 46), (-4, 43), (22, 36), (33, 22), (19, 8), (-10, -6),
             (14, -15), (44, -23), (82, -35), (97, -49), (84, -62), (42, -67), (0, -74), (-18, -87), (-4, -99), (36, -101), (74, -107), (90, -119), (76, -131), (38, -135), (10, -142), (0, -154),
             (13, -165), (46, -172), (68, -188), (66, -214), (50, -250), (40, -300)], 1.)
WAY2 = curve([(40, -300), (22, -352), (64, -420), (30, -500), (-60, -560), (-40, -660), (60, -740), (30, -860), (-90, -940), (-60, -1080), (40, -1180)], 4.)
LANE = curve([(-10, -6), (-44, -22), (-84, -34), (-126, -20), (-170, -34), (-230, -30), (-300, -60), (-420, -50), (-560, -130), (-700, -110)], 2.)      # a grassy cart track along the bottom of the valley
CREST = curve([(-226, -236), (-206, -212), (-214, -184), (-194, -160), (-202, -134), (-184, -112), (-196, -84), (-190, -58)], 1.)        # where the hill of clay has broken off
EAST = -1                                                    # which side of that line that is
DOME = np.array([-112., 66.])                                # the lavender hill and how its rows run
LAV_WAY = np.radians(214.)


def dome(p, cx, cz, ax, az, high, turn=0., sharp=2.6, foot=1.6):
    d = p - np.array([cx, cz])
    c, s = np.cos(turn), np.sin(turn)
    r = np.hypot((d[..., 0] * c - d[..., 1] * s) / ax, (d[..., 0] * s + d[..., 1] * c) / az)
    return high * np.maximum(1 - r ** sharp, 0) ** foot


def billows(p):
    """round hills with sharp creases, like a cushion: a crease is where water runs. Gives heights 0 to 1 and how near a crease is"""
    w = np.stack([p[..., 0] + 70 * noise(p, 420, 101, 2), p[..., 1] + 70 * noise(p, 420, 102, 2)], -1)
    a = np.abs(noise(w * [1., 1.25], 640, 103, 1)) * 2.1
    b = np.abs(noise(w, 250, 104, 1)) * 2.1
    c = np.abs(noise(w, 105, 105, 1)) * 2.1
    h = np.minimum(a, 1.15) ** .8
    h = h + .34 * np.minimum(b, 1.2) ** .85 * np.minimum(.25 + h, 1) + .10 * np.minimum(c, 1.2) * np.minimum(h, 1)
    return h / 1.4, np.minimum(np.minimum(a * 1.3, b * 1.0), 1)


def shape(p, soft=1.):
    """the heights before water and hands have worked on them, for any places"""
    x, z = p[..., 0], p[..., 1]
    r = np.hypot(x, z + 40)
    b, crease = billows(p)
    amp = 46 + 62 * step(420, 1500, r)
    far = 5 + 9 * step(500, 1900, r) + amp * b
    far = far + dome(p, -640, -1760, 1000, 760, 250, .2, 1.5, 1.7) + dome(p, 1150, -1500, 700, 600, 150, .4, 1.6, 1.7) + 60 * step(500, 1400, z)
    warp = p + np.stack([9 * noise(p, 90, 111, 2), 9 * noise(p, 90, 112, 2)], -1)
    k = 7.
    near = 6.5 + 2.2 * noise(p, 90, 113, 3) + .022 * np.maximum(-x - 20, 0)
    for d in (dome(warp, 6, 236, 156, 236, 37, 0., 2.5, 1.9), dome(warp, 44, -262, 172, 262, 57, 0., 2.5, 1.6), dome(warp, 176, 128, 172, 190, 46, 0., 2.2, 1.5),
              dome(warp, *DOME, 92, 78, 21, -.5, 2.2, 1.35), dome(warp, -230, 210, 150, 130, 30), dome(warp, -206, -142, 104, 118, 41, .1, 2.3, 1.3)):
        near = smax(near, 5.5 + d, k)
    near = near + 1.4 * noise(p, 60, 114, 3)
    box = np.maximum(np.abs(x - 0) / 236, np.abs(z + 6) / 262)
    k = step(1.30, .90, box + .10 * noise(p, 200, 115, 2))
    return far * (1 - k) + near * k, crease, k


def far_clay(p):
    """torn flanks of bare clay far away, 0 to 1"""
    return step(.16, .30, noise(p, 420, 123, 2)) * step(330, 460, np.hypot(p[..., 0], p[..., 1]))


def broken(p, top):
    """the hill of clay on the left: its side towards the road has broken off, and the rain has cut one gully beside the other into it. Fine ones at the edge run together
    into deep ones further down, and between them stand knife edges. top: how high its edge is (for each metre along it). Heights"""
    d, s, side = line_far(p, CREST)
    d = d * np.where(side > 0, 1, -1) * EAST + 5 * noise(p, 34, 124, 3)
    t = np.clip(d / 74, 0, 1)
    h = np.interp(s, np.arange(len(top)), top)
    low = 6.5 + 1.2 * noise(p, 40, 129, 2)
    y = low + (h + 1.5 - low) * (1 - t) ** 1.75
    q = s + 10 * noise(p, 52, 126, 3) + .22 * d
    tooth = lambda a, w: np.abs((a / w) % 1 - .5) * 2          # 0 on an edge, 1 in a gully
    down = lambda a, b, c_, e: step(a, b, d) * step(c_, e, d)
    luck = 1 + .5 * noise(np.stack([q, 0 * q], -1), 40, 130, 2)
    cut = 9.0 * luck * down(4, 30, 82, 46) * tooth(q, 27.) ** 1.25 + 3.4 * down(1, 13, 62, 30) * tooth(q + 4 * noise(p, 21, 127, 2), 9.) ** 1.1 + 1.0 * down(0, 5, 40, 14) * tooth(q + 1.6 * noise(p, 9, 128, 2), 3.)
    y = np.maximum(y - cut * np.minimum((y - low) / 9, 1), low)
    e = s + 9 * noise(p, 26, 132, 3)
    ends = step(34, -4, e) ** 2 + step(len(top) - 35, len(top) + 3, e) ** 2
    return np.where((d > -6) & (d < 104), y + 46 * ends + 30 * step(0, -6, d) + 60 * step(66, 104, d + 14 * noise(p, 30, 133, 2)) ** 2, 1e3)


def gullies(p, long, seed):
    """knife edges with sharp valleys between them, 0 to 1"""
    w = p + np.stack([.30 * long * noise(p, long * 1.4, seed, 3), .30 * long * noise(p, long * 1.4, seed + 1, 3)], -1)
    return noise(w, long, seed + 2, 4, .52, 2.1, kind='crest')


def road_heights(line, h, most=.115):
    """how high a road runs that follows the hill but never climbs steeper than `most`"""
    y = ndimage.gaussian_filter1d(h, 9, mode='nearest')
    for _ in range(3):
        up, down = y.copy(), y[::-1].copy()
        for i in range(1, len(y)):
            up[i] = min(max(up[i], up[i - 1] - most), up[i - 1] + most)
            down[i] = min(max(down[i], down[i - 1] - most), down[i - 1] + most)
        y = ndimage.gaussian_filter1d((up + down[::-1]) / 2, 7, mode='nearest')
    return y


def make(say=print):
    note = '/tmp/lands_sunny_ground.pickle'
    code = open(__file__).read() + open(kit.__file__).read()
    if os.path.exists(note):
        old = pickle.load(open(note, 'rb'))
        if old['code'] == code:
            return old
    p, q = table(FAR), table(NEAR)
    x, z = p[..., 0], p[..., 1]
    h, crease, _ = shape(p)
    bare = far_clay(p)
    out = step(300, 420, np.hypot(x, z))
    h = h + out * bare * step(10, 40, h) * (18 * gullies(p, 120, 131) - 8)
    h = rain(h, CELL_FAR, 420000, 1 - (.12 + .88 * bare) * out, 3, carries=3.2, bites=.34, drops_it=.12, steps=50)
    h = ndimage.gaussian_filter(h, 1.1) * (1 - bare * .8) + h * bare * .8
    say('far land', h.min(), h.max())

    # ---- the near ground
    near, _, own = shape(q)
    k = rim(NEAR, 46.)
    near = near * k + finer(h) * (1 - k)
    top = ndimage.gaussian_filter1d(at(near, CREST, NEAR), 6)
    y = broken(q, top)
    was = near
    near = np.where(y < near, near * (1 - k) + y * k, near)
    bn = np.clip(step(.25, 1.3, was - near + .5 * noise(q, 13, 121, 3)), 0, 1)
    bn = np.maximum(bn, far_clay(q) * (1 - k))
    say('clay')

    d, s, side = line_far(q, WAY)
    dl, sl, _ = line_far(q, LANE)
    # terraces on the hill to the right of the road
    where = dome(q + np.stack([10 * noise(q, 40, 151, 2), 10 * noise(q, 40, 152, 2)], -1), 128, 146, 112, 104, 1., 0., 3, 1.) * step(6.5, 11, d)
    on = step(.10, .24, where)
    soft = ndimage.gaussian_filter(near, 16) + .8 * noise(q, 46, 153, 2)
    high = 2.5
    t = soft / high
    f = t - np.floor(t)
    steps = (np.floor(t) + .36 * f / .955 + .64 * step(.955, 1., f)) * high
    near = near * (1 - on) + steps * on
    level = np.where(on > .97, t, np.nan)

    # the road is cut into the hill and filled up on its lower side
    ry = road_heights(WAY, at(ndimage.gaussian_filter(near, 5), WAY, NEAR))
    y = np.interp(s, np.arange(len(WAY)), ry)
    reach = 3.0 + np.clip(np.abs(near - y) * 1.75, 0, 9)
    m = step(reach + 1.2, 2.5, d)
    near = near * (1 - m) + y * m
    ly = road_heights(LANE, at(ndimage.gaussian_filter(near, 5), LANE, NEAR), .12)
    m2 = step(4.5, 1.6, dl) * step(6, 9, d)
    near = near * (1 - m2) + np.interp(sl, np.arange(0, 2 * len(LANE), 2.), ly) * m2
    # small things: ruts, a middle that stands up a little, a bank, bumps beside it
    bumps = .30 * noise(q, 11, 161, 3) + .09 * noise(q, 2.6, 162, 3)
    near = near + bumps * step(2.2, 6, d) * (1 - bn) * (1 - .7 * on)
    near = near - .11 * np.exp(-((d - .74) / .24) ** 2) * (1 + .5 * noise(q, 8, 163, 2)) + .10 * np.exp(-((d - 2.35) / .42) ** 2) - .06 * np.exp(-((dl - .74) / .24) ** 2)
    edge = rim(NEAR, 18.)
    near = near * edge + finer(h) * (1 - edge)
    h, near = join_tables(h, near)
    say('near ground', near.min(), near.max(), 'road', ry.min(), ry.max(), 'steepest', np.abs(np.diff(ry)).max())

    # ---- fields: every place belongs to the nearest of some points, the hills before one's eyes are laid out by hand
    g = np.random.default_rng(8)
    pts = kit.strew(FAR + 300, 128., np.ones((9, 9)), 9, 3.)
    kinds = g.choice([MEADOW, WHEAT, STUBBLE, TURNED, LAVENDER, GROVE, FALLOW], len(pts), p=[.12, .28, .13, .13, .05, .20, .09])
    turns = g.random(len(pts)) * np.pi
    tree = cKDTree(pts * [1., 1.])

    def fields(p, h, crease, near_):
        w = p + np.stack([16 * noise(p, 90, 171, 2), 16 * noise(p, 90, 172, 2)], -1)
        dd, i = tree.query(w.reshape(-1, 2), k=2)
        i, seam = i[:, 0].reshape(h.shape), (dd[:, 1] - dd[:, 0]).reshape(h.shape)
        kind, turn = kinds[i], turns[i]
        x, z = p[..., 0], p[..., 1]
        ser = dome(w, 44, -240, 190, 236, 1., 0., 3, 1.) > .10                            # the hill with the bends: one single field of wheat
        kind, turn, seam = np.where(ser, WHEAT, kind), np.where(ser, .35, turn), np.where(ser, 20, seam)
        lav = dome(p + np.stack([5 * noise(p, 50, 181, 2), 5 * noise(p, 50, 182, 2)], -1), *DOME, 84, 70, 1., -.5, 3, 1.)
        kind, turn, seam = np.where(lav > .03, LAVENDER, kind), np.where(lav > .03, LAV_WAY % np.pi, turn), np.where(lav > .03, 60 * lav, seam)
        mine = (np.abs(x) < 236) & (z > -8) & (z < 256) & (lav <= .03)
        kind = np.where(mine, MEADOW, kind)
        kind = np.where(crease < .10 + .05 * noise(p, 60, 183, 2), MEADOW, kind)
        kind = np.where(seam < 3.0, MEADOW, kind)
        return kind, turn, seam
    _, cn, _ = shape(q)
    cn = np.where(own > .5, 1, cn)
    crease = np.where((np.abs(x) < 236) & (np.abs(z + 6) < 262), 1, crease)
    kf, tf, sf = fields(p, h, crease, False)
    kn, tn, sn = fields(q, near, cn, True)
    out = dict(code=code, far=h, near=near, bare_far=bare, bare_near=bn, crease=crease, d=d, s=s, side=side, dl=dl, on=on, level=level, high=high, ry=ry,
               kind_far=kf, turn_far=tf, seam_far=sf, kind_near=kn, turn_near=tn, seam_near=sn)
    pickle.dump(out, open(note, 'wb'), 4)
    return out


if __name__ == '__main__':
    import time
    from PIL import Image
    T = time.time()
    r = make(lambda *a: print('%5.1f s' % (time.time() - T), *a, flush=True))
    for n, h, c, kind, wide in (('far', r['far'], CELL_FAR, r['kind_far'], FAR), ('near', r['near'], CELL_NEAR, r['kind_near'], NEAR)):
        gz, gx = np.gradient(h, c)
        nn = unit(np.stack([-gx, np.ones_like(h), -gz], -1))
        l = np.clip(nn @ unit(np.array([-.7, .5, .45])), 0, 1)
        col = np.array([(170, 160, 100), (205, 175, 90), (200, 185, 130), (165, 135, 105), (120, 90, 160), (120, 130, 95), (130, 140, 80)])[kind] / 255.
        dd, _, _ = line_far(table(wide), WAY)
        col[dd < (3 if n == 'near' else 5)] = 1
        b = r['bare_' + n][..., None]
        col = col * (1 - b) + .8 * b
        Image.fromarray((np.clip(col * (l[..., None] * 1.1 + .1), 0, 1) * 255).astype(np.uint8)).save('/tmp/out/ground_%s.png' % n)
