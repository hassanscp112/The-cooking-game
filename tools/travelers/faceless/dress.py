"""Clothes and limbs every one of them wears, cut round the first traveler's bones: gown, sleeves, legs, boots, mittens, gauntlets."""
from smith import *  # noqa


def body_weights(P):
    """a garment round the trunk: goes with chest, back and hips, and below with the thighs, so it folds when its wearer sits down"""
    x, y, z = P[..., 0].ravel(), P[..., 1].ravel(), P[..., 2].ravel()
    right, front, side = step(-7, 7, x), step(9, -7, z), step(10, 24, np.abs(x))
    legs = np.clip(front + .95 * side * (1 - front), 0, 1)
    leg = step(80, 60, y) * legs * (1 - .38 * step(9, 0, np.abs(x)) * step(-8, -16, z))
    hang = step(52, 40, y)
    tail = step(86, 70, y) * (1 - legs)
    chest = step(96, 110, y)
    neck = step(124, 131, y) * .5
    return weights(x.size, chest=chest * (1 - neck), neck=chest * neck, spine=np.clip(1 - chest - step(103, 88, y), 0, 1), hips=np.clip(step(103, 88, y) * (1 - leg - tail), 0, 1), tail=tail,
                   thigh_R=leg * right * (1 - hang), thigh_L=leg * (1 - right) * (1 - hang), hem_R=leg * right * hang, hem_L=leg * (1 - right) * hang)


def gown(R, paint, folds=(0,), m=24, seed=0., hem=1.5, square=2., thick=.9, belly=0., inside=.8, **k):      # light inside: a pleat may turn over when one sits
    """rings from the neck down: (height, half width, half depth). folds: how deep, one number per ring or few to be stretched"""
    R = np.array(R, float)
    t = np.linspace(0, 2 * np.pi, m + 1)                       # begins behind
    i = np.arange(m + 1)
    z = np.where(i % 2, 1., -1.) * (.75 + .45 * np.sin(i * 1.9 + .6 + seed))
    z[-1] = z[0] = 0
    deep = np.interp(np.linspace(0, 1, len(R)), np.linspace(0, 1, len(folds)), folds)
    rows, F = [], []
    for j, (y, rx, rz) in enumerate(R):
        f = z * deep[j]
        x, zz = around(t + np.pi, rx, rz, rz, square)
        l = 1 + f / np.maximum(np.hypot(x, zz), 3)
        front = np.clip(-np.cos(t), 0, 1)
        flat_ = 1 - np.where(np.cos(t) < 0, .22, .16) * step(88, 70, y)
        drop = hem * (np.sin(3 * t + 1 + seed) - .7 * np.abs(np.sin(t))) if j == len(R) - 1 else 0
        rows.append(np.stack([x * l, np.full(m + 1, y) + drop, zz * l * flat_ - belly * front * np.exp(-((y - 94) / 16.) ** 2) + .4], 1))
        F.append(f / max(deep.max(), .5))
    P = np.array(rows)
    U, V = lengths(P)
    return cloth(P, U, V, body_weights(P), paint, lambda q: q * [1, 0, 1], closed=True, thick=thick, inside=inside, at=dict(fold=np.array(F)), **k)


def limb(path, r, bones, paint, m=10, wrinkle=0., seed=1, dark=None, crease=38., **k):
    """a pipe along an arm or a leg; bones: how much of the second bone, one number per ring, with the names of both"""
    n = len(path)
    P, F = pipe(path, r, m, seed, np.broadcast_to(np.asarray(wrinkle, float), n))
    U, V = lengths(P)
    a, b, much = bones
    g = (np.asarray(much, float)[:, None] * np.ones((1, m + 1))).ravel()
    w = weights(g.size, **{a: 1 - g})
    w[:, B[b]] += g
    sh = np.ones(n) if dark is None else np.asarray(dark, float)
    path = np.asarray(path, float)

    def out(q):
        d = np.linalg.norm(q[:, None] - path[None], axis=-1).argmin(1)
        return q - path[d]
    return cloth(P, U, V, w, paint, out, closed=True, shade=sh[:, None], double=False, at=dict(fold=F), crease=crease, **k)


ARM, ELBOW, HAND_ = where['arm_R'], where['elbow_R'], where['hand_R']


