"""Where everything lies in the land of the stone towers: a slow river in two bends, the way beside it, and the towers. Metres, x to the east, z to the south.
The river comes from the north. Its outer bends eat into the rock, as real rivers do: there stand the cliffs and there the way goes under the rock.
On its inner bends it drops its stones: there lie the gravel banks, the landing and the camp under the great fig."""
import numpy as np

from landkit import FAR, NEAR, at, curve, line_far, noise, smin, step, table

RIVER = curve([(520, -2100), (330, -1650), (250, -1250), (-60, -930), (-190, -640), (-40, -430), (52, -318), (90, -215), (90, -130), (45, -36), (-28, 38), (-64, 104), (-50, 172), (26, 250), (128, 338), (240, 520),
               (190, 760), (-20, 980), (-120, 1240), (60, 1560), (330, 1800), (420, 2100)], 2.)
HALF = np.interp(np.arange(len(RIVER)), np.linspace(0, len(RIVER) - 1, 9), [44, 40, 42, 34, 31, 32, 40, 44, 46])          # half as wide as the water is
WAY = curve([(-86, -268), (-72, -238), (-46, -205), (-10, -176), (18, -146), (22, -112), (4, -72), (-32, -30), (-72, 10), (-98, 46), (-107, 80), (-108, 112), (-106, 142), (-107, 170), (-104, 189), (-95, 201), (-84, 201), (-74, 192.5),
             (-24, 157), (-10, 149), (14, 146), (46, 156), (72, 186), (88, 226), (98, 272)], 1.)
FIG = np.array([42., -142.])                                  # the great tree over the camp
CAMP = np.array([32., -120.])                                 # where the cart stands
LAND = np.array([55., -104.])                                 # the steps down to the water
FERRY = np.array([(-79., 196.), (-19., 153.5)])                # the floating bridge, from bank to bank
HOLLOW = np.array([(-107.5, 66.), (-108., 112.), (-106., 158.)])      # the way under the rock: from here to there
MOON = np.array([104., 27., 57.])                              # x, z and height of the hole in the hill
THROUGH = np.array([.655, .20, -.728])                         # the way through it, a little upwards: there stands the morning sun when it shines through

# a tower: its domes (x, z, half as wide, high, how round from above, which way it is long, how it leans, how steep its sides stay), then the sides that have fallen off
# (which way they look in degrees, how far from the first dome, how much the wall leans out in 1)
TOWERS = {
    'hollow': dict(domes=[(-150, 112, 66, 120, .84, 86, (-.04, .03), 3.6), (-180, 50, 34, 80, .9, 20, (.02, -.03), 2.8), (-186, 172, 34, 66, .9, 60, (0, .04), 2.6)],
                   cuts=[(1, 50.5, .02), (206, 50, .05)], seed=11),
    'painted': dict(domes=[(170, -168, 50, 142, .80, 78, (.03, .02), 4.2), (192, -112, 36, 96, .9, 30, (.05, 0), 3.0), (198, -222, 33, 84, .85, 0, (0, -.03), 2.6), (150, -204, 22, 58, .9, 0, (0, 0), 2.5)],
                    cuts=[(182, 42, .02), (262, 47, .04)], seed=23),
    'moon': dict(domes=[(106, 29, 66, 101, .33, 42, (0, 0), 3.8), (154, 72, 31, 66, .9, 10, (.05, .04), 2.6), (66, 4, 21, 47, .9, 0, (0, 0), 2.6)],
                 cuts=[], seed=37),
    'west': dict(domes=[(-150, -70, 44, 156, .86, 30, (-.06, -.03), 3.9), (-118, -104, 27, 84, .9, 80, (.03, 0), 2.7), (-196, -28, 34, 92, .9, 0, (-.03, .05), 2.7), (-146, -30, 22, 62, .9, 0, (0, 0), 2.5)],
                 cuts=[(352, 38, .03), (100, 41, .04)], seed=41),
    'north': dict(domes=[(-172, -224, 40, 112, .88, 120, (.02, .03), 3.1), (-222, -176, 36, 88, .9, 40, (0, 0), 2.6), (-146, -204, 21, 56, .9, 0, (0, 0), 2.5)], cuts=[(35, 36, .03)], seed=53),
    'south': dict(domes=[(178, 176, 40, 126, .84, 100, (.02, -.04), 3.7), (214, 220, 34, 82, .9, 20, (0, .03), 2.7), (222, 134, 28, 66, .9, 50, (.03, 0), 2.5), (154, 206, 20, 52, .9, 0, (0, 0), 2.5)], cuts=[(200, 35, .03)], seed=61),
    'gate': dict(domes=[(44, 372, 33, 98, .86, 120, (-.02, -.02), 3.4), (8, 398, 27, 62, .9, 20, (0, 0), 2.7)], cuts=[(300, 30, .03)], seed=71),
    'elder': dict(domes=[(-66, 300, 38, 132, .8, 10, (.03, .02), 3.8), (-118, 268, 31, 86, .9, 70, (-.03, 0), 2.8), (-34, 312, 20, 60, .9, 0, (0, 0), 2.6)], cuts=[(300, 34, .03)], seed=83),
}


