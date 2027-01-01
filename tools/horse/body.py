"""The horse's body: bones, and a shape made from a few outlines and round pieces. Slim, leggy, 1.42 m at the withers.
Centimetres, Y up, looks to -Z, its right side on +X. Zero is on the ground between its four feet."""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'travelers'))
from tailor import *  # noqa

# ------------------------------------------------------------ where the joints are
HEAD = V3(0, 171, -89)                                           # the poll: the head nods here
AXIS = unit(V3(0, -.84, -.545))                                  # from there down to the nose
FRONT = unit(V3(0, .545, -.84))                                  # and this is where its face looks
FORE = dict(blade=(9, 128, -36), arm=(13, 99, -52), elbow=(13, 84, -38), knee=(11.2, 45, -40), fet=(10.8, 16.5, -40.5), hoof=(10.8, 7.5, -45))
HIND = dict(thigh=(11, 116, 46), stifle=(14.2, 88, 35), hock=(11.8, 54, 63), het=(11.2, 17.5, 60), hhoof=(11.2, 7.5, 55.5))
NECK = [V3(0, 118, -42), V3(0, 141, -64), V3(0, 158, -79.5), HEAD]


# ------------------------------------------------------------ the trunk, read off its outlines: z, back, belly, half width, how narrow on top
TRUNK = np.array([[-58, 119, 89, 12.0, .1], [-47, 132, 81, 16.8, .28], [-36, 140.5, 79, 18.8, .50], [-25, 140.5, 79.5, 20.4, .46], [-10, 136, 81, 22.0, .22],
                  [6, 133.5, 83, 22.6, .10], [20, 135, 86, 22.2, .10], [33, 139, 90.5, 20.8, .16], [44, 140, 96, 19.4, .22], [54, 136.5, 101, 17.2, .22], [62, 129, 104, 13.0, .15]], float)


def trunk(p):
    z = np.clip(p[..., 2], TRUNK[0, 0], TRUNK[-1, 0])
    top, bot, w, nar = (curve(TRUNK[:, 0], TRUNK[:, k], z) for k in (1, 2, 3, 4))
    c, h = (top + bot) / 2, (top - bot) / 2
    v = (p[..., 1] - c) / h
    x = np.abs(p[..., 0]) / (w * (1 - nar * np.clip(v, 0, 1) ** 1.3) * (1 - .10 * np.clip(-v, 0, 1) ** 2))
    r = (x ** 2.15 + np.abs(v) ** 2.15) ** (1 / 2.15)
    d = (r - 1) * np.minimum(w, h) * .9
    d = d + np.abs(p[..., 2] - z)
    d = smin(d, ellipsoid(p, (0, 107, -52), (13.5, 19, 14.5)), 5)                          # breast
    return smin(d, ellipsoid(p, (0, 121, 58), (13, 13.5, 14)), 5)                          # and the other end


def oval(p, path, rad, wide):
    """a round limb that is `wide` times as wide as it is deep"""
    q = p * [1 / wide, 1, 1]
    d = None
    P = [np.asarray(a, float) * [1 / wide, 1, 1] for a in path]
    for a, b, r, s in zip(P, P[1:], rad, rad[1:]):
        c = cone(q, a, b, r, s)
        d = c if d is None else smin(d, c, 3.)
    return d * min(1., wide)


def tilted(p, c, r, a):
    """an egg, leaning forward by `a` degrees round X"""
    a = np.radians(a)
    q = p - np.asarray(c, float)
    y, z = q[..., 1] * np.cos(a) - q[..., 2] * np.sin(a), q[..., 1] * np.sin(a) + q[..., 2] * np.cos(a)
    return ellipsoid(np.stack([q[..., 0], y, z], -1), (0, 0, 0), r)


def neck(p):
    return oval(p, NECK, (22.5, 16.2, 12.4, 10.0), .55)


def head(p):
    """only to put the hood on"""
    a = lambda s, t, x=0.: HEAD + AXIS * s + FRONT * t + V3(x, 0, 0)
    d = oval(p, [a(4, -2), a(22, -3), a(52, 0)], (11.0, 11.0, 7.0), .78)
    return smin(d, oval(p, [a(12, -7), a(26, -7)], (9.5, 6.5), .62), 3)


def leg_front(p):
    q = {k: V3(*v) for k, v in FORE.items()}
    d = tilted(p, (10.4, 111, -43), (8.2, 25, 13.5), 26)                                    # shoulder
    d = smin(d, tilted(p, (11.8, 93, -46), (7.0, 13, 11.0), -28), 6)                       # upper arm
    d = smin(d, oval(p, [q['elbow'] + (0, 2, 1), lerp(q['elbow'], q['knee'], .45), q['knee'] + (0, 7, .5)], (8.0, 5.6, 4.0), .80), 4)
    d = smin(d, ellipsoid(p, q['knee'] + (0, 0, -.6), (4.2, 5.6, 4.5)), 2.2)
    d = smin(d, oval(p, [q['knee'] + (0, -5, .6), lerp(q['knee'], q['fet'], .5), q['fet'] + (0, 5, .4)], (3.3, 2.9, 3.0), .86), 2)
    d = smin(d, ellipsoid(p, q['fet'] + (0, 0, .7), (3.6, 4.0, 4.2)), 1.6)
    return smin(d, cone(p, q['fet'], q['hoof'], 3.2, 3.7), 1.6)


