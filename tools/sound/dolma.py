"""Cuts the sounds of loose rice and of rolling dolma out of CC0 recordings.   python tools/sound/dolma.py RECORDINGS_DIR
Only cutting, loudness, a low and a high cut; nothing is made or mixed in. Writes game/grains/sound/ with its SOURCES.md."""
import os
import re
import subprocess
import sys

import numpy as np

R, OUT, SR = sys.argv[1] + '/', 'game/grains/sound/', 32000
os.makedirs(OUT, exist_ok=True)
# name: (recording, how many, seconds, loudness dB, high cut Hz, loop?, look only from .. to s, how loud beside the rest of the recording 0..1)
CUTS = {
    'grain_pour': ('trickle/199930', 1, 3.2, -27, 9000, True, None, .75),
    'grain_heap': ('trickle/556974', 1, 2.4, -27, 9000, True, None, .70),
    'grain_dig': ('trickle/627070', 4, .42, -27, 7000, False, None, .85),
    'grain_mix': ('pot_stir-thick/485484', 5, .36, -28, 6500, False, None, .70),
    'leaf': ('leaves_rustle/437356', 4, .34, -31, 7000, False, None, .60),
    'roll': ('pot_stir-thick/575332', 4, .38, -31, 6000, False, None, .65),
}


def find(k):
    d, i = k.split('/')
    return next(d + '/' + f for f in sorted(os.listdir(R + d)) if f.startswith(i))


def rms(x):
    return np.sqrt((x ** 2).mean() + 1e-12)


rows = {}
for l in open(R + 'SOURCES.md'):
    c = [q.strip() for q in l.split('|')]
    m = re.match(r'([\w-]+/\d+)', c[1]) if len(c) > 9 else None
    if m:
        rows[m.group(1)] = c
made = []
for name, (key, count, long, want, high, loop, where, level) in CUTS.items():
    b = subprocess.run(['ffmpeg', '-v', 'error', '-i', R + find(key), '-ac', '1', '-ar', str(SR), '-af', 'highpass=f=110,lowpass=f=%d' % high, '-f', 'f32le', '-'], capture_output=True, check=True).stdout
    x = np.frombuffer(b, 'f4').astype(float)
    w = int(.02 * SR)
    db = 20 * np.log10(np.sqrt((x[:len(x) // w * w].reshape(-1, w) ** 2).mean(1) + 1e-12))
    over = .5 if loop else 0
    k = int((long + over) / .02)
    if k >= len(db):
        long = len(db) * .02 - over - .06
        k = int((long + over) / .02)
    goal = np.percentile(db, 100 * level)
    cost = np.array([db[i:i + k].std() * (1.6 if loop else .6) + abs(db[i:i + k].mean() - goal) for i in range(len(db) - k)])
    pick = []
    for i in np.argsort(cost):
        if all(abs(i - j) > k * 1.3 for j in pick):
            pick.append(int(i))
        if len(pick) == count:
            break
    for n, i in enumerate(pick):
        y = x[i * w:i * w + int((long + over) * SR)].copy()
        if loop:
            o, z = int(over * SR), int(long * SR)
            f = np.linspace(0, np.pi / 2, o)
            y[:o] = y[:o] * np.sin(f) + y[z:z + o] * np.cos(f)
            y = y[:z]
        else:
            a, e = int(.03 * SR), int(.45 * len(y))
            y[:a] *= np.linspace(0, 1, a)
            y[-e:] *= np.cos(np.linspace(0, np.pi / 2, e)) ** 2
        y *= 10 ** (want / 20) / rms(y)
        y *= min(1.0, .85 / np.abs(y).max())
        title = name if loop else '%s_%d' % (name, n)
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '1', '-i', '-', '-c:a', 'libvorbis', '-q:a', '4', '-map_metadata', '-1', OUT + title + '.ogg'], input=y.astype('f4').tobytes(), check=True)
        s = np.abs(np.fft.rfft(y * np.hanning(len(y)))) ** 2
        q = np.fft.rfftfreq(len(y), 1 / SR)
        print('%-13s from %.2f s, %.2f s, middle %d Hz, one note %.0f %%, swings %.1f dB' % (title, i * .02, len(y) / SR, (s * q).sum() / s.sum(), 100 * s[np.abs(q - q[s.argmax()]) < 12].sum() / s.sum(), db[i:i + k].std()))
        c = rows[key]
        made.append('| %s.ogg | from %.2f s, %.2f s long%s | %s | %s | %s | %s | %s |' % (title, i * .02, len(y) / SR, ', goes round' if loop else '', c[4], c[5], c[6], c[7], c[8]))
open(OUT + 'SOURCES.md', 'w').write('\n'.join(['# Sounds of loose rice and of rolling: where every one comes from', '', 'Only real recordings, all CC0 1.0 on their own Freesound pages, cut by `tools/sound/dolma.py`. Nobody has listened to them yet: the takes were picked by measuring.', '',
    '| Sound | Cut | Recording | Title | Author | Link | Licence |', '|---|---|---|---|---|---|---|'] + made) + '\n')
