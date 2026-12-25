"""Cuts the sounds of the frying pan out of CC0 recordings (listed in game/pan/sound/SOURCES.md).
   Only cutting, loudness, a low cut, held down clicks and crossfaded loops; nothing is made or mixed in.   python3 tools/sound/pan.py RECORDINGS_DIR"""
import subprocess, sys, numpy as np
R, OUT, SR = sys.argv[1] + "/", "game/pan/sound/", 32000
CHOPS, DROP, SCRAPE, SET = "frying/197997_lamb-chops-sizzling.ogg", "frying/540080_sizzler.ogg", "pot_scrape/341280_metal-soft-scrape.ogg", "pot_set-down/513887_setting-cast-iron-on-stove.ogg"

PRESSED = ("flames", "whoosh_0", "crack_1", "crack_2", "press_0", "press_1")


def load(p, low):
    b = subprocess.run(["ffmpeg", "-v", "error", "-i", R + p, "-ac", "1", "-ar", str(SR), "-af", "highpass=f=%d,highpass=f=%d" % (low, low), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(b, "f4").astype(float)


def save(name, a, rms):
    if name in PRESSED:                                          # single clicks would keep all the rest quiet: only they are held down
        for _ in range(6):
            a = a * 10 ** (rms / 20) / np.sqrt((a ** 2).mean())
            a = .9 * np.tanh(a / .9)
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
    # eggs, the falafel maker, and oil that burns
    EGG, PULP, OATS = "egg/250133_egg-cracking.ogg", "egg/137238_egg-crack-and-pulp.ogg", "food_squish/151184_moist-oatmeal.ogg"
    shot("crack_0", EGG, 120, .845, .55, -25)
    shot("crack_1", PULP, 120, 1.425, .42, -25)
    shot("crack_2", PULP, 120, 2.165, .46, -25)
    shot("plop_0", PULP, 80, 25.045, .30, -25)
    shot("plop_1", PULP, 80, 24.365, .30, -25)
    shot("squish_0", PULP, 80, 29.415, .46, -25)
    shot("squish_1", PULP, 80, 31.025, .32, -25)
    shot("squish_2", PULP, 80, 27.395, .40, -25)
    shot("press_0", OATS, 100, 1.27, .36, -26)
    shot("press_1", OATS, 100, 2.06, .34, -26)
    shot("whoosh_0", "fire_light/244926_fire-whoosh.ogg", 170, .15, 3.0, -21, .7)
    loop("flames", "fire_campfire/508110_fire-ambience-flames-crackles-po.ogg", 170, 4.0, 13.5, 1.0, -23)
