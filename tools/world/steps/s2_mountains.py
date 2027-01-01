"""Step 2: raises the mountains and sets the rocks. Reads the layers of step 1, makes raw, uplift, rock, hard and volcano.

How nature does it, and what is done here:
 1. Crust floats. Thick young crust stands high; its root grows cold and heavy, so old ranges sink (Fischer 2002). High plateaus flow apart at about 5 km (Wolf 2022).
 2. Behind trenches and under land that is being torn the mantle is hot and lifts the country; that ends where cold old land begins (Hyndman and Currie 2005, Hyndman 2015).
 3. The front of a range is a wedge that rises about 50 m a km, with low hills before it, and its weight bends the land before it down into a basin.
 4. A long collision is felt far inland: old weak belts fold again (England, Houseman and Sonder 1985; Molnar and Tapponnier 1975: Tian Shan, Baikal).
 5. Old belts keep a low, broken range beside the older land. Uplands wander inland from torn coasts (Gernon 2024). Hot spots lift wide swells.
 6. Near the sea ground stays low: measured on young coasts, the highest squares of 20 km are 1100 m at 25 km, 2000 m at 55, 4000 m at 120. No square passes 6500 m.
 7. Volcanoes stand in lines where the diving plate is about 105 km deep (Syracuse and Abers 2006), on hot spots and along rifts. None grow in the middle of a collision.
 8. Beds of sand, lime and mud lie in wide saucers. Bare old basement shows far from young ranges, loose ground where land is flattest: both measured on the map of
    the world's rocks (GLiM, Hartmann and Moosdorf 2012). Hardness follows how fast each kind is worn (Moosdorf 2018).
 9. uplift is how fast the ground would rise if nothing wore it, as a mean over some million years. Sinking basins get none, ground near the limit of height hardly any.
10. Dunes, river ground and ice-worn plains are not here: later steps lay them. Tuned on the Americas only; the other half of the Earth is the proof.
"""
import numpy as np
from scipy.ndimage import maximum_filter
from world import *
try: from .s2_ground import Ground, steps
except ImportError: from s2_ground import Ground, steps

FLAT = 41.          # km: crust up to here carries no mountain
LIFT = 140.         # m a km: how much one km more of young, warm, light crust lifts the ground
LIFT_OLD = 18.      # m a km: the same in belts whose roots have grown cold and heavy (Fischer 2002)
ROOT = 130.         # million years in which a root loses 63 % of its lift
STRONG = 4900.      # m: higher no wide plateau gets, the hot crust below flows away (Tibet, Altiplano)
PEAK = 6500.        # m: higher no square of 20 km stands on the whole, single peaks do
WARM, WARM_FOR, WARM_WIDE = 680., 90., 260.    # m, million years, km: belts folded not long ago stand on a hot mantle, and so does the land behind them (Hyndman and Currie 2005)
TAPER, SIDES = 48., .35    # m a km: how steeply the front of a range rises on the whole (a wedge of pushed-together rock is that steep), and how much that differs from side to side
SHORE, INLAND = 450., 34.   # m, m a km: the highest squares of 20 km near the sea, and how much higher they may stand for every km inland (measured: 1100 m at 25 km, 2000 m at 55, 4000 m at 120)
DOME, DOME_FOR, DOME_WIDE = 1000., 30., 250.   # m, million years, km: where a land is being torn the hot mantle comes up and lifts all the country round it (Kenya, Great Basin)
OLD_TOP, OLD_FOR = 1150., 260.   # m, million years: a worn range between an old belt and the older land beside it
MANTLE = 330.       # m: how strongly the slow flow of the mantle bends whole countries up
FAR_PUSH = 1.3      # a collision is felt this many times its own length inland: old weak belts there fold again (England 1985; Tian Shan and Altai behind India)
ARC = 230.          # km from the trench to the line of volcanoes: there the diving plate is some 105 km deep (Syracuse and Abers 2006; measured 266 in the west)
FAST = 500.         # m in a million years: no cell of 20 km rises faster than about this for long
COVER = .80         # km: beds on an ordinary low piece of old land; more of it hides more of the basement
BARE = 1.8          # km: so much less far from young belts, whose sand and mud bury the land round them (measured: within 500 km a tenth is bare, beyond 2000 km half)
LOOSE = 1.1         # above this mark rivers, wind and ice still lay down loose ground; lower gives more of it


