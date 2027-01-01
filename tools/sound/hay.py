"""Cuts the sounds of the hay barn (hens, feet in the hay) out of CC0 recordings, listed in game/village/hay/sound/SOURCES.md.
   Only cutting, loudness, a low and a high cut; nothing is made or mixed in.   python3 tools/sound/hay.py RECORDINGS_DIR"""
import subprocess, sys, numpy as np
R, OUT, SR = sys.argv[1] + "/hens_and_hay/", "game/village/hay/sound/", 32000
COOP, HEN, DRY = "362069_chickens-in-coop.mp3", "456803_chicken-clucking.mp3", "853612_dried-moss-grass.mp3"

# name, recording, from s, length s, loudness dB, low cut Hz
CUTS = [("hen_talks_0", HEN, .08, 1.00, -31, 220), ("hen_talks_1", HEN, 3.32, .95, -31, 220), ("hen_talks_2", HEN, 6.38, .86, -31, 220), ("hen_talks_3", HEN, 8.42, .92, -32, 220), ("hen_talks_4", HEN, 2.76, .56, -30, 220),
        ("hen_flees_0", HEN, 1.16, .66, -22, 220), ("hen_flees_1", HEN, 4.64, .66, -22, 220), ("hen_flees_2", HEN, 7.22, .70, -22, 220),
        ("hen_sings_0", COOP, 8.80, 3.30, -29, 200), ("hen_sings_1", COOP, 5.02, 2.32, -29, 200), ("hen_sings_2", COOP, 25.02, 2.05, -29, 200),
        ("hay_step_0", DRY, 21.64, .60, -29, 120), ("hay_step_1", DRY, 26.06, .56, -29, 120), ("hay_step_2", DRY, 28.76, .62, -29, 120), ("hay_step_3", DRY, 31.14, .62, -29, 120), ("hay_step_4", DRY, 33.72, .60, -29, 120),
        ("hay_fall_0", DRY, 24.72, .90, -23, 90), ("hay_fall_1", DRY, 27.30, .92, -23, 90)]

for name, p, at, long, rms, low in CUTS:
    b = subprocess.run(["ffmpeg", "-v", "error", "-ss", str(at), "-t", str(long), "-i", R + p, "-ac", "1", "-ar", str(SR), "-af", "highpass=f=%d,highpass=f=%d,lowpass=f=9000" % (low, low), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    a = np.frombuffer(b, "f4").astype(float).copy()
    n = int(.012 * SR); a[:n] *= np.linspace(0, 1, n)
    m = int(min(len(a) * .3, .3 * SR)); a[-m:] *= np.linspace(1, 0, m) ** 1.5
    a = a * 10 ** (rms / 20) / np.sqrt((a ** 2).mean())
    a = a * min(1.0, .9 / np.abs(a).max())
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", "-map_metadata", "-1", OUT + name + ".ogg"], input=a.astype("f4").tobytes(), check=True)
    f = np.abs(np.fft.rfft(a * np.hanning(len(a)))) ** 2; q = np.fft.rfftfreq(len(a), 1 / SR)
    print("%s %.2f s, peak %.2f, middle %d Hz" % (name, len(a) / SR, np.abs(a).max(), (f * q).sum() / f.sum()))
