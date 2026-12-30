"""The shape of the black volcanic land: a lava field that ends in a steep front, a basin of black sand with hot springs before it, a cliff of basalt columns, a plain with
a green mountain on it, bare coloured hills and a glacier behind. Three tables of heights: far (4 km), near (512 m), and `spring`, 128 m wide with a point every 12.5 cm."""
import numpy as np
from scipy import ndimage

import landkit as kit
from landkit import CELL_FAR, CELL_NEAR, FAR, NEAR, N, at, curve, finer, join_tables, line_far, noise, rain, rim, slide, smax, smin, step, table

SPRING, MID = 128., np.array([-14., 44.])                      # how wide the table round the springs is, and its middle
CELL_SPRING = SPRING / (N - 1)
# the way: out of the lava field to its edge, down along the front (nowhere steeper than 8 in 100), past the springs and out onto the plain
WAY = curve([(-16, 262), (-22, 230), (-6, 198), (13, 166), (12, 131), (40, 117), (76, 102), (101, 76), (103, 44), (85, 14), (53, -7), (24, -32), (2, -68), (-12, -112), (-6, -160), (4, -210), (-4, -262)], 1.)
TRACK = curve([(24, -32), (-14, -31), (-50, -24), (-78, 2), (-88, 38), (-84, 66), (-78, 80)], 1.)      # to the hut
# the edge of the lava: to its left (seen along it) lies the lava, to the right the basin and the plain
FRONT = curve([(-2100, -150), (-900, -40), (-500, 30), (-256, 66), (-190, 84), (-140, 97), (-92, 107), (-50, 109), (-14, 108), (12, 122), (46, 128), (88, 113), (116, 84), (121, 48), (130, 22), (150, 8), (172, 2), (187, -14),
               (193, -36), (187, -58), (172, -76), (154, -92), (146, -118), (156, -160), (176, -205), (200, -262), (300, -480), (520, -760), (900, -1000), (2100, -1150)], 2.)
_s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(FRONT, axis=0), axis=1))])
along_front = lambda x, z: float(_s[np.argmin(np.hypot(FRONT[:, 0] - x, FRONT[:, 1] - z))])
CLIFF = along_front(134, 18), along_front(148, -108)            # between these the front is a wall of columns
FALL = np.array([192.6, -36.])                                  # where water comes over it
BROOK = curve([(188, -36), (176, -38), (150, -50), (118, -72), (84, -92), (44, -106), (6, -112), (-24, -118), (-48, -132)], 1.)
WARM = curve([(-109, 100), (-105, 90), (-108, 70), (-112, 44), (-108, 10), (-96, -28), (-76, -72), (-54, -118), (-46, -170), (-52, -215), (-46, -262)], 1.)
PEAK = np.array([-150., -830.])
BATH = np.array([-104.5, 87.])
MAIN = np.array([-22., 62.])                                    # the great blue pool
LEVEL = 7.70
GEYSER = np.array([33., 44.])
# the small pools: where, how wide (radius), how high their water stands over the ground round them, how deep, which water (see spring.gdshader)
SMALL = dict(green=((10., 30.), 3.5, .42, 2.8, 1), milk=((-3., 11.), 4.6, .30, 1.6, 2), rust=((-47., 25.), 2.5, .34, .9, 3), eye=((19., 15.), 1.15, .30, 3., 0), twin=((22., 11.5), .75, .22, 2., 0), drop=((-14., -1.), 1.3, .24, 1.8, 1), far=((8., 72.), 1.7, .30, 2.4, 0))
HISS = np.array([-60., 50.])
MUD = [((-63., 14.), 2.7), ((-57.5, 8.), 1.7), ((-68.5, 7.5), 1.9), ((-60.5, 2.2), 1.2), ((-55.8, 15.5), 1.0), ((-70., 15.), 1.0)]
RUNS = [curve(l, .5) for l in ([(-24, 44), (-25, 30), (-22, 20), (-27, 6), (-34, -8), (-42, -26), (-60, -48), (-80, -62)], [(10, 30), (9, 26.5), (3, 20), (-1, 15)], [(-3, 11), (-6, 6.6), (-13, -6), (-24, -13), (-36, -14)], [(33, 41), (32, 36), (27, 26), (20, 18)], [(19, 15), (14, 9), (6, 4), (-10, -5)],
                               [(-47, 25), (-46.5, 21), (-44, 10), (-39, -4), (-40, -20)], [(-38, 51), (-47, 43), (-52, 30), (-51, 8), (-46, -12)])]


