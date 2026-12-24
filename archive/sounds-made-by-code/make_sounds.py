"""Every sound of the hands test, made from ringing tones and short noise.   python make_sounds.py OUT_DIR"""
import os
import sys
import wave

import numpy as np

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
SR = 32000
g = np.random.default_rng(4)


def save(name, x, peak=.8):
    x = x / np.abs(x).max() * peak
    n = int(SR * .004)
    x[-n:] *= np.linspace(1, 0, n)
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(1), w.setsampwidth(2), w.setframerate(SR)
        w.writeframes((x * 32767).astype('<i2').tobytes())


def noise(n, lo, hi):
    f = np.fft.rfftfreq(n, 1 / SR)
    s = np.fft.rfft(g.standard_normal(n))
    s *= np.exp(-(np.maximum(lo - f, 0) / (lo * .4 + 1)) ** 2 - (np.maximum(f - hi, 0) / (hi * .35)) ** 2)
    y = np.fft.irfft(s, n)
    return y / np.abs(y).max()


def ring(modes, length, tap, tap_len, lo, hi, jitter=.02):
    n = int(SR * length)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for f, a, d in modes:
        f *= 1 + g.uniform(-jitter, jitter)
        x += a * g.uniform(.7, 1.2) * np.sin(2 * np.pi * f * t + g.uniform(0, .5)) * np.exp(-t / d)
    x += tap * noise(n, lo, hi) * np.exp(-t / tap_len)
    k = int(SR * .0012)
    x[:k] *= np.linspace(0, 1, k)
    return x


KIND = {
    'wood': ([(212, 1, .035), (418, .8, .028), (760, .45, .018), (1290, .22, .012)], .16, .8, .006, 300, 3500),
    'clay': ([(980, .6, .06), (1740, .8, .05), (2960, .5, .035), (4300, .25, .02)], .28, .5, .003, 900, 7000),
    'copper': ([(430, .9, .30), (905, .8, .26), (1530, .6, .20), (2410, .4, .13), (3620, .22, .08)], .75, .35, .003, 800, 6000),
    'iron': ([(620, .7, .12), (1460, .7, .10), (2550, .5, .08), (4100, .35, .05)], .42, .5, .003, 800, 8000),
    'stone': ([(330, .8, .022), (890, .6, .018), (1650, .4, .012)], .13, 1.1, .008, 250, 3000),
    'soft': ([(105, 1, .035), (170, .5, .025)], .14, .5, .016, 80, 700),
    'nut': ([(1350, .8, .012), (2300, .7, .010), (3900, .3, .006)], .07, .8, .003, 900, 6000),
}
for name, (m, ln, tap, tl, lo, hi) in KIND.items():
    for i in range(3):
        save(f'{name}_{i}', ring([(f * (1 + .035 * (i - 1)), a, d) for f, a, d in m], ln, tap, tl, lo, hi), .75)

n = int(SR * .12)                                       # a hand closing: skin and cloth
t = np.arange(n) / SR
save('grab', noise(n, 180, 1400) * np.exp(-((t - .018) / .022) ** 2) + .5 * noise(n, 60, 260) * np.exp(-t / .03), .5)
n = int(SR * .34)                                       # dough giving way
t = np.arange(n) / SR
wob = np.sin(2 * np.pi * (90 + 60 * np.exp(-t / .1)) * t) * np.exp(-((t - .09) / .09) ** 2)
save('squish', .7 * noise(n, 90, 620) * np.exp(-((t - .10) / .085) ** 2) * (1 + .6 * np.sin(2 * np.pi * 23 * t)) + .6 * wob, .6)
n = int(SR * .3)
t = np.arange(n) / SR
save('puff', noise(n, 250, 1800) * np.exp(-((t - .05) / .06) ** 2), .4)
n = SR * 12                                             # forest at dusk: wind in leaves, a few crickets, one far bird
t = np.arange(n) / SR
w = noise(n, 150, 900) * (.55 + .25 * np.sin(2 * np.pi * t / 6) + .2 * np.sin(2 * np.pi * t / 4 + 1))
cr = np.zeros(n)
for f0, rate, a, ph in ((4100, 2.1, .10, 0), (4650, 1.6, .07, .3)):
    chirp = np.clip(np.sin(2 * np.pi * rate * t * 1. + ph * 6), 0, 1) ** 8 * (np.sin(2 * np.pi * 31 * t) > 0)
    cr += a * np.sin(2 * np.pi * f0 * t) * np.convolve(chirp, np.ones(90) / 90, 'same')
for s, f1 in ((2.2, 1850), (2.62, 1600), (8.3, 1900), (8.7, 1640)):
    d = t - s
    cr += .10 * np.sin(2 * np.pi * (f1 + 70 * np.sin(d * 24)) * d) * np.exp(-((d - .14) / .09) ** 2)
x = .5 * w + cr
k = SR                                                  # the end runs into the beginning
x[:k] = x[:k] * np.linspace(0, 1, k) + x[-k:] * np.linspace(1, 0, k)
save('forest', x[:-k], .32)
print(len(os.listdir(OUT)), 'sounds')
