"""The slate the menus are written on: assets/ui/slate.png, one dot of it is one dot of the small picture.
    python3 tools/art/make_board.py
Dark stone that has been wiped with a wet cloth a hundred times and never got quite clean. The grain is the game's own stone scan (CC0)."""
import numpy as np
from pathlib import Path
from PIL import Image, ImageFilter

HERE = Path(__file__).resolve().parents[2] / "game" / "assets"
W, H = 340, 320
rng = np.random.default_rng(5)


def soft(n, w=W, h=H):
    a = rng.random((max(2, h // n), max(2, w // n))) * 255
    return np.asarray(Image.fromarray(a.astype(np.uint8)).resize((w, h), Image.BICUBIC), dtype=float) / 255 - 0.5


stone = np.asarray(Image.open(HERE / "scans" / "stone.png").convert("L"), dtype=float) / 255
stone = np.tile(stone, (2, 2))[:H, :W]
stone = (stone - stone.mean()) / max(stone.std(), 1e-3)
v = 0.118 + 0.010 * stone + 0.018 * soft(70) + 0.010 * soft(22)
# the cloth went round in bows
y, x = np.mgrid[0:H, 0:W].astype(float)
for i in range(9):
    cx, cy, r = rng.uniform(-60, W + 60), rng.uniform(H * 0.4, H * 1.6), rng.uniform(120, 330)
    d = np.hypot(x - cx, y - cy) - r
    v += 0.020 * np.exp(-(d / rng.uniform(7, 16)) ** 2) * (0.6 + soft(16)) * (0.5 + 0.5 * np.sin(d * 1.7 + soft(30) * 6))
# chalk dust gathers at the bottom edge, and the corners were never reached
v += 0.030 * np.exp(-(H - y) / 9.0) * (0.7 + soft(9))
edge = np.minimum(np.minimum(x, W - 1 - x), np.minimum(y, H - 1 - y))
v *= 0.72 + 0.28 * np.clip(edge / 10.0, 0, 1)
v += rng.normal(0, 0.006, v.shape)
# a few scratches
for i in range(14):
    px, py, a, n = rng.uniform(0, W), rng.uniform(0, H), rng.uniform(-0.5, 0.5) + (np.pi if rng.random() < 0.5 else 0), int(rng.uniform(8, 40))
    for k in range(n):
        qx, qy = int(px + np.cos(a) * k), int(py + np.sin(a) * k)
        if 0 <= qx < W and 0 <= qy < H and rng.random() < 0.75:
            v[qy, qx] += 0.045
rgb = np.stack([v * 0.93, v * 1.02, v * 1.05], -1)
Image.fromarray((np.clip(rgb, 0, 1) * 255).round().astype(np.uint8)).save(HERE / "ui" / "slate.png")
