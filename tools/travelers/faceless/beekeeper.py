"""The beekeeper wears an old straw hive against the stings, and the bees have moved back in. Working clothes: jacket, apron,
trousers. No long robe and no rope round the waist, or he looks like a monk (Hassan's rule: nothing from a church).
    python3 tools/travelers/faceless/beekeeper.py game/assets/travelers/        -> beekeeper.glb, beekeeper.png"""
from dress import *  # noqa

SMOCK, SHAWL, ROPE_, POT = hexc('#5d5238'), hexc('#857a60'), hexc('#836b41'), hexc('#5d3f2e')

# ------------------------------------------------------------ the hive: rolls of straw, one on the other
COIL = 5.0
BASE, TOP = 121.5, 176.
N_COIL = 11


def wide_at(y):
    """how wide the hive is at a height"""
    return curve([121, 130, 142, 153, 163, 170, 175, 177.5], [20.2, 21.6, 21.8, 20.6, 17.6, 13.2, 7.4, .1], y)


def spot(a, y, off=0.):
    r = wide_at(y) + off
    return np.stack(np.broadcast_arrays(np.sin(a) * r, y, -np.cos(a) * r + .8), -1)


DOOR = (147.0, 11.6, 13.4)                       # middle, half width, half height of the hole
FRONT = rad([-34, -23, -11.5, 0, 11.5, 23, 34])


def hive():
    ys = []
    y = BASE
    while y < 174:
        h = COIL if y < 160 else COIL * .82
        ys += [(y, -.9), (y + h * .22, .35), (y + h * .5, .75), (y + h * .78, .35)]
        y += h
    ys += [(y, -.6), (177.2, 0)]
    # fewer rings: every roll is a valley, a belly
    ys = [q for i, q in enumerate(ys) if i % 4 in (0, 2) or i >= len(ys) - 2]
    cols = np.concatenate([rad([-180, -157, -134, -111, -88, -66, -48]), FRONT, rad([48, 66, 88, 111, 134, 157, 180])])
    P = np.array([spot(cols, yy, off) for yy, off in ys])
    P[:, 0] = P[:, -1]
    m = (P[:-1, :-1] + P[1:, 1:]) / 2
    keep = ((m[..., 0] / DOOR[1]) ** 2 + ((m[..., 1] - DOOR[0]) / DOOR[2]) ** 2 > 1) | (m[..., 2] > 0)
    U, V = lengths(P)

    def paint(a):
        y_ = a['p'][:, 1]
        c = straw(a['u'] * (.6 + .4 * np.clip(wide_at(np.clip(y_, 121, 177)) / 21, 0, 1)), a['v'])
        c = c * (1 + .34 * np.clip(a['belly'], -1, 1))[:, None]
        # bindings of bramble: a slanted stitch every few cm on every roll
        x = np.arctan2(a['p'][:, 0], -a['p'][:, 2]) * 21 / 4.4 + a['belly'] * .10 + .37 * np.floor(y_ / COIL)
        c = np.where((np.abs(x % 1 - .5) < .09)[:, None], c * .68, c)
        old = noise.fbm(a['p'], .09, 3)
        c = over(c, hexc('#4c4327') * photo('straw', a['v'], a['u'], 34), step(.52, .80, old + .15 * step(140, 121, y_)) * .55)
        return over(c, hexc('#4d5527'), step(.70, .80, noise2.fbm(a['p'], .12, 2)) * step(.0, .5, a['n'][:, 1]) * .5)
    belly = np.array([[off for _, off in ys]]).T * np.ones((1, len(cols)))
    return shell(P, weights(P[..., 0].size, head=1.), paint, lambda q: q - V3(0, 148, 0), keep, deep=3.0, inner=.05, rim=.5, lit=.7, at=dict(belly=belly / .8), crease=55)


