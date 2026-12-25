"""Cuts the sounds of the fish out of CC0 recordings (listed in game/seafood/sound/SOURCES.md).
   Only cutting, loudness, a low and a high cut, and the two that go on and on are faded into their own beginning; nothing is made or mixed in.
   python3 tools/sound/seafood.py RECORDINGS_DIR"""
import subprocess, sys, os, numpy as np
R, OUT, SR = sys.argv[1] + "/", "game/seafood/sound/", 32000
os.makedirs(OUT, exist_ok=True)
LAMB, BEEF, CRUST, SPONGE, LEAVES = ("frying/197997_lamb-chops-sizzling.ogg", "frying/560945_bubbling-ground-beef.ogg", "bread/347384_cutting-croissant-st.ogg",
    "pot_stir-thick/575332_squishing-and-squeezing-a-wet-sp.ogg", "leaves_rustle/437356_rustling-leaves.ogg")

# name, recording, from s, length s, average dB, low cut, high cut Hz
LOOPS = [("fish_sizzle", LAMB, 43.4, 6.0, -25, 420, 11000), ("fish_fry", BEEF, 1.0, 5.6, -25, 160, 9000)]
# name, recording, from s, length s, loudest dB, low cut, high cut Hz, how long it swells s
CUTS = [("fish_crisp_%d" % i, CRUST, t - .015, .26, -8, 200, 10000, .003) for i, t in enumerate((1.76, 4.29, 4.52, 5.71, 8.55))]
CUTS += [("fish_flake_%d" % i, SPONGE, t - .02, .34, -11, 120, 7000, .012) for i, t in enumerate((2.33, 3.09, 6.03, 8.43))]
CUTS += [("fish_brush_%d" % i, LEAVES, t, .42, -13, 250, 7500, .10) for i, t in enumerate((.66, 2.6, 4.4, 5.9))]


def read(p, at, long, low, high):
    b = subprocess.run(["ffmpeg", "-v", "error", "-ss", str(at), "-t", str(long), "-i", R + p, "-ac", "1", "-ar", str(SR), "-af", "highpass=f=%d,highpass=f=%d,lowpass=f=%d" % (low, low, high), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(b, "f4").astype(float).copy()


def write(name, a):
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", "-map_metadata", "-1", OUT + name + ".ogg"], input=a.astype("f4").tobytes(), check=True)
    f = np.abs(np.fft.rfft(a * np.hanning(len(a)))) ** 2; q = np.fft.rfftfreq(len(a), 1 / SR); i = f.argmax()
    print("%-13s %.2f s, loudest %.0f dB at %.3f s, average %.0f dB, middle %d Hz, one note %.0f %%" % (name, len(a) / SR, 20 * np.log10(np.abs(a).max()), np.abs(a).argmax() / SR, 20 * np.log10(np.sqrt((a ** 2).mean())), (f * q).sum() / f.sum(), 100 * f[np.abs(q - q[i]) < 12].sum() / f.sum()))


for name, p, at, long, loud, low, high in LOOPS:
    a = read(p, at, long, low, high)
    n = int(.6 * SR); s = np.sin(np.linspace(0, np.pi / 2, n))
    b = a[n:].copy(); b[-n:] = b[-n:] * s[::-1] + a[:n] * s                     # its end becomes its beginning
    b *= 10 ** (loud / 20) / np.sqrt((b ** 2).mean())
    write(name, np.clip(b, -.95, .95))
for name, p, at, long, loud, low, high, swell in CUTS:
    a = read(p, at, long, low, high)
    n = max(1, int(swell * SR)); a[:n] *= np.linspace(0, 1, n)
    m = int(len(a) * .5); a[-m:] *= np.linspace(1, 0, m) ** 1.6
    write(name, a * 10 ** (loud / 20) / np.abs(a).max())
