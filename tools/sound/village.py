"""Cuts the sounds of the first village out of CC0 recordings, see game/village/sound/SOURCES.md: water beside the street, washing in the wind, ladles that knock against each other,
the wood of the bridge. Only cutting, loudness, a low and a high cut. A loop is laid over its own end.   python3 tools/sound/village.py RECORDINGS_DIR   (from the top of the repository)"""
import subprocess
import sys

import numpy as np

R, OUT, SR = sys.argv[1] + '/', 'game/village/sound/', 32000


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


loop('village_brook', 'stream/381202_water-trickling.ogg', 14., 90, 5200, -27)
loop('village_trickle', 'stream/381202_water-trickling.ogg', 11., 480, 9000, -29)
takes('washing', 'cloth/435293_cloth-rustle-6.ogg', 4, .62, 90, 5000, -13, .10)
takes('ladles', 'lantern/411530_lantern-swinging.ogg', 4, .80, 250, 8000, -12, .008)
takes('timber', 'wood_creak/397620_wood-creaking.ogg', 4, 1.30, 90, 4200, -14, .06)