def sleeve_of(paint, r=(5.6, 7.4, 7.6, 7.4, 7.5, 7.9, 8.0, 7.6), wrinkle=.5, end=.86, seed=4, cuff=True):
    u, f = ELBOW - ARM, HAND_ - ELBOW
    path = [ARM + (-3, -1.5, 0), ARM + (-1, -2.5, 0), ARM + u * .30, ARM + u * .62, ARM + u * .88, ELBOW + f * .14, ELBOW + f * .42, ELBOW + f * .68, ELBOW + f * end]
    rad_ = [.05, *r]
    much, dark = [0, 0, 0, 0, .22, .8, 1, 1, 1], [1] * 9
    if cuff:                                                     # one looks a little into it
        path += [ELBOW + f * (end - .06)]
        rad_ += [r[-1] * .6]
        much += [1]
        dark = [1] * 9 + [.1]
    w = np.full(len(path), float(wrinkle))
    w[0] = w[-1] = 0
    return limb(path, rad_, ('arm_R', 'elbow_R', much), paint, wrinkle=w, seed=seed, dark=dark)


HIP, KNEE, FOOT = where['thigh_R'], where['knee_R'], where['foot_R']


def leg_of(paint, r=(7.4, 8.0, 8.0, 7.8, 7.4), wrinkle=.45, seed=9, low=.9, high=.68):
    if high >= 1:                                    # under a long gown: begins below the knee as a small round end, or it looks out when its wearer sits
        top = KNEE * (2 - high) + FOOT * (high - 1)
        path = [top, top * .9 + FOOT * .1, KNEE * .7 + FOOT * .3, KNEE * .5 + FOOT * .5, KNEE * (1 - low) + FOOT * low]
        return limb(path, (.5, *r[1:]), ('knee_R', 'foot_R', [0] * 5), paint, wrinkle=wrinkle, seed=seed)
    path = [HIP * (1 - high) + KNEE * high, KNEE + (0, 3, 0), KNEE * .78 + FOOT * .22, KNEE * .5 + FOOT * .5, KNEE * (1 - low) + FOOT * low]
    return limb(path, r, ('thigh_R', 'knee_R', [.06, .5, .95, 1, 1]), paint, wrinkle=wrinkle, seed=seed)


def boot_of(paint, tris=190, big=1., size=96):
    c = V3(12, 0, -3)

    def upper(p):
        d = cone(p, (12, 25, 3.6), (12, 10, 3.4), 6.3, 6.6)
        d = smin(d, cone(p, (12, 6.5, 5.6), (12.4, 6, -8), 6.6, 6.7), 3.)
        d = smin(d, ellipsoid(p, (12.6, 5.6, -11.5), (7.4, 6.4, 8.2)), 2.5)
        return smax(d, 2.6 - p[..., 1], .3)

    def sole(p):
        return np.maximum(smin(cone(p * [1, 0, 1], (12, 0, 5.8), (12.4, 0, -8), 7.2, 7.2), sphere(p * [1, 0, 1], (12.6, 0, -11.2), 8.3), 3), np.abs(p[..., 1] - 1.6) - 1.6)

    def f(p):
        q = (p - c) / big + c
        return np.minimum(upper(q), sole(q)) * big

    def w(v):
        toe = step(-7, -11, v[:, 2]) * step(12, 8, v[:, 1])
        leg = step(11, 19, v[:, 1])
        return weights(len(v), toe_R=toe * (1 - leg), knee_R=leg, foot_R=(1 - toe) * (1 - leg))
    return solid_part(f, (-1, -1, -26), (25, 27 * big, 17), .55, tris, size, w, paint)


def leather_boot(base=BOOT, mud=.5):
    def paint(a):
        p = a['p']
        u, v = flat(p, a['n'])
        c = np.asarray(base, float) * photo('leather_old', u, v, 34) ** 1.2 * squares(u, v, 2.7, .12)
        c = np.where((np.abs(p[:, 1] - (13.5 + .35 * p[:, 2])) < .55)[:, None], c * .6, c)
        c = over(c, np.asarray(base, float) * 1.45, step(9, 12.5, p[:, 1]) * step(-4, -9, p[:, 2]) * .5)
        c = np.where((p[:, 1] < 3.3)[:, None], SOLE * (1 + .25 * (rand(np.floor(u / 1.6), 1.) - .5))[:, None], c)
        return over(c, hexc('#3b2b1d'), step(9, 1, p[:, 1] + 5 * (noise(p, .3) - .5)) * mud)
    return paint


