"""Cuts the sounds of buying out of CC0 recordings, see game/market/sound/SOURCES.md: the small bell on the counter, the plank that comes down on its half log.
Only cutting, loudness, a low and a high cut.   python3 tools/sound/market.py RECORDINGS_DIR   (from the top of the repository)"""
import subprocess
import sys

import numpy as np

R, OUT, SR = sys.argv[1] + '/', 'game/market/sound/', 32000
# name, recording, from s, length s, loudest dB, low cut Hz, high cut Hz
CUTS = [('shop_bell', 'bell/531031_bell8.ogg', .114, 1.12, -9, 500, 9000)]

for name, p, at, long, loud, low, high in CUTS:
    b = subprocess.run(['ffmpeg', '-v', 'error', '-ss', str(at), '-t', str(long), '-i', R + p, '-ac', '1', '-ar', str(SR), '-af', 'highpass=f=%d,lowpass=f=%d' % (low, high), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
    a = np.frombuffer(b, 'f4').astype(float).copy()
    n, m = int(.002 * SR), int(.35 * len(a))
    a[:n] *= np.linspace(0, 1, n)
    a[-m:] *= np.linspace(1, 0, m) ** 1.5
    a *= 10 ** (loud / 20) / np.abs(a).max()
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '1', '-i', '-', '-c:a', 'libvorbis', '-q:a', '4', '-map_metadata', '-1', OUT + name + '.ogg'], input=a.astype('f4').tobytes(), check=True)
    print('%-12s %.2f s, average %.0f dB, first 20 ms %.0f dB' % (name, len(a) / SR, 20 * np.log10(np.sqrt((a ** 2).mean())), 20 * np.log10(np.abs(a[:640]).max())))