def leg_hind(p):
    q = {k: V3(*v) for k, v in HIND.items()}
    d = tilted(p, (11.0, 117, 50), (10.2, 21, 20), 8)                                       # haunch
    d = smin(d, oval(p, [q['thigh'] + (.6, -6, 2), q['stifle'] + (0, 1, 3)], (15.0, 10.5), .70), 5)
    d = smin(d, oval(p, [q['stifle'] + (0, 0, 4), lerp(q['stifle'], q['hock'], .48) + (0, 0, .5), q['hock'] + (0, 7, -2.0)], (11.0, 7.6, 4.8), .72), 4)
    d = smin(d, ellipsoid(p, q['hock'] + (0, 0, .4), (4.1, 6.0, 5.4)), 2.2)
    d = smin(d, sphere(p, q['hock'] + (0, 4.5, 4.6), 2.6), 2.0)                             # the point of the hock
    d = smin(d, oval(p, [q['hock'] + (0, -5, .6), lerp(q['hock'], q['het'], .5), q['het'] + (0, 5, .4)], (3.8, 3.1, 3.1), .82), 2)
    d = smin(d, ellipsoid(p, q['het'] + (0, 0, .7), (3.7, 4.1, 4.3)), 1.6)
    return smin(d, cone(p, q['het'], q['hhoof'], 3.3, 3.8), 1.6)


def half(p):
    """the right half, all of it"""
    d = smin(trunk(p), neck(p), 9)
    d = smin(d, leg_front(p), 7)
    return smin(d, leg_hind(p), 6)


def whole(p):
    q = np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1)
    return half(q)


