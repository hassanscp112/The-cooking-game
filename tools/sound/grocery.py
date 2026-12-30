"""Cuts the sounds of the village grocery out of CC0 recordings, see game/village/grocery/sound/SOURCES.md: wind in the crown over the roof, dry bunches and wicker baskets that somebody
walks into. Only cutting, loudness, a low and a high cut.   python3 tools/sound/grocery.py RECORDINGS_DIR   (from the top of the repository)"""
import subprocess
import sys

import numpy as np

R, OUT, SR = sys.argv[1] + '/', 'game/village/grocery/sound/', 32000


def takes(name, p, many, long, low, high, want, rise, before):
    """the clearest single ones, each beginning `before` seconds ahead of its loudest place and rising for `rise` seconds"""
    b = subprocess.run(['ffmpeg', '-v', 'error', '-i', R + p, '-ac', '1', '-ar', str(SR), '-af', 'highpass=f=%d,lowpass=f=%d' % (low, high), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
    a, n = np.frombuffer(b, 'f4').astype(float), int(long * SR)
    w = int(.05 * SR) if long < 1 else int(.4 * SR)
    e = np.sqrt(np.convolve(a ** 2, np.ones(w) / w, 'same')[::320])
    out = []
    for i in np.argsort(-e):
        at = max(0, i * 320 - int(before * SR))
        if at + n < len(a) and all(abs(at - o) > n * .9 for o in out):
            out.append(at)
        if len(out) == many:
            break
    for k, at in enumerate(sorted(out)):
        x = a[at:at + n].copy()
        m, f = int(rise * SR), int(.5 * n)
        x[:m] *= np.linspace(0, 1, m) ** 1.3
        x[-f:] *= np.linspace(1, 0, f) ** 1.5
        x *= 10 ** (want / 20) / np.abs(x).max()
        file = '%s%s_%d.ogg' % (OUT, name, k)
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '1', '-i', '-', '-c:a', 'libvorbis', '-q:a', '4', '-map_metadata', '-1', file], input=x.astype('f4').tobytes(), check=True)
        print('%-10s from %6.2f s, average %.0f dB' % (name + '_%d' % k, at / SR, 20 * np.log10(np.sqrt((x ** 2).mean()))))


takes('crown', 'forest_wind/662575_wind-in-trees-1.ogg', 4, 3.6, 200, 8500, -14, 1.3, 1.8)
takes('bunch', 'leaves_rustle/437356_rustling-leaves.ogg', 4, .50, 500, 10000, -13, .03, .10)
takes('wicker', 'basket/202965_basket-creak.ogg', 4, .55, 180, 8000, -14, .03, .12)
