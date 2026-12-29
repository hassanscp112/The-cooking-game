"""The marsh's own stuffs. Everything woven, bundled or trodden here is made out of one CC0 photo scan of a reed roof, strip by strip."""
import os

import numpy as np
from PIL import Image
from scipy import ndimage

import tiles
from scans import read, small                                  # noqa: E402  (tiles.py has put tools/art on the path)

SCANS = [os.environ.get('SCANS_LANDS', '/mnt/project-files/cc0/scans-lands'), os.environ.get('SCANS', '/mnt/project-files/cc0/scans')]
S = 256
# name: (scan, saturation, brightness, tint, crop, how strongly its big light and dark patches are evened out 0..1)
TILES = {
    'mud': ('ground_mud-trodden', .95, 1.02, (1.06, .97, .84), None, .6),
    'sedge': ('Ground037', .66, .60, (.98, 1.0, .66), None, .8),
    'crackmud': ('mud_cracked_dry_03', .45, .84, (1.02, .96, .88), None, .5),
    'palesand': ('Ground054', .75, 1.20, (1.12, .96, .78), None, .8),
    'drygrass': ('Ground037', .62, .92, (1.16, .98, .66), None, .7),
    'bed': ('ground_mud-dark', .9, .92, (.92, 1.02, .78), None, .6),
    'tar': ('wood_oiled-dark', .35, 1.25, (.92, .98, 1.02), None, .3),
    'wood': ('wood_grey-raw', .30, .80, (1.08, .98, .84), None, .3),
    'rope': ('cloth_burlap-dense', .8, .74, (1.04, .94, .76), (0, 0, .25, .25), 0.),
    'hide': ('leather_wrinkled', .25, .62, (1.02, 1.0, 1.0), (0, .1, .4, .5), .5),
}
STRAW = np.array([[.115, .075, .045], [.33, .235, .135], [.575, .45, .27], [.745, .635, .42], [.86, .785, .58]])


def ramp(g, tone=STRAW, even=.9):
    """light and dark of the scan as the colours of dry reed"""
    g = (g - g.mean()) / (g.std() * 5.2) * even + .5
    x = np.clip(g, 0, .9999) * (len(tone) - 1)
    i = x.astype(int)
    f = (x - i)[..., None]
    return tone[i] * (1 - f) + tone[i + 1] * f


def reeds(size=1024):
    c = read(os.path.join(SCANS[1], 'reed_thatch'), None, size) @ [.3, .59, .11]
    return c * (1 + .85 * (c.mean() / ndimage.gaussian_filter(c, size / 9, mode='wrap') - 1))


def thatch():
    """reeds side by side, lying along the picture's height"""
    return small(ramp(reeds()), S)


def bundle():
    """a bundle of reeds along the picture's height, thicker reeds than life"""
    r = reeds()[:, :620]
    f = np.clip(np.arange(160) / 160, 0, 1)[None, :]            # its right edge runs over into its left one
    r = np.concatenate([r[:, 460:620] * (1 - f) + r[:, :160] * f, r[:, 160:460]], 1)
    return small(ramp(np.asarray(Image.fromarray(r.astype(np.float32)).resize((1024, 1024), Image.BICUBIC), float)), S)


def mat(strips=26):
    """split reeds woven two over two under, the slant turning every few strips: the zigzag of a real floor mat"""
    n = strips * 40
    r = ramp(reeds(1024), even=.7)
    g = np.random.default_rng(4)
    w = n // strips
    out = np.zeros((n, n, 3))
    x = (np.arange(w) + .5) / w * 2 - 1
    bulge = .62 + .42 * np.sqrt(1 - x ** 2 * .96)
    lay = {}
    for a in (0, 1):
        for i in range(strips):
            j = g.integers(0, 1024 - w)
            q = np.resize(r[:, j:j + w], (n, w, 3)) if n > 1024 else r[:n, j:j + w]
            q = np.concatenate([q, r[:max(n - len(q), 0), j:j + w]], 0)[:n] * bulge[None, :, None] * g.uniform(.80, 1.12)
            lay[a, i] = q
    half = strips // 2
    for i in range(strips):
        for j in range(strips):
            s = j if j < half else strips - 1 - j
            up = (i + s) % 4 < 2
            along = np.linspace(-1, 1, w)
            dip = (.74 + .30 * np.sqrt(1 - along ** 2 * .9))[:, None]
            if up:
                out[i * w:(i + 1) * w, j * w:(j + 1) * w] = lay[0, j][i * w:(i + 1) * w] * dip[:, :, None]
            else:
                out[i * w:(i + 1) * w, j * w:(j + 1) * w] = lay[1, i][j * w:(j + 1) * w].transpose(1, 0, 2) * dip.T[:, :, None] * .93
    return small(out, S)


