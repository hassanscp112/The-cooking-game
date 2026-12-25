"""Cuts the sounds of the frying pan out of CC0 recordings (listed in game/pan/sound/SOURCES.md).
   Only cutting, loudness, a low cut and crossfaded loops; nothing is made or mixed in.   python3 tools/sound/pan.py RECORDINGS_DIR"""
import subprocess, sys, numpy as np
R, OUT, SR = sys.argv[1] + "/", "game/pan/sound/", 32000
CHOPS, DROP, SCRAPE, SET = "frying/197997_lamb-chops-sizzling.ogg", "frying/540080_sizzler.ogg", "pot_scrape/341280_metal-soft-scrape.ogg", "pot_set-down/513887_setting-cast-iron-on-stove.ogg"


def load(p, low):
    b = subprocess.run(["ffmpeg", "-v", "error", "-i", R + p, "-ac", "1", "-ar", str(SR), "-af", "highpass=f=%d,highpass=f=%d" % (low, low), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(b, "f4").astype(float)


def save(name, a, rms):
    a = a * 10 ** (rms / 20) / np.sqrt((a ** 2).mean())
    top = np.abs(a).max()
    a = a * min(1.0, .9 / top)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", "-map_metadata", "-1", OUT + name + ".ogg"], input=a.astype("f4").tobytes(), check=True)
    f = np.abs(np.fft.rfft(a * np.hanning(len(a)))) ** 2
    q = np.fft.rfftfreq(len(a), 1 / SR)
    i = f.argmax()
    print("%-8s %.2f s, peak %.2f, loudness %.0f dB, middle %d Hz, one note %.0f %%" % (name, len(a) / SR, np.abs(a).max(), 20 * np.log10(np.sqrt((a ** 2).mean())), (f * q).sum() / f.sum(), 100 * f[np.abs(q - q[i]) < 12].sum() / f.sum()))


def loop(name, p, low, a, b, fade, rms):
    x = load(p, low)[int(a * SR):int(b * SR)]
    n = int(fade * SR)
    t = np.linspace(0, np.pi / 2, n)
    y = x[n:].copy()
    y[-n:] = y[-n:] * np.cos(t) + x[:n] * np.sin(t)            # its end runs into its own beginning
    save(name, y, rms)


def shot(name, p, low, at, long, rms, dies=.5):
    y = load(p, low)[int(at * SR):int((at + long) * SR)].copy()
    n = int(.004 * SR)
    y[:n] *= np.linspace(0, 1, n)
    m = int(len(y) * dies)
    y[-m:] *= np.linspace(1, 0, m) ** 1.5
    save(name, y, rms)


def onset(p, low, a, b):
    """where it gets loud all at once between a and b"""
    x = load(p, low)[int(a * SR):int(b * SR)]
    e = np.convolve(np.abs(x), np.ones(96) / 96, "same")
    return a + max(0., np.argmax(e > e.max() * .3) / SR - .008)


if __name__ == "__main__":
    loop("fry", CHOPS, 200, 33.0, 44.0, 1.0, -23)
    loop("scrape", SCRAPE, 120, 5.6, 9.4, .6, -26)
    shot("spit_0", DROP, 200, onset(DROP, 200, 0, .6), 1.0, -23, .8)
    # loud crackles out of the chops, the three strongest that are far from each other
    x = load(CHOPS, 200)
    e = np.convolve(np.abs(x), np.ones(1600) / 1600, "same")
    e[:24 * SR] = 0
    for k in (1, 2):
        i = int(e[:-SR].argmax())
        e[max(0, i - 2 * SR):i + 2 * SR] = 0
        shot("spit_%d" % k, CHOPS, 200, i / SR - .06, .8, -23, .75)
    shot("set_0", SET, 60, onset(SET, 60, .5, 2.), .45, -24)