def door():
    """a thick plaited ring round the hole"""
    t = np.linspace(0, 2 * np.pi, 21)[:-1]
    P = []
    for s in t:
        x, y = np.sin(s) * (DOOR[1] + .6), DOOR[0] + np.cos(s) * (DOOR[2] + .4)
        r = wide_at(y)
        P.append((x, y, -np.sqrt(max(r * r - x * x, 0)) + .8 - .7))

    def paint(a):
        c = straw(a['v'], a['u'], STRAW * [1.05, 1.0, .95])
        k = (a['v'] / 2.6 + a['u'] / 9.) % 1
        return skinny(np.where((k < .26)[:, None], c * .5, c), a['p'], a['n'])
    return cord(P, 2.1, 6, dict(head=1.), paint, closed=True, glow=.35)


def sill():
    """a little landing board under the hole, as every hive has one"""
    f = lambda p: box(p - V3(0, 131.0, -24.0), (0, 0, 0), (8.0, .9, 4.6), .4)

    def paint(a):
        return skinny(wood(a['p'][:, 2], a['p'][:, 0], hexc('#6a5236')), a['p'], a['n'], .3)
    return solid_part(f, (-9.5, 129, -30), (9.5, 133, -18), .45, 40, 40, lambda v: weights(len(v), head=1.), paint)


def handle():
    t = np.linspace(0, np.pi, 7)
    P = np.stack([np.cos(t) * 3.4, 176.0 + np.sin(t) * 6.2, np.full(7, .8)], 1)

    def paint(a):
        c = straw(a['v'], a['u'], STRAW * .9)
        return np.where(((a['v'] / 2.4 + a['u'] / 8) % 1 < .3)[:, None], c * .55, c)
    return cord(P, 1.35, 6, dict(head=1.), paint, up=(0, 0, 1))


def bee(at, out, ahead, k=1.):
    """a fat one: it has to be seen from the counter"""
    z = -unit(ahead)
    y = unit(np.asarray(out, float) - z * (np.asarray(out, float) @ z))
    x = np.cross(y, z)
    at = np.asarray(at, float) + y * .7 * k

    def own(p):
        q = p - at
        return np.stack([q @ x, q @ y, q @ z], -1) / k

    def f(p):
        q = own(p)
        b = np.minimum(ellipsoid(q, (0, .9, .6), (1.35, 1.25, 1.9)), ellipsoid(q, (0, .9, -1.6), (.95, .9, .95)))
        for s in (-1, 1):
            r = q - V3(s * 1.0, 1.9, .3)
            c, s_ = np.cos(.22), np.sin(.22) * s                                      # laid back along the body: spread out they make a cross
            r = np.stack([r[..., 0] * c - r[..., 2] * s_, r[..., 1], r[..., 0] * s_ + r[..., 2] * c], -1)
            b = np.minimum(b, ellipsoid(r, (s * .5, .15, 1.2), (1.0, .32, 1.9)))
        return b * k

    def paint(a):
        q = own(a['p'])
        wing = q[:, 1] > 1.95 + .0 * q[:, 0]
        c = np.where(((q[:, 2] + .35) % 1.35 < .62)[:, None], hexc('#231a12'), hexc('#a87a24'))
        c = np.where((q[:, 2] < -1.0)[:, None], hexc('#2c2118'), c)
        return np.where(wing[:, None], hexc('#a9a18c'), c)
    return solid_part(f, at - 4.2 * k, at + 4.2 * k, .30 * k, 84, 32, lambda v: weights(len(v), head=1.), paint)


def bees():
    out = []
    for a, y, turn in ((rad(47), 160.5, 1.2), (rad(-62), 149, -.7), (rad(18), 166.5, 2.6)):
        p = spot(np.array(a), np.array(y), .6)
        n = unit(spot(np.array(a), np.array(y), 1.) - V3(0, y - 6, .8))
        side = unit(np.cross((0, 1, 0), n))
        out.append(bee(p, n, side * np.cos(turn) + np.cross(n, side) * np.sin(turn), 1.0))
    out.append(bee((-4.5, 131.9, -26.0), (0, 1, 0), (.5, 0, 1), 1.0))
    return out


