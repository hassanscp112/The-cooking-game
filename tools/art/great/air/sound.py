"""The air's own sounds out of CC0 recordings (freesound numbers, see /mnt/project-files/cc0/recordings/SOURCES.md): a gust in the crowns, as a loop without
a seam. Nobody has heard it yet, it was only measured and looked at. After the rain the floor's own rain goes on softly: the drips we have were recorded in a room."""
import glob, os, subprocess
import numpy as np
FROM = "/mnt/project-files/cc0/recordings/"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../../game/assets/great/air/sound/")
RATE = 44100


def take(number, *more):
    f = glob.glob(FROM + f"*/{number}_*")[0]
    return np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", *more, "-i", f, "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"], capture_output=True, check=True).stdout, np.float32).copy()


def loud(a, each=4410):
    n = len(a) // each
    return np.sqrt((a[:n * each].reshape(n, each) ** 2).mean(1))


def even(a, over=2.0):
    """takes the recording's own rise and fall out: in the game the gust itself does that"""
    e = np.sqrt(np.convolve(a ** 2, np.ones(int(over * RATE)) / (over * RATE), "same")) + 1e-4
    return a * np.median(e) / e


def loop(a, over=3.0):
    k = int(over * RATE); t = np.sqrt(np.linspace(0, 1, k))
    b = a[:-k].copy(); b[:k] = a[:k] * t + a[-k:] * t[::-1]
    return b


def give(name, a, to):
    a = a * to / max(np.sqrt((a ** 2).mean()), 1e-6)
    a = np.tanh(a * .9) / .9 if np.abs(a).max() > .95 else a
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", OUT + name + ".ogg"], input=a.astype(np.float32).tobytes(), check=True)
    e = loud(a)
    print(name, round(len(a) / RATE, 1), "s, loudest tenth over quietest tenth", round(float(np.percentile(e, 90) / np.percentile(e, 10)), 2), "peak", round(float(np.abs(a).max()), 2))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    give("crowns", loop(even(take(662575)[RATE:RATE * 45])), .08)
