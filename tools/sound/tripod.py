"""Cuts the sounds of the hanging pot out of CC0 recordings (listed in game/tripod/sound/SOURCES.md).
   Only cutting, loudness, a low and a high cut; nothing is made or mixed in.   python3 tools/sound/tripod.py RECORDINGS_DIR"""
import subprocess, sys, os, numpy as np
R, OUT, SR = sys.argv[1] + "/", "game/tripod/sound/", 32000
os.makedirs(OUT, exist_ok=True)
CHAIN, ROPE, HANDLE = "chain/571375_iron-chain.ogg", "rope_leather/145786_rope-cracking.ogg", "lantern/593464_bucket-handle.ogg"

# name, recording, from s, length s, loudness dB, high cut Hz
CUTS = [("chain_0", CHAIN, 12.23, .36, -27, 5200), ("chain_1", CHAIN, 16.81, .46, -27, 5200), ("chain_2", CHAIN, 44.65, .36, -27, 5200), ("chain_3", CHAIN, 9.74, .45, -27, 5200),
        ("rope_0", ROPE, 5.75, 1.05, -30, 7000), ("rope_1", ROPE, 10.55, .85, -30, 7000), ("rope_2", ROPE, 15.75, .75, -30, 7000),
        ("bail_0", HANDLE, .44, .34, -27, 6000), ("bail_1", HANDLE, 1.45, .30, -27, 6000)]

for name, p, at, long, rms, high in CUTS:
    b = subprocess.run(["ffmpeg", "-v", "error", "-ss", str(at), "-t", str(long), "-i", R + p, "-ac", "1", "-ar", str(SR), "-af", "highpass=f=90,lowpass=f=%d,lowpass=f=%d" % (high, high), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    a = np.frombuffer(b, "f4").astype(float).copy()
    n = int((.05 if p == ROPE else .004) * SR); a[:n] *= np.linspace(0, 1, n)
    m = int(len(a) * .5); a[-m:] *= np.linspace(1, 0, m) ** 1.5
    a = a * 10 ** (rms / 20) / np.sqrt((a ** 2).mean())
    top = np.abs(a).max()
    a = a * min(1.0, .9 / top)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", "-map_metadata", "-1", OUT + name + ".ogg"], input=a.astype("f4").tobytes(), check=True)
    f = np.abs(np.fft.rfft(a * np.hanning(len(a)))) ** 2; q = np.fft.rfftfreq(len(a), 1 / SR); i = f.argmax()
    print("%s %.2f s, peak %.2f, middle %d Hz, one note %.0f %%" % (name, len(a) / SR, np.abs(a).max(), (f * q).sum() / f.sum(), 100 * f[np.abs(q - q[i]) < 12].sum() / f.sum()))
