"""The pictures of everything small that grows: green beech leaves out of the scan, the rest painted here dot by dot.

    python3 green.py            # some seconds, writes game/assets/great/floor/
"""
import numpy as np
from PIL import Image
from scipy import ndimage as nd
import tiles as T


def noise(shape, seed, soft):
    n = nd.gaussian_filter(np.random.default_rng(seed).standard_normal(shape), soft)
    return n / n.std()


def beech():
    """nine whole green leaves, 3 x 3, stalk down"""
    S = 192
    im = np.zeros((3 * S, 3 * S, 4), np.float32)
    for i, (c, m) in enumerate(T.cut("scans/leaves_beech")[:9]):
        g = (c @ T.GREY)[..., None]
        k = (g / (g.sum() / m.sum()))
        c = np.clip(np.array([.290, .375, .115], np.float32) * k ** 1.5, 0, 1)
        a = Image.fromarray((np.dstack([c, m]) * 255).astype("uint8"))
        z = (S - 6) / max(a.size)
        a = a.resize((int(a.size[0] * z), int(a.size[1] * z)), Image.LANCZOS)
        y, x = i // 3 * S + (S - a.size[1]) // 2, i % 3 * S + (S - a.size[0]) // 2
        im[y:y + a.size[1], x:x + a.size[0]] = np.asarray(a, np.float32) / 255
    T.bleed(im)
    T.save("beech_leaf", im[..., :3], im[..., 3])


def feather():
    """one feather of a fern, its foot down: two rows of small toothed lobes, a light line in the middle"""
    W, H = 96, 128
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    v = 1 - yy / (H - 1)
    u = (xx / (W - 1) - .5) * 2
    lobes = 9
    lean = v - np.abs(u) * .10                               # lobes look a little to the tip
    f = (lean * lobes) % 1
    full = .97 * (1 - .15 * v)
    w = full * np.clip(1 - np.abs(f - .5) * 2, 0, 1) ** .33
    w *= 1 + .07 * np.sign(np.sin(f * 30))
    m = (np.abs(u) < w) | (np.abs(u) < .13)
    k = .78 + .30 * np.clip(1 - np.abs(f - .5) * 2.4, 0, 1) - .20 * np.abs(u)
    c = np.array([.270, .385, .130]) * k[..., None]
    rib = np.abs(u) < .07
    c[rib] = [.34, .38, .17]
    c *= (1 + .07 * noise((H, W), 3, 1.2))[..., None]
    im = np.dstack([c, m]).astype(np.float32)
    T.bleed(im)
    T.save("fern", im[..., :3], im[..., 3])


def heart():
    """a leaflet of wood sorrel, its foot down"""
    S = 64
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    v = 1 - yy / (S - 1)
    u = np.abs(xx / (S - 1) - .5) * 2
    top = .80 + .19 * np.sin(np.clip(u, 0, 1) * np.pi) ** .7
    half = np.where(v < .72, (v / .72) ** .75, np.sqrt(np.clip(1 - ((v - .72) / .30) ** 2, 0, 1)))
    m = (u < half * .99) & (v < top)
    c = np.array([.265, .385, .115]) * (.86 + .25 * v - .10 * u)[..., None]
    c[u < .05] = [.35, .46, .19]
    ribs = np.abs(((v - u * .6) * 7) % 1 - .5) > .44
    c[ribs & (u > .05)] *= 1.10
    im = np.dstack([c, m]).astype(np.float32)
    T.bleed(im)
    T.save("sorrel", im[..., :3], im[..., 3])


def fungi():
    """left half: the bracket fungus (rings on top, pores below). right half: the bonnet (cap above, gills and stalk below)"""
    W, H = 128, 128
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    t = np.clip(yy / 64, 0, 1)
    wob = .05 * noise((H, W), 5, 9)
    q = t + wob
    ring = .5 + .5 * np.sin(q * 34)
    a = np.array([.24, .19, .15]) + (np.array([.43, .36, .27]) - [.24, .19, .15]) * ring[..., None] * .7
    a = np.where((q > .80)[..., None], np.array([.50, .33, .17]), a)
    a = np.where((q > .92)[..., None], np.array([.62, .55, .42]), a)
    low = yy >= 64
    a[low] = np.array([.50, .44, .33]) * (.88 + .18 * ((xx[low] * 7 + yy[low] * 13) % 5 < 2))[:, None]
    b = np.array([.42, .25, .12]) * (1 - .28 * t[..., None]) + np.array([.16, .12, .06]) * (np.clip(t - .55, 0, 1) * 1.8)[..., None]
    b *= (1 - .10 * (np.sin(xx * 1.6) > .3) * (t > .35))[..., None]
    gill = (yy >= 72) & (yy < 92)
    b[gill] = np.array([.50, .41, .29]) * (.72 + .28 * (np.sin(xx[gill] * 1.1) > 0))[:, None]
    stalk = yy >= 92
    b[stalk] = [.43, .33, .23]
    im = np.concatenate([a, b], 1) * (1 + .06 * noise((H, 2 * W), 6, .8))[..., None]
    T.save("fungi", im)


if __name__ == "__main__":
    for f in (beech, feather, heart, fungi):
        f()
