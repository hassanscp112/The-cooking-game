"""Cuts the sounds of the village's two bridges out of CC0 recordings, see game/village/bridges/sound/SOURCES.md: a step, a hoof and a cart's wheels on hollow planks, and the
wooden wheel one walks in. Only cutting, loudness, a low and a high cut. A loop is laid over its own end.   python3 tools/sound/bridges.py RECORDINGS_DIR   (from the top of the repository)"""
import os
import subprocess
import sys

import numpy as np

R, OUT, SR = sys.argv[1] + '/', 'game/village/bridges/sound/', 32000
os.makedirs(OUT, exist_ok=True)


def load(p, low, high):
    b = subprocess.run(['ffmpeg', '-v', 'error', '-i', R + p, '-ac', '1', '-ar', str(SR), '-af', 'highpass=f=%d,lowpass=f=%d' % (low, high), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
    return np.frombuffer(b, 'f4').astype(float).copy()


def save(name, a, at):
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '1', '-i', '-', '-c:a', 'libvorbis', '-q:a', '4', '-map_metadata', '-1', OUT + name + '.ogg'], input=a.astype('f4').tobytes(), check=True)
    print('| %s.ogg | from %.2f s, %.2f s long, loudest %.0f dB |' % (name, at, len(a) / SR, 20 * np.log10(np.abs(a).max())))


def takes(name, p, places, long, low, high, want):
    a, n = load(p, low, high), int(long * SR)
    for k, at in enumerate(places):
        w = a[int(at * SR):int((at + .12) * SR)]
        i = int(at * SR) + int(np.argmax(np.abs(w) > .25 * np.abs(w).max()))      # just before it begins
        i = max(0, i - int(.006 * SR))
        x = a[i:i + n].copy()
        x[:96] *= np.linspace(0, 1, 96)
        f = int(.6 * n)
        x[-f:] *= np.linspace(1, 0, f) ** 1.6
        save('%s_%d' % (name, k), x * 10 ** (want / 20) / np.abs(x).max(), i / SR)


def loop(name, p, long, low, high, want):
    """the evenest stretch, laid over its own end"""
    a, n, over = load(p, low, high), int(long * SR), int(.8 * SR)
    e = np.array([np.sqrt((a[k:k + 1600] ** 2).mean()) for k in range(0, len(a) - 1600, 1600)])
    w = (n + over) // 1600
    k = min(range(20, len(e) - w - 20, 3), key=lambda i: e[i:i + w].std() / e[i:i + w].mean() + .3 * e[i:i + w].max() / e[i:i + w].mean())
    x = a[k * 1600:k * 1600 + n + over].copy()
    t = np.linspace(0, 1, over)
    x[:over] = x[:over] * np.sqrt(t) + x[-over:] * np.sqrt(1 - t)
    x = x[:-over]
    x *= 10 ** (want / 20) / np.sqrt((x ** 2).mean())
    save(name, x * min(1, .7 / np.abs(x).max()), k * .05)


takes('plank', 'wood_shoes/198962_footsteps-on-wood.ogg', (1.46, 2.22, 2.89, 4.32, 7.19, 8.82), .34, 55, 5200, -14)
takes('plank_hoof', 'knuckles_wood/250539_door-pounding-increasing-intensi.ogg', (0., 1.14, 2.31, 3.47, 5.80), .36, 50, 3400, -11)
loop('plank_wheels', 'cart_wheel/715478_mechrolr-turning-a-wooden-wheel.ogg', 9., 50, 1500, -26)
loop('walking_wheel', 'cart_wheel/715478_mechrolr-turning-a-wooden-wheel.ogg', 11., 90, 4800, -27)