def way_heights():
    """how high the road lies at each of its metres"""
    s = np.arange(len(WAY), dtype=float)
    edge = float(np.argmin(np.linalg.norm(WAY - [12, 131], axis=1)))
    y = np.where(s < edge, 20.6 + .010 * (edge - s) + .5 * np.sin(s / 21), 20.6 - .076 * (s - edge))
    base = basin(WAY)
    y = smax(y, base + .12, 1.2)
    return ndimage.gaussian_filter1d(y, 6, mode='nearest')


def basin(p):
    """the floor of the basin and the plain, which falls away gently to the south"""
    z = p[..., 1]
    return 5.6 + .0125 * np.clip(z, -262, 140) + .0016 * np.clip(z + 262, -900, 0) + .35 * noise(p, 60, 201, 3) * step(-2000, 0, z)


def lava_top(p):
    x, z = p[..., 0], p[..., 1]
    return 21.5 + .014 * (z - 120) + 2.2 * noise(p, 120, 202, 3) + 2. * step(120, 190, x)


def front_far(p):
    """metres into the lava (below 0: out of it), and where along its edge"""
    d, s, k = line_far(p, FRONT)
    return d * k, s


def on_cliff(s):
    return step(CLIFF[0] - 6, CLIFF[0] + 6, s) * step(CLIFF[1] + 6, CLIFF[1] - 6, s)


def natural(p, rough=True):
    """basin, front and lava field, without the way and the springs. Gives the height, metres into the lava, along its edge"""
    t, s = front_far(p)
    rag = t + (2.6 * noise(p, 17, 203, 3) + 4 * noise(p, 60, 204, 2)) * (1 - on_cliff(s))
    c = on_cliff(s)
    up = (1 - c) * step(-7, 6, rag) ** .8 + c * step(.6, 2.2, t)
    low, high = basin(p), lava_top(p)
    foot = 1.5 * np.exp(-np.clip(-t, 0, 99) / 7) * c              # broken columns lie at the cliff's foot
    h = low + (high - low) * up + foot * (t < 1.5)
    if rough:
        lump = noise(p, 6.5, 205, 4, .55, kind='lump')
        rock = step(-10, 3, t) * (1 - c * step(8, -1, t))
        h = h + rock * (1.5 * lump + .5 * noise(p, 15, 206, 3)) + step(-9, -2, t) * step(8, 1, t) * (1 - c) * (1.9 * noise(p, 4.2, 207, 3, kind='lump') + .8 * noise(p, 1.9, 208, 2, kind='lump'))
    return h, t, s


