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
