"""What one sees of a shop's inside from further away than it is drawn (village.gd: SEEN): behind every door and hatch a dark niche with boards on its back wall, and on them
what this shop sells, as plain blocks. The lamps light it in the evening like the real room."""
import numpy as np

from houses import up3
from shapes import ONE, quad, slab

DEEP = 1.7
SELLS = dict(                                                      # stuffs of what stands on the boards, how wide and high it is, how much of the board is full
    butcher=(('cloth:cream', 'cloth:red', 'clay:pumpkin', 'cloth:ochre'), .20, .30, .55),
    grocery=(('clay:pumpkin', 'green', 'clay', 'cloth:ochre', 'cloth:red', 'sack', 'green:leaf', 'wicker'), .24, .24, .85),
    gear=(('copper', 'iron', 'copper', 'copper:dark', 'iron', 'clay'), .34, .30, .70))


def niche(p, name, h):
    goods, wide, tall, full = SELLS[name]
    g = np.random.default_rng(len(name) * 7)
    w, d = np.array(h['inside']) / 2
    lit = lambda f, warm=.0: ONE * [f, 1, 1, 1] + [0, 0, 0, warm]
    for o in h['openings']:
        if o['kind'] not in ('door', 'gate', 'hatch', 'window', 'loft'):
            continue
        side = o['side']
        put = {'front': lambda x, y, z: up3(x, y, d - z), 'back': lambda x, y, z: up3(x, y, z - d), 'right': lambda x, y, z: up3(w - z, y, x), 'left': lambda x, y, z: up3(z - w, y, x)}[side]
        turn = 0. if side in ('front', 'back') else np.pi / 2
        a, b, low, high = o['from'] - .5, o['to'] + .5, (0. if o['low'] < 1.2 else o['low'] - .4), o['high'] + .25
        deep = DEEP * (1.5 if o['kind'] == 'gate' else 1.)
        mid = put((a + b) / 2, (low + high) / 2, deep / 2)
        k = 1. if o['kind'] in ('door', 'gate', 'hatch') else .6
        for e, c in (([(a, low, deep), (b, low, deep), (b, high, deep), (a, high, deep)], (.20, .20, .13, .13)), ([(a, low, -.1), (b, low, -.1), (b, low, deep), (a, low, deep)], (.62, .62, .22, .22)),
                     ([(a, high, -.1), (b, high, -.1), (b, high, deep), (a, high, deep)], (.16, .16, .08, .08)), ([(a, low, -.1), (a, low, deep), (a, high, deep), (a, high, -.1)], (.40, .20, .13, .26)),
                     ([(b, low, -.1), (b, low, deep), (b, high, deep), (b, high, -.1)], (.40, .20, .13, .26))):
            e = np.array([put(*q) for q in e])
            uv = np.array([[0, 0], [b - a, 0], [b - a, high - low], [0, high - low]]) * .5
            quad(p['wood:dark'], e, uv, np.stack([lit(f * k) for f in c]), mid - e.mean(0))
        if o['kind'] in ('window', 'loft'):
            continue
        for y in np.arange(low + .75, high - .35, .62):
            slab(p['beam'], put((a + b) / 2, y, deep - .14), [b - a - .1, .05, .30], turn, lit(.42))
            for x in np.arange(a + .22, b - .2, wide * 1.18):
                if g.random() < full:
                    t = tall * g.uniform(.6, 1.15)
                    slab(p[goods[g.integers(len(goods))]], put(x, y + .025 + t / 2, deep - .16), [wide * g.uniform(.75, 1.), t, .2], turn, lit(g.uniform(.38, .56)))


