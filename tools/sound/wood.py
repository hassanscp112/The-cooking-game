"""Cuts the sounds of the axe and the firewood out of CC0 recordings (listed in game/wood/sound/SOURCES.md).
   Only cutting, loudness, a low and a high cut; nothing is made or mixed in.   python3 tools/sound/wood.py RECORDINGS_DIR"""
import subprocess, sys, os, numpy as np
R, OUT, SR = sys.argv[1] + "/", "game/wood/sound/", 32000
os.makedirs(OUT, exist_ok=True)
AXE, SMALL, STICKS, KNOCK, CRACK, FALL = ("axe_saw/445782_wood-chopping.ogg", "axe_saw/521449_small-wooden-piece-chop.ogg", "antlers_sticks/213066_wood-jostling.ogg",
    "wood_set-down-knock/463651_wood-board-hit.ogg", "forest_branch/538455_wood-cracking.ogg", "antlers_sticks/389679_falling-sticks.ogg")

# name, recording, from s, length s, loudest dB, high cut Hz
CUTS = [("axe_hit_%d" % i, AXE, t - .012, .62, -4, 9000) for i, t in enumerate((.925, 3.49, 6.745, 9.8, 11.89, 15.075))]
CUTS += [("axe_crack_0", SMALL, .185, .60, -6, 9000), ("axe_crack_1", CRACK, 4.385, .34, -6, 9000), ("axe_crack_2", CRACK, 7.14, .42, -6, 9000)]
CUTS += [("wood_knock_%d" % i, STICKS, t - .008, .17, -9, 7000) for i, t in enumerate((2.685, 4.035, 5.89, 8.665, 11.335, 19.675))]
CUTS += [("wood_fall_0", FALL, 1.20, 1.00, -7, 8000), ("wood_fall_1", FALL, 2.76, .95, -7, 8000), ("wood_fall_2", FALL, 4.25, 1.05, -7, 8000)]

for name, p, at, long, loud, high in CUTS:
    b = subprocess.run(["ffmpeg", "-v", "error", "-ss", str(at), "-t", str(long), "-i", R + p, "-ac", "1", "-ar", str(SR), "-af", "highpass=f=70,lowpass=f=%d" % high, "-f", "f32le", "-"], capture_output=True, check=True).stdout
    a = np.frombuffer(b, "f4").astype(float).copy()
    n = int(.003 * SR); a[:n] *= np.linspace(0, 1, n)
    m = int(len(a) * .5); a[-m:] *= np.linspace(1, 0, m) ** 1.6
    a *= 10 ** (loud / 20) / np.abs(a).max()
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", "-map_metadata", "-1", OUT + name + ".ogg"], input=a.astype("f4").tobytes(), check=True)
    f = np.abs(np.fft.rfft(a * np.hanning(len(a)))) ** 2; q = np.fft.rfftfreq(len(a), 1 / SR); i = f.argmax()
    e = np.array([np.abs(a[k:k + 320]).max() for k in range(0, len(a) - 320, 320)])
    print("%-13s %.2f s, loudest at %.3f s, average %.0f dB, middle %d Hz, one note %.0f %%" % (name, len(a) / SR, np.abs(a).argmax() / SR, 20 * np.log10(np.sqrt((a ** 2).mean())), (f * q).sum() / f.sum(), 100 * f[np.abs(q - q[i]) < 12].sum() / f.sum()))
