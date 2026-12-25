"""Cuts the sounds of the mortar out of CC0 recordings (listed in game/mortar/sound/SOURCES.md).
   Only cutting, loudness, a low cut and crossfaded loops; nothing is made or mixed in.   python3 tools/sound/mortar.py RECORDINGS_DIR"""
import os, subprocess, sys, numpy as np
R, OUT, SR = sys.argv[1] + "/", "game/mortar/sound/", 32000
HIT, RUB, WET = "mortar/388700_perstle-and-mortar-02.mp3", "mortar/354094_stone-scratching-over-rock.mp3", "pot_stir-thick/485484_squishing.ogg"
SPONGE = "pot_stir-thick/575332_squishing-and-squeezing-a-wet-sp.ogg"
NUTS, WOOD, SUGAR, PEAS = "nuts/843306_nutcracking-sound-effects-crunch.ogg", "wood_spoons/42812_mixing-food-wooden-spoon.ogg", "trickle/98794_pouring-sugar.ogg", "nuts/184306_pouring-cereal-into-bowl.ogg"
os.makedirs(OUT, exist_ok=True)


def load(p, low):
    b = subprocess.run(["ffmpeg", "-v", "error", "-i", R + p, "-ac", "1", "-ar", str(SR), "-af", "highpass=f=%d,highpass=f=%d" % (low, low), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(b, "f4").astype(float)


def save(name, a, rms, src, at):
    a = a * 10 ** (rms / 20) / np.sqrt((a ** 2).mean())
    a = a * min(1.0, .9 / np.abs(a).max())
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", "-map_metadata", "-1", OUT + name + ".ogg"], input=a.astype("f4").tobytes(), check=True)
    f = np.abs(np.fft.rfft(a * np.hanning(len(a)))) ** 2
    q = np.fft.rfftfreq(len(a), 1 / SR)
    print("%-14s from %.2f s, %.2f s long | %s | peak %.2f loud %.0f dB middle %d Hz" % (name, at, len(a) / SR, src.split("/")[1][:28], np.abs(a).max(), 20 * np.log10(np.sqrt((a ** 2).mean())), (f * q).sum() / f.sum()))


def loop(name, p, low, a, b, fade, rms):
    x = load(p, low)[int(a * SR):int(b * SR)]
    n = int(fade * SR)
    t = np.linspace(0, np.pi / 2, n)
    y = x[n:].copy()
    y[-n:] = y[-n:] * np.cos(t) + x[:n] * np.sin(t)            # its end runs into its own beginning
    save(name, y, rms, p, a)


def shot(name, p, low, at, long, rms, dies=.5, swells=.004):
    y = load(p, low)[int(at * SR):int((at + long) * SR)].copy()
    n = int(swells * SR)
    y[:n] *= np.linspace(0, 1, n)
    m = int(len(y) * dies)
    y[-m:] *= np.linspace(1, 0, m) ** 1.5
    save(name, y, rms, p, at)


def onset(p, low, a, b):
    """where it gets loud all at once between a and b"""
    x = load(p, low)[int(a * SR):int(b * SR)]
    e = np.convolve(np.abs(x), np.ones(96) / 96, "same")
    return a + max(0., np.argmax(e > e.max() * .3) / SR - .006)


shot("pestle_0", HIT, 60, 0.0, .30, -24, .6, .001)
shot("pestle_1", HIT, 60, .046, .26, -25, .6, .002)              # the pestle jumps and falls back: the second, smaller hit alone
loop("pestle_rub", RUB, 90, 10.3, 16.0, .7, -31)                 # stone on stone, without a pause
loop("pestle_mash", WET, 90, 30.0, 37.2, .8, -30)                # thick and wet
for k, t in enumerate((9.0, 15.2, 11.85, 17.15, 31.36)):
    shot("pestle_crack_%d" % k, NUTS, 150, onset(NUTS, 150, t, t + .3), .22, -27, .6, .002)
for k, t in enumerate((13.0, 15.8, 22.55)):
    shot("paste_%d" % k, WET, 80, onset(WET, 80, t, t + .4) - .02, .34, -29, .6, .01)
shot("paste_3", SPONGE, 80, 1.42, .34, -29, .6, .01)
for k, t in enumerate((.44, .7, 1.38, 1.82)):
    shot("toss_%d" % k, WOOD, 140, onset(WOOD, 140, t, t + .2), .20, -34, .7)
for k, t in enumerate((31.1, 30.4, 7.7)):
    shot("spice_%d" % k, SUGAR, 700, t, .38, -33, .6, .05)
for k, t in enumerate((1.6, 1.98, 5.74)):
    shot("peas_%d" % k, PEAS, 140, onset(PEAS, 140, t - .05, t + .2), .30, -30, .6)
STRETCH, APPLE = "rope_leather/536187_leather-creak-stretching.ogg", "knife_cut-soft/807394_food-slicing-a-fruit.ogg"
loop("peeling", STRETCH, 160, 6.15, 8.55, .5, -33)               # burnt skin that lets go
for k, t in enumerate((6.12, 9.00, 11.02)):
    shot("peel_%d" % k, APPLE, 160, t, .42, -31, .6, .02)
