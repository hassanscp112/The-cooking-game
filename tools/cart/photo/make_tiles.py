"""Turns CC0 photo scans into the tiles the cart is painted with.
   python make_tiles.py SCANS_DIR OUT_DIR
SCANS_DIR is the project's cc0/scans folder (one folder a scan: colour.jpg, normal_gl.jpg, ao.jpg). Its files are only read.
Each tile has the photo's own relief baked in (guide part 2, section 9) and is evened out to a mean of 1 (stored as 0.25),
so that the shader gives it the cart's colours and the photo gives it everything else."""
import os
import sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, distance_transform_edt

SRC, OUT = sys.argv[-2:]
os.makedirs(OUT, exist_ok=True)
SIZE = 1024


def rd(n, f):
    p = os.path.join(SRC, n, f + '.jpg')
    return np.asarray(Image.open(p).convert('RGB').resize((SIZE, SIZE), Image.LANCZOS), float) / 255 if os.path.exists(p) else None


def relief(n, turn=False):
    c, ao, nn = rd(n, 'colour'), rd(n, 'ao'), rd(n, 'normal_gl') * 2 - 1
    if turn:                                      # the grain runs along x in every tile: turn the picture and its slopes
        c, ao, nn = np.rot90(c, -1), None if ao is None else np.rot90(ao, -1), np.rot90(nn, -1)
        nn = np.stack([nn[..., 1], -nn[..., 0], nn[..., 2]], 2)
    L = np.array([-.45, .55, .7])
    L /= np.linalg.norm(L)
    d = (nn / np.linalg.norm(nn, axis=2, keepdims=True) * L).sum(2, keepdims=True)
    a = 1 if ao is None else ao[..., :1]
    return np.clip(c * (.45 + .55 * a) * np.clip(.55 + .6 * d, .35, 1.25), 0, 1), c


def save(name, lin):
    Image.fromarray((np.clip(lin * .25, 0, 1) ** (1 / 2.2) * 255).round().astype('uint8')).save(os.path.join(OUT, name + '.png'))


def even(rgb, wide=0, keep=None):
    """Linear light, mean 1 in each channel. `wide`: also takes out light and dark patches larger than this many dots."""
    x = rgb ** 2.2
    if wide:
        g = np.stack([gaussian_filter(x[..., i], wide, mode='wrap') for i in range(3)], 2)
        x = x / np.maximum(g, 1e-3)
    m = x[keep].mean(0) if keep is not None else x.mean((0, 1))
    return x / m


def field(mask):
    """Distance to the edge of a mask in dots, inside above .5. Moving the threshold grows or shrinks the patches along the photo's own shapes."""
    t = np.tile(mask, (3, 3))
    d = distance_transform_edt(t) - distance_transform_edt(~t)
    return np.clip(.5 + d[SIZE:2 * SIZE, SIZE:2 * SIZE] / 64, 0, 1)


hint = lambda x, k: x.mean(2, keepdims=True) + k * (x - x.mean(2, keepdims=True))          # the photo's own colours only as a hint
WOOD = dict(beam=('wood_beam-rough', True), boards=('wood_planks-dark-worn', False), old=('wood_planks-old-dark', True), grey=('wood_planks-old-grey', True))
for k, (n, t) in WOOD.items():
    save(k, even(relief(n, t)[0]))
e, _ = relief('wood_end-grain-cracked')
q = SIZE // 4
save('end', np.asarray(Image.fromarray((np.clip(even(e[q:3 * q, q:3 * q]) * .25, 0, 1) * 255).astype('uint8')).resize((SIZE, SIZE)), float) / 255 / .25)

# paint: the brushed, cracked skin of one scan, and where another one has let go of the wood
r, c = relief('wood_paint-blue')
skin = (c[..., 2] - c[..., 0]) > .10
x = even(r, 0, skin)
save('paint', np.repeat(np.clip(x.mean(2, keepdims=True), .25, 1.5), 3, 2))
r, c = relief('wood_paint-peeling-dark')
bare = gaussian_filter(c[..., 0] - c[..., 2], .8, mode='wrap') > .10
f = field(bare)
Image.fromarray((np.repeat(f[..., None], 3, 2) * 255).round().astype('uint8')).save(os.path.join(OUT, 'peel.png'))
print('bare share of the peeling scan %.2f' % bare.mean())

x = even(relief('iron_worn-dark')[0]) ** 2.0 * even(relief('iron_rust-smooth')[0], 200).mean(2, keepdims=True) ** .8
save('iron', x.mean(2, keepdims=True) + .25 * (x - x.mean(2, keepdims=True)))         # the scan's blue and orange cast stays only as a hint
save('rust', even(relief('iron_rust-smooth')[0]) ** 1.3)
r, c = relief('iron_rust-heavy')
rust = gaussian_filter(c[..., 0] - c[..., 2], .8, mode='wrap') > .13
Image.fromarray((np.repeat(field(rust)[..., None], 3, 2) * 255).round().astype('uint8')).save(os.path.join(OUT, 'rusted.png'))
print('rusted share %.2f' % rust.mean())
save('cloth', even(relief('cloth_canopy-coarse')[0]) ** 1.6)
save('cloth2', even(relief('cloth_canopy-heavy')[0]) ** 1.2)
save('thatch', hint(even(relief('reed_thatch', True)[0], 160) ** 1.15, .5))
save('leather', even(relief('leather_worn-dark')[0]) ** 1.5)
save('moss', hint(even(relief('moss_ground')[0], 120) ** 1.2, .3))
r = relief('copper_pot-stained')[0][690:930, 90:330]                  # a clean piece of the pot's wall, mirrored so that it repeats
r = np.asarray(Image.fromarray((r * 255).astype('uint8')).resize((SIZE // 2, SIZE // 2), Image.LANCZOS), float) / 255
r = np.concatenate([r, r[:, ::-1]], 1)
save('copper', hint(even(np.concatenate([r, r[::-1]], 0), 120) ** 2.2, .35))
d = even(relief('ground_mud-dark')[0]).mean(2, keepdims=True)
save('dirt', np.repeat(d, 3, 2))
w = gaussian_filter(even(relief('ground_mud-trodden')[0]).mean(2), 9, mode='wrap')
w = (w - w.mean()) / w.std() * .28 + 1
save('stain', np.repeat(w[..., None], 3, 2))
for n in sorted(os.listdir(OUT)):
    a = np.asarray(Image.open(os.path.join(OUT, n)), float) / 255
    print(n, a.shape, 'mean %.3f spread %.3f' % (a.mean(), a.std()))
