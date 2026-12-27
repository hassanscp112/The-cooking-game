"""The skins and the insides of everything that is stuffed besides vine leaves, and the ribs under it. All of it is taken from the CC0 photo scans
(pear, apple, pomegranate and onion skin, cucumber slices, see cc0/scans/SOURCES.md):   python tools/dolma/veg.py game/dolma/veg.png
Eight rows of 128: zucchini, aubergine, pepper, tomato, rib, boiled onion, corer, stalks. Left the skin, from the closed end (below) to the
cap (above), then the flesh, then the cap. Also two shells of onion for the wrap shader, beside the two vine leaves in leaf.png:
python tools/dolma/veg.py game/dolma/veg.png game/dolma/leaf.png"""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage

SCANS = '/mnt/project-files/cc0/scans/'
rng = np.random.default_rng(4)


def crop(scan, x0, y0, x1, y1, w, h, turn=False):
    im = Image.open(SCANS + scan + '/colour.jpg').convert('RGB')
    W, H = im.size
    im = im.crop((int(x0 * W), int(y0 * H), int(x1 * W), int(y1 * H)))
    if turn:
        im = im.transpose(Image.ROTATE_90)
    a = np.asarray(im, float) / 255
    bad = ndimage.binary_dilation(a.max(2) < .09, iterations=3)          # holes in the scan take what is beside them
    if bad.any() and not bad.all():
        i = ndimage.distance_transform_edt(bad, return_indices=True)[1]
        a = np.where(bad[..., None], ndimage.gaussian_filter(a[i[0], i[1]], (5, 5, 0)), a)
    return np.asarray(Image.fromarray((a * 255).astype('uint8')).resize((w, h), Image.LANCZOS), float) / 255


def own(a, soft=14):
    """only what is fine in it: light and dark round 1"""
    l = a.mean(2)
    return (l / np.maximum(ndimage.gaussian_filter(l, soft, mode='wrap'), .02))[..., None]


def round_(a):
    """its left and right edges fit together"""
    w = a.shape[1]
    t = np.clip(np.abs(np.linspace(-1, 1, w)) * 6 - 5, 0, 1)[None, :, None] * .5
    return a * (1 - t) + a[:, ::-1] * t


step = lambda a, b, x: np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1))
mix = lambda a, b, t: a * (1 - t) + b * t
C = np.array
out = np.zeros((1024, 512, 3))
v = np.linspace(1, 0, 128)[:, None, None]                    # 1 at the cap
u = np.linspace(0, 1, 256)[None, :, None]


def row(n, skin, flesh, cap):
    out[n * 128:(n + 1) * 128, :256] = round_(skin)
    out[n * 128:(n + 1) * 128, 256:384] = flesh
    out[n * 128:(n + 1) * 128, 384:512] = cap


pear = lambda w, h, k=0.: crop('food_pear-skin', .03 + k, .45, .40 + k, .95, w, h)
apple = lambda w, h: crop('food_apple-skin', .36, .53, .60, .90, w, h)
pome = lambda w, h: crop('food_pomegranate-skin', .20, .06, .55, .30, w, h, True)
cuke = lambda x, y: crop('food_cucumber-cut', x - .10, y - .10, x + .10, y + .10, 128, 128)
slices = cuke(.165, .165)

# zucchini: dark green with pale streaks and dots along it
s = own(pear(256, 128)) ** 1.6
bands = .5 + .5 * np.cos(u * 2 * np.pi * 7 + .8 * np.sin(v * 5) + own(pear(256, 128, .2))[..., :1] * 2)
fine = ndimage.gaussian_filter(rng.random((128, 256)), (9, .8), mode='wrap')[..., None]
fine = np.clip((fine - fine.mean()) / fine.std() * .5 + .5, 0, 1)
t = np.clip(bands * .55 + fine * .55 - .25, 0, 1)
skin = mix(C([.125, .205, .060]), C([.36, .44, .17]), t) * s
flesh = own(slices, 20) * mix(C([.74, .74, .45]), C([.60, .66, .30]), .35)
row(0, skin, flesh, np.concatenate([skin[:, :128]], 1) * C([.95, 1., .9]))

# aubergine: nearly black purple, a little brown at its end
a = own(apple(256, 128), 24)
skin = C([.115, .050, .115]) * a ** 1.4 * (1 + .55 * step(.35, 1., fine))
skin = mix(skin, C([.24, .13, .15]) * a, step(.80, 1., v) * .5)
flesh = own(cuke(.5, .5), 20) ** .7 * C([.74, .68, .46])
row(1, skin, flesh, C([.20, .25, .10]) * own(pear(128, 128)) ** 1.4 * mix(1., .75, v))

# pepper: green, paler on its shoulders
a = own(crop('food_apple-skin', .04, .45, .28, .92, 256, 128), 18)
skin = mix(C([.235, .335, .070]), C([.40, .46, .13]), np.clip(fine * .7 + .1, 0, 1)) * a ** .8 * (1 + .12 * v)
row(2, skin, own(slices, 20) ** .8 * C([.56, .62, .25]), skin[:, 64:192] * .95)

