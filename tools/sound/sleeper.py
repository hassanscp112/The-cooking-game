"""Cuts the sounds of the long low house out of CC0 recordings, see game/village/sleeper/sound/SOURCES.md. Only cutting, loudness, a low and a high cut.
    python3 tools/sound/sleeper.py RECORDINGS_DIR   (from the top of the repository)"""
import os
import subprocess
import sys

import numpy as np

R, OUT, SR = sys.argv[1] + '/', 'game/village/sleeper/sound/', 32000
SNORE, BOARD = 'sleeping/180148_snoring.ogg', 'wood_creak/397620_wood-creaking.ogg'
CUTS = [('snore_0', SNORE, 1.15, 1.60, -11), ('snore_1', SNORE, 11.12, 1.25, -11), ('puff_0', SNORE, 5.72, 1.70, -17), ('puff_1', SNORE, 12.42, 1.20, -17), ('snort_0', SNORE, 4.15, 1.45, -9),
        ('floorboard_0', BOARD, .05, .55, -12), ('floorboard_1', BOARD, 14.7, .70, -12), ('floorboard_2', BOARD, 8.65, .60, -12)]
os.makedirs(OUT, exist_ok=True)
for name, p, at, long, want in CUTS:
    b = subprocess.run(['ffmpeg', '-v', 'error', '-ss', str(at), '-t', str(long), '-i', R + p, '-ac', '1', '-ar', str(SR), '-af', 'highpass=f=70,lowpass=f=5200', '-f', 'f32le', '-'], capture_output=True, check=True).stdout
    x = np.frombuffer(b, 'f4').astype(float).copy()
    a, z = int(.03 * SR), int(.30 * len(x))
    x[:a] *= np.linspace(0, 1, a)
    x[-z:] *= np.linspace(1, 0, z) ** 1.3
    x *= 10 ** (want / 20) / np.abs(x).max()
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '1', '-i', '-', '-c:a', 'libvorbis', '-q:a', '4', '-map_metadata', '-1', OUT + name + '.ogg'], input=x.astype('f4').tobytes(), check=True)
    print(name, len(x) / SR)
