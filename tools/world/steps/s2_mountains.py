"""Step 2, third draft."""
import time
import numpy as np
from scipy.ndimage import maximum_filter
from world import *
try: from .s2_ground import Ground, steps
except ImportError: from s2_ground import Ground, steps

FLAT = 41.          # km: crust up to here carries no mountain
LIFT = 140.         # m a km: how much one km more of young, warm, light crust lifts the ground
LIFT_OLD = 12.      # m a km: the same in belts whose roots have grown cold and heavy (Fischer 2002)
ROOT = 130.         # million years in which a root loses 63 % of its lift
STRONG = 4900.      # m: higher no wide plateau gets, the hot crust below flows away (Tibet, Altiplano)
WARM, WARM_FOR, WARM_WIDE = 620., 90., 260.    # m, million years, km: belts folded not long ago stand on a hot mantle, and so does the land behind them (Hyndman and Currie 2005)
TAPER = 48.         # m a km: how steeply the front of a range rises on the whole (a wedge of pushed-together rock is that steep)
SHORE = 1500.       # m: nothing stands higher right at the sea
OLD_TOP, OLD_FOR = 1250., 260.   # m, million years: a worn range between an old belt and the older land beside it
MANTLE = 330.       # m: how strongly the slow flow of the mantle bends whole countries up
FAR_PUSH = 1100.    # km: how far inland a collision wakes old weak belts (Tian Shan)


def runs(x): return 3 * np.log1p(np.exp(np.clip(x / 3, -30, 30)))      # x above 0, soft start
def top(m, s): return m / (1 + (np.maximum(m, 0) / s) ** 6) ** (1 / 6)
def bell(x, mid, wide): return np.exp(-((x - mid) / wide) ** 2)


class Signs:
    """The layers of step 1 and the distances everything below asks for."""
    def __init__(s, g, w):
        f = lambda n: w.get(n).astype('f4'); s.T, s.A, s.base, s.push, s.torn, s.hot = map(f, ('thick', 'crust_age', 'base', 'push', 'torn', 'hot')); s.crust = w.get('crust') > 0; s.edge = w.get('edge'); s.land = s.base > 0; s.floor = np.where(s.crust, 9999, s.A); s.A = np.where(s.crust, s.A, 0)
        s.solid = s.T > 15; s.T = np.where(s.solid, g.blur(s.T, 22, s.solid), s.T); s.ground = s.crust | s.solid; s.sea = g.far(~s.land)[0]; s.act = g.far(np.isin(s.edge, (1, 2, 3)) & (s.push > 8))[0]; s.coll = g.far((s.edge == 1) & (s.push > 8) & s.crust)[0]