# ------------------------------------------------------------ bones
class Steed(Folk):
    """like Folk, but on four legs. Everything about cloth, paint and saving is the travelers' tailor's"""
    def __init__(self, name):
        self.name, self.parts, self.size = name, [], 1.
        self.names, self.parents, self.where = [], [], {}
        b = self.bone
        b('body', '', (0, 118, 28)), b('front', 'body', (0, 116, -22))
        b('neck_a', 'front', NECK[0] + (0, 3, 0)), b('neck_b', 'neck_a', NECK[1]), b('neck_c', 'neck_b', NECK[2]), b('head', 'neck_c', HEAD)
        b('jaw', 'head', HEAD + AXIS * 14 - FRONT * 9), b('brow', 'head', HEAD + AXIS * 4 + FRONT * 19), b('peak', 'head', (0, 187, -72)), b('cord', 'jaw', (0, 108.3, -126.2))
        for i, at in enumerate([(0, 133, 67), (0, 122, 77), (0, 104, 81), (0, 84, 80)]):
            b('tail_%d' % i, 'tail_%d' % (i - 1) if i else 'body', at)
        for s, S in ((1, 'R'), (-1, 'L')):
            m = lambda q: (q[0] * s, q[1], q[2])
            b('ear_' + S, 'head', HEAD + V3(6.6 * s, 0, 0) - AXIS * 5 + FRONT * 1)
            for n, p in (('blade', 'front'), ('arm', 'blade_'), ('elbow', 'arm_'), ('knee', 'elbow_'), ('fet', 'knee_'), ('hoof', 'fet_')):
                b(n + '_' + S, p + S if p.endswith('_') else p, m(FORE[n]))
            for n, p in (('thigh', 'body'), ('stifle', 'thigh_'), ('hock', 'stifle_'), ('het', 'hock_'), ('hhoof', 'het_')):
                b(n + '_' + S, p + S if p.endswith('_') else p, m(HIND[n]))
            b('flap_' + S, 'body', (24 * s, 118, 14))
        self.tag = repr((name, 1, FORE, HIND, TRUNK.tobytes()))
        self.under = D.Under(lambda p: np.minimum(whole(p), head(p)), (-60, -4, -150), (60, 215, 110), 1.)

    def w_neck(self, P):
        """along the neck, from the chest to the head"""
        A = [self.where[n] for n in ('front', 'neck_a', 'neck_b', 'neck_c', 'head')]
        ax = [unit(A[2] - A[1]), unit(A[2] - A[1]), unit(A[4] - A[2]), unit(A[4] - A[2])]
        k = [step(-9, 7, (P - A[i + 1]) @ ax[i]) for i in range(4)]
        k[3] = step(-6, 5, (P - A[4]) @ ax[3])
        for i in range(1, 4):
            k[i] = np.minimum(k[i], k[i - 1])
        w = [1 - k[0], k[0] - k[1], k[1] - k[2], k[2] - k[3], k[3]]
        return self.weights(len(P), **dict(zip(('front', 'neck_a', 'neck_b', 'neck_c', 'head'), w)))

    def w_skin(self, P):
        """the coat: trunk, neck and four legs"""
        x, y, z = P[:, 0], P[:, 1], P[:, 2]
        T = self.weights(len(P), body=step(-30, 18, z), front=1 - step(-30, 18, z))
        ne = step(-3, 9, (P - (0, 121, -47)) @ unit(V3(0, .75, -.66)))[:, None]
        T = T * (1 - ne) + self.w_neck(P) * ne
        f, h = {k: V3(*v) for k, v in FORE.items()}, {k: V3(*v) for k, v in HIND.items()}
        for s, S in ((1, 'R'), (-1, 'L')):
            q = P * [s, 1, 1]
            on = q[:, 0] > -.01
            # the foreleg: shoulder blade and upper arm slide under the skin, then one joint after the other
            leg = step(96, 82, y) * step(4, 9, q[:, 0]) * step(-18, -26, z)
            sho = step(5, 11, q[:, 0]) * step(-22, -34, z) * step(134, 112, y) * step(-66, -56, z) * .62
            m = np.maximum(leg, sho * (1 - ne[:, 0])) * on
            m = np.maximum(m, step(77, 66, y) * (z < 10) * on)                              # below the breastbone there is nothing but leg
            j = [step(108, 96, y), step(90, 80, y), step(49, 41, y - .15 * (z + 40)), step(20.5, 13.5, y), step(9.6, 8.0, y)]
            for i in range(1, 5):
                j[i] = np.minimum(j[i], j[i - 1])
            W = self.weights(len(P), **{'blade_' + S: 1 - j[0], 'arm_' + S: j[0] - j[1], 'elbow_' + S: j[1] - j[2], 'knee_' + S: j[2] - j[3], 'fet_' + S: j[3] - j[4], 'hoof_' + S: j[4]})
            T = T * (1 - m[:, None]) + W * m[:, None]
            # the hind leg
            d = (P * [s, 1, 1] - h['thigh'])
            m = np.maximum(step(100, 82, y), step(3, 10, q[:, 0]) * step(24, 38, z + .25 * (110 - y)) * step(138, 108, y) * .85) * step(8, 22, z) * step(1.5, 7, q[:, 0]) * on
            m = np.where((y < 78) & (z > 10) & on, 1., m)
            j = [step(-4, 8, (h['stifle'] - (0, 0, 2) - q) @ unit(V3(0, .75, -.45)) * -1 * -1), step(60, 49, y + .25 * (z - 63)), step(21.5, 14.5, y), step(9.6, 8.0, y)]
            for i in range(1, 4):
                j[i] = np.minimum(j[i], j[i - 1])
            W = self.weights(len(P), **{'thigh_' + S: 1 - j[0], 'stifle_' + S: j[0] - j[1], 'hock_' + S: j[1] - j[2], 'het_' + S: j[2] - j[3], 'hhoof_' + S: j[3]})
            T = T * (1 - m[:, None]) + W * m[:, None]
        return T


if __name__ == '__main__':                                       # only its outline: OUT.png
    from PIL import Image
    v, t = mesh(lambda p: np.minimum(whole(p), head(p)), (-40, -2, -150), (40, 205, 100), 1.6, 9000)
    m = trimesh.Trimesh(v, t)
    print(len(t))
    out = []
    for a in (90, 0, 40, 180):
        a = np.radians(a)
        eye, right = V3(np.sin(a), 0, -np.cos(a)), V3(-np.cos(a), 0, -np.sin(a))
        W, H, cm = 560, 480, .45
        X, Y = np.meshgrid((np.arange(W) - W / 2) * cm, (H / 2 - np.arange(H)) * cm)
        O = X.ravel()[:, None] * right + Y.ravel()[:, None] * V3(0, 1, 0) + eye * 300 + (0, 97, 0) + (0, 0, -18 * abs(np.sin(a)))
        loc, ray, tri = m.ray.intersects_location(O, np.repeat(-eye[None], len(O), 0), multiple_hits=False)
        c = np.full(W * H, .15)
        c[ray] = .25 + .7 * np.clip(m.face_normals[tri] @ unit(eye + right * -.5 + (0, .7, 0)), 0, 1)
        out.append(c.reshape(H, W))
    im = np.concatenate([np.concatenate(out[:2], 1), np.concatenate(out[2:], 1)], 0)
    Image.fromarray((im * 255).astype(np.uint8)).save(sys.argv[1])
