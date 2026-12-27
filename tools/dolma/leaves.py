"""Vine leaves, two of them side by side, out of the photo scan leaves_ivy (CC0, ambientCG LeafSet017), whose leaves have the same five
lobes and veins:   python tools/dolma/leaves.py game/dolma/leaf.png     The stalk is at the bottom, red-green-blue and the outline in alpha.
They come out of salt water: olive, not grass green. An ivy leaf is a star, a vine leaf is nearly round with teeth all along its edge: so
the scan is pulled outwards until it fills that outline, and its veins go along. The two onion shells beside them come from veg.py."""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage

SCAN = '/mnt/project-files/cc0/scans/leaves_ivy/'
N = 256
im = np.asarray(Image.open(SCAN + 'colour.jpg').convert('RGB'), float) / 255
al = np.asarray(Image.open(SCAN + 'opacity.jpg').convert('L'), float) / 255
nm = np.asarray(Image.open(SCAN + 'normal_gl.jpg').convert('RGB').resize(im.shape[1::-1]), float) / 127.5 - 1
al = np.asarray(Image.fromarray((al * 255).astype('uint8')).resize(im.shape[1::-1]), float) / 255
k = im.shape[0] / 1000
out = np.zeros((N, N * 2, 4))
for n, (x, y, w, h) in enumerate([(45, 8, 340, 322), (60, 365, 348, 318)]):
    box = [int(q * k) for q in (x, y, x + w, y + h)]
    side = max(w, h)
    c = im[box[1]:box[3], box[0]:box[2]]
    a = al[box[1]:box[3], box[0]:box[2]]
    lab, m = ndimage.label(a > .5)
    big = 1 + np.argmax(ndimage.sum(a > .5, lab, range(1, m + 1)))
    a = ndimage.binary_erosion(lab == big, iterations=2).astype(float)      # without its pale rim
    c = np.stack([ndimage.distance_transform_edt(a < .5, return_indices=True)[1][q] for q in (0, 1)], 0)
    c = im[box[1]:box[3], box[0]:box[2]][c[0], c[1]]          # colour goes on a little outside the outline
    l = c.mean(2, keepdims=True)
    vein = np.clip((l - ndimage.gaussian_filter(l, (6 * k, 6 * k, 0))) * 5, 0, 1)
    t = np.clip((l - .18) / .5, 0, 1)
    olive = np.array([.20, .215, .055]) * (1 - t) + np.array([.50, .47, .17]) * t
    c = olive * .85 + c * np.array([.95, .80, .45]) * .15
    c = c * (1 - .42 * vein) + np.array([.50, .47, .21]) * .42 * vein
    light = np.clip(.55 + .5 * (nm[box[1]:box[3], box[0]:box[2]] @ (np.array([-.4, .5, .77]))), .6, 1.15)[..., None]
    c = c * light
    pic = np.concatenate([c, a[..., None]], 2)
    s = N - 8
    p = Image.fromarray((np.clip(pic, 0, 1) * 255).astype('uint8'), 'RGBA').resize((int(s * w / side), int(s * h / side)), Image.LANCZOS)
    q = np.asarray(p, float) / 255
    X, Y = n * N + (N - q.shape[1]) // 2, N - 4 - q.shape[0]
    out[:, n * N:(n + 1) * N, :3] = np.median(q[..., :3][q[..., 3] > .5], 0)
    out[Y:Y + q.shape[0], X:X + q.shape[1]] = q


def vine(pic, k):
    """the same leaf with a vine leaf's outline: every ray from its middle is stretched"""
    a = pic[..., 3] > .5
    y, x = np.nonzero(a)
    cy, cx = y.mean() + 8, x.mean()
    M = 720
    th = np.arange(M) / M * 2 * np.pi
    far = np.zeros(M)
    for i, t in enumerate(th):
        r = np.arange(4, N * .75)
        q = ndimage.map_coordinates(a.astype(float), [cy - r * np.cos(t), cx + r * np.sin(t)], order=1)
        far[i] = r[np.nonzero(q > .5)[0][-1]]
    far = ndimage.gaussian_filter(far, 16, mode='wrap')
    off = lambda c: (th - c + np.pi) % (2 * np.pi) - np.pi
    new = np.full(M, .90)
    for c, h, w in [(0, .24, .32), (1.12, .20, .34), (-1.10, .20, .34), (2.12, .15, .36), (-2.14, .15, .36)]:         # five lobes, the bays between them shallow
        new += h * np.exp(-(off(c + .03 * k) / w) ** 2)
    new -= .30 * np.exp(-(off(np.pi) / .15) ** 2)               # the bay at the stalk
    saw = (th * 41 / (2 * np.pi) + .3 * np.sin(th * 3 + k)) % 1
    teeth = .040 * (np.where(saw < .7, saw / .7, (1 - saw) / .3) - .5) * (1 - np.exp(-(off(np.pi) / .3) ** 2))
    new = new + teeth
    Y, X = np.mgrid[0:N, 0:N]
    s = N / 2 / 1.13 - 1
    mx, my = N / 2, N / 2 + 3
    r, t = np.hypot(X - mx, my - Y), np.arctan2(X - mx, my - Y) % (2 * np.pi)
    i = np.arange(M + 1) / M * 2 * np.pi
    rn, ro = np.interp(t, i, np.append(new, new[0])) * s, np.interp(t, i, np.append(far, far[0]))
    q = r * (ro * .93) / rn
    got = np.stack([ndimage.map_coordinates(pic[..., c], [cy - q * np.cos(t), cx + q * np.sin(t)], order=1, mode='nearest') for c in range(3)], 2)
    return np.concatenate([got, (r < rn)[..., None].astype(float)], 2)


for n in range(2):
    out[:, n * N:(n + 1) * N] = vine(out[:, n * N:(n + 1) * N], n)
def bleed(a):
    """leaf colour also outside the outline and over dark holes at it, or the leaf gets a black rim and black spots from far away"""
    good = ndimage.binary_erosion(a[..., 3] > .5, iterations=2) & (a[..., :3].sum(2) > .45)
    i = ndimage.distance_transform_edt(~good, return_distances=False, return_indices=True)
    a[..., :3] = a[..., :3][i[0], i[1]]
    return a


for n in range(2):
    out[:, n * N:(n + 1) * N] = bleed(out[:, n * N:(n + 1) * N])
old = Image.open(sys.argv[1]).convert('RGBA')                 # the onion shells stay
if old.width >= N * 4:
    out = np.concatenate([out, np.asarray(old, float)[:, N * 2:N * 4] / 255], 1)
Image.fromarray((np.clip(out, 0, 1) * 255).round().astype('uint8'), 'RGBA').save(sys.argv[1])
