"""A little oil lamp of burnt clay with a spout, on two wires: it hangs over the butcher's block and over the manqal."""
import numpy as np

from sdfkit import cone, smin, step, mix


def turned(q, turn):
    """`q` as the lamp sees it when it is turned by `turn` degrees: 0 is with the spout to +z, 90 to +x"""
    if not turn:
        return q
    c, s = np.cos(np.radians(turn)), np.sin(np.radians(turn))
    return np.stack([q[..., 0] * c - q[..., 2] * s, q[..., 1], q[..., 0] * s + q[..., 2] * c], -1)


def lamp(at, turn=0):
    """its shape; `at`: the middle of its bowl"""
    def f(p):
        q = turned(p - at, turn)
        x, y, z = q[..., 0], q[..., 1], q[..., 2]
        r = np.hypot(x, z)
        body = np.sqrt((r / 4.4) ** 2 + ((y + .2) / 2.3) ** 2)
        d = (body - 1) * 2.2
        spout = cone(q, np.array([0, -.3, 2.5]), np.array([0, 1.0, 6.4]), 1.7, 1.0)
        d = smin(d, spout, 1.0)
        top = np.sqrt((r / 1.7) ** 2 + ((y - 2.1) / .7) ** 2) - 1
        d = smin(d, top * .7, .4)
        hole = np.sqrt(x ** 2 + ((z - 6.6) * .9) ** 2 + (y - 1.7) ** 2) - .8
        d = np.maximum(d, -hole)
        for s in (-1, 1):                                                                       # the wires, together at the crook's end
            a, b = np.array([s * 3.4, 1.2, 0]), np.array([0, 9.4, .5])
            d = np.minimum(d, cone(q, a, b, .22, .22))
        return d
    return f


def paint_lamp(at, clay, iron, turn=0):
    def paint(a):
        p, n, ao = a['p'], a['n'], a['ao']
        q = turned(p - at, turn)
        c = clay.on(q, turned(n, turn), 12.) * 1.1
        wire = (q[:, 1] > 1.4) & (np.hypot(q[:, 0], q[:, 2]) > .9) & (np.abs(q[:, 2]) < 1.2) | (q[:, 1] > 3.4)
        c = np.where(wire[:, None], iron.at(q[:, 0] / 5, q[:, 1] / 5) * .8, c)
        soot = step(3.4, 6.2, q[:, 2])
        c = mix(c, c * .22, soot)
        return c * (.35 + .65 * np.clip(ao, 0, 1))[:, None]
    return paint
