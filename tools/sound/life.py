"""Cuts the voices of the village's sheep and ducks and the bell out of CC0 recordings, see game/village/life/sound/SOURCES.md. Only cutting, loudness, a low and a high cut.
    python3 tools/sound/life.py RECORDINGS_DIR   (from the top of the repository)"""
import os
import subprocess
import sys

import numpy as np

R, OUT, SR = sys.argv[1] + '/village_animals/', 'game/village/life/sound/', 32000
SHEEP, BELL, DUCK = '210511_sheep-bleat-outdoors.mp3', '350743_sheepsnbells.mp3', '188376_duck-quack-sweden.mp3'
CUTS = ([('bleat_%d' % i, SHEEP, a, l, -10, 180, 7000) for i, (a, l) in enumerate(((1.22, 1.40), (5.92, 1.40), (12.82, 1.20), (21.52, 1.40)))]
        + [('sheep_bell_%d' % i, BELL, a, l, -14, 600, 9000) for i, (a, l) in enumerate(((1.49, .46), (2.08, .40), (10.52, .40), (10.91, .48), (11.41, .38), (12.10, .52), (13.87, .90)))]
        + [('duck_%d' % i, DUCK, a, l, -14, 350, 7000) for i, (a, l) in enumerate(((1.82, .45), (2.70, .45), (3.53, .45), (4.43, .50), (10.46, .42), (21.28, .45)))])
os.makedirs(OUT, exist_ok=True)
for name, p, at, long, want, lo, hi in CUTS:
    b = subprocess.run(['ffmpeg', '-v', 'error', '-ss', str(at), '-t', str(long), '-i', R + p, '-ac', '1', '-ar', str(SR), '-af', 'highpass=f=%d,lowpass=f=%d' % (lo, hi), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
    x = np.frombuffer(b, 'f4').astype(float).copy()
    a, z = int(.012 * SR), int(.35 * len(x))
    x[:a] *= np.linspace(0, 1, a)
    x[-z:] *= np.linspace(1, 0, z) ** 1.3
    x *= 10 ** (want / 20) / np.abs(x).max()
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '1', '-i', '-', '-c:a', 'libvorbis', '-q:a', '4', '-map_metadata', '-1', OUT + name + '.ogg'], input=x.astype('f4').tobytes(), check=True)