def dark():
    a = np.linspace(-np.pi, np.pi, 17)
    P = np.array([spot(a, y, -3.4) for y in (121., 132, 142, 153, 163, 169)] + [np.tile([[0., 172., .8]], (17, 1))])
    Q, t = grid(P, True, lambda q: q - V3(0, 146, 0))
    return Part(Q, t, np.zeros((len(Q), 2)), weights(len(Q), head=1.), None, shade=0.)


# ------------------------------------------------------------ clothes
def jacket():
    """a short work jacket, and a leather apron tied on below the belt"""
    R = [(127, 13, 11), (122, 20.5, 13), (112, 23.5, 16.2), (101, 23.6, 16.8), (91.5, 21.4, 15.6), (86, 23.0, 17.0), (76, 25.4, 19.2), (66, 27.2, 20.8), (56, 28.6, 22.2), (47.5, 29.6, 23)]

    def paint(a):
        p = a['p']
        c = worn(woven(a['u'], a['v'], SMOCK, 'burlap'), a, p, .5, 60)
        x, y = p[:, 0], p[:, 1]
        for k in (112, 104, 96):                                                                  # wooden pegs, closed at the side
            c = np.where((stud(x - 8.0 - .3 * (y - 104), y - k, 1.5) & (p[:, 2] < 0))[:, None], hexc('#8a7345'), c)
        half = 15.5 - 2.6 * step(58, 50, y) + .03 * (91 - y)
        on = (np.abs(x) < half) & (y < 90) & (y > 51 + .010 * x * x) & (p[:, 2] < 0)
        le = hexc('#5b3f29') * photo('leather_old', a['u'], a['v'], 34) ** 1.2 * squares(a['u'], a['v'], 2.7, .08) * (1 + .3 * a['fold'])[:, None]
        le = over(le, hexc('#8a6018'), step(.60, .66, noise.fbm(p + 21, .13, 3)) * .5)                 # honey
        c = np.where(on[:, None], le, c)
        near = on & ((np.abs(np.abs(x) - half + .9) < .5) | (np.abs(y - 52.2 - .010 * x * x) < .5))
        return np.where(near[:, None], c * 1.45, c)
    return gown(R, paint, (0, .2, .3, .5, .2, .7, 1.0, 1.2, 1.4, 1.5), seed=1.3, hem=1.0)


def belt():
    return belt_of(leather(BELT * 1.25), 91.0, 22.0, 16.2)


def shawl():
    """a sack that shuts the hive: lies on the shoulders with a jagged end"""
    t = np.linspace(0, 2 * np.pi, 25)
    rows, F = [], []
    for j, (y, rx, rz) in enumerate(((134, 15.5, 14.5), (128.5, 18.5, 16.5), (123.0, 25.5, 18.2), (117.0, 30.0, 19.8), (111.0, 32.0, 21.0))):
        f = swing(t, 5.0, 8) * [0, .3, .7, 1.2, 1.7][j]
        x, z = around(t + np.pi, rx, rz, rz, 2.)
        l = 1 + f / 30
        rows.append(np.stack([x * l, y + (0 if j < 4 else 1) * (2.6 * np.cos(t * 12)) - .4 * f, z * l + .6], 1))
        F.append(f / 1.7)
    P = np.array(rows)
    U, V = lengths(P)
    x, y = np.abs(P[..., 0]).ravel(), P[..., 1].ravel()
    arm = step(12, 27, x) * step(128, 114, y) * .85
    r = P[..., 0].ravel() > 0
    neck = step(124, 132, y) * .6
    w = weights(x.size, chest=(1 - arm) * (1 - neck), neck=(1 - arm) * neck, arm_R=arm * r, arm_L=arm * ~r)

    def paint(a):
        c = woven(a['u'], a['v'], SHAWL, 'burlap')
        c = worn(c, a, a['p'], 0)
        d = V.max() - a['v']
        return np.where((np.abs(d - 2.6) < .6)[:, None], c * 1.35, c)
    return by_trunk(cloth(P, U, V, w, paint, lambda q: q * [1, 0, 1] + V3(0, 14, 0), closed=True, at=dict(fold=np.array(F))))


