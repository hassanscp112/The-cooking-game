"""Cuts single seeds that jump and come down again out of a CC0 recording of seeds being poured: for dry grains and nuts on hot iron.
python tools/sound/toast.py RECORDINGS_DIR     Only cutting, loudness and a low cut. Writes game/grains/sound/grain_tick_*.ogg and its lines in SOURCES.md there
(run it again after tools/sound/dolma.py, which writes that file anew)."""
import re
import subprocess
import sys

import numpy as np

R, OUT, SR = sys.argv[1] + '/', 'game/grains/sound/', 32000
KEY, FILE, COUNT, LONG = 'trickle/556974', 'trickle/556974_pouring-grain-or-seeds.ogg', 5, .085
b = subprocess.run(['ffmpeg', '-v', 'error', '-i', R + FILE, '-ac', '1', '-ar', str(SR), '-af', 'highpass=f=300', '-f', 'f32le', '-'], capture_output=True, check=True).stdout
x = np.frombuffer(b, 'f4').astype(float)
w = int(.002 * SR)
e = np.sqrt((x[:len(x) // w * w].reshape(-1, w) ** 2).mean(1) + 1e-12)
n, pre = int(LONG / .002), 3
score = []
for i in range(20, len(e) - n - 5):                          # one loud tick, quiet before it and quiet after it
    if e[i] == e[i - 10:i + n].max():
        score.append((e[i] / (e[i - 14:i - pre].mean() + e[i + 12:i + n].mean() + 1e-6), i))
pick = []
for s, i in sorted(score, reverse=True):
    if all(abs(i - j) > n * 2 for j in pick):
        pick.append(i)
        print('tick at %.3f s stands out %.0f times' % (i * .002, s))
    if len(pick) == COUNT:
        break
c = next(c for c in ([q.strip() for q in l.split('|')] for l in open(R + 'SOURCES.md')) if len(c) > 9 and c[1].startswith(KEY))
made = []
for k, i in enumerate(pick):
    y = x[(i - pre) * w:(i - pre) * w + int(LONG * SR)].copy()
    a, z = int(.003 * SR), int(.55 * len(y))
    y[:a] *= np.linspace(0, 1, a)
    y[-z:] *= np.cos(np.linspace(0, np.pi / 2, z)) ** 2
    y *= .5 / np.abs(y).max()
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '1', '-i', '-', '-c:a', 'libvorbis', '-q:a', '4', '-map_metadata', '-1', OUT + 'grain_tick_%d.ogg' % k], input=y.astype('f4').tobytes(), check=True)
    made.append('| grain_tick_%d.ogg | from %.2f s, %.2f s long, by `tools/sound/toast.py` | %s | %s | %s | %s | %s |' % (k, (i - pre) * .002, LONG, c[4], c[5], c[6], c[7], c[8]))
s = [l for l in open(OUT + 'SOURCES.md').read().rstrip('\n').split('\n') if 'grain_tick' not in l]
open(OUT + 'SOURCES.md', 'w').write('\n'.join(s + made) + '\n')