def heights(g, s, seed, chance=True):
    o = {}; T, A = s.T, s.A
    # 1 how high the crust floats
    woken = np.exp(-(s.coll / FAR_PUSH) ** 2) * (A < 650) * s.crust; new = np.maximum(np.exp(-A / ROOT), .6 * woken); lift = LIFT_OLD + (LIFT - LIFT_OLD) * new; m = top(runs(T - FLAT) * lift, STRONG) * s.ground; m = g.blur(m, 15)
    warm = g.blur(WARM * np.exp(-A / WARM_FOR) * s.crust, WARM_WIDE) * s.ground; o['root'], o['warm'] = m, warm
    # 2 young belts get fronts, rims, tops and a taper
    young = g.blur(np.maximum(np.exp(-A / 110.), .8 * woken) * s.crust, 40); n = int(130 / g.dy); crest = g.blur(maximum_filter(m, (2 * n + 1, 2 * n + 1), mode=('nearest', 'wrap')), 70); inside = (m > .52 * np.maximum(crest, 200)) & (crest > 500) & s.land
    din = np.maximum(g.far(~inside)[0] - .5 * g.dy, 0); dout = g.far(inside)[0]; flat = steps(din, 110, 200) * steps(crest, 2200, 3600)
    wedge = np.where(inside, crest * np.minimum(din * TAPER / np.maximum(crest, 300), 1) ** .8 * (1 + .13 * bell(din, 85, 45) - .06 * flat), .16 * crest * np.exp(-dout / 35)); wedge = g.blur(wedge, 12); wedge *= np.clip(g.blur(m, 220) / np.maximum(g.blur(wedge, 220), 50), .7, 1.25)
    k = np.clip(young * 1.4, 0, 1); h = m * (1 - k) + wedge * k
    # 3 worn ranges: on the young side of the line where an old belt was welded to older land
    fold = (A > 100) & (A < 620) & s.crust; dw = g.far(s.crust & (A >= 650))[0]; worn = g.blur(OLD_TOP * np.exp(-A / OLD_FOR) * bell(dw, 95, 60) * fold, 18)
    # 4 what the mantle does: uplands behind torn coasts that wander inland (Gernon 2024), swells over hot spots
    tear = (s.torn < 220) & s.crust & (g.far(~s.crust)[0] < 120); t = np.where(tear, g.blur(np.where(tear, s.torn, 0), 200) / np.maximum(g.blur(tear, 200), 1e-4), 0); dt, i, j = g.far(tear); t = t[i, j]; quiet = steps(s.act, 400, 800)
    wave = g.blur(np.exp(-((dt - 5. * np.maximum(t - 20, 0)) / 330) ** 2) * np.exp(-np.maximum(t - 120, 0) / 60) * quiet * s.crust, 60); shoulder = g.blur(np.exp(-t / 90) * bell(dt, 70, 80) * quiet, 20)
    swell = np.clip(3 * g.blur(np.exp(-s.hot / 35) * (s.hot < 200), 170), 0, 1) * (1 + .35 * g.noise(seed + 10, (500, 250))); luck = g.noise(seed + 5, (2600, 1300, 650), .6) if chance else 0 * T; f = .55 * luck + .9 * wave + 1.6 * swell - .2
    deep = MANTLE * (np.exp(1.1 * np.clip(f, -3, 1.9)) - .75) * s.crust; side = steps(g.noise(seed + 6, (1300, 500)), -.9, 1.1) if chance else .5
    deep = np.maximum(deep, -80) * (1 - .7 * np.exp(-s.sea / 90)); shoulder = 1200 * shoulder * side * s.land
    # 5 ranges and basins in the belts, drawn out the way the belt runs
    e, nn, clear = g.strike(g.blur(m + worn + warm, 90), 260); bend = .5 * g.noise(seed + 4, (700, 300)); c, s_ = np.cos(bend), np.sin(bend); e, nn = e * c - nn * s_, e * s_ + nn * c; clear = g.blur(steps(clear, .2, .75), 60)
    far_ = g.grain(e, nn, seed + 1, 130, 260) * clear + g.noise(seed + 7, (150, 80)) * (1 - clear); near_ = g.grain(e, nn, seed + 2, 70, 100) * clear + g.noise(seed + 8, (80,)) * (1 - clear); dust = g.noise(seed + 3, (40,))
    tex = .72 * far_ + .55 * near_ + .3 * dust; tex *= .65 + .35 * np.clip(1 + g.noise(seed + 9, (500, 250)), 0, 2.2); tex = np.where(tex > 0, tex, -.75 * np.tanh(-tex)); rough = .26 * (1 - .72 * flat); o['band'] = g.grain(e, nn, seed + 12, 110, 500) * clear + g.noise(seed + 13, (260, 130)) * (1 - clear)
    h = h * np.clip(1 + rough * tex, .3, 1.9) + 130 * tex * steps(h, 200, 900) * (1 - .7 * flat) + worn * np.clip(1 + .4 * tex, 0, 2)
    # 6 the pull of the load: basins in front
    sink = 3.4 * (g.blur(h, 85) * young + g.blur(h, 150) * (1 - young)) * (1 - steps(h, 100, 500)) * s.crust; h = h - .05 * sink + .05 * np.minimum(crest, 4000) * np.exp(-dout / 45) * young * ~inside
    h = h + warm * (1 + .35 * tex * steps(warm, 150, 400)) + deep * (1 + .12 * tex) + shoulder * (1 + .35 * tex)
    o.update(young=young, inside=inside, din=din, dout=dout, crest=crest, flat=flat, worn=worn, deep=deep, shoulder=shoulder, swell=swell, tex=tex, sink=sink, woken=woken, wave=wave, h=h); return o


