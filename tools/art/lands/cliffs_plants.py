"""What grows on the cliffs, as small pictures (128 dots): short turf the wind keeps low, moor grass, heather in three colours, sea pinks, cotton grass, bracken, rushes, yellow vetch.
Flowers are round heads or spikes, never four or five petals, and no stalk crosses another in the middle."""
import numpy as np
from numba import njit

from landkit import N, NEAR
from plants import Sheet, _line

KINDS = ['turf', 'turf_long', 'moor', 'heather', 'ling', 'bell', 'pinks', 'cotton', 'bracken', 'vetch', 'rushes', 'dry_heath']


def grass(tones, many, low, high, foot=.13, open_=.52, tips=None):
    """a bunch out of one foot. tips: (how many of them, colours) of seeds"""
    def draw(d, n, g):
        for i in range(many):
            a = np.clip(g.normal(0, open_), -1.2, 1.2)
            x = n * (.5 + np.clip(g.normal(0, foot), -.36, .36) + .05 * a)
            h = n * g.uniform(low, high) * (1 - .30 * abs(a))
            p = np.array([x, n - 1.])
            t = np.array(tones[g.integers(len(tones))], float)
            for k in range(9):
                f = (k + 1) / 9
                w = np.array([np.clip(x + np.sin(a) * h * (.55 * f + .30 * f ** 2.4), 1, n - 2), n - 1 - h * np.cos(a * .8) * (f - .22 * abs(a) * f ** 2.5)])
                _line(d, p, w, t * (.58 + .50 * f), 2 if k < 5 else 1)
                p = w
            if tips and g.random() < tips[0]:
                c = tips[1][g.integers(len(tips[1]))]
                for k in range(6):
                    w = p + [g.normal(0, 1.2), k * 1.8 - 3]
                    _line(d, w, w + [g.normal(0, 1.4), -2], c)
    return draw


def heath(bloom, much, leaf=((62, 72, 42), (74, 82, 48), (54, 60, 38), (84, 84, 54)), wood=(66, 50, 42), sprigs=150):
    """a cushion of upright twigs: dark below, small scales of leaves on them, and the upper third of most a spike of tiny bells"""
    def draw(d, n, g):
        order = np.sort(g.random(sprigs))                      # the ones further back first, higher up
        for q in order:
            a = g.uniform(-1, 1)
            top = (1 - abs(a) ** 2.6) ** .5 * (.93 - .34 * q) + g.normal(0, .035)
            x0, x1 = n * (.5 + a * .30), n * (.5 + a * .485)
            y1 = n * (1 - max(top, .12))
            y0 = n - 1. + 0 * q
            c = np.array(leaf[g.integers(len(leaf))], float) * (.62 + .50 * q)
            m = 22
            flower = g.random() < much
            b = np.array(bloom[g.integers(len(bloom))], float) * (.70 + .38 * q) * g.uniform(.9, 1.1)
            for k in range(m):
                f = k / (m - 1)
                p = np.array([x0 + (x1 - x0) * f ** 1.4, y0 + (y1 - y0) * f])
                if k % 7 == 0:
                    _line(d, p, p + [0, -3], wood)
                r = 2.1 * (1.15 - .75 * f)
                t = b if flower and f > .56 + .16 * g.random() else c * (.75 + .40 * f)
                if f > .88:                                    # its tip is one thin line: arms up there would be small crosses
                    _line(d, p, p + [0, -1.5], t)
                    continue
                for s in (-1, 1):
                    _line(d, p, p + [s * r * g.uniform(.6, 1.3), -g.uniform(.6, 2.)], t * g.uniform(.82, 1.16))
    return draw


def heads(d, x, y, r, c, g):
    """a round head of many small flowers: light above, dark below, ragged all round"""
    for k in range(int(26 * r * r / 9) + 8):
        a, q = g.random() * 2 * np.pi, r * np.sqrt(g.random())
        px, py = x + np.cos(a) * q, y + np.sin(a) * q * .82
        t = np.array(c, float) * (1.08 - .30 * (np.sin(a) * q / r * .5 + .5)) * g.uniform(.86, 1.12)
        d.point([(px, py), (px + 1, py)], tuple(int(v) for v in np.clip(t, 0, 255)) + (255,))