# tomato: red, orange-green shoulders
a = own(pome(256, 128), 20)
skin = C([.52, .085, .038]) * a ** .9 * (1 + .10 * fine)
skin = mix(skin, C([.62, .30, .08]) * a, step(.70, 1.05, v + .10 * (fine - .5)) * .75)
row(3, skin, own(cuke(.83, .5), 16) * C([.66, .20, .085]), mix(skin[:, :128], C([.58, .32, .10]) * a[:, :128], .4))

# rib: a lamb chop. Its flat sides are lean meat with a little fat in it (u = 0 and .5), one edge is a rim of fat (u = .25)
meat = np.asarray(Image.open('game/assets/food/meat.png').convert('RGB'), float) / 255
m = np.asarray(Image.fromarray((meat[:110, 10:240] * 255).astype('uint8')).resize((256, 128), Image.LANCZOS), float) / 255
grain = ndimage.gaussian_filter(rng.random((128, 256)), (3, 5), mode='wrap')[..., None]
grain = np.clip((grain - grain.mean()) / grain.std() * .5 + .5, 0, 1)
big = ndimage.gaussian_filter(rng.random((128, 256)), (13, 17), mode='wrap')[..., None]
big = np.clip((big - big.mean()) / big.std() * .5 + .5, 0, 1)
skin = mix(C([.47, .150, .120]), C([.35, .085, .075]), grain) * own(m, 20) ** .8
fat = C([.80, .69, .55]) * own(m, 20) ** .4 * (1 - .12 * grain)
rim = 1 - step(.055, .105, np.abs(u - .25) + .03 * (big - .5))
vein = ndimage.gaussian_filter(rng.random((128, 256)), (2.2, 9), mode='wrap')[..., None]
vein = np.clip((vein - vein.mean()) / vein.std() * .5 + .5, 0, 1)
line = step(.78, 1.0, vein) * step(.35, .75, big) * .8                  # fine streaks of fat, more of them in some places
skin = skin * (.82 + .36 * big)
skin = mix(skin, fat, np.maximum(rim, line * .75))
bone = own(crop('food_cheese-cut', .3, .3, .6, .6, 128, 128)) ** .8 * C([.80, .72, .58])
row(4, skin, bone, bone * mix(.8, 1., v))

# a boiled onion: glassy, its veins from pole to pole
o = crop('food_onion', .05, .50, .20, .90, 256, 128)
l = own(o, 10)
skin = mix(C([.74, .70, .52]), C([.80, .72, .60]), fine) * l ** 1.5
skin = mix(skin, C([.60, .54, .33]) * l, step(.82, 1., v) * .7 + step(.12, .0, v) * .5)
row(5, skin, skin[:, :128], skin[:, 128:])

# the corer
w = crop('wood_oiled-dark', .1, .1, .5, .3, 256, 128, True)
row(6, w * C([1.25, 1.1, .95]), crop('iron_worn-dark', .1, .1, .5, .5, 128, 128) * 1.3, crop('iron_worn-dark', .5, .1, .9, .5, 128, 128) * 1.3)
g = C([.24, .27, .10]) * own(pear(256, 128)) ** 1.4 * (.75 + .5 * fine)
row(7, g, g[:, :128], g[:, 128:])
Image.fromarray((np.clip(out, 0, 1) * 255).round().astype('uint8')).save(sys.argv[1])

if len(sys.argv) > 2:                                        # onion shells: long ovals, veins across, thin at the edge
    leaf = np.asarray(Image.open(sys.argv[2]).convert('RGBA'), float) / 255
    leaf = leaf[:, :512]
    N = 256
    both = np.zeros((N, 2 * N, 4))
    y, x = np.mgrid[0:N, 0:N] / (N - 1.) * 2 - 1
    for k, box in enumerate([(.05, .50, .20, .90), (.055, .54, .185, .86)]):
        c = crop('food_onion', *box, N, N, True)[:, ::1 - 2 * k]
        l = own(c, 16)
        vein = ndimage.gaussian_filter(rng.random((N, N)), (1.6, 60), mode='wrap')[..., None]
        vein = np.clip((vein - vein.mean()) / vein.std() * .5 + .5, 0, 1)
        col = mix(C([.72, .69, .47]), C([.50, .50, .27]), vein ** 2 * .7) * l ** 1.3
        wob_ = .03 * np.sin(np.arctan2(y, x) * 5 + k * 2) + .02 * np.sin(np.arctan2(y, x) * 9 + k)
        rr = (np.abs(x) ** 2.4 + np.abs(y / .97) ** 3.2) ** (1 / 2.8) + wob_
        col = mix(col, C([.52, .47, .26]) * l, step(.82, .97, rr)[..., None] * .5)
        both[:, k * N:(k + 1) * N, :3] = col
        both[:, k * N:(k + 1) * N, 3] = rr < .985
    Image.fromarray((np.clip(np.concatenate([leaf, both], 1), 0, 1) * 255).round().astype('uint8'), 'RGBA').save(sys.argv[2])
