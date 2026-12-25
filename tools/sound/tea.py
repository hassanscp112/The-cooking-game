"""Cuts the tea corner's sounds out of CC0 recordings (listed in game/assets/sound/SOURCES.md and game/liquid/sound/SOURCES.md).
   Only cutting, loudness, a low cut and crossfaded loops; nothing is made or mixed in.   python3 tools/sound/tea.py RECORDINGS_DIR"""
import subprocess, sys, numpy as np
R, SR = sys.argv[1] + "/", 32000
GAME = "game/assets/sound/"

def load(p, low):
    b = subprocess.run(["ffmpeg", "-v", "error", "-i", R + p, "-ac", "1", "-ar", str(SR), "-af", "highpass=f=%d,highpass=f=%d" % (low, low), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(b, "f4").astype(float)

def save(path, a, rms):
    want = 10 ** (rms / 20)
    a = a * want / np.sqrt((a ** 2).mean())
    for i in range(12):                                       # single loud drops are held down, so that the rest can be heard
        b = np.tanh(a / 0.55) * 0.55
        a = a * min(want / np.sqrt((b ** 2).mean()), 1.5)
    a = np.tanh(a / 0.55) * 0.55
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", path + ".ogg"], input=a.astype("f4").tobytes(), check=True)
    print(path, "%.2f s" % (len(a) / SR), "rms %.0f peak %.2f" % (20 * np.log10(np.sqrt((a ** 2).mean())), np.abs(a).max()))

def loop(path, p, a, b, fade, rms, low=90):
    x = load(p, low)[int(a * SR):int(b * SR)]
    n = int(fade * SR)
    t = np.linspace(0, np.pi / 2, n)
    y = x[n:].copy()
    y[-n:] = y[-n:] * np.cos(t) + x[:n] * np.sin(t)            # its end runs into its own beginning
    save(path, y, rms)

loop("game/liquid/sound/thin", "tea_pour/395615_pouring-tea.mp3", 8.15, 12.0, 0.6, -25, 250)      # a thin stream out of a spout
loop(GAME + "kettle", "liquid_boil/843352_water-boiling-in-a-pot.ogg", 20.0, 32.0, 1.0, -30, 120)
loop(GAME + "lid_dance", "tea_pour/238830_clanking-lid.mp3", 9.2, 14.2, 0.5, -28, 200)
loop(GAME + "sugar_fall", "trickle/98794_pouring-sugar.ogg", 27.5, 31.3, 0.5, -30, 400)
loop(GAME + "leaf_fall", "trickle/556974_pouring-grain-or-seeds.ogg", 2.6, 5.4, 0.5, -30, 400)
