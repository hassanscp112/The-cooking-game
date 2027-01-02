"""The sounds of the open sea, cut out of CC0 recordings (list: game/lands/water/sound/SOURCES.md): freed of rumble, brought to one loudness, and turned into rounds whose end runs over into their start.
   water_sound.py FOLDER [NAME ...]      with the recordings in it as NUMBER.wav; only those named, or all"""
import os
import subprocess
import sys

import numpy as np

R = 44100
TO = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../../game/lands/water/sound')
CUTS = {'bow': (360631, 1.5, 74, 90), 'wind': (360633, 2, 72, 90), 'surge': (384359, 2, 86, 60), 'howl': (463373, 1, 69, 110), 'swell': (531015, 0, 50, 90), 'creak': (397620, 1, 58, 90)}
TOPS = {'creak': .40}                                       # single hard knocks are held down to this: the boat creaks close to one's ear
OVER = 4.0

for name, (what, a, b, low) in CUTS.items():
    if sys.argv[2:] and name not in sys.argv[2:]:
        continue
    x = np.frombuffer(subprocess.run(['ffmpeg', '-v', 'error', '-ss', str(a), '-t', str(b - a), '-i', f'{sys.argv[1]}/{what}.wav', '-af', f'highpass=f={low}:p=2', '-ac', '2', '-ar', str(R), '-f', 'f32le', '-'], capture_output=True, check=True).stdout, np.float32).reshape(-1, 2).copy()
    k = int(OVER * R)
    f = np.sqrt(np.linspace(0, 1, k))[:, None]                 # both ends are strangers to each other: equal strength
    x[:k] = x[:k] * f + x[-k:] * f[::-1]
    x = x[:-k]
    x *= 10 ** (-23 / 20) / np.sqrt((x ** 2).mean())
    top = np.abs(x).max()
    if top > .85:
        x = np.where(np.abs(x) > .5, np.sign(x) * (.5 + .4 * np.tanh((np.abs(x) - .5) / .4)), x)
    if name in TOPS:
        t = TOPS[name]
        x = np.where(np.abs(x) > t / 2, np.sign(x) * (t / 2 + t / 2 * np.tanh((np.abs(x) - t / 2) / (t / 2))), x)
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(R), '-ac', '2', '-i', '-', '-c:a', 'libvorbis', '-q:a', '4', f'{TO}/{name}.ogg'], input=x.astype(np.float32).tobytes(), check=True)
    print(name, round(len(x) / R, 1), 's, top', round(float(np.abs(x).max()), 2))