def strewn(seed, many, long, wide, dark=.5, tone=STRAW, slant=None):
    """cut reeds lying about, trodden flat: strips of the scan, thrown on each other"""
    n = 768
    r = (np.clip(ramp(reeds(1024), tone), 0, 1) * 255).astype(np.uint8)
    g = np.random.default_rng(seed)
    base = Image.fromarray(r).rotate(90).resize((n, n))
    out = Image.fromarray((np.asarray(base, float) * dark * .8).astype(np.uint8))
    for k in range(many):
        l_, w_ = int(g.uniform(*long)), int(g.uniform(*wide))
        x, y = g.integers(0, 1024 - w_), g.integers(0, 1024 - l_)
        s = r[y:y + l_, x:x + w_].astype(float) * (dark + (1.12 - dark) * k / many) * g.uniform(.78, 1.12)
        s[:, 0] *= .55
        s[:, -1] *= .72
        a = g.uniform(0, 360) if slant is None else slant + g.normal(0, 16)
        p = Image.fromarray(np.clip(s, 0, 255).astype(np.uint8)).convert('RGBA').rotate(a, expand=True, resample=Image.BICUBIC)
        cx, cy = g.integers(0, n, 2)
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                at = (int(cx + ox - p.width / 2), int(cy + oy - p.height / 2))
                if at[0] < n and at[1] < n and at[0] + p.width > 0 and at[1] + p.height > 0:
                    out.paste(p, at, p)
    return small(np.asarray(out, float) / 255, S)


def stacked():
    """the edge of an island: layer upon layer of cut reeds, none as thick as the next, their ends sticking out, wet and dark below each layer"""
    r = ramp(reeds(1024)).transpose(1, 0, 2)
    g = np.random.default_rng(8)
    cut = np.cumsum(g.uniform(.55, 1.5, 9))
    cut = np.concatenate([[0], cut / cut[-1]]) * 1024
    wob = ndimage.gaussian_filter1d(g.standard_normal((9, 1024)), 26, axis=1, mode='wrap')
    wob = wob / wob.std() * 9
    y = np.arange(1024)[:, None]
    ends = ndimage.zoom(g.random((128, 256)), (8, 4), order=0)
    out = np.zeros((1024, 1024, 3))
    for i in range(9):
        for o in (-1024, 0, 1024):
            top, low = cut[i] + wob[i] + o, cut[i + 1] + wob[(i + 1) % 9] + o
            f = (y - top) / (low - top)
            m = (f >= 0) & (f < 1)
            k = (1.12 - .80 * np.clip(f, 0, 1) ** 1.6) * (.66 + .5 * ends) * (.86 + .28 * ((i * .618) % 1))
            out[m] = (np.roll(r, 113 * i, 1) * k[..., None])[m]
    return small(out, S)


def tops(seed=6):
    """a bed of reeds from above, plume by plume, all combed by the same wind"""
    from PIL import ImageDraw
    n = 768
    g = np.random.default_rng(seed)
    im = Image.new('RGB', (n, n), (52, 54, 34))
    d = ImageDraw.Draw(im)
    leaf = np.array([(92, 98, 56), (108, 110, 62), (78, 88, 50), (138, 124, 74), (122, 112, 66)], float)
    head = np.array([(146, 122, 98), (128, 104, 86), (164, 142, 112), (112, 92, 78)], float)
    for k in range(5200):
        f = k / 5200
        x, y = g.random(2) * n
        plume = f > .55 and g.random() < .5
        a = .5 + g.normal(0, .5 if not plume else .22)
        l_ = g.uniform(14, 34) if not plume else g.uniform(12, 22)
        c = (head if plume else leaf)[g.integers(4)] * (.55 + .55 * f) * g.uniform(.85, 1.1)
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                if -40 < x + ox < n + 40 and -40 < y + oy < n + 40:
                    d.line([(x + ox, y + oy), (x + ox + np.cos(a) * l_, y + oy + np.sin(a) * l_)], fill=tuple(int(v) for v in np.clip(c, 0, 255)), width=5 if plume else 3)
    return small(np.asarray(im, float) / 255, S)


def make(land):
    wet = STRAW * [.62, .60, .56]
    drawn = {'thatch': thatch(), 'bundle': bundle(), 'mat': mat(), 'litter': strewn(3, 2600, (60, 190), (6, 13)), 'stacked': stacked(), 'tops': tops(),
             'trodden': strewn(5, 2200, (70, 220), (5, 10), .55, wet, 90)}
    try:
        from desert_tiles import scales
        drawn['palm'] = scales()
    except ImportError:
        pass
    return tiles.pile(SCANS, TILES, land.file('tiles.png'), drawn, look=os.environ.get('LOOK'))


if __name__ == '__main__':
    import types
    os.environ['LOOK'] = '/tmp/marsh_tiles.jpg'
    os.makedirs('/tmp/marsh', exist_ok=True)
    print(make(types.SimpleNamespace(file=lambda f: '/tmp/marsh/' + f)))