def mountains():
    """the far table before the near one is laid into it. Gives heights and four shares: green, ochre hills, ice, how wet"""
    p = table(FAR)
    x, z = p[..., 0], p[..., 1]
    h, t, s = natural(p, False)
    warp = np.stack([x + 110 * noise(p, 520, 21, 3), z + 110 * noise(p, 520, 22, 3)], -1)
    out = np.hypot(x, z)
    # the lava field rises slowly to the north, where the cold land begins
    h += step(0, 60, t) * (60 * step(300, 1500, z) + 14 * noise(p, 260, 23, 4) * step(250, 500, out) + 5 * noise(p, 70, 24, 3, kind='lump') * step(256, 330, np.maximum(np.abs(x), np.abs(z))))

    def cone(c, high, wide, seed, lobes=.22, power=1.12):
        d = p - np.asarray(c, float)
        a = np.arctan2(d[..., 1], d[..., 0])
        r = np.hypot(d[..., 0], d[..., 1]) / (wide * (1 + lobes * noise(np.stack([np.cos(a), np.sin(a)], -1) * 1.0, .9, seed, 3)))
        return high * np.clip(1 - r, 0, 1) ** power, r

    # the green mountain: straight steep sides that begin at once out of the sand, and a wide bitten crater instead of a point
    g1, r1 = cone(PEAK, 262, 350, 31, .30, 1.02)
    d = p - PEAK
    crater = 62 * np.exp(-((d[..., 0] + 14) ** 2 / 78 ** 2 + (d[..., 1] - 26) ** 2 / 60 ** 2)) + 46 * np.exp(-((d[..., 0] - 40) ** 2 / 44 ** 2 + (d[..., 1] - 88) ** 2 / 90 ** 2))
    g1 = np.where(g1 > 0, np.maximum(g1 - crater, 0), 0)
    g2, _ = cone((-520, -1010), 128, 300, 32, .5)
    g3, _ = cone((250, -1120), 118, 270, 33, .5)
    g4, _ = cone((-360, -640), 52, 150, 34, .5)
    ribs = noise(warp, 150, 35, 5, .55, kind='crest')
    green = np.maximum.reduce([g1, g2, g3, g4])
    gm = step(1, 14, green)
    green = green + gm * (26 * ribs - 11) * step(4, 90, green) * step(262, 215, green)

    def ridges(cx, cz, wx, wz, high, seed, long=520, turn=0.):
        c, s_ = np.cos(turn), np.sin(turn)
        q = np.stack([(x - cx) * c + (z - cz) * s_, (z - cz) * c - (x - cx) * s_], -1)
        far_ = np.hypot(q[..., 0] / wx, q[..., 1] / wz) + .42 * noise(p, long * .9, seed + 3, 3) + .12 * noise(p, long * .25, seed + 4, 2)      # no round heaps: arms and bays
        m = np.clip(1.12 - far_, 0, 1) ** 1.15
        return high * m * (.42 + .85 * noise(warp, long, seed, 5, .5, kind='crest') + .2 * noise(warp, long * .4, seed + 7, 4))

    ochre = ridges(1150, -720, 760, 860, 470, 41, 480, .4)
    dark = np.maximum(ridges(-1330, -520, 720, 980, 400, 42, 600, -.2), ridges(-1500, 800, 700, 700, 210, 43, 640))
    dark = np.maximum(dark, ridges(1500, 800, 660, 800, 190, 44, 640))
    dome = 470 * step(-1240, -2050, z + 190 * noise(p, 900, 51, 3) + .10 * np.abs(x + 250)) ** .85 * step(1900, 900, np.abs(x + 260))      # the ice
    dome += step(10, 120, dome) * (9 * noise(p, 190, 52, 3) + 5 * noise(np.stack([x * .8 + .5 * z, z * 1.9], -1), 130, 53, 3, kind='crest'))
    raw = h + np.maximum.reduce([green, ochre, dark])
    soft = np.where(np.maximum.reduce([ochre, dark, green]) > 3, 0, 1.)
    worn = rain(raw, CELL_FAR, 420000, soft, 3, carries=2.4, bites=.34, steps=80)
    worn = slide(worn, CELL_FAR, 1.0, 8, soft)
    h = np.maximum(np.where(soft > .5, h, worn), h - 2)
    fine = np.maximum.reduce([ochre, dark, green])
    h += (9 * noise(warp, 62, 45, 4, .55, kind='crest') - 3.5) * step(14, 60, fine)
    h = np.maximum(h, dome - 14)
    ice = step(-6, 10, dome - 14 - np.maximum(worn, 0) + 8 * noise(p, 80, 54, 3))
    # the braided river: bands of threads that part and meet again
    run = curve([(-46, -262), (-30, -330), (40, -470), (120, -640), (330, -820), (420, -1040), (300, -1330)], 4.)
    dr, sr, _ = line_far(p, run)
    wide = 26 + 74 * step(0, 260, sr)
    q = np.stack([dr * np.sign(1.), sr / 5.5], -1)
    bent = p + 26 * np.stack([noise(p, 120, 61, 2), noise(p, 120, 62, 2)], -1)
    thread = np.abs(noise(np.stack([bent[..., 0], bent[..., 1] / 5.], -1), 34, 63, 2, .4))
    wet = step(.085, .03, thread) * step(wide, wide * .6, dr) * (fine < 2) * (t < -2)
    wet = np.maximum(wet, .45 * step(wide * 1.3, wide * .7, dr) * (fine < 2) * (t < -2))
    shares = dict(green=np.where(green >= np.maximum(ochre, dark) - .5, step(1, 5, green), 0), ochre=np.where(ochre > np.maximum(dark, green), step(4, 40, ochre), 0), dark=step(6, 60, dark), ice=ice, wet=wet, t=t, s=s)
    return h, shares


def path_in(h, p, line, y, wide=1.7, soft=11., rut=.05):
    """lays a way into the ground: flat where the wheels go, and the land comes to meet it"""
    d, s, _ = line_far(p, line)
    want = np.interp(s, np.arange(len(line)), y)
    k = step(soft, wide + .8, d)
    h = h * (1 - k) + want * k
    return h - rut * np.exp(-((d - .72) / .2) ** 2) * (1 - .0 * d), d