# ------------------------------------------------------------ hands: one block of fingers and a thumb
_A, _E, _T = where['finger_a_R'], where['finger_b_R'], where['thumb_a_R']
_d = unit(_A - HAND_)
_s = unit(np.cross(_d, np.cross((0, 0, -1.), _d)))
_n = np.cross(_d, _s)
_n = -_n if _n[0] > 0 else _n


def mitten(paint, tris=190, size=80, fat=1., cuff=None):
    """cuff: (from, to, radius there, radius at the end) along the arm, for a gauntlet's bell"""
    W = HAND_

    def f(p):
        q = p - W
        x, y, z = q @ _d, q @ _s, q @ _n
        palm = box(np.stack([x, y, z], -1), (5.0, 0, .1), (5.2, 5.0 * fat, 3.0 * fat), 2.6)
        o = smin(palm, cone(p, W - _d * 5, W + _d * 2, 3.8, 3.9), 2.4)
        q2 = p - _A
        x2, y2, z2 = q2 @ _d, q2 @ _s, q2 @ _n
        fingers = box(np.stack([x2, y2, z2 - .035 * x2 ** 2], -1), (3.4, .1, .25), (5.6, 4.9 * fat, 2.5 * fat), 2.4)
        o = smin(o, fingers, 1.2)
        th = np.minimum(cone(p, _T - _d * 1.5 - _s * 1.0, _T + _d * 3.2 + _s * 1.9 + _n * .6, 2.4 * fat, 2.2 * fat), cone(p, _T + _d * 3.2 + _s * 1.9 + _n * .6, _T + _d * 6.2 + _s * 2.3 + _n * 1.4, 2.2 * fat, 1.9 * fat))
        return smin(o, th, .8)

    def w(v):
        q = v - W
        x, y = q @ _d, q @ _s
        LA, LB = np.linalg.norm(_A - W), np.linalg.norm(_E - W)
        thumb = step(4.6, 5.8, y) * step(1, 3.6, x)
        a_, b_ = step(LA - 1.6, LA + 1.0, x), step(LB - 1.0, LB + 1.0, x)
        return weights(len(v), thumb_a_R=thumb, finger_a_R=(a_ - b_) * (1 - thumb), finger_b_R=b_ * (1 - thumb), hand_R=(1 - a_) * (1 - thumb))
    return solid_part(f, W + (-11, -26, -14), W + (14, 9, 10), .42, tris, size, w, paint, crease=50)


def hand_space(p):
    q = p - HAND_
    return q @ _d, q @ _s, q @ _n


def bell(paint, r0=5.2, r1=10.5, back=17., m=10, **k):
    """the wide cuff of a gauntlet, open towards the elbow"""
    path = [HAND_ + _d * 1.0, HAND_ - _d * 2.5, HAND_ - _d * back * .6, HAND_ - _d * back, HAND_ - _d * (back - 1.4)]
    r = [r0, r0, (r0 + r1) / 2 - .4, r1, r1 * .72]
    return limb(path, r, ('hand_R', 'elbow_R', [0, .1, .6, .8, .8]), paint, m=m, dark=[1, 1, 1, 1, .12], **k)


def belt_of(paint, y=91.5, rx=19.3, rz=13.8, high=5.4, m=20, out=1.3, square=2.):
    t = np.linspace(0, 2 * np.pi, m + 1)
    rows = []
    for yy, g in ((y + high / 2, 0.), (y + high / 2 - .3, out), (y - high / 2 + .3, out + .3), (y - high / 2, .2)):
        x, z = around(t + np.pi, rx + g, rz + g, rz + g, square)
        rows.append(np.stack([x, np.full(m + 1, yy) - .8 * np.cos(t), z + .4], 1))
    P = np.array(rows)
    U, V = lengths(P)
    return cloth(P, U, V, weights(P[..., 0].size, hips=.5, spine=.5), paint, lambda q: q * [1, 0, 1], closed=True, double=False)


def leather(base, scan='leather', cm=30, much=.8):
    def paint(a):
        c = np.asarray(base, float) * photo(scan, a['u'], a['v'], cm) ** much
        return c * squares(a['u'], a['v'], 2.4, .10)
    return paint