def sleeve():
    def paint(a):
        c = woven(a['u'], a['v'], SMOCK * .96, 'burlap')
        c = worn(c, a, a['p'], 0)
        x = hand_space(a['p'])[0]
        return np.where((np.abs(x + 7.2) < .8)[:, None], ROPE_ * np.where(((a['u'] / 1.4) % 1 < .4)[:, None], .6, 1.), c)          # tied shut at the wrist
    return sleeve_of(paint, r=(5.0, 7.0, 8.0, 8.2, 8.6, 9.6, 8.8, 5.4), wrinkle=.6, end=.90, cuff=False)


def hand():
    def paint(a):
        x, y, z = hand_space(a['p'])
        c = hexc('#5e4128') * photo('leather', x, y, 30) * squares(x, y, 2.4, .10)
        return over(c, hexc('#3a2818'), step(13, 18, x) * .35)
    return mitten(paint, fat=1.06)


def honey():
    """a clay pot with a cloth over it, on the hip"""
    O = where['bag'] + V3(2.5, -9.5, -4.0)
    pot = lambda p: smin(ellipsoid(p, O, (7.6, 7.4, 7.6)), cone(p, O + (0, 5, 0), O + (0, 7.2, 0), 4.9, 5.4), 1.2)
    lid = lambda p: np.minimum(ellipsoid(p, O + (0, 8.2, 0), (6.2, 2.6, 6.2)), np.maximum(cone(p, O + (0, 7.6, 0), O + (0, 5.0, 0), 5.7, 6.6), np.abs(p[..., 1] - O[1] - 6.4) - 1.7))
    f = lambda p: np.minimum(np.maximum(pot(p), -(p[..., 1] - O[1] + 6.4)), lid(p))

    def paint(a):
        p = a['p']
        u, v = np.arctan2(p[:, 0] - O[0], p[:, 2] - O[2]) * 7, p[:, 1]
        c = POT * photo('clay', u, v, 40) * squares(u, v, 3., .08)
        drip = (p[:, 1] < O[1] + 5.4) & (p[:, 1] > O[1] + 4.6 - 7.5 * rand(np.floor(u / 2.3), 1.) ** 2) & (rand(np.floor(u / 2.3), 2.) > .35)
        c = np.where(drip[:, None], hexc('#7a5016'), c)
        l = lid(p) < pot(p)
        cl = woven(u, v, hexc('#8c8066'), 'linen', 30, .8, patch=1.6)
        c = np.where(l[:, None], cl, c)
        return skinny(np.where((l & (np.abs(p[:, 1] - O[1] - 6.6) < .5))[:, None], ROPE_ * .7, c), p, a['n'])
    return solid_part(f, O - (10, 9, 10), O + (10, 13, 10), .5, 200, 96, lambda v: weights(len(v), bag=1.), paint)


if __name__ == '__main__':
    sl, ha, le, bo = sleeve(), hand(), leg_of(lambda a: worn(woven(a['u'], a['v'], hexc('#65583f'), 'burlap'), a, a['p'], .5, 30), high=.60), boot_of(leather_boot(hexc('#4c382a')))
    two = [x for q in (sl, ha, le, bo) for x in (q, mirrored(q))]
    finish('beekeeper', [hive(), door(), sill(), handle(), *bees(), dark(), shawl(), jacket(), belt(), honey(), *two],
           dict(legs=.98, trunk=.98, head=.95), flat_face(-18.3, 146.8, 20.5, bend=3.6))