def round_(p, c, r, seed, much=.16):
    """how far from a crooked pool's rim: 1 on it, 0 in the middle"""
    d = p - np.asarray(c, float)
    a = np.arctan2(d[..., 1], d[..., 0])
    ring = np.stack([np.cos(a), np.sin(a)], -1)
    return np.hypot(d[..., 0], d[..., 1]) / (r * (1 + much * 2.2 * noise(ring + .37, 1.7, seed, 2) + much * .55 * noise(p, r * .55 + .3, seed + 1, 3)))


def springs(h, p):
    """pools with rims of white stone, steps that the water has built, runnels, mud pots, the geyser's plate. Gives the height, and what the ground is made of there"""
    x, z = p[..., 0], p[..., 1]
    floor = h.copy()
    white = np.zeros_like(h)
    # the great pool stands on a mound of its own making. On its south side the water has built steps
    r = round_(p, MAIN, 13., 71, .15)
    d = p - MAIN
    away = (r - 1) * 13.
    a = np.arctan2(d[..., 1], d[..., 0])                          # -pi/2 is south
    south = step(1.75, 1.05, np.abs(np.angle(np.exp(1j * (a + np.pi / 2 + .25)))) + .22 * noise(p, 9, 72, 2))
    long = 7.0 + 11.5 * south
    f = np.clip(1 - (away - 1.1) / (long * (1 + .22 * noise(p, 8, 73, 3))), 0, 1)
    f = np.where(away < 1.1, 1, f)
    top = LEVEL + .10
    mound = floor + (top - floor) * (f * (1 - .25 * south) + .25 * south * f * f * (3 - 2 * f))
    s_ = .36
    u = (mound - 5.60) / s_ + .28 * noise(p, 3.4, 74, 2) * south
    k, q = np.floor(u), u - np.floor(u)
    lip = step(0, .05, q) * step(.26, .13, q)
    wall = step(.74, 1., q)
    stepped = 5.60 + s_ * (k + .10 + .16 * lip - .34 * step(.12, .30, q) * (1 - wall) + 1.0 * wall)
    terr = south * step(.6, 2.2, away) * step(.05, .16, f)
    h = np.where(f > 0, np.maximum(h, mound * (1 - terr) + stepped * terr), h)
    level = np.full_like(h, -99.)
    level = np.where((terr > .7) & (q > .06) & (q < .97), 5.60 + s_ * (k + .10), level)
    deep = np.interp(r, [0, .30, .42, .60, .74, .90, 1.0, 1.05], [6.5, 5.2, 3.0, 1.1, .62, .30, .02, -.08])
    h = np.where(r < 1.05, LEVEL - deep, h)
    white = np.maximum(white, step(0, .25, f + .16 * noise(p, 5, 75, 3)))
    for i, (name, (c, rad, up, dp, _)) in enumerate(SMALL.items()):
        r = round_(p, c, rad, 80 + 3 * i, .14)
        base = float(floor.ravel()[np.argmin(np.abs(x - c[0]).ravel() + np.abs(z - c[1]).ravel())])
        aw = (r - 1) * rad
        l = base + up
        rim_ = np.clip(1 - aw / (1.6 + rad * .75), 0, 1)
        h = np.where((r > 1) & (rim_ > 0), np.maximum(h, floor + (l + .07 - floor) * rim_ ** 1.4), h)      # only where the rim is: elsewhere it would fill the other pools again
        h = np.where(r <= 1.0, np.minimum(h, l - dp * step(1.0, .45, r) - .12 * step(1, .9, r) + .04 * step(.93, 1, r)), h)
        white = np.maximum(white, step(.05, .5, rim_ + .22 * noise(p, 2.4, 76, 3)))
    # the geyser: a low plate of stone with a bowl in it and a hole in the bowl
    r = np.hypot(*(p - GEYSER).T).T
    base = float(basin(GEYSER[None])[0])
    plate = np.clip(1 - (r - 3.4) / (6.8 * (1 + .25 * noise(p, 5, 77, 3))), 0, 1)
    ring = 5.6 + .0125 * GEYSER[1]
    h = np.where(r > 3.4, np.where(plate <= 0, h, np.maximum(h, floor + (.62 * plate + .10 * step(4.6, 3.6, r) + .035 * np.sin(r * 5 + 2 * noise(p, 2, 78, 2)) * plate))), base + .72 - .10 * step(3.4, 3.0, r) - .45 * step(3.2, 1.3, r) - 5 * step(1.15, .5, r))
    white = np.maximum(white, step(.02, .3, plate + .1 * noise(p, 2, 79, 3)))
    # a mound that hisses: broad and low, with its top blown off
    r = np.hypot(*(p - HISS).T).T
    m = np.clip(1 - r / (4.2 * (1 + .3 * noise(p, 3, 81, 3))), 0, 1)
    h = h + 1.05 * smin(m * 1.7, .72 + 0 * m, .12) * step(0, .05, m) - 2.2 * step(.62, .30, r)
    white = np.maximum(white, step(.0, .4, m) * .9)
    # mud pots
    clay = np.zeros_like(h)
    pot = np.full_like(h, 99.)
    for i, (c, rad) in enumerate(MUD):
        r = round_(p, c, rad, 90 + 2 * i, .16)
        base = float(floor.ravel()[np.argmin(np.abs(x - c[0]).ravel() + np.abs(z - c[1]).ravel())])
        aw = (r - 1) * rad
        near_ = step(2.4, .3, aw)                                  # the ground comes level to the rim, or there would be a step in it
        h = np.where(r > 1, h * (1 - near_) + (base + .10 * np.exp(-(np.maximum(aw, 0) / .8) ** 2)) * near_, base + .10 - .52 * step(1.02, .50, r))
        pot = np.minimum(pot, np.abs(aw))
        clay = np.maximum(clay, step(4.2, .3, aw + 2.2 * noise(p, 4.2, 95, 3)))
    # runnels
    wet = np.zeros_like(h)
    hot = np.full_like(h, 99.)
    for i, l in enumerate(RUNS):
        d, s, _ = line_far(p + .5 * np.stack([noise(p, 3.5, 96, 2), noise(p, 3.5, 97, 2)], -1), l)
        w = (.40 + .022 * np.minimum(s, 40)) * (1.5 if i == 0 else 1)
        h = np.where(white < 2, h - .11 * np.exp(-(d / w) ** 2) * step(0, 1.5, s), h)
        wet = np.maximum(wet, step(w * 1.25, w * .55, d) * step(.16, .02, f))
        hot = np.minimum(hot, np.maximum(d - w * .8, 0) + .035 * s)
    return h, dict(white=white, clay=clay, wet=wet, hot=hot, level=level, floor=floor, terr=terr, pot=pot)