def pinks(d, n, g):
    grass([(74, 92, 50), (88, 104, 58), (64, 80, 46), (98, 112, 68)], 130, .16, .36, .24, .50)(d, n, g)
    xs = np.linspace(.12, .88, 9) + g.normal(0, .025, 9)
    for x in g.permutation(xs):
        lean, h = (x - .5) * .22 + g.normal(0, .03), g.uniform(.48, .84) * (1 - .55 * abs(x - .5))
        p, q = np.array([n * (.5 + (x - .5) * .74), n * .84]), np.array([n * (x + lean * .5), n * (1 - h)])
        _line(d, p, q, (92, 98, 62), 1)
        heads(d, q[0], q[1] - 3, g.uniform(4.4, 6.0), [(176, 118, 142), (188, 132, 152), (160, 102, 130)][g.integers(3)], g)


def cotton(d, n, g):
    grass([(108, 104, 62), (92, 92, 56), (122, 108, 66)], 60, .20, .46, .16, .42)(d, n, g)
    for x in np.linspace(.20, .74, 7) + g.normal(0, .03, 7):
        h = g.uniform(.52, .90)
        p, q = np.array([n * (.5 + (x - .5) * .5), n - 1.]), np.array([n * x, n * (1 - h)])
        _line(d, p, q, (112, 106, 70), 1)
        for k in range(52):                                    # wool that hangs to one side: the wind always comes from the sea
            f = g.random()
            a = q + [1 + f * 13 + g.normal(0, 1.2), f * f * 7 + g.normal(0, 2.6 * (1 - .4 * f))]
            t = np.array((206, 204, 190), float) * g.uniform(.80, 1.08) * (1 - .12 * f)
            _line(d, a, a + [2.2, .8], np.clip(t, 0, 255))


def bracken(d, n, g):
    """fronds that arch to both sides, each with short side leaves that get smaller towards its tip"""
    for i in range(11):
        a = np.linspace(-1, 1, 11)[(i * 4) % 11] + g.normal(0, .06)
        h = n * g.uniform(.72, .96) * (1 - .22 * abs(a))
        x = n * (.5 + a * .10)
        t = np.array([(92, 104, 46), (106, 112, 50), (128, 112, 52), (80, 94, 44)][g.integers(4)], float)
        p = np.array([x, n - 1.])
        for k in range(1, 27):
            f = k / 26
            w = np.array([x + a * n * .40 * f ** 1.5, n - 1 - h * (f - .30 * abs(a) * f ** 2.4)])
            _line(d, p, w, t * .62, 1)
            if f > .26:
                v = (w - p) / (np.linalg.norm(w - p) + 1e-6)
                o = np.array([-v[1], v[0]])
                r = n * .125 * (1.05 - f) + 1.2
                for s in (-1, 1):
                    _line(d, w, w + o * s * r + v * r * .55, t * (.74 + .42 * f) * g.uniform(.9, 1.08), 2 if r > 8 else 1)
            p = w


def vetch(d, n, g):
    grass([(80, 98, 48), (94, 108, 56), (70, 86, 46)], 110, .14, .38, .26, .60)(d, n, g)
    for x in np.linspace(.14, .86, 10) + g.normal(0, .02, 10):
        y = n * (1 - g.uniform(.26, .46) * (1 - .5 * abs(x - .5)))
        heads(d, n * x, y, g.uniform(3.0, 4.6), [(186, 154, 62), (196, 164, 74), (178, 132, 58)][g.integers(3)], g)


