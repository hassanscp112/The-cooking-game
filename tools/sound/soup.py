"""Cuts the soup's sounds out of CC0 recordings (listed in game/liquid/sound/SOURCES.md).
   Only cutting, loudness, a low cut and crossfaded loops; nothing is made or mixed in.   python3 tools/sound/soup.py RECORDINGS_DIR"""
import subprocess, sys, numpy as np
R, OUT, SR = sys.argv[1] + "/", "game/liquid/sound/", 32000

def load(p, low=70):
    b = subprocess.run(["ffmpeg", "-v", "error", "-i", R + p, "-ac", "1", "-ar", str(SR), "-af", "highpass=f=%d" % low, "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(b, "f4").astype(float)

def save(name, a, rms):
    a = a * 10 ** (rms / 20) / np.sqrt((a ** 2).mean())
    top = np.abs(a).max()
    if top > 0.95:
        a = np.tanh(a / 0.8) * 0.8 if top < 1.6 else a * 0.95 / top
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", OUT + name + ".ogg"], input=a.astype("f4").tobytes(), check=True)
    print(name, "%.2f s" % (len(a) / SR))

def loop(name, p, a, b, fade, rms, low=70):
    x = load(p, low)[int(a * SR):int(b * SR)]
    n = int(fade * SR)
    t = np.linspace(0, np.pi / 2, n)
    y = x[n:].copy()
    y[-n:] = y[-n:] * np.cos(t) + x[:n] * np.sin(t)            # its end runs into its own beginning
    save(name, y, rms)

def shot(name, p, near, long, rms, before=0.012):
    x = load(p)
    a = int(max(0, near - 0.2) * SR); b = int((near + 0.3) * SR)
    env = np.convolve(np.abs(x[a:b]), np.ones(64) / 64, "same")
    s = max(0, a + int(np.argmax(env > env.max() * 0.25)) - int(before * SR))
    y = x[s:s + int(long * SR)].copy()
    n = int(0.004 * SR); y[:n] *= np.linspace(0, 1, n)
    m = min(len(y), int(long * 0.45 * SR)); y[-m:] *= np.linspace(1, 0, m) ** 1.5
    save(name, y, rms)

loop("simmer", "liquid_boil/456382_boiling-pot-of-water.ogg", 1.0, 9.0, 0.8, -25)
loop("roll", "scrapshift-kit/ur2c_boil.ogg", 0.0, 4.05, 0.3, -24)
loop("pour", "liquid_pour/411438_pouring-water.ogg", 1.0, 3.7, 0.5, -23)
loop("stir", "water_stir/219473_bath-with-gurgle-02.ogg", 1.2, 4.6, 0.7, -25)
for i, t in enumerate([0.85, 3.35, 6.6, 8.35, 11.6]):
    shot("drip_%d" % i, "splash_drip/536188_water-dripping.ogg", t, 0.28, -27)
shot("plop_0", "water_plop/829677_landing-in-water.ogg", 0.1, 0.6, -24)
shot("plop_1", "water_plop/269251_splash-water.ogg", 0.1, 0.8, -24)
shot("plop_2", "water_plop/364700_water-splash.ogg", 0.1, 0.6, -24)
shot("spill_0", "splash_drip/210427_water-splash-2.ogg", 0.15, 0.7, -26)
# water from the stream: a vessel goes in, and the water runs into it with gulps
loop("fill", "water_stir/219473_bath-with-gurgle-02.ogg", 0.3, 5.6, 0.6, -21)
shot("dip_0", "water_plop/364700_water-splash.ogg", 0.1, 0.8, -21)
shot("dip_1", "water_plop/269251_splash-water.ogg", 0.1, 0.8, -21)
# thick soup: it bubbles slowly and heavily, is hard to stir, sticks to the bottom and crackles there, and the ladle scrapes it off
loop("glop", "frying/560945_bubbling-ground-beef.ogg", 1.0, 9.0, 0.8, -25, 160)
loop("crackle", "frying/197997_lamb-chops-sizzling.ogg", 6.0, 13.0, 0.8, -27, 900)
loop("mush", "pot_stir-thick/485484_squishing.ogg", 4.0, 8.6, 0.5, -25, 120)
loop("scrape", "pot_scrape/341280_metal-soft-scrape.ogg", 1.5, 8.0, 0.8, -28, 200)