def home(p, m, out, wide, high, door=False, seed=0):
    """a home's window or door from afar: a small lit room behind the glass, with a lamp, a board with crocks on its back wall and a curtain. Everything wears the dye 'room': it goes dark
    when everybody sleeps. m: the middle of the glass, out: the way out"""
    m, out = np.asarray(m, float), np.asarray(out, float)
    g = np.random.default_rng(int(abs(m[0] * 97 + m[1] * 31 + m[2] * 57)) + seed)
    side = np.cross([0, 1., 0], out)
    put = lambda x, y, z: m + side * x + up3(0, y, 0) - out * z
    turn = np.arctan2(-side[2], side[0])
    a, b, low, high_ = -wide / 2 - .30, wide / 2 + .30, -high / 2 - (0. if door else .28), high / 2 + .30
    deep, near = 1.7, .03
    lit = lambda f, warm: ONE * [f, 1, 1, 0] + [0, 0, 0, warm]
    lamp = np.array([a + (.28 if g.random() < .5 else .72) * (b - a), high * (.24 if not door else .3), .85])      # where its lamp hangs
    mid = put((a + b) / 2, (low + high_) / 2, deep / 2)
    def wall_(q, stuff, f):
        q = np.array(q, float)                                     # brighter where the lamp is near
        n = 5
        s, t = np.meshgrid(np.linspace(0, 1, n), np.linspace(0, 1, n))
        P = q[0] * ((1 - s) * (1 - t))[..., None] + q[1] * (s * (1 - t))[..., None] + q[2] * (s * t)[..., None] + q[3] * ((1 - s) * t)[..., None]
        warm = f * .50 / (.35 + ((P - lamp) ** 2).sum(-1))
        V = np.array([[put(*e) for e in r] for r in P])
        L, H = np.linalg.norm(q[1] - q[0]), np.linalg.norm(q[3] - q[0])
        for i in range(n - 1):
            for j in range(n - 1):
                k = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]
                quad(p[stuff], [V[e] for e in k], [[s[e] * L / 2, -t[e] * H / 2] for e in k], np.array([[.16, 0, 0, min(warm[e], .85)] for e in k]), mid - V[i, j])
    wall_([(a, low, deep), (b, low, deep), (b, high_, deep), (a, high_, deep)], 'plaster:room', 1.)
    wall_([(a, low, near), (a, low, deep), (a, high_, deep), (a, high_, near)], 'plaster:room', 1.)
    wall_([(b, low, near), (b, low, deep), (b, high_, deep), (b, high_, near)], 'plaster:room', 1.)
    wall_([(a, low, near), (b, low, near), (b, low, deep), (a, low, deep)], 'wood:room', .9)
    wall_([(a, high_, near), (b, high_, near), (b, high_, deep), (a, high_, deep)], 'wood:room', .7)
    slab(p['glow:room'], put(*lamp), [.10, .13, .10], turn, ONE)
    slab(p['iron:room'], put(lamp[0], lamp[1] + .09, lamp[2]), [.14, .03, .14], turn, lit(.2, .1))
    slab(p['iron:room'], put(lamp[0], (lamp[1] + .1 + high_) / 2, lamp[2]), [.015, high_ - lamp[1] - .1, .015], turn, lit(.1, .1))
    y = -high * .16                                      # a board with crocks and folded things
    slab(p['wood:room'], put((a + b) / 2, y, deep - .13), [b - a - .06, .04, .24], turn, lit(.2, .30))
    x = a + .16
    while x < b - .14:
        t = g.uniform(.10, .24)
        slab(p[('clay:room', 'copper:room', 'cloth:room', 'clay:room')[g.integers(4)]], put(x, y + .02 + t / 2, deep - .14), [g.uniform(.10, .18), t, .14], turn + g.uniform(-.2, .2), lit(.2, g.uniform(.22, .42)))
        x += g.uniform(.20, .42)
    if not door and wide > .5:                                     # half a curtain close behind the glass
        e = 1 if g.random() < .5 else -1
        x = e * .40 * wide
        slab(p['cloth:room'], put(x, .02 * high, near + .10), [.20 * wide, high * .98, .02], turn, lit(.25, .22))