def sheet(land):
    s = Sheet(4, 3, 128, seed=12)
    green = [(86, 104, 48), (98, 114, 56), (76, 92, 44), (110, 120, 64), (120, 118, 70)]
    s.cell(0, 0, grass(green, 120, .34, .95, .20, .60))
    s.cell(1, 0, grass(green + [(134, 124, 78)], 96, .45, .96, .17, .50, (.16, [(126, 110, 76), (112, 96, 66)])))
    s.cell(2, 0, grass([(142, 126, 76), (124, 116, 66), (106, 108, 58), (156, 136, 88)], 90, .45, .98, .13, .46, (.35, [(104, 76, 74), (118, 88, 80)])))
    s.cell(3, 0, heath([(146, 88, 128), (130, 76, 118), (160, 104, 140)], .80))
    s.cell(0, 1, heath([(164, 118, 146), (150, 104, 136), (176, 134, 156)], .72, sprigs=165))
    s.cell(1, 1, heath([(136, 66, 104), (120, 58, 96), (146, 80, 114)], .52))
    s.cell(2, 1, pinks)
    s.cell(3, 1, cotton)
    s.cell(0, 2, bracken)
    s.cell(1, 2, vetch)
    s.cell(2, 2, grass([(70, 88, 52), (60, 78, 48), (84, 98, 58)], 64, .60, .98, .10, .20, (.4, [(98, 74, 50), (84, 62, 44)])))
    s.cell(3, 2, heath([(120, 96, 76), (134, 106, 84)], .35, ((70, 66, 44), (82, 74, 50), (60, 56, 40), (92, 78, 56))))
    land.picture('plants.png', s.done(), True)
    return s


def heath_tile(seed=9, size=256):
    """heather from above, for the ground under it and for whole slopes far away: round cushions, purple and green, dark between them. It goes on over its edges"""
    g = np.random.default_rng(seed)
    out = np.ones((size, size, 3)) * (.105, .095, .075)
    zz, xx = np.mgrid[:size, :size]
    tones = np.array([(.40, .25, .37), (.46, .30, .43), (.36, .20, .31), (.24, .25, .15), (.29, .28, .17), (.33, .24, .22)])
    for _ in range(1100):
        r, c = g.uniform(4, 8), g.random(2) * size
        dx, dz = (xx - c[0] + size / 2) % size - size / 2, (zz - c[1] + size / 2) % size - size / 2
        d = np.hypot(dx, dz) / (r * (1 + .22 * np.sin(np.arctan2(dz, dx) * 7 + g.random() * 6)))
        t = tones[g.choice(6, p=(.24, .16, .16, .20, .14, .10))] * g.uniform(.8, 1.1)
        m = d < 1
        out[m] = (t * (1.12 - .62 * d[..., None] ** 1.6))[m]
    return np.clip(out * (1 + g.normal(0, .16, out.shape[:2]))[..., None], 0, 1)


@njit(cache=True)
def _lay(h, t, up):
    n = h.shape[0]
    for k in range(len(t)):
        ax, ay, az, bx, by, bz, cx, cy, cz = t[k, 0, 0], t[k, 0, 1], t[k, 0, 2], t[k, 1, 0], t[k, 1, 1], t[k, 1, 2], t[k, 2, 0], t[k, 2, 1], t[k, 2, 2]
        det = (bz - cz) * (ax - cx) + (cx - bx) * (az - cz)
        if abs(det) < 1e-9:
            continue
        for i in range(max(int(np.ceil(min(az, bz, cz) - 1e-4)), 0), min(int(np.floor(max(az, bz, cz) + 1e-4)), n - 1) + 1):
            for j in range(max(int(np.ceil(min(ax, bx, cx) - 1e-4)), 0), min(int(np.floor(max(ax, bx, cx) + 1e-4)), n - 1) + 1):
                u = ((bz - cz) * (j - cx) + (cx - bx) * (i - cz)) / det
                v = ((cz - az) * (j - cx) + (ax - cx) * (i - cz)) / det
                if u > -1e-4 and v > -1e-4 and u + v < 1.0001:
                    y = u * ay + v * by + (1 - u - v) * cy
                    h[i, j] = max(h[i, j], y) if up else y


def lay(heights, tris, up=False):
    """a table of heights as the triangles (k, 3, 3) of a mesh lie on it. up: only where they lie higher"""
    out, t = heights.astype(np.float64).copy(), tris.astype(np.float64).copy()
    t[..., [0, 2]] = (t[..., [0, 2]] / NEAR + .5) * (N - 1)
    _lay(out, t, up)
    return out


if __name__ == '__main__':
    from types import SimpleNamespace
    from PIL import Image

    def show(name, a, _=None):
        im = Image.fromarray(a)
        b = Image.new('RGBA', im.size, (70, 84, 44, 255))
        im.putalpha(im.getchannel('A').point(lambda v: 255 if v > 100 else 0))
        b.alpha_composite(im)
        b.resize((b.width * 3, b.height * 3), 0).convert('RGB').save('/tmp/w/plants.png')
    sheet(SimpleNamespace(picture=show))