def half_at(s):
    return np.interp(s / 2., np.arange(len(HALF)), HALF)


def river(p):
    """how far a place is from the water's edge (negative: in it), and where along the river"""
    d, s, side = line_far(p, RIVER)
    return d - half_at(s) + 4.5 * noise(p, 46, 201, 3), s, side


def far_towers(seed=5):
    """the towers further out, in crowds as the real ones stand: many shoulders, few peaks, none like the other. They keep off the river and off the two ways out"""
    g = np.random.default_rng(seed)
    out, here = {}, [(d[0], d[1], d[2]) for t in TOWERS.values() for d in t['domes']]
    ways = [np.array([(-86, -268), (-190, -520), (-330, -900), (-420, -1500)], float), np.array([(98, 272), (160, 420), (420, 700), (620, 1300)], float)]
    tries = 0
    while len(out) < 64 and tries < 30000:
        tries += 1
        a, r = g.random() * 2 * np.pi, 285 + 1500 * g.random() ** 1.25
        c = np.array([np.cos(a), np.sin(a)]) * r
        big = g.uniform(.75, 1.25) * (1 + .5 * step(300, 1100, r))
        R = 42 * big
        e = river(c[None])[0][0]
        if e < R + 14 or any(line_far(c[None], w)[0][0] < R + 34 for w in ways):
            continue
        if any(np.hypot(c[0] - x, c[1] - z) < (R + q) * (.92 if r > 700 else 1.02) for x, z, q in here):
            continue
        H = R * g.uniform(1.9, 3.1) * (1 if r > 420 else .92)
        domes = [(c[0], c[1], R, H, g.uniform(.74, .95), g.uniform(0, 180), tuple(g.uniform(-.07, .07, 2)), g.uniform(2.7, 4.4))]
        for k in range(g.integers(1, 4)):
            b = a + g.uniform(0, 2 * np.pi)
            q = R * g.uniform(.45, .85)
            m = c + np.array([np.cos(b), np.sin(b)]) * (R * .72 + q * .55)
            if river(m[None])[0][0] < q + 8:
                continue
            domes.append((m[0], m[1], q, H * g.uniform(.38, .80) * (q / R) ** .35, g.uniform(.8, .95), g.uniform(0, 180), tuple(g.uniform(-.06, .06, 2)), g.uniform(2.2, 3.4)))
        cuts = [(g.uniform(0, 360), R * g.uniform(.80, .95), g.uniform(-.01, .06)) for _ in range(g.integers(1, 3))]
        out['far%d' % len(out)] = dict(domes=domes, cuts=cuts, seed=100 + 7 * len(out))
        here += [(d[0], d[1], d[2]) for d in domes]
    return out


