"""Cuts the sounds of the washer's house out of CC0 recordings, see game/village/washer/sound/SOURCES.md: the water wheel, the boiling copper, wet hoods that fall back into the tub, drops.
Only cutting, loudness, a low and a high cut. A loop is laid over its own end.   python3 tools/sound/washer.py RECORDINGS_DIR   (from the top of the repository)"""
import subprocess
import sys

import numpy as np

R, OUT, SR = sys.argv[1] + '/', 'game/village/washer/sound/', 32000


def load(p, low, high):
    b = subprocess.run(['ffmpeg', '-v', 'error', '-i', R + p, '-ac', '1', '-ar', str(SR), '-af', 'highpass=f=%d,lowpass=f=%d' % (low, high), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
    return np.frombuffer(b, 'f4').astype(float).copy()


def save(name, a, at, why):
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '1', '-i', '-', '-c:a', 'libvorbis', '-q:a', '4', '-map_metadata', '-1', OUT + name + '.ogg'], input=a.astype('f4').tobytes(), check=True)
    print('%-16s from %6.2f s, %5.2f s, average %.0f dB, loudest %.0f dB  %s' % (name, at, len(a) / SR, 20 * np.log10(np.sqrt((a ** 2).mean()) + 1e-9), 20 * np.log10(np.abs(a).max()), why))


def loop(name, p, long, low, high, want):
    """the evenest stretch of a recording, laid over its own end"""
    a, n, over = load(p, low, high), int(long * SR), int(.8 * SR)
    e = np.array([np.sqrt((a[k:k + 1600] ** 2).mean()) for k in range(0, len(a) - 1600, 1600)])
    w = (n + over) // 1600
    k = min(range(20, len(e) - w - 20, 5), key=lambda i: e[i:i + w].std() / e[i:i + w].mean() + .3 * e[i:i + w].max() / e[i:i + w].mean())
    x = a[k * 1600:k * 1600 + n + over].copy()
    t = np.linspace(0, 1, over)
    x[:over] = x[:over] * np.sqrt(t) + x[-over:] * np.sqrt(1 - t)
    x = x[:-over]
    save(name, x * 10 ** (want / 20) / np.sqrt((x ** 2).mean()), k * .05, 'goes round')


def takes(name, p, many, long, low, high, want, soft=.04):
    """the clearest single ones, each from just before it begins"""
    a, n = load(p, low, high), int(long * SR)
    e = np.array([np.abs(a[k:k + 320]).max() for k in range(0, len(a) - 320, 320)])
    out = []
    for i in np.argsort(-e):
        at = max(0, i * 320 - int(.25 * n))
        if at + n < len(a) and all(abs(at - o) > n for o in out):
            out.append(at)
        if len(out) == many:
            break
    for k, at in enumerate(sorted(out)):
        x = a[at:at + n].copy()
        m, f = int(soft * SR), int(.45 * n)
        x[:m] *= np.linspace(0, 1, m)
        x[-f:] *= np.linspace(1, 0, f) ** 1.5
        save('%s_%d' % (name, k), x * 10 ** (want / 20) / np.abs(x).max(), at / SR, '')


loop('washer_wheel', 'cart_wheel/715478_mechrolr-turning-a-wooden-wheel.ogg', 12., 80, 3600, -30)
loop('washer_boil', 'liquid_boil/843352_water-boiling-in-a-pot.ogg', 9., 90, 6000, -28)
takes('washer_slap', 'pot_stir-thick/575332_squishing-and-squeezing-a-wet-sp.ogg', 5, .70, 70, 5200, -13, .02)
takes('washer_drop', 'splash_drip/536188_water-dripping.ogg', 4, .45, 200, 8000, -16, .008)
