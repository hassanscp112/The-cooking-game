"""What grows where the sky is open: closed turf, knee-high grass of August, its seed heads, and a few flowers. Real blades, no cards.

Two kinds of grass carry seeds here, as on real clearings in beech woods: tufted hair grass with its golden cloud of fine branches, and wood small-reed with its
narrow plume. Flowers: yarrow, knapweed, hawkbit, devil's-bit. None of them has four petals in a cross.

COLOR as everywhere (forms.py): r how much light gets in, b how far the wind moves it, a 0 a band that turns to the eye. And g: how dry, 0 green to 1 straw.
On a band of a flower g says more: .5 + which flower / 16 is the colour of its head. a .6: a leaf without a picture, in the colour of the stalks.
Each blade and each stalk has lucky numbers of its own, so the plainer shapes have theirs in the same places.
"""
import numpy as np
import forms as F


def dried(m, g):
    m["c"][:, 1] = g
    return m


def tussock(seed, many, long, wide, bow=(.7, 1.7), spread=.06, parts=4, up=(1.05, 1.5), old=.18, of=None):
    """a bunch of blades. old: so many of them are straw already, the others only at the tip. of: so many the full shape has, of which these are some"""
    out = []
    of = of or many
    for k in np.linspace(0, of - 1, many).round().astype(int):
        r = F.rng([seed, k])
        w = k * 2.39996 + r.normal() * .3
        q = spread * np.sqrt((k + .5) / of)
        straw = r.random() < old
        m = F.blade((q * np.cos(w), -.02, q * np.sin(w)), w + r.normal() * .5, long * r.uniform(.55, 1.15) * (.8 if straw else 1), wide * r.uniform(.7, 1.2), r.uniform(*bow) * (1.25 if straw else 1),
                    tint=r.uniform(.78, 1.1), up=r.uniform(*up), parts=parts)
        t = np.repeat(np.linspace(0, 1, parts + 1), 2)
        out.append(dried(m, .72 + .28 * t if straw else r.uniform(0, .18) + .5 * t ** 3))
    return F.join(out)


def band(path, rad, g, sway, light=1.):
    m = F.ribbon(path, rad)
    m["c"][:, 0], m["c"][:, 1], m["c"][:, 2] = light, g, np.repeat(np.broadcast_to(sway, len(path)), 2)
    return m


def stalk(r, tall, lean, bow, n, at=.04):
    """the line of a stalk, and how far up each of its points is"""
    w, q = r.uniform(0, 2 * np.pi), at * np.sqrt(r.random())
    t = np.linspace(0, 1, n)
    a = np.pi / 2 - lean - bow * t ** 2.2
    d = np.array([np.cos(w), np.sin(w)])
    h, y = np.cumsum(np.r_[0, np.cos(a[:-1]) * tall / (n - 1)]), np.cumsum(np.r_[-.02, np.sin(a[:-1]) * tall / (n - 1)])
    return np.stack([q * d[0] + d[0] * h, y, q * d[1] + d[1] * h], 1), t