def runs(x): return 3 * np.log1p(np.exp(np.clip(x / 3, -30, 30)))      # x above 0, soft start
def top(m, s): return m / (1 + (np.maximum(m, 0) / s) ** 6) ** (1 / 6)
def bell(x, mid, wide): return np.exp(-((x - mid) / wide) ** 2)


class Signs:
    """The layers of step 1 and the distances everything below asks for."""
    def __init__(s, g, w):
        f = lambda n: w.get(n).astype('f4')
        s.T, s.A, s.base, s.push, s.torn, s.hot = map(f, ('thick', 'crust_age', 'base', 'push', 'torn', 'hot'))
        s.crust = w.get('crust') > 0; s.edge = w.get('edge'); s.land = s.base > 0; s.floor = np.where(s.crust, 9999, s.A)
        s.A = np.where(s.crust, s.A, 0)
        s.solid = s.T > 15; s.T = np.where(s.solid, g.blur(s.T, 22, s.solid), s.T); s.ground = s.crust | s.solid
        s.sea = g.far(~s.land)[0]; s.act = g.far(np.isin(s.edge, (1, 2, 3)) & (s.push > 8))[0]
        s.coll = g.far((s.edge == 1) & (s.push > 8) & s.crust)[0]


def heights(g, s, seed, chance=True):
    o = {'chance': chance}; T, A = s.T, s.A
    # 1 how high the crust floats
    front = (s.edge == 1) & (s.push > 8) & s.crust; c, i, j = g.far(front)
    long = (g.blur(np.where(front, s.push / 40, 0), 800) * 2 * np.pi * 800 ** 2 / g.dy)[i, j]; long = g.blur(long, 200)
    woken = np.exp(-(c / np.maximum(FAR_PUSH * long, 50)) ** 2) * g.blur((A < 650) * s.crust, 30) * s.crust * (A < 650)
    new = np.maximum(np.exp(-A / ROOT), woken); o['long'] = long; lift = LIFT_OLD + (LIFT - LIFT_OLD) * new
    m = top(runs(T - FLAT) * lift, STRONG) * s.ground; wide = steps(g.blur(s.ground & (s.base > -500), 180), .12, .5)
    m = g.blur(m, 15) * (.25 + .75 * wide)      # a narrow strip in the sea is worn and sinks faster than it is pushed up
    dome = DOME * np.clip(1.7 * g.blur(np.exp(-s.torn / DOME_FOR) * (s.torn < 200) * (s.T > 32) * s.crust, DOME_WIDE), 0, 1)
    warm = (g.blur(WARM * np.exp(-A / WARM_FOR) * s.crust, WARM_WIDE) * g.blur(1 - .9 * steps(A, 250, 700) * s.crust, 35) + dome) * s.ground
    o['dome'] = dome; o['root'], o['warm'], o['wide'] = m, warm, wide
    # 2 young belts get fronts, rims, tops and a taper
    young = g.blur(np.maximum(np.exp(-A / 110.), .8 * woken) * s.crust, 40); n = int(130 / g.dy)
    crest = g.blur(maximum_filter(m, (2 * n + 1, 2 * n + 1), mode=('nearest', 'wrap')), 70)
    inside = (m > .52 * np.maximum(crest, 200)) & (crest > 500) & s.land
    din = np.maximum(g.far(~inside)[0] - .5 * g.dy, 0); dout = g.far(inside)[0]; flat = steps(din, 110, 200) * steps(crest, 2200, 3600)
    taper = TAPER * np.exp(np.clip(SIDES * g.noise(seed + 24, (1000, 450)), -1.3, .5))          # one side of a plateau is a wall, another a long ramp
    wedge = np.where(inside, crest * np.minimum(din * taper / np.maximum(crest, 300), 1) ** .8 * (1 + .13 * bell(din, 85, 45) - .06 * flat), .17 * crest * np.exp(-dout / 50))
    wedge = g.blur(wedge, 12); wedge *= np.clip(g.blur(m, 220) / np.maximum(g.blur(wedge, 220), 50), .7, 1.25)
    k = np.clip(young * 1.4, 0, 1); h = m * (1 - k) + wedge * k
    # 3 worn ranges: on the young side of the line where an old belt was welded to older land
    fold = (A > 100) & (A < 620) & s.crust; dw = g.far(s.crust & (A >= 650))[0]
    rim = bell(dw + 110 * g.noise(seed + 15, (700, 300)), 140, 75) * np.clip(.55 + .9 * g.noise(seed + 16, (1000, 450)), 0, 1.6)
    block = steps(g.noise(seed + 18, (420, 210)), .55, 1.7) * steps(dw, 120, 260) * np.clip(1 + .6 * g.noise(seed + 19, (1400,)), 0, 1.6)   # in wide belts single blocks stand up, as the Harz and the Ardennes do
    worn = g.blur(OLD_TOP * np.exp(-A / OLD_FOR) * np.maximum(rim, block) * fold, 18)
    # 4 what the mantle does: uplands behind torn coasts that wander inland (Gernon 2024), swells over hot spots
    tear = (s.torn < 220) & s.crust & (g.far(~s.crust)[0] < 120)
    t = np.where(tear, g.blur(np.where(tear, s.torn, 0), 200) / np.maximum(g.blur(tear, 200), 1e-4), 0); dt, i, j = g.far(tear)
    t = t[i, j]; quiet = steps(s.act, 400, 800) * (1 - np.clip(young, 0, 1))
    wave = g.blur(np.exp(-((dt - 5. * np.maximum(t - 20, 0)) / 330) ** 2) * np.exp(-np.maximum(t - 120, 0) / 60) * quiet * s.crust, 60)
    shoulder = g.blur(np.exp(-t / 90) * bell(dt, 70, 80) * quiet, 20)
    swell = np.clip(3 * g.blur(np.exp(-s.hot / 35) * (s.hot < 200), 170), 0, 1) * (1 + .35 * g.noise(seed + 10, (500, 250)))
    luck = g.noise(seed + 5, (2600, 1300, 650), .6) if chance else 0 * T; f = .55 * luck + .9 * wave + 1.6 * swell - .2
    deep = MANTLE * (np.exp(1.1 * np.clip(f, -3, 1.9)) - .75) * s.crust; side = steps(g.noise(seed + 6, (1300, 500)), -.9, 1.1) if chance else .5
    deep = np.maximum(deep, -80) * (1 - .7 * np.exp(-s.sea / 90)); shoulder = 1200 * shoulder * side * s.land
    # 5 ranges and basins in the belts, drawn out the way the belt runs
    e, nn, clear = g.strike(g.blur(m + worn + .5 * warm, 90), 340); bend = .3 * g.noise(seed + 4, (700, 300))
    c, s_ = np.cos(bend), np.sin(bend); e, nn = e * c - nn * s_, e * s_ + nn * c
    clear = g.blur(steps(clear, .2, .75) * steps(m + 2 * worn, 150, 800), 60)
    far_ = g.grain(e, nn, seed + 1, 130, 260) * clear + g.noise(seed + 7, (150, 80)) * (1 - clear)
    near_ = g.grain(e, nn, seed + 2, 70, 100) * clear + g.noise(seed + 8, (80,)) * (1 - clear); dust = g.noise(seed + 3, (40,))
    tex = .72 * far_ + .55 * near_ + .3 * dust; tex *= .6 + .4 * np.clip(1 + g.noise(seed + 9, (500, 250)), 0, 2.2)
    tex = np.where(tex > 0, tex, -.75 * np.tanh(-tex)); rough = .22 * (1 - .85 * flat); tex *= .65 + .35 * clear
    o['band'] = g.grain(e, nn, seed + 12, 110, 500) * clear + g.noise(seed + 13, (260, 130)) * (1 - clear)
    h = h * np.clip(1 + rough * tex, .3, 1.9) + 130 * tex * steps(h, 400, 1300) * (1 - .85 * flat) + worn * np.clip(1 + .4 * tex, 0, 2)
    # 6 the pull of the load: basins in front
    sink = 3.4 * (g.blur(h, 85) * young + g.blur(h, 150) * (1 - young)) * (1 - steps(h, 100, 500)) * s.crust
    h = h - .11 * sink + .04 * np.minimum(crest, 4000) * np.exp(-dout / 60) * young * ~inside
    # the plain of step 1 already stands higher where the crust is thick: that lift is counted here, so the belts start from the land beside them
    old = s.crust & s.land & (A >= 650); plain = np.where(g.blur(old, 400) > .02, g.blur(np.where(old, s.base, 0), 400) / np.maximum(g.blur(old, 400), .02), 250)
    h = h - np.maximum(s.base - plain - 30, 0) * g.blur((A < 650) & s.crust, 30) - .7 * (1 - wide) * np.clip(s.base - 60, 0, 500)
    h = h + warm * (1 + .45 * tex * steps(warm, 150, 400)) + deep * (1 + .12 * tex) + shoulder * (1 + .35 * tex)
    o.update(young=young, inside=inside, din=din, dout=dout, crest=crest, flat=flat, worn=worn, deep=deep, shoulder=shoulder, swell=swell, tex=tex, sink=sink, woken=woken, wave=wave, h=h)
    return o


