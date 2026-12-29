"""Behind the last rocks of the desert: three more rows of them, painted. Flat and round tops with straight sides, no peaks."""
import numpy as np
from PIL import Image

from landkit import noise


def horizon(path, rows=((.95, .050, 9, 3), (.82, .046, 12, 5), (.66, .036, 15, 8)), wide=2048, tall=128, band=(-.03, .21)):
    out = np.zeros((tall, wide, 4), np.uint8)
    a = np.linspace(0, 2 * np.pi, wide, endpoint=False)
    up = band[0] + (1 - (np.arange(tall) + .5) / tall)[:, None] * (band[1] - band[0])
    for k, (far, high, many, seed) in enumerate(rows):
        ring = np.stack([np.cos(a), np.sin(a)], 1) * many
        n = noise(ring, 1.5, seed, 4, .5) + .12 * noise(ring, .18, seed + 5, 3)
        rock = np.clip((n - .02) / .06, 0, 1) ** .7                                      # straight sides
        hump = .62 + .38 * np.sqrt(np.clip((n - .02) / .45, 0, 1)) + .10 * noise(ring, .30, seed + 9, 3)
        notch = 1 - .55 * np.clip((noise(ring, .22, seed + 12, 2) - .30) / .08, 0, 1)
        line = high * (.10 + .06 * noise(ring, 2.5, seed + 3, 2) + .9 * rock * hump * notch * (.62 + .5 * noise(ring, 3.1, seed + 4, 2)))
        rib = noise(ring, .16, seed + 14, 3, kind='lump')
        lean = np.clip(.5 + 9 * (np.roll(line, 2) - np.roll(line, -2)) / high + .7 * (np.roll(rib, 1) - rib), 0, 1)
        there = up < line[None]
        out[..., 0][there] = int(far * 255)
        out[..., 1][there] = (np.broadcast_to(lean, there.shape)[there] * 255).astype(np.uint8)
        out[..., 2][there] = np.where((up < high * .10)[:, :1] & there, 255, 0)[there]
        out[..., 3][there] = 255
    Image.fromarray(out, 'RGBA').save(path)
