"""The forest's own sounds out of CC0 recordings (freesound numbers in the names): single steps on dry leaves, and five loops without a seam."""
import glob, os, subprocess
import numpy as np
FROM = "/mnt/project-files/cc0/recordings/"
OUT = os.path.join(os.path.dirname(__file__), "../../../../game/assets/great/floor/sound/")
RATE = 44100


def take(number, more=()):
    f = glob.glob(FROM + f"*/{number}_*")[0]
    return np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", f, *more, "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"], capture_output=True, check=True).stdout, np.float32).copy()


def give(name, a, loud):
    a = a * loud / max(np.sqrt((a ** 2).mean()), 1e-6)
    a = np.tanh(a * .9) / .9 if np.abs(a).max() > .95 else a
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", OUT + name + ".ogg"], input=a.astype(np.float32).tobytes(), check=True)


def loop(a, over=3.0):
    k = int(over * RATE); t = np.sqrt(np.linspace(0, 1, k))
    b = a[:-k].copy(); b[:k] = a[:k] * t + a[-k:] * t[::-1]
    return b


os.makedirs(OUT, exist_ok=True)
a = take(218305)
e = np.sqrt(np.convolve(a ** 2, np.ones(882) / 882, "same"))[::441]          # every 10 ms
peaks, last = [], -99
for i in np.argsort(-e):
    if e[i] < np.median(e) * 2.0:
        break
    if all(abs(i - j) > 38 for j in peaks) and 40 < i < len(e) - 50:
        peaks.append(i)
mid = sorted(peaks, key=lambda i: abs(e[i] - np.median(e[peaks])))[:9]        # the nine most ordinary ones
for k, i in enumerate(sorted(mid)):
    q = a[(i - 16) * 441:(i + 30) * 441].copy()
    n = len(q); q[:900] *= np.linspace(0, 1, 900); q[-6000:] *= np.linspace(1, 0, 6000) ** 2
    give(f"step_{k}", q, .09)
print(len(peaks), "steps found, 9 kept")
give("birds", loop(take(723913), .5), .05)
give("stream", loop(take(381202)[:RATE * 50]), .08)
give("wind", loop(take(531016)[:RATE * 45]), .07)
give("crickets", loop(take(522298)[:RATE * 40]), .05)
give("rain", loop(take(536843)[RATE * 100:RATE * 155]), .07)
