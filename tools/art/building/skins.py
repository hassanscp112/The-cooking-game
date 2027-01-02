"""The building system's materials, made from real photo scans (all CC0, list in README.md).
    python3 skins.py SCANS_DIR CC0_DIR OUT_DIR
Each comes as two pictures: NAME.webp its colour, NAME_n.webp how it bends the light (red, green) and how high it lies (blue)."""
import sys
import numpy as np
from PIL import Image, ImageFilter

SCANS, CC0, OUT = sys.argv[1:4]
N = 1024


def get(path, size=N, grey=False):
    im = Image.open(path).convert("L" if grey else "RGB")
    return np.asarray(im.resize((size, size), Image.LANCZOS), np.float32) / 255.0


def blur(a, r):
    """wraps round, so what fits stays fitting"""
    f = np.fft.fft2(a, axes=(0, 1))
    n = a.shape[0]
    k = np.exp(-2.0 * (np.pi * r * np.fft.fftfreq(n)) ** 2)
    k2 = k[:, None] * k[None, :]
    return np.real(np.fft.ifft2(f * (k2[..., None] if a.ndim == 3 else k2), axes=(0, 1))).astype(np.float32)


def evened(c, r, much):
    """takes the big light and dark patches out, or one sees where the picture begins again"""
    low = blur(c, r)
    return c * (1.0 + much * (low.mean((0, 1)) / np.maximum(low, 0.02) - 1.0))


def graded(c, mean, contrast=1.0, colour=1.0):
    g = c.mean(2, keepdims=True)
    c = g + (c - g) * colour
    m = c.mean((0, 1))
    return np.clip((c - m) * contrast + np.array(mean, np.float32), 0.0, 1.0)


def bent(h, much):
    """light-bending picture out of a height"""
    x = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * much
    y = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * much
    l = np.sqrt(x * x + y * y + 1.0)
    return np.stack([-x / l, y / l], 2) * 0.5 + 0.5


def levels(h):
    lo, hi = np.percentile(h, [1, 99])
    return np.clip((h - lo) / max(hi - lo, 1e-4), 0.0, 1.0)


def save(name, c, n, h):
    Image.fromarray((np.clip(c, 0, 1) * 255 + 0.5).astype(np.uint8)).save(f"{OUT}/{name}.webp", quality=92, method=6)
    both = np.concatenate([n[..., :2], h[..., None]], 2)
    Image.fromarray((np.clip(both, 0, 1) * 255 + 0.5).astype(np.uint8)).save(f"{OUT}/{name}_n.webp", quality=94, method=6)
    for k in (name, name + "_n"):                               # with smaller copies for far away, packed for the graphics card
        with open(f"{OUT}/{k}.webp.import", "w") as f:
            f.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=2\ncompress/high_quality=false\nmipmaps/generate=true\ndetect_3d/compress_to=0\n')
    print(name, "mean", (c.mean((0, 1)) * 255).astype(int))


def poly(name):
    return [get(f"{SCANS}/{name}_{k}.jpg", N, k == "disp") for k in ("diff", "nor_gl", "disp")]


def scan(name):
    return [get(f"{CC0}/{name}/{k}.jpg") for k in ("colour", "normal_gl")]


def fits(a, over):
    """makes a picture's top and bottom run into each other"""
    n = a.shape[0] - over
    w = np.linspace(0, 1, over, dtype=np.float32)[:, None]
    w = w[..., None] if a.ndim == 3 else w
    b = a[:n].copy()
    b[:over] = a[:over] * w + a[n:] * (1 - w)
    return b


rng = np.random.default_rng(7)

# the land's own stone: a grey-brown one, and some warmer, finer ones between
c, n, h = poly("rock_boulder_dry")
save("stone", graded(evened(c, 120, 0.7), (.40, .372, .33), 1.1, 0.9), n, levels(h))
c, n, h = poly("worn_rock_natural_01")
yellow = np.clip((c[..., 1] - c[..., 2] * 1.9) * 8, 0, 1)[..., None]      # a few loud yellow spots of lichen
c = c * (1 - yellow) + c.mean((0, 1)) * yellow
save("stone_warm", graded(evened(c, 120, 0.7), (.42, .362, .29), 1.3, 0.7), n, levels(h))

# lime with sand in it
c, n, h = poly("rough_concrete")
sand = blur(rng.random((N, N), np.float32), 1.3)
sand = levels(sand)[..., None]
save("lime", graded(evened(c, 90, 0.9), (.49, .45, .385), 1.0, 0.5) * (0.90 + 0.2 * sand), n, levels(h))