def volcanoes(g, s, o, seed):
    """Single mountains of fire: above diving sea floor, over hot spots, along rifts. Gives the map of them and how much they lift their cell."""
    r = np.random.default_rng(seed + 20); code = np.zeros((H, W), 'u1'); near = (s.edge == 2) | (s.edge == 3); d, i, j = g.far(near); v = g.blur(np.where(near, s.push, 0), 120)[i, j] / np.maximum(g.blur(near, 120)[i, j], 1e-3); soft = g.blur(s.T, 60); r0, c0 = np.meshgrid(np.arange(H), np.arange(W), indexing='ij')
    over = soft > soft[np.clip(2 * i - r0, 0, H - 1), (j + ((j - c0 + W // 2) % W - W // 2)) % W] + 1; line = 205 + 45 * g.noise(seed + 21, (1500, 700)); arc = np.exp(-((d - line) / 28) ** 2) * over * steps(v, 12, 30) * (s.T > 9)                       # the trench bends, the slab is some 105 km deep below them
    rift = (s.torn < 25) * s.crust * .12 * np.exp(-s.torn / 15); spot = np.exp(-s.hot / 4) * (s.hot < 20) * .5; back = .02 * (o['warm'] > 250) * steps(900 - s.act, 0, 500)
    want = np.maximum.reduce([arc, rift, spot, back]) * s.ground; score = want * (r.random((H, W)) ** .35); score[want < .01] = 0; order = np.argsort(-score.ravel())[:int((score > 0).sum())]; gap = np.where(arc > .15, 2.3, 3.2)
    taken = np.zeros((H, W), bool); pick = []
    for q in order:
        y, x = divmod(int(q), W)
        if taken[y, x]: continue
        n = gap[y, x]; k = int(n) + 1; f = g.dx[y] / g.dy; kx = min(int(k / f) + 1, 40)
        for a in range(-k, k + 1):
            for b in range(-kx, kx + 1):
                if a * a + (b * f) ** 2 <= n * n and 0 <= y + a < H: taken[y + a, (x + b) % W] = True
        if r.random() < min(1, 4 * want[y, x]): pick.append((y, x))
    y, x = np.array(pick).T if pick else (np.zeros(0, int),) * 2; luck = r.random(len(y)); alive = (arc[y, x] > .1) & (luck < .75) | (s.hot[y, x] < 3) | (s.torn[y, x] < 6) & (luck < .5); code[y, x] = np.where(alive, 3, 2)
    worn = (r.random((H, W)) < .010) * (((s.hot > 8) & (s.hot < 70)) | (o['young'] > .3) & (s.act > 250) & (s.T < 45)) * s.ground; code = np.where((code == 0) & worn, 1, code)
    size = np.clip(r.lognormal(0, .45, (H, W)), .4, 2.2); lift = np.select([code == 3, code == 2, code == 1], [750 * size, 550 * size, 220 * size], 0); lift = lift + .35 * (np.maximum(maximum_filter(lift, 3, mode=('nearest', 'wrap')) - lift, 0)); o['arc'] = arc; return code, lift.astype('f4')


def rising(g, s, o):
    """How fast the ground would still rise if nothing wore it down, m in a million years. Crust that is pushed together gets thicker, a seventh of that shows at the top."""
    c = steps(300 - g.far((s.edge == 1) & (s.push > 2))[0], 0, 200); belt = np.clip(g.blur(s.A < 30, 40) + o['inside'] * .5, 0, 1) * s.ground; grow = np.maximum(s.push, 0) * (.1 * c + .011 * (1 - c)) * belt
    grow = np.maximum(grow, .55 * o['woken'] * o['inside']); up = 140 * grow * (.6 + .5 * np.clip(o['h'] / np.maximum(o['crest'], 800), 0, 1.3)) * (1 + .3 * o['tex'])
    up += 45 * np.clip(g.blur((s.hot < 20), 150) * 3, 0, 1) * s.crust + .07 * o['shoulder'] * np.exp(-g.blur(np.minimum(s.torn, 200), 60) / 40) + .012 * o['worn'] + 6 * o['wave'] + 3 * s.crust
    down = 30 * steps(o['sink'], .5e3, 3e3) * steps(o['young'], .3, .7) + 12 * np.exp(-s.torn / 50) * s.crust * (s.T < 32); return np.where(s.land | s.crust, up - down, 0)


NAMES = {1: 'granite and gneiss', 2: 'folded hard rock', 3: 'sandstone', 4: 'limestone', 5: 'clay and shale', 6: 'basalt', 7: 'young lava and ash', 8: 'loose sediment', 9: 'salt and gypsum'}
HARD = np.array([.5, .74, .68, .50, .62, .36, .60, .42, .18, .10])      # by rock; the rivers' step takes ten times more for every .5 less


def rocks(g, s, o, code, seed, height=None):
    """What lies at the surface. Basement shows where the ground was lifted and worn; where it was low, old shallow seas and rivers have laid their beds over it."""
    N = lambda k, *z: g.noise(seed + 40 + k, z); A = s.A; z = s.base + o['deep'] if height is None else height; low = g.blur(z, 30, s.land); wide = g.blur(z, 250, s.land); tex, band, din, dout = o['tex'], o['band'], o['din'], o['dout']; lat = np.abs(lats(H))[:, None] * np.ones((1, W)); inside = o['inside'] & (o['young'] > .35)
    # thickness of the beds on top of the basement, km
    thin = np.clip((36 - s.T) / 8, 0, 1.5) * (s.torn < 400); beds = .75 * N(1, 1400, 600) + .35 * N(2, 300, 150) + 1.1 * steps(-low, -420, -60) - .0011 * np.maximum(low - 500, 0) - .9 * np.clip(o['worn'] / 350, 0, 1.5) + .7 * o['sink'] / 1000 + 1.2 * thin - .35 * (A > 1500) + .25 * ((A < 650) & (A > 100)) + .15
    # basement
    vein = N(3, 220, 110); rock = np.where(A > 650, np.where(band + .5 * vein > 1.15, 2, 1), np.where(vein + .3 * band > .75, 1, 2))
    # young belts: folded beds at the front, hard rock inside, granite below the line of volcanoes
    mix = band + .35 * vein; front = np.select([mix > .55, mix > -.25, mix > -.9], [4, 3, 5], 4); core = np.select([mix > .85, mix > -.55, mix > -1.1], [1, 2, 3], 5); plate = np.select([mix > .9, mix > .25, mix > -.35, mix > -1.], [1, 2, 4, 3], 5); batho = (o['arc'] > .05) | (bell(s.act, 200, 70) * (s.T > 30) > .6)
    belt = np.where(din < 95 + 30 * vein, front, np.where(o['flat'] > .5, plate, core)); belt = np.where(batho & (mix > -.2), 1, belt); rock = np.where(inside | (o['young'] > .5) & (o['h'] > 600), belt, rock)
    # beds: lime in warm shallow seas, sand near the mountains that shed it, clay further out, loose ground where rivers still lay down
    lime = N(4, 900, 400) + .5 * N(5, 200) - np.maximum(lat - 38, 0) / 22 + .15; sand = N(6, 700, 300) + .5 * N(7, 200) + .8 * np.exp(-dout / 400); bed = np.where(lime > .75, 4, np.where(sand > .25, 3, 5)); fresh = .9 * steps(o['sink'], 300, 2500) + 1.1 * steps(-low, -260, -20) + .5 * steps(-wide, -300, -60) + .55 * N(8, 800, 350) + .25 * N(9, 150) + .5 * (s.torn < 30) + .35 * steps(beds, 1, 2.2)
    bed = np.where(fresh > 1.25, 8, bed); salt = (N(10, 260, 120) > 1.7) & (lat < 42) & (lat > 8) & (beds > .8) & ((s.torn < 300) | (o['sink'] > 400) | (low < 150)); bed = np.where(salt, 9, bed)
    rock = np.where((beds > 0) & ~(inside & (o['flat'] < .5)) & ~((o['h'] > 900) & (o['young'] > .5)), bed, rock); rock = np.where(inside & (o['flat'] > .5) & (tex < -.45), 8, rock)
    # lava
    field = g.blur(s.hot < 300, 45) * np.exp(-np.minimum(s.hot, 400) / 500) > .3 + .12 * vein; rock = np.where(field & (s.hot < 300) & s.crust, 6, rock); fire = g.blur((code >= 2) * 1., 26) * 2 * np.pi * (26 / g.dy) ** 2; rock = np.where((fire > .62 + .15 * vein) & s.ground, np.where((s.hot < 30) | (s.torn < 30), 6, 7), rock)
    rock = np.where(s.land, np.where(s.ground, rock, np.where(code >= 2, 7, 6)), np.where(s.ground & s.crust, 8, np.where(s.floor < 35, 6, 8))).astype('u1')
    hard = HARD[rock] - .10 * np.clip(o['young'], 0, 1) * inside + .05 * (A > 1500) * (rock <= 2) + .03 * np.clip(vein, -2, 2); return rock, np.clip(hard, .03, .97), beds


def run(w, seed=None, height=None):
    g = Ground(w); s = Signs(g, w); seed = seed if seed is not None else 11 + sum(map(ord, w.name)); o = heights(g, s, seed, chance=w.name not in ('earth', 'mirror')); code, lift = volcanoes(g, s, o, seed); h = o['h'] + lift * s.land
    cap = SHORE + TAPER * np.maximum(s.sea - g.dy, 0) + lift; h = np.where(h > .6 * cap, .6 * cap + .4 * cap * np.tanh((h - .6 * cap) / (.4 * cap)), h)
    raw = np.where(s.land, np.maximum(s.base + h, 3 + .15 * s.sea), np.where(lift > 0, np.minimum(s.base + lift * 1.2, np.minimum(s.base * .3, -15)), s.base)); up = rising(g, s, o); rock, hard, beds = rocks(g, s, o, code, seed, height); o.update(raw=raw, up=up, rock=rock, hard=hard, beds=beds, code=code)
    w.put('raw', raw); w.put('uplift', up); w.put('rock', rock); w.put('hard', hard); w.put('volcano', code); return o
