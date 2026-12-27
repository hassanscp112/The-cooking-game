"""Cuts the sounds of fishing out of CC0 recordings (listed in game/fishing/sound/SOURCES.md).
   Only cutting, loudness, a low and a high cut and soft ends; nothing is made or mixed in.
   python3 tools/sound/fishing.py RECORDINGS_DIR"""
import glob, os, subprocess, sys
import numpy as np
R, OUT, SR = sys.argv[1] + "/", "game/fishing/sound/", 32000
os.makedirs(OUT, exist_ok=True)
MUD, ROPE = "steps_earth/840086", "rope_leather/145786"

# name, recording, from s, length s, loudest dB, low cut, high cut Hz, how long it swells s
CUTS = [("dive_0", "splash_drip/210428", .36, 1.00, -7, 90, 11000, .004), ("dive_1", "splash_drip/210427", .13, .85, -7, 90, 11000, .004),
        ("dive_2", "water_plop/269251", .03, .60, -7, 90, 11000, .002), ("dive_3", "water_plop/364700", .03, .55, -7, 90, 11000, .002)]
CUTS += [("swirl_%d" % i, "water_stir/219473", t, .70, -13, 110, 8000, .10) for i, t in enumerate((1.40, 2.75, 3.45))]
CUTS += [("flop_%d" % i, MUD, t, .28, -9, 90, 9000, .010) for i, t in enumerate((2.872, 5.753, 8.708, 11.522, 17.406, 20.115))]
CUTS += [("rod_creak_%d" % i, ROPE, t - .02, long, -14, 160, 7000, .020) for i, (t, long) in enumerate(((.82, .50), (3.54, .70), (5.80, .80), (10.62, .70), (13.50, .70), (18.82, .70)))]


def read(p, at, long, low, high):
    f = sorted(glob.glob(R + p + "*"))[0]
    b = subprocess.run(["ffmpeg", "-v", "error", "-ss", str(at), "-t", str(long), "-i", f, "-ac", "1", "-ar", str(SR), "-af", "highpass=f=%d,highpass=f=%d,lowpass=f=%d" % (low, low, high), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(b, "f4").astype(float).copy()


def write(name, a):
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", "-map_metadata", "-1", OUT + name + ".ogg"], input=a.astype("f4").tobytes(), check=True)
    f = np.abs(np.fft.rfft(a * np.hanning(len(a)))) ** 2
    q = np.fft.rfftfreq(len(a), 1 / SR)
    i = f.argmax()
    print("%-13s %.2f s, loudest %.0f dB at %.3f s, average %.0f dB, middle %d Hz, one note %.0f %%" % (name, len(a) / SR, 20 * np.log10(np.abs(a).max()), np.abs(a).argmax() / SR, 20 * np.log10(np.sqrt((a ** 2).mean())), (f * q).sum() / f.sum(), 100 * f[np.abs(q - q[i]) < 12].sum() / f.sum()))


for name, p, at, long, loud, low, high, swell in CUTS:
    a = read(p, at, long, low, high)
    n = max(1, int(swell * SR))
    a[:n] *= np.linspace(0, 1, n)
    m = int(len(a) * .5)
    a[-m:] *= np.linspace(1, 0, m) ** 1.6
    write(name, a * 10 ** (loud / 20) / np.abs(a).max())

# something heavy dragged over grass and leaves: a steady passage laid over its own end, so it goes round without a seam
a, n = read("leaves_rustle/117884", 5.0, 2.9, 90, 4200), int(.4 * SR)
w = np.linspace(0, 1, n)
a[:n] = a[:n] * np.sqrt(w) + a[-n:] * np.sqrt(1 - w)
a = a[:-n]
write("fish_drag", a * 10 ** (-9 / 20) / np.abs(a).max())