# the wash of white lime over clay; where it is thin, the clay looks through (the height says where)
c, n, h = poly("medieval_wall_01")
save("wash", graded(evened(c, 160, 0.6), (.60, .578, .525), 0.55, 0.45), n, levels(h))
c, n, h = poly("clay_floor_001")
fibre = levels(blur(rng.random((N, N), np.float32), 0.8))
clay = graded(c, (.34, .283, .212), 1.3, 0.55) * (0.9 + 0.2 * fibre[..., None])
for k in range(5200):                                          # chopped straw, trodden in so that it doesn't crack
    x, y, a, l = rng.random() * N, rng.random() * N, rng.uniform(0, np.pi), rng.uniform(5, 26)
    t = np.linspace(0, l, int(l * 1.5))
    iy, ix = (y + np.sin(a) * t).astype(int) % N, (x + np.cos(a) * t).astype(int) % N
    clay[iy, ix] = clay[iy, ix] * 0.45 + np.array([.50, .42, .28], np.float32) * rng.uniform(0.55, 1.05) * 0.55
save("clay", clay, n, levels(h))

# oak: along the picture's height
c, n = scan("wood_beam-rough")
g = levels(c.mean(2))
save("oak", graded(evened(c, 200, 0.5), (.36, .32, .275), 1.25, 1.1), n, g)
c, n = scan("wood_end-grain-cracked")
s = slice(int(N * .30), int(N * .70))
ends = np.asarray(Image.fromarray((c[s, s] * 255).astype(np.uint8)).resize((512, 512), Image.LANCZOS), np.float32) / 255
bend = np.asarray(Image.fromarray((n[s, s] * 255).astype(np.uint8)).resize((512, 512), Image.LANCZOS), np.float32) / 255
save("oak_end", graded(ends, (.40, .325, .235), 1.3, 0.8), bend, levels(ends.mean(2)))

# straw: the strip of sods at the top goes, the rest is made to run on
def cut(a):
    m = a.shape[0]
    a = a[int(m * .10):int(m * .97)]
    a = fits(a, int(m * .12))
    im = [Image.fromarray(a[..., i] if a.ndim == 3 else a, mode="F").resize((N, N), Image.LANCZOS) for i in range(a.shape[2] if a.ndim == 3 else 1)]
    return np.stack([np.asarray(i) for i in im], 2) if a.ndim == 3 else np.asarray(im[0])


c = cut(get(f"{SCANS}/reed_roof_04_diff.jpg", 2048))
n = cut(get(f"{SCANS}/reed_roof_04_nor_gl.jpg", 2048))
h = cut(get(f"{SCANS}/reed_roof_04_disp.jpg", 2048, True))
save("straw", graded(evened(c, 110, 0.75), (.41, .345, .24), 1.15, 1.0), n, levels(h))

# and its ends, where the eave is cut: thousands of little pipes, seen from the front
n_ = 512
best = np.full((n_, n_), 9.0, np.float32)
tone = np.zeros((n_, n_), np.float32)
hole = np.zeros((n_, n_), np.float32)
yy, xx = np.mgrid[0:n_, 0:n_].astype(np.float32)
for k in range(17000):                                          # 40 cm of it
    px, py = rng.random(2) * n_
    r = rng.uniform(2.4, 5.2)
    q, a = rng.uniform(0.55, 1.0), rng.uniform(0, np.pi)
    y0, x0 = int(py) - 7, int(px) - 7
    ys, xs = np.arange(y0, y0 + 15), np.arange(x0, x0 + 15)
    dy, dx = np.meshgrid(ys - py, xs - px, indexing="ij")
    u, v = dx * np.cos(a) + dy * np.sin(a), -dx * np.sin(a) + dy * np.cos(a)
    d = np.sqrt((u / r) ** 2 + (v / (r * q)) ** 2)
    iy, ix = np.ix_(ys % n_, xs % n_)
    new = d < 1.0
    lift = rng.random()
    best[iy, ix] = np.where(new, d, best[iy, ix])
    tone[iy, ix] = np.where(new, 0.45 + 0.55 * lift, tone[iy, ix])
    hole[iy, ix] = np.where(new, (d < 0.42) * (rng.random() < 0.6), hole[iy, ix])
k = tone * (1 - 0.62 * hole) * np.where(best > 1.0, 0.0, 1.0 - 0.35 * np.clip(best, 0, 1) ** 4)
k = k * (0.85 + 0.3 * levels(blur(rng.random((n_, n_), np.float32), 14)))
col = np.array([.47, .40, .29], np.float32) * k[..., None] + np.array([.085, .060, .035], np.float32)
save("straw_end", col, bent(blur(k, 0.8), 2.2), levels(k))
