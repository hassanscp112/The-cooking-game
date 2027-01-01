"""What floats on open water, for the bench of the shared water (ocean.py): a small open boat to look from, a drifting log, rafts of weed, a whale's back. Closed shapes (v, n, t, c, uv)."""
import numpy as np

import beach_things as things
from landkit import carve, noise, nooks, smin, step, thin_more, unit


def tube(line, r, ring=10):
    """a round stick along a line, r: how thick at each point"""
    p = np.asarray(line, float)
    d = unit(np.gradient(p, axis=0))
    a = unit(np.cross(d, [.03, 1., .02]))
    b = np.cross(d, a)
    w = np.linspace(0, 2 * np.pi, ring, endpoint=False)
    o = np.cos(w)[None, :, None] * a[:, None] + np.sin(w)[None, :, None] * b[:, None]
    v = (p[:, None] + o * np.broadcast_to(r, len(p))[:, None, None]).reshape(-1, 3)
    n = o.reshape(-1, 3)
    i = np.arange(len(p) - 1)[:, None] * ring + np.arange(ring)
    j = np.arange(len(p) - 1)[:, None] * ring + (np.arange(ring) + 1) % ring
    t = np.concatenate([np.stack([i, i + ring, j], -1).reshape(-1, 3), np.stack([j, i + ring, j + ring], -1).reshape(-1, 3)])
    f = (np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]) * n[t].mean(1)).sum(1) < 0
    t[f] = t[f][:, ::-1]
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    uv = np.stack([np.repeat(s, ring) / 1.3, np.tile(w * .08, len(p))], 1)
    return v, n, t, np.tile([.9, 0, 0, 1.], (len(v), 1)), uv


def coil(at, r, thick, turns=3.6):
    a = np.linspace(0, turns * 2 * np.pi, int(turns * 18))
    k = r * (1 - .09 * a / (2 * np.pi)) + .008 * np.sin(a * 3.7)
    line = np.stack([np.cos(a) * k, thick * .8 + a / (2 * np.pi) * thick * .52, np.sin(a) * k], 1) + at
    v, n, t, c, uv = tube(line, thick, 6)
    c[:, 3] = 0                                                # 0: rope and not wood
    return v, n, t, c, uv


def skiff(land):
    hull = things.boat(5, long=6.4, wide=1.9, deep=.62, rise=.50)
    parts = [hull]
    for z in (-.30, -.10, .10, .30):                           # the boards one stands on
        parts.append(things.box_((.1, -.40, z), (1.75, .014, .088), 60 + int(z * 100), dark=.72))
    pole = np.array([[-2.55, -.1, .12], [-2.60, .6, .13], [-2.66, 1.35, .135]])      # leans a little: a light hangs from its bent end
    bend = np.array([[-2.66, 1.35, .135], [-2.66, 1.46, .15], [-2.63, 1.55, .20], [-2.58, 1.58, .28], [-2.54, 1.55, .35]])
    parts += [tube(pole, .030), tube(bend, np.linspace(.029, .020, 5), 8)]
    steer = np.array([[-2.2, .62, -.18], [-2.9, .35, -.34], [-3.7, -.05, -.52], [-4.15, -.42, -.62]])
    parts.append(tube(steer, .024))
    blade = things.box_((0, 0, 0), (.40, .10, .012), 64, dark=.8)
    d = unit(steer[-1] - steer[-2])
    x = np.stack([d, unit(np.cross(np.cross(d, [0, 1., 0]), d)), np.cross(d, [0, 1., 0])], 1)
    parts.append((blade[0] @ x.T + steer[-1] + d * .2, blade[1] @ x.T, *blade[2:]))
    parts += [coil(np.array([1.75, -.33, .10]), .21, .020), coil(np.array([-1.25, -.385, -.33]), .16, .016, 2.6)]
    land.shape('skiff', *(lambda v, n, t, c, uv: (v, n, t, 'boat', c, uv))(*things.joined5(parts)), kind=True)


def lantern(land):
    """hangs from (0, 0, 0): a roof, a floor, four wires at its corners and a glass"""
    parts = [things.box_((0, -.075, 0), (.052, .010, .052), 3, dark=.45), things.box_((0, -.055, 0), (.030, .014, .030), 4, dark=.45), things.box_((0, -.245, 0), (.050, .010, .050), 5, dark=.45)]
    for x in (-.043, .043):
        for z in (-.043, .043):
            parts.append(things.box_((x, -.16, z), (.005, .08, .005), 6, dark=.35))
    v, n, t, c, uv = things.box_((0, -.16, 0), (.030, .068, .030), 7)
    c = np.array(c, float)
    c[:, 3] = .5
    parts += [(v, n, t, c, uv), tube(np.array([[0, .01, 0], [.0, -.02, .0], [0, -.05, 0]]), .006, 5)]
    land.shape('lantern', *(lambda v, n, t, c, uv: (v, n, t, 'boat', c, uv))(*things.joined5(parts)), kind=True)