def volcanoes(g, s, o, seed):
    """Single mountains of fire: above diving sea floor, over hot spots, along rifts. Gives the map of them and how much they lift their cell."""
    r = np.random.default_rng(seed + 20); code = np.zeros((H, W), 'u1'); near = (s.edge == 2) | (s.edge == 3)
    d, i, j = g.far(near); v = g.blur(np.where(near, s.push, 0), 120)[i, j] / np.maximum(g.blur(near, 120)[i, j], 1e-3)
    soft = g.blur(s.T, 60); r0, c0 = np.meshgrid(np.arange(H), np.arange(W), indexing='ij')
    over = soft > soft[np.clip(2 * i - r0, 0, H - 1), (j + ((j - c0 + W // 2) % W - W // 2)) % W] + 1
    line = ARC + 50 * g.noise(seed + 21, (1500, 700)); gap = steps(g.noise(seed + 23, (1100,)), -1.3, -.8) if o['chance'] else 1
    arc = np.exp(-((d - line) / 28) ** 2) * gap * over * steps(v, 12, 30) * (s.T > 9)                       # the trench bends, the slab is some 105 km deep below them
    rift = (s.torn < 25) * s.crust * .16 * np.exp(-s.torn / 15) * steps(g.noise(seed + 22, (900, 400)) + 1.5 * (s.hot < 120), .2, 1.3)
    spot = np.exp(-s.hot / 4) * (s.hot < 20) * np.where(s.ground, .5, .1); back = .022 * (o['warm'] > 250) * steps(900 - s.act, 0, 500) * (.12 + .88 * steps(1000 - d, 0, 500) * over)
    isle = s.land & ~s.ground; spot = np.where(isle, np.maximum(spot, .5 * np.exp(-s.hot / 30)), spot)
    want = np.maximum.reduce([arc, rift, spot, back]) * (s.ground | isle | (s.hot < 12)); score = want * (r.random((H, W)) ** .35); score[want < .01] = 0
    order = np.argsort(-score.ravel())[:int((score > 0).sum())]; room = np.where(arc > .15, 2.3, 3.2)
    taken = np.zeros((H, W), bool); pick = []
    for q in order:
        y, x = divmod(int(q), W)
        if taken[y, x]: continue
        n = room[y, x]; k = int(n) + 1; f = g.dx[y] / g.dy; kx = min(int(k / f) + 1, 40)
        for a in range(-k, k + 1):
            for b in range(-kx, kx + 1):
                if a * a + (b * f) ** 2 <= n * n and 0 <= y + a < H: taken[y + a, (x + b) % W] = True
        if r.random() < min(1, 4 * want[y, x]): pick.append((y, x))
    y, x = np.array(pick).T if pick else (np.zeros(0, int),) * 2; luck = r.random(len(y))
    alive = (arc[y, x] > .1) & (luck < .75) | (s.hot[y, x] < 3) | (s.torn[y, x] < 6) & (luck < .5)
    code[y, x] = np.where(alive, 3, 2)
    worn = (r.random((H, W)) < .010) * (((s.hot > 8) & (s.hot < 70)) | (o['young'] > .3) & (s.act > 250) & (s.T < 45)) * (s.ground | isle)
    code = np.where((code == 0) & worn, 1, code)
    size = np.clip(r.lognormal(0, .45, (H, W)), .4, 2.2)
    lift = np.select([code == 3, code == 2, code == 1], [750 * size, 550 * size, 220 * size], 0)
    lift = lift + .35 * (np.maximum(maximum_filter(lift, 3, mode=('nearest', 'wrap')) - lift, 0)); o['arc'] = arc
    return code, lift.astype('f4')


def rising(g, s, o):
    """How fast the ground would still rise if nothing wore it down, m in a million years. Crust that is pushed together gets thicker, a seventh of that shows at the top."""
    c = steps(300 - g.far((s.edge == 1) & (s.push > 2))[0], 0, 200)
    belt = np.clip(g.blur(o['inside'] | (s.A < 30), 30) * (1 - .95 * steps(o['sink'], 200, 1200) * ~o['inside']), 0, 1) * s.ground
    grow = np.maximum(s.push, 0) * (.1 * c + .011 * (1 - c)) * belt
    grow = np.maximum(grow, .55 * o['woken'] * o['inside'])
    up = 140 * grow * (.6 + .5 * np.clip(o['h'] / np.maximum(o['crest'], 800), 0, 1.3)) * (1 + .3 * o['tex'])
    up += 45 * np.clip(g.blur((s.hot < 20), 150) * 3, 0, 1) * s.crust + .07 * o['shoulder'] * np.exp(-g.blur(np.minimum(s.torn, 200), 60) / 40) + .012 * o['worn'] + 6 * o['wave'] + .08 * o['dome'] + 3 * s.crust
    down = 30 * steps(o['sink'], .5e3, 3e3) * steps(o['young'], .3, .7) + 12 * np.exp(-s.torn / 50) * s.crust * (s.T < 32)
    return np.where(s.land | s.crust, top(up, FAST) - down, 0)


NAMES = {1: 'granite and gneiss', 2: 'folded hard rock', 3: 'sandstone', 4: 'limestone', 5: 'clay and shale', 6: 'basalt', 7: 'young lava and ash', 8: 'loose sediment', 9: 'salt and gypsum'}
HARD = np.array([.5, .74, .68, .50, .62, .36, .60, .42, .18, .10])      # by rock; the rivers' step takes ten times more for every .5 less


def rocks(g, s, o, code, seed, height=None):
    """What lies at the surface. The old basement shows where the ground was lifted and worn. Elsewhere seas and rivers laid bed over bed in wide saucers:
    sand first, then lime and mud, sand again, lime again. Where a saucer's rim was worn, the older beds come out in rings."""
    N = lambda k, *z: g.noise(seed + 40 + k, z); A, inside, tex, din, dout = s.A, o['inside'], o['tex'], o['din'], o['dout']
    z = s.base + o['deep'] if height is None else height; low = g.blur(z, 25, s.land); wide = g.blur(z, 220, s.land)
    lat = np.abs(lats(H))[:, None] * np.ones((1, W)); young = o['young'] > .35; vein = N(3, 220, 110); small = N(2, 260, 120, 60)
    belt = inside & young | (o['young'] > .5) & (o['h'] > 700)
    # thickness of the beds: one unit is about one km
    flat = g.blur((z - g.blur(z, 40, s.land)) ** 2, 60, s.land); q = np.argsort(np.argsort(flat[s.land]))
    flat[s.land] = q / max(len(q), 1); flat[~s.land] = 0      # 0 the flattest land there is, 1 the roughest
    far = BARE * steps(np.log(np.maximum(dout, 1) / 600), 0, 1.5)                            # no young range near enough to send sand and mud
    lifted = .3 * steps(wide, 600, 1500) + .0009 * np.clip(z - wide, -400, 900) + 1.1 * np.clip(o['worn'] / 350, 0, 1.5)      # high ground was worn down to the basement
    sunk = .7 * np.exp(-(np.maximum(low, 0) / 130) ** 2) + 1.1 * np.clip((36 - s.T) / 8, 0, 1) * (s.torn < 400) + .5 * steps(o['sink'], 300, 2500)
    cover = COVER + .65 * N(1, 2400, 1200) + .10 * small - far - lifted + sunk
    # beds: which one is on top goes by how many are left; lime needs warm shallow seas, mud and sand come from mountains near by
    lime = N(4, 2000, 900) - np.maximum(lat - 40, 0) / 25; sand = N(6, 2000, 900) + .8 * np.exp(-dout / 500)
    a = .22 * np.tanh(lime); b = .15 * np.tanh(sand)
    bed = np.select([cover < .28 + b, cover < .72 + a, cover < 1.05 - b, cover < 1.45 + b - a, cover < 1.95 + a], [3, 4, 5, 3, 4], 5)
    loose = 1.4 * np.exp(-flat / .12) + .8 * np.exp(-flat / .5) + .5 * np.exp(-(np.maximum(low, 0) / 110) ** 2) + .5 * steps(o['sink'], 500, 3000) + .55 * N(8, 1700, 800) + .10 * small
    salt = (N(10, 260, 120) > 1.65) & (lat < 42) & (lat > 8) & (cover > .7) & ((s.torn < 300) | (o['sink'] > 400) | (low < 150))
    bed = np.where(salt, 9, np.where(loose > LOOSE, 8, bed))
    # basement: granite and gneiss, with belts of folded rock that were squeezed in between
    band = o['band']
    base = np.where(A > 650, np.where(.6 * band + .3 * vein + .75 * N(12, 1100, 450) > .75, 2, 1), np.where(vein + .3 * band > .75, 1, 2))
    # young belts: folded beds at the front, hard rock inside, granite below the old line of volcanoes, basins between the ranges
    mix = band + .35 * vein; f = mix + .5 * lime; front = np.select([f > .35, f > -.45, f > -1.1], [4, 3, 5], 4)
    core = np.select([mix > 1.25, mix > .4, mix > -.35, mix > -.9], [1, 2, 3, 5], 4); core = np.where(tex < -.55, 8, core)
    plate = np.select([mix > 1.5, mix > .95, mix > .3, mix > -.5], [1, 2, 4, 3], 5); plate = np.where(tex < -.45, 8, plate)
    batho = (o['arc'] > .05) | (bell(s.act, 200, 70) * (s.T > 30) > .6)
    fold = np.where(din < 75 + 45 * N(11, 900), front, np.where(o['flat'] > .5, plate, core))
    fold = np.where(batho & (mix > -.3), 1, fold)
    rock = np.where(belt, fold, np.where((cover > 0) | (loose > LOOSE), bed, base))                # river ground, wind-blown sand and old lake beds lie on bare basement too
    # lava: old floods over hot spots and torn land, young lava and ash round the volcanoes
    field = np.exp(-np.minimum(s.hot, 400) / 500) * g.blur(s.hot < 300, 80) > .42 + .12 * vein + .06 * small
    rock = np.where(field & (s.hot < 300) & s.crust, 6, rock); d = g.far(s.edge == 2)[0]
    ash = steps(1100 - d, 0, 800) * steps(d, 120, 260) * np.exp(-A / 120) * s.crust * (s.T > 30)
    rock = np.where((ash > .15) & (.9 * vein + .3 * small + .7 * N(13, 700) > 2.2 - 1.6 * ash), np.where(vein > small, 7, 6), rock) if (ash > .1).any() else rock
    fire = g.blur((code >= 2) * 1., 26) * 2 * np.pi * (26 / g.dy) ** 2
    rock = np.where((fire > .62 + .15 * vein + .1 * small) & s.ground, np.where((s.hot < 30) | (s.torn < 30), 6, 7), rock)
    rock = np.where((s.torn < 22) & s.crust & (rock != 6), 8, rock)
    rock = np.where(s.land, np.where(s.ground, rock, np.where(code >= 2, 7, 6)), np.where(s.ground & s.crust, 8, np.where(s.floor < 35, 6, 8))).astype('u1')
    hard = HARD[rock] - .10 * np.clip(o['young'], 0, 1) * inside + .05 * (A > 1500) * (rock <= 2) + .03 * np.clip(vein, -2, 2)
    return rock, np.clip(hard, .03, .97), cover


def run(w, seed=None, height=None):
    g = Ground(w); s = Signs(g, w); seed = seed if seed is not None else 11 + sum(map(ord, w.name))
    o = heights(g, s, seed, chance=w.name not in ('earth', 'mirror')); code, lift = volcanoes(g, s, o, seed)
    h = o['h'] + lift * s.land
    cap = (SHORE + INLAND * np.maximum(s.sea - .5 * g.dy, 0)) * np.clip(.76 + .26 * g.noise(seed + 17, (700, 300)), .3, 1.1) * (.4 + .6 * o['wide']) + lift
    h = np.where(h > .5 * cap, .5 * cap + .5 * cap * np.tanh((h - .5 * cap) / (.5 * cap)), h)
    raw = np.where(s.land, np.maximum(top(s.base + h, PEAK), 3 + .15 * np.minimum(s.sea, 300)), np.where(lift > 0, np.minimum(s.base + lift * 1.2, np.minimum(s.base * .3, -15)), s.base))
    up = rising(g, s, o) * (1 - .94 * steps(g.blur(raw, 30), 2600, 5400))   # high ground spreads under its own weight instead of growing on
    rock, hard, beds = rocks(g, s, o, code, seed, height)
    o.update(raw=raw, up=up, rock=rock, hard=hard, beds=beds, code=code)
    w.put('raw', raw); w.put('uplift', up); w.put('rock', rock); w.put('hard', hard); w.put('volcano', code); return o