def build(say=print):
    far, sh = mountains()
    say('mountains', round(far.max()))
    q = table(NEAR)
    near, t, s = natural(q)
    wy = way_heights()
    ty = ndimage.gaussian_filter1d(np.concatenate([[wy[int(np.argmin(np.linalg.norm(WAY - TRACK[0], axis=1)))]], basin(TRACK[1:]) + .1]), 8, mode='nearest')
    ford = np.minimum(line_far(q, BROOK)[0], 99)

    def ways(h, p):
        h, dt = path_in(h, p, TRACK, ty, 1.4, 7.)
        h, dw = path_in(h, p, WAY, wy, 2.0, 13.)
        return h, dw, dt
    near, dw, dt = ways(near, q)
    # the bathing pool under the lava's edge, its warm stream, and the brook from the fall
    r = round_(q, BATH, 4.1, 111, .14)
    lb = float(basin(BATH[None])[0]) + .42
    aw = (r - 1) * 4.1
    near = np.where(aw < 3, np.where(r > 1, near * (1 - np.clip(1 - aw / 3, 0, 1)) + (lb + .16) * np.clip(1 - aw / 3, 0, 1), lb - 1.0 * step(1., .72, r) + .1), near)
    wet = np.zeros_like(near)
    wd = {}
    for name, l, w0, w1, dig, tail in (('warm', WARM[3:], .9, 2.6, .30, 0), ('brook', BROOK, 1.5, 2.8, .34, 0)):
        d, s_, _ = line_far(q + 1.4 * np.stack([noise(q, 9, 98, 2), noise(q, 9, 99, 2)], -1), l)
        w = w0 + (w1 - w0) * np.clip(s_ / 120, 0, 1)
        bed = ndimage.gaussian_filter(near, 6)
        k = step(w * 2.6, w * .8, d)
        keep = (r > 1.02) if name == 'warm' else (d > -1)
        near = np.where(keep, near * (1 - k) + (np.minimum(bed, near) - dig * step(w * 1.5, w * .5, d)) * k, near)
        wet = np.maximum(wet, step(w * 1.15, w * .75, d))
        wd[name] = d - w
    # a rim all the way round the bath, also where its stream comes out between the stones: water that stood higher than the ground there would hang in the air
    aw = (r - 1) * 4.1
    near = np.where(aw > -.12, np.maximum(near, lb + .10 - .30 * np.maximum(aw - .9, 0) - 9 * np.maximum(aw - 2.6, 0)), near)
    rim_of_bath = aw
    # the pool the fall drops into
    r = round_(q, FALL - [6.5, .8], 5.2, 115, .15)
    lf = float(basin(FALL[None] - [[14, 0]])[0]) + .35
    near = np.where(r < 1.35, near * step(1., 1.35, r) + (lf - 1.3 * step(1., .5, r)) * (1 - step(1., 1.35, r)), near)
    # threads of the braided river where the near land ends
    thread = np.abs(noise(np.stack([q[..., 0] + 9 * noise(q, 40, 64, 2), q[..., 1] / 4.], -1), 17, 65, 2, .4))
    delta = step(-150, -215, q[..., 1]) * step(66, 40, np.abs(q[..., 0] + 46))
    wet = np.maximum(wet, step(.10, .04, thread) * step(.3, .8, delta + .2 * noise(q, 14, 66, 2)) * step(5, 8, dw))
    near -= .12 * wet * delta
    k = rim()
    near = near * k + finer(np.where(np.maximum(np.abs(table(FAR)[..., 0]), np.abs(table(FAR)[..., 1])) < 200, ndimage.zoom(near, 1 / 1, order=1)[::1, ::1] * 0 + at(near, table(FAR), NEAR), far)) * (1 - k)
    # the ways go on to the very edge
    say('near')
    # the fine table round the springs
    p = MID + table(SPRING)
    q_ = (p / NEAR + .5) * (N - 1)
    fine = ndimage.map_coordinates(near, [q_[..., 1], q_[..., 0]], order=1, mode='nearest')
    inner = kit.step(63.2, 55, np.abs(p - MID).max(-1))
    dug, made = springs(ndimage.gaussian_filter(fine, 3), p)
    spring = fine + (dug - fine) * inner
    for a in made:
        if a not in ('level', 'hot', 'floor', 'pot'):
            made[a] = made[a] * inner
    say('springs')
    far, near = join_tables(far, near)
    # what one walks on is the fine table there
    a, b = int(round((MID[0] - SPRING / 2 + NEAR / 2) / CELL_NEAR)), int(round((MID[1] - SPRING / 2 + NEAR / 2) / CELL_NEAR))
    true = near.copy()
    true[b:b + 257, a:a + 257] = spring[::4, ::4]
    return dict(far=far, sh=sh, near=near, true=true, spring=spring, made=made, t=t, s=s, dw=dw, dt=dt, wet=wet, wd=wd, wy=wy, box=(a, b), bath=lb, bath_rim=rim_of_bath, fall=lf, delta=delta)


if __name__ == '__main__':                                      # a quick look from above: python volcanic_shape.py OUT.png
    import sys
    import time
    from PIL import Image
    T = time.time()
    o = build(lambda *a: print('%5.1f' % (time.time() - T), *a, flush=True))

    def relief(h, c):
        gz, gx = np.gradient(h, c)
        n = kit.unit(np.stack([-gx, np.ones_like(h), -gz], -1))
        l = np.clip(n @ kit.unit(np.array([-.6, .6, -.5])), 0, 1)
        k = np.clip((h - h.min()) / (h.max() - h.min()), 0, 1) ** .5
        return np.dstack([l * (.5 + .5 * k), l * (.5 + .4 * k), l * (.6 + .3 * k)])
    pics = [relief(o['far'], CELL_FAR), relief(o['true'], CELL_NEAR), relief(o['spring'], CELL_SPRING)]
    Image.fromarray((np.concatenate(pics, 1).clip(0, 1) * 255).astype(np.uint8)).save(sys.argv[1])
    i = np.gradient(o['wy'])
    print('steepest', np.abs(i).max(), 'way from', o['wy'][0], 'to', o['wy'][-1])