def hair(seed, stalks, tall, level=0):
    """tufted hair grass: stalks that bow under a wide, thin cloud of branches, each finer than a hair with two or three grains on it"""
    out = []
    for n in range([stalks, stalks, max(3, stalks * 2 // 3)][level]):
        r = F.rng([100 + seed, n])
        L = tall * r.uniform(.72, 1.1)
        c, t = stalk(r, L, r.uniform(.05, .38), r.uniform(.25, .8), 9)
        k = [9, 5, 3][level]
        i = np.linspace(0, 8, k).round().astype(int)
        out.append(band(c[i], np.interp(t[i], [0, 1], [.0011, .0005]) * [1, 1, 1.5][level], .55 + .4 * t[i].repeat(2), t[i] ** 1.5, .55 + .45 * np.repeat(t[i], 2)))
        long_, rings = L * .30, [8, 5, 3][level]
        for j in range(rings):
            s = (j + .3) / rings
            p = np.array([np.interp(1 - .30 * (1 - s), t, c[:, a]) for a in range(3)])
            size = long_ * .42 * (1 - s) ** .7 * (.5 + .5 * min(1, s * 5)) + .012
            for b in range([4, 3, 2][level]):
                w = j * 1.1 + b * 2 * np.pi / [4, 3, 2][level] + r.normal() * .4
                e = F.unit(np.array([np.cos(w), r.uniform(.25, .95), np.sin(w)]))
                l = size * r.uniform(.6, 1.15)
                q = p + np.array([0, .5, 1])[:, None] * e * l - np.array([0, .03, .16])[:, None] * np.array([0, l, 0])
                if level == 0:
                    out.append(band(q, np.full(3, .0004), .95, .9))
                    for u in (.45, .75, 1.):
                        g = np.array([np.interp(u, [0, .5, 1], q[:, a]) for a in range(3)])
                        d = F.unit(e + r.normal(size=3) * .35) * .0035
                        out.append(band(np.stack([g - d, g + d]), np.array([.0014, .0009]), 1., 1.))
                else:
                    out.append(band(q[[0, 2]], np.array([.0012, .0024]) * [1, 1, 1.7][level], 1., .95))
    return F.join(out)


def reed(seed, stalks, tall, level=0):
    """wood small-reed: stiff, upright, a narrow plume the colour of straw"""
    out = []
    for n in range(stalks):
        r = F.rng([140 + seed, n])
        L = tall * r.uniform(.75, 1.08)
        c, t = stalk(r, L, r.uniform(.0, .20), r.uniform(.05, .38), 9, .07)
        i = np.linspace(0, 8, [7, 4, 3][level]).round().astype(int)
        out.append(band(c[i], np.interp(t[i], [0, 1], [.0016, .0007]), .45 + .4 * t[i].repeat(2), t[i] ** 1.5, .55 + .45 * np.repeat(t[i], 2)))
        long_ = L * r.uniform(.17, .23)
        on = lambda s: np.array([np.interp(1 - long_ / L * (1 - s), t, c[:, a]) for a in range(3)])
        tip = F.unit(c[-1] - c[-2])
        if level == 0:
            for j in range(26):
                s = (j + .5) / 26
                w = j * 2.4
                e = F.unit(tip + np.array([np.cos(w), 0, np.sin(w)]) * r.uniform(.25, .6))
                l = .022 * np.sin(np.pi * (.12 + .8 * s)) + .006
                out.append(band(np.stack([on(s), on(s) + e * l]), np.array([.0022, .0008]), 1., .95))
        else:
            s = np.linspace(0, 1, 4)
            out.append(band(np.stack([on(q) for q in s]), .0085 * np.array([.45, 1, .75, .12]), 1., .95))
    return F.join(out)


HEAD = (.034, .017, .016, .0125)                                # half as wide as a head of each: yarrow, knapweed, hawkbit, devil's-bit
TALL = (.46, .52, .30, .58)


def dome(p, up, size, high, cell, n=4):
    """a head: a round cushion with its picture from above on it"""
    a = np.linspace(-1, 1, n)
    U, V = np.meshgrid(a, a, indexing="ij")
    up = F.unit(np.asarray(up, float)); s = F.unit(np.cross(up, [.3, .1, 1.])); q = np.cross(s, up)
    d = np.clip(U ** 2 + V ** 2, 0, 2)
    P = np.asarray(p) + size * (U[..., None] * s + V[..., None] * q) + (high * (1 - d))[..., None] * up
    m = F.sheet(P, np.stack([(cell + .5 + .49 * U) / 4, .5 + .49 * V], -1))
    m["n"] = F.unit(m["n"] * np.sign(m["n"] @ up)[:, None] + up * .6)
    m["c"][:, 2] = 1.
    return m


def leaf(m):
    m["c"][:, 3] = .6
    return m


def flower(cell, level=0):
    out = []
    for k in range([3, 3, 4, 3][cell]):
        r = F.rng([180 + cell, k])
        L = TALL[cell] * r.uniform(.7, 1.12)
        c, t = stalk(r, L, r.uniform(.02, .25), r.uniform(0, .35), 7, .06)
        out.append(band(c[::1 if level == 0 else 3], np.interp(t, [0, 1], [.0016, .0010])[::1 if level == 0 else 3], .0, t[::1 if level == 0 else 3] ** 1.5, .6))
        heads = [(c[-1], F.unit(c[-1] - c[-2]))]
        if cell in (1, 3):                                   # these branch
            for j in range(2):
                p = c[4]; w = r.uniform(0, 6.28); e = F.unit(np.array([np.cos(w) * .5, 1, np.sin(w) * .5])); q = p + e * L * r.uniform(.2, .34)
                out.append(band(np.stack([p, q]), np.array([.0011, .0009]), 0., [.6, 1.], .8)); heads.append((q, e))
        for p, e in heads:
            s = HEAD[cell] * r.uniform(.8, 1.1)
            if level < 2:
                out.append(dome(p, e, s, s * (.28, .75, .22, .8)[cell], cell, 4 if level == 0 else 2))
                if level == 0 and cell == 0:
                    for w in np.arange(5) * 1.2566:          # the little ribs under the white plate
                        out.append(band(np.stack([p - e * s * .9, p + np.array([np.cos(w), 0, np.sin(w)]) * s * .7]), np.array([.0009, .0007]), 0., 1., .7))
                if level == 0 and cell == 1:                 # the brown scaly egg under the purple
                    out.append(band(np.stack([p - e * s * 1.25, p - e * s * .6, p]), np.array([.3, .62, .4]) * s, 0., 1., .6))
            else:
                out.append(band(np.stack([p - e * s * .8, p + e * s * .8]), np.array([s, s]) * .8, .5 + cell / 16, 1.))
        if level < 2 and cell != 2:
            for j in range(5 if level == 0 else 3):          # narrow leaves along the stalk
                p = c[1 + j % 4]
                out.append(leaf(F.blade(p, r.uniform(0, 6.28), L * r.uniform(.14, .24), .007, 1.1, parts=2, up=.9)))
    if cell == 2 and level < 2:                              # hawkbit has all its leaves flat on the ground
        out.append(leaf(F.grass(190, 9, .09, .012, (.3, .7), .01, parts=2)))
    return F.join(out)


def shapes():
    """every shape by its name, the plainer ones with ~1, ~2, ~3. A blade should never be much thinner than a dot of the picture (1.8 mm for each metre away),
    or it sparkles while one walks: that says where one shape goes over into the next (REACH in floor.gd)"""
    o = {}
    for k in range(3):
        L = (.36, .42, .31)[k]
        o[f"meadow_{k}"] = tussock(k, (38, 44, 32)[k], L, .0048, old=(.16, .24, .10)[k])
        o[f"meadow_{k}~1"] = tussock(k, (19, 22, 16)[k], L, .0088, parts=3, of=(38, 44, 32)[k], old=(.16, .24, .10)[k])
        o[f"meadow_{k}~2"] = tussock(k, (8, 9, 7)[k], L * .98, .021, parts=2, old=.2, spread=.07, of=(38, 44, 32)[k])
        o[f"meadow_{k}~3"] = tussock(k, 5, L * .94, .046, parts=2, old=.0, spread=.10, bow=(.5, 1.2), of=(38, 44, 32)[k])
    for k in range(2):
        o[f"turf_{k}"] = tussock(20 + k, 58, .105, .0036, spread=.17, parts=3, up=(.7, 1.5), old=.22)
        o[f"turf_{k}~1"] = tussock(20 + k, 24, .105, .0085, of=58, spread=.17, parts=2, up=(.7, 1.5), old=.22)
        o[f"turf_{k}~2"] = tussock(20 + k, 9, .105, .020, of=58, spread=.17, parts=2, up=(.7, 1.5), old=.22)
        for l in range(3):
            e = f"~{l}" if l else ""
            o[f"hair_{k}" + e] = hair(k, (7, 5)[k], (.86, .74)[k], l)
            o[f"reed_{k}" + e] = reed(k, (4, 6)[k], (.92, .80)[k], l)
    for k in range(4):
        for l in range(3):
            o[f"flower_{k}" + (f"~{l}" if l else "")] = flower(k, l)
    return o


if __name__ == "__main__":
    for n, m in shapes().items():
        print(n.ljust(14), len(m["i"]), "triangles", m["v"].min(0).round(2), m["v"].max(0).round(2))