def log(land):
    """a trunk that has been at sea for years: bare, bored through by worms, weed on its underside"""
    s = np.linspace(-1, 1, 25)

    def f(p):
        x = p[..., 0]
        y, z = p[..., 1] - .10 * np.sin(x * .8), p[..., 2] - .16 * np.sin(x * .55 + 1)
        r = .27 - .030 * x + .05 * noise(p * [.35, 1, 1], .5, 71, 3)
        o = np.maximum(np.hypot(y, z) - r, np.abs(x) - 2.7 + .25 * noise(p, .3, 72, 2)) * .85
        k = p - np.array([1.1, .1, .1])                        # what is left of one bough
        a = unit(np.array([.35, .75, .5]))
        u = k @ a
        return smin(o, np.maximum(np.linalg.norm(k - u[..., None] * a, axis=-1) - (.11 - .06 * u), np.maximum(u - .75, -u)), .10)
    v, n, t = carve(f, (-3.1, -.7, -.8), (3.1, 1.1, 1.0), .07, .012)
    c = np.ones((len(v), 4))
    c[:, 0] = .45 + .55 * nooks(f, v, n, .3, 4)
    c[:, 1] = 0
    c[:, 2] = step(.02, -.16, v[:, 1] + .08 * noise(v, .4, 73, 2))
    t, v, n, c = thin_more(v, n, c, t, .012)
    land.shape('log', v, n, t, 'boat', c, np.stack([v[:, 0] / 1.3, np.arctan2(v[:, 2], v[:, 1]) * .09], 1), kind=True)


def whale(land):
    """a big one, only what the sea ever shows of it: a long dark back with a small fin far behind. Its head stays a smooth end: nothing in it has a face. x: where it swims to"""
    def f(p, whole=False):
        x = p[..., 0]
        p = np.stack([x, p[..., 1] + .021 * x ** 2 + .012 * np.maximum(-x - 3, 0) ** 2, p[..., 2]], -1)      # it bends its back: only the middle of it comes out of the water
        k = np.clip((x + 9.) / 18., 0, 1)
        r = 1.55 * np.sin(np.pi * np.clip(k * .93 + .035, 0, 1) ** .72) ** .62 * (1 - .62 * step(.45, .0, k)) + .02
        d = np.hypot((p[..., 1] + r * .85) / .95, p[..., 2] / 1.05) - r
        o = np.maximum(d, np.abs(x) - 9) * .7
        u = p - np.array([-4.6, .02, 0])                         # the fin: bent back, thin
        fin = np.maximum(np.abs(u[..., 2]) - .075 * (1 - .6 * step(0, .55, u[..., 1])), np.maximum(u[..., 0] - .55 + 1.25 * u[..., 1] ** 1. * 1.0, -u[..., 0] - .50 - .75 * u[..., 1]))
        fin = np.maximum(fin, u[..., 1] - .72)
        if not whole:                                        # with the tail in sight a fin standing over it would make a cross
            o = smin(o, fin * .7, .12)
        if whole:                                            # the tail: a wide flat crescent, lying level, its tips bent back
            w = np.abs(p[..., 2])
            lead = -8.3 - .62 * w - .10 * w ** 2
            trail = lead - 1.05 * np.clip(1 - w / 2.35, 0, 1) ** .6 + .34 * np.exp(-(w / .22) ** 2)
            fluke = np.maximum(np.maximum(p[..., 0] - lead, trail - p[..., 0]), np.abs(p[..., 1] + .10) - .12 * (1 - .25 * w))
            o = smin(o, np.maximum(fluke, w - 2.3) * .7, .25)
        return o + .012 * noise(p * [.3, 1, 1], .5, 75, 2)
    v, n, t = carve(f, (-9.2, -5.4, -1.9), (9.2, 1.0, 1.9), .14, .02)
    c = np.ones((len(v), 4))
    c[:, 0] = .9
    c[:, 1] = step(.25, .6, noise(v * [.18, 1, 1], .8, 76, 3)) * .5
    c[:, 2] = 0
    t, v, n, c = thin_more(v, n, c, t, .02)
    keep = (v[t][:, :, 1] > -3.2).any(1)
    land.shape('whale', v, n, t[keep], 'whale', c, v[:, [0, 2]] / 3, kind=True)
    v, n, t = carve(lambda p: f(p, True), (-12.2, -5.8, -2.6), (9.2, 1.0, 2.6), .13, .02)      # all of it, for when one sees it under the water or its tail in the air
    c = np.ones((len(v), 4))
    c[:, 0] = .9
    c[:, 1] = step(.25, .6, noise(v * [.18, 1, 1], .8, 76, 3)) * .5
    c[:, 2] = 0
    t, v, n, c = thin_more(v, n, c, t, .02)
    land.shape('leviathan', v, n, t, 'whale', c, v[:, [0, 2]] / 3, kind=True)
