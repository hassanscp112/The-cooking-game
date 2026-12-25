"""The picture while the game starts: the cook of the icon, fading into the dark.   python make_start.py"""
from pathlib import Path
import numpy as np
from PIL import Image

UI = Path(__file__).resolve().parents[2] / "game/assets/ui"
DARK = np.array([0.09, 0.06, 0.05]) * 255                       # boot_splash/bg_color in project.godot
a = np.asarray(Image.open(UI / "icon.png").convert("RGB")).astype(float)
n = a.shape[0]
dot = 4                                                         # the icon's pixels are four wide: the edge crumbles in the same ones
y, x = np.mgrid[0:n // dot, 0:n // dot]
r = np.hypot(x + 0.5 - n / dot / 2, y + 0.5 - n / dot / 2) / (n / dot / 2)
k = np.clip((0.97 - r) / 0.38, 0, 1)
k = np.round(k * 10) / 10
k = np.kron(k, np.ones((dot, dot)))[..., None]
Image.fromarray((a * k + DARK * (1 - k)).round().astype("uint8")).save(UI / "start.png")