def skyline(path, wide=2048, tall=128, band=(-.03, .21), seed=5):
    """row behind row of towers all round, the furthest first, for the sky (game/lands/sky.gdshader): how far (r), which side has light (g), there (a)"""
    from PIL import Image
    g = np.random.default_rng(seed)
    out = np.zeros((tall, wide, 4), np.uint8)
    up = band[0] + (1 - (np.arange(tall) + .5) / tall) * (band[1] - band[0])
    a = np.arange(wide) / wide * 2 * np.pi
    for far, high, many, big in ((.95, .040, 90, .030), (.84, .052, 64, .036), (.70, .062, 44, .042)):
        line, lit = np.full(wide, .004), np.full(wide, .5)
        for i in range(many):
            c, r, h = g.random() * 2 * np.pi, big * g.uniform(.6, 1.35), high * g.uniform(.45, 1.25)
            if noise(np.array([[np.cos(c) * 2.2, np.sin(c) * 2.2]]), 1., seed + 3, 2)[0] < -.16:      # they stand in crowds, with gaps between
                continue
            u = (a - c + np.pi) % (2 * np.pi) - np.pi
            for o, q, k in ((0, 1., 1.), (g.uniform(-1, 1) * r * 1.1, g.uniform(.5, .8), g.uniform(.4, .75))):
                t = (u - o) / (r * q)
                y = h * k * np.clip(1 - np.abs(t) ** g.uniform(2.6, 4.), 0, 1) ** g.uniform(.34, .5) * (1 + .10 * noise(np.stack([u * 60, 0 * u], 1), 1., seed + i, 3))
                m = y > line
                line = np.where(m, y, line)
                lit = np.where(m, np.clip(.5 - t * .42, 0, 1), lit)
        there = up[:, None] < line[None]
        out[..., 0][there] = int(far * 255)
        out[..., 1][there] = (np.broadcast_to(lit, there.shape)[there] * 255).astype(np.uint8)
        out[..., 3][there] = 255
    Image.fromarray(out, 'RGBA').save(path)


if __name__ == '__main__':
    from PIL import Image, ImageDraw
    k = 1000 / 600.
    im = Image.new('RGB', (1000, 1000), (120, 130, 90))
    d = ImageDraw.Draw(im)
    to = lambda p: tuple(((np.asarray(p)[:2] + 300) * k).tolist())
    for p, h in list(zip(RIVER, HALF)):
        if np.abs(p).max() < 340:
            d.ellipse([*to(p - h), *to(p + h)], fill=(70, 110, 120))
    for n, t in {**TOWERS, **far_towers()}.items():
        for x, z, r, h, sq, turn, lean, s in t['domes']:
            a = np.radians(turn)
            u = np.linspace(0, 2 * np.pi, 40)
            e = np.stack([np.cos(u) * r, np.sin(u) * r * sq], 1) @ np.array([[np.cos(a), np.sin(a)], [-np.sin(a), np.cos(a)]]) + [x, z]
            v = int(60 + h)
            d.polygon([to(q) for q in e], outline=(255, 255, 255), fill=(min(v, 255),) * 3)
        x, z = t['domes'][0][:2]
        d.text(to((x - 12, z)), '%s %d' % (n, t['domes'][0][3]), fill=(255, 80, 0))
    d.line([to(p) for p in WAY], fill=(200, 140, 80), width=5)
    d.line([to(p) for p in FERRY], fill=(255, 230, 120), width=7)
    d.line([to(p) for p in HOLLOW], fill=(255, 0, 120), width=2)
    for n, p in dict(FIG=FIG, CAMP=CAMP, LAND=LAND).items():
        d.ellipse([*to(p - 3), *to(p + 3)], fill=(255, 0, 0))
        d.text(to(p), n, fill=(0, 0, 0))
    d.rectangle([*to((-256, -256)), *to((256, 256))], outline=(0, 0, 0))
    im.save('/tmp/plan.png')
    k = 1000 / 4096.
    im = Image.new('RGB', (1000, 1000), (120, 130, 90))
    d = ImageDraw.Draw(im)
    for p, h in list(zip(RIVER, HALF)):
        q = (p + 2048) * k
        d.ellipse([*(q - h * k), *(q + h * k)], fill=(70, 110, 120))
    for n, t in {**TOWERS, **far_towers()}.items():
        for x, z, r, *_ in t['domes']:
            q = (np.array([x, z]) + 2048) * k
            d.ellipse([*(q - r * k), *(q + r * k)], outline=(255, 255, 255))
    im.save('/tmp/plan_far.png')
