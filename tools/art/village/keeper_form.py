"""What the outside (house_keeper.py) and the inside (tools/shops/inside_keeper.py) of the bridge keeper's house must agree on: its measures, how it leans, and its hood of straw."""
import json
import os

import numpy as np

M = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'house_keeper.json')))
W, D, T = M['inside'][0] / 2, M['inside'][1] / 2, M['wall']      # half the room, and how thick the stone is
WO, DO = W + T, D + T                                          # the outer face of the stone
F = M['upper']['floor']                                        # the upper floor
JET = DO + M['upper']['out']                                   # so far out its front stands
WU, BU = WO + .05, DO + .05                                    # the boards hang over the stone, so that rain drips off
UNDER = F - .34                                                # where they end below
THICK = .34                                                    # the straw
SIDES = ('front', 'back', 'left', 'right', 'up_front', 'up_right', 'up_back')
OPEN = {k: [o for o in M['openings'] + M['openings_above'] if o['side'] == k] for k in SIDES}


def step(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def lean(v):
    """it has leaned towards the road for a long time: straight, so that boards stay on their wall. The room inside leans with it"""
    v = np.asarray(v, float)
    return v + np.stack([M['lean'][0] * v[..., 1], 0 * v[..., 1], M['lean'][1] * v[..., 1]], -1)


def straw(u, v):
    """the skin of its hood. u from the tip to the back, v from the left eave over the ridge to the right one"""
    u, v = np.broadcast_arrays(np.asarray(u, float), np.asarray(v, float))
    a, B = np.abs(v), .70
    k = np.clip((u - B) / (1 - B), 0, 1)                            # the part behind the back wall
    t = np.minimum(u / B, 1)
    left = step(.25, -.25, v)
    eave = 4.98 + (4.30 - 4.98) * left - .10 * np.sin(np.pi * t)
    ridge = 9.0 + .28 * np.sin(np.pi * t) - .45 * t
    ridge = np.where(k > 0, ridge - 2.7 * k ** 1.25, ridge)
    eave = np.where(k > 0, eave + .55 * k ** 1.5, eave)
    half = np.where(v < 0, WU + .52, WU + .46) * np.where(k > 0, np.maximum((1 - k) ** .62, .10), 1.)
    x = np.sign(v) * half * (a + .10 * np.sin(np.pi * a))
    x = x + (.34 - .22 * t) * (1 - a)
    y = eave + (ridge - eave) * (1 - a ** 1.22)
    front, back = JET + .62 + .75 * (1 - a) ** .9, -BU - .34
    z = np.where(k > 0, back - 1.35 * k, front + (back - front) * t)
    s = step(.52, 0., u) * (1 - a) ** 1.7                             # the tip: out over the road, a little to the side the bridge is on, and down again
    x = x - .75 * s ** 1.4
    y = y + .75 * s - 1.75 * s ** 3.2
    z = z + 2.0 * s ** 1.35
    return x, y, z


def inner(x, z, more=0.):
    """how high the straw is over a place, seen from inside"""
    from scipy.interpolate import LinearNDInterpolator, NearestNDInterpolator
    if not hasattr(inner, 'f'):
        u, v = np.meshgrid(np.linspace(.12, .985, 130), np.linspace(-1, 1, 121), indexing='ij')
        P = np.stack(straw(u, v), -1)
        n = np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0))
        n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-9)
        n *= np.where(n[..., 1:2] < 0, -1, 1)
        q = (P - n * THICK).reshape(-1, 3)
        inner.f, inner.near = LinearNDInterpolator(q[:, [0, 2]], q[:, 1]), NearestNDInterpolator(q[:, [0, 2]], q[:, 1])
    y = inner.f(x, z)
    return np.where(np.isnan(y), inner.near(x, z), y) - more
