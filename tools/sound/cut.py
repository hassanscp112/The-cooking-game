"""Cuts the game's sounds out of real CC0 recordings. Nothing is made here: only cut, faded, low rumble taken off and brought to one loudness.
   python cut.py RECORDINGS_DIR OUT_DIR [SHEET.png]
   python cut.py RECORDINGS_DIR game/dough/sound [SHEET.png] part=dough      only the sounds of one part of the game, see PART
RECORDINGS_DIR is cc0/recordings in the project files, with its SOURCES.md. Writes OUT_DIR/SOURCES.md with where every sound comes from."""
import os
import re
import subprocess
import sys

import numpy as np
from scipy.signal import butter, resample_poly, sosfilt, sosfiltfilt

SR = 44100
ONLY = next((a[5:] for a in sys.argv if a.startswith('part=')), '')
sys.argv = [a for a in sys.argv if not a.startswith('part=')]
SRC, OUT = sys.argv[1:3]

# name: (recording, how many, longest s, loudness, extra)          one take each, picked by the machine
#   from/to: only look there, s   ring: how much of a lasting note is allowed   low/high: filters, Hz   gap: quiet needed before a take, s
HITS = {
    'wood': ('wood_set-down-knock/463651', 3, .32, -23, {}),
    'clay': ('clay_set-down/420440', 3, .30, -24, dict(ring=.6)),
    'copper': ('pot_set-down/553850', 3, .45, -23, dict(ring=.6)),
    'iron': ('knife_handle/218341', 3, .30, -25, dict(ring=.6)),
    'stone': ('clay_set-down/133893', 3, .28, -23, dict(ring=.6, high=3500)),
    'soft': ('sack_drop/382642', 3, .30, -25, dict(high=5000)),
    'nut': ('nuts/628997', 3, .12, -27, dict(gap=.02)),
    'wicker': ('basket/202965', 3, .55, -27, dict(gap=.05)),
    'grab': ('cloth/870604', 3, .28, -31, dict(gap=.05)),
    'puff': ('cloth/870604', 2, .70, -27, dict(gap=.05, long=True)),
    'squish': ('dough_knead/323769', 4, .55, -25, dict(gap=.04, long=True)),
    'slap': ('dough_knead/172489', 3, .35, -24, {}),
    'lid': ('pot_lid/210100', 2, .45, -23, dict(ring=.6)),
    'step': ('steps_leaves/218305', 4, .40, -31, dict(gap=.05)),
    'ember': ('fire_embers/532191', 4, .16, -33, dict(gap=.05)),
    'snap': ('vegetable_snap/174941', 3, .25, -23, dict(gap=.05)),
    'crust': ('bread/495813', 3, .45, -25, {}),
    'plop': ('water_plop/829677', 1, .70, -23, {}),
    'drip': ('splash_drip/536188', 3, .30, -28, dict(gap=.05)),
    'knife_crisp': ('knife_chop/125521', 4, .28, -25, dict(gap=.04)),
    'knife_crack': ('vegetable_snap/574752', 4, .16, -25, dict(gap=.03)),
    'knife_soft': ('knife_cut-soft/163275', 4, .32, -28, dict(gap=.04, long=True)),
    'knife_dense': ('knife_cut-soft/807394', 4, .34, -26, dict(gap=.04, long=True)),
    'knife_wet': ('knife_cut-soft/87508', 4, .34, -28, dict(gap=.04, long=True)),
    'knife_leaf': ('knife_chop/572434', 4, .26, -27, dict(gap=.04)),
    'creak': ('wood_creak/502507', 3, .90, -30, dict(gap=.05, long=True)),
}
# name: (recording, how many pieces, length s, loudness, extra)     steady stuff: the evenest stretches, soft at both ends
PIECES = {
    'stir': ('pot_scrape/341280', 4, .55, -27, {}),
    'stir_thick': ('pot_stir-thick/485484', 4, .60, -27, {}),
    'knife_saw': ('knife_cut-meat/593682', 5, .30, -28, {}),
    'slide': ('wood_slide/368654', 2, .45, -29, {}),
}
# name: (recording, places from-to s, loudness, extra)              picked by eye from a picture of the recording; `start`: fade in, s
PLACES = {
    'boot': ('steps_earth/264469', [(.435, .62), (.843, 1.03), (1.243, 1.43), (1.795, 1.98), (2.375, 2.56), (4.04, 4.22)], -30, {}),
    'rustle': ('cloth/732161', [(3.98, 4.45), (5.05, 5.55), (6.25, 6.75), (7.40, 7.85), (8.55, 9.05)], -31, dict(low=140, start=.08)),
    'leather': ('rope_leather/536187', [(4.57, 4.99), (6.13, 6.43), (3.44, 3.76)], -33, dict(high=6000)),
    'gulp': ('slurp/422263', [(1.33, 1.80), (2.48, 2.92), (3.68, 4.12), (6.20, 6.62), (7.64, 8.02)], -29, dict(low=180, start=.03)),
    'slurp': ('slurp/28010', [(.95, 1.75), (.30, .95)], -29, dict(high=5000, start=.10)),
    'mew': ('cat/196251', [(.42, 1.03), (1.48, 2.07), (2.77, 3.38), (4.77, 5.50), (7.12, 7.72)], -29, dict(low=320, start=.02)),
    'trill': ('cat/200336', [(.04, .72), (3.42, 4.18), (5.12, 5.84), (6.05, 6.66), (9.84, 10.26)], -29, dict(low=180, start=.02)),
    'nibble': ('cat/723851', [(.28, .50), (.655, .79), (1.085, 1.28)], -29, dict(low=150)),
    'hoof': ('hooves/233345', [(7.47, 7.70), (9.52, 9.78), (10.04, 10.30), (11.60, 11.92), (12.12, 12.44)], -29, {}),
    'clop': ('hooves/238920', [(2.55, 2.75), (5.04, 5.26), (7.51, 7.72), (10.41, 10.62), (13.36, 13.57)], -29, {}),
    # two horses each: the third and fourth are the same ones, a little slower, like a bigger horse
    'snort': (['horse_breath/285', 'horse_breath/286'] * 2, [(.07, .60), (.19, .60), (.07, .60, .90), (.19, .60, .88)], -28, dict(low=120, start=.03)),
    'breath': (['horse_breath/287', 'horse_breath/1543'] * 2, [(.03, .50), (.03, .58), (.03, .50, .90), (.03, .58, .88)], -34, dict(low=120, start=.05)),
    'bite': ('eating/256311', [(1.38, 1.74), (2.20, 2.52), (3.72, 4.02)], -27, dict(low=120, start=.02)),
    'chew': ('eating/256311', [(4.42, 4.70), (5.16, 5.38), (5.76, 5.98), (6.50, 6.76), (7.10, 7.34)], -34, dict(low=140, high=6000, start=.02)),
    'clink': ('tea_spoon/665189', [(.235, .50), (1.16, 1.43), (3.335, 3.60), (5.445, 5.70), (6.365, 6.62)], -34, dict(low=300, start=.002)),
    'gate': ('wood_creak/397620', [(3.15, 4.70), (16.30, 17.95), (32.70, 34.40)], -27, dict(low=90, high=5000, start=.06)),
    'knock': ('knuckles_wood/443476', [(1.827, 2.033), (2.07, 2.276), (2.323, 2.529), (2.558, 2.764)], -25, dict(low=80, start=.004)),
    'snore': ('sleeping/180148', [(1.15, 2.75), (11.15, 12.75)], -36, dict(low=70, high=2500, start=.10)),
    'bird': ('forest_birds/723913', [(.36, 1.55), (2.82, 4.20), (5.75, 6.70), (6.75, 7.95), (14.5, 15.65), (15.70, 16.95), (19.35, 21.30), (24.25, 26.30)], -27, dict(low=1300, start=.05)),
    'raven': ('forest_birds/275466', [(.33, 1.95), (6.28, 7.20)], -30, dict(low=550, high=4500, start=.06)),
    'owl': ('forest_night/465697', [(.12, 4.38), (2.08, 4.38)], -32, dict(low=350, high=4000, start=.05)),
}
# name: (recording, length s, loudness, extra)                      goes round without a seam   from/to: use only what lies between, s
LOOPS = {
    'fire': ('fire_campfire/370938', 14.0, -27, {}),
    'wind': ('forest_wind/531016', 24.0, -36, dict(high=2500)),
    'boil_water': ('liquid_boil/456382', 7.0, -28, {}),
    'purr': ('cat/260881', 9.0, -30, dict(low=45, high=6000)),
    'birds': ('forest_birds/456766', 34.0, -40, dict(low=1300, high=6500, to=48.0)),
    'crickets': ('forest_night/522298', 26.0, -42, dict(low=1500)),
}
# finished cuts from Scrapshift's kitchen that fit
KIT = dict(boil='ur2c_boil', pour='ur2c_pour', splash='ur2c_splash', ladle_0='ur2c_ladle_0', ladle_1='ur2c_ladle_1',
           chop_0='ur2c_chop_0', chop_1='ur2c_chop_1', chop_2='ur2c_chop_2', cut_0='ur2b_cut_0', cut_1='ur2b_cut_1', cut_2='ur2b_cut_2',
           hiss_0='ur2d_hiss_0', hiss_1='ur2d_hiss_1', salt_0='ur2d_salt_0', salt_1='ur2d_salt_1', scrape='ur2d_scrape', splat='ur2d_splat')

# sounds that belong to one part of the game and live in its folder: the same tables again
PART = {
    'evening': dict(
        PLACES={
            'coin': ('pieces_roll/275218', [(3.793, 4.02), (6.233, 6.46), (1.435, 1.66)], -28, dict(low=300, start=.002)),
            'coins': ('pieces_roll/184372', [(.74, 1.38), (1.02, 1.62), (1.70, 2.36)], -27, dict(low=200, start=.03)),
            'lamp': ('lantern/516740', [(4.265, 4.58), (15.15, 15.55), (17.00, 17.75)], -29, dict(low=150, start=.004)),
            'thud': ('sack_drop/213912', [(.315, .62), (4.86, 5.14), (7.87, 8.20)], -23, dict(start=.004)),
            'rope': ('rope_leather/145786', [(2.42, 3.12), (5.82, 6.55), (7.50, 8.10)], -30, dict(low=120, start=.03)),
        }),
    'dough': dict(
        PIECES={
            'knead': ('dough_knead/612769', 5, .55, -29, dict(low=90, high=5000)),
            'roll': ('dough_knead/241813', 4, .50, -30, dict(low=150, high=5500)),
            'dough_mix': ('pot_stir-thick/485484', 5, .42, -31, dict(low=90, high=4000)),
            'dough_pull': ('pot_stir-thick/575332', 4, .30, -33, dict(low=120, high=3500)),
        },
        HITS={
            'fold': ('dough_knead/323769', 4, .40, -27, dict(gap=.04, long=True, low=90)),
            'flop': ('dough_knead/172489', 4, .30, -26, dict(high=4500)),
            'dough_tear': ('steps_earth/207142', 3, .28, -28, dict(gap=.04, high=4500, long=True)),
        }),
    'shawarma': dict(
        LOOPS={
            'sizzle': ('frying/197997', 11.0, -30, {'low': 220, 'from': 24.0}),          # lamb
        }),
    'oven': dict(
        PLACES={                                                 # clay slides over wood: the peel on the floor of the oven
            'peel_slide': ('clay_set-down/264757', [(24.95, 25.72), (26.02, 26.80), (28.78, 29.42), (35.50, 36.36)], -30, dict(low=190, start=.06, notch=[478, 1358])),
            # a loaf fresh out of the oven: its crust cracks as it cools
            'crust_tick': ('bread/347384', [(4.408, 4.469), (16.277, 16.338), (18.300, 18.361), (8.842, 8.903), (5.202, 5.263), (7.848, 7.909), (16.141, 16.202), (5.382, 5.443)], -34, dict(low=700, start=.002)),
            'door_thud': ('wood_set-down-knock/449955', [(.015, .47)], -21, dict(start=.004)),
        },
        LOOPS={
            'oven_fire': ('fire_embers/532191', 11.0, -31, {'low': 70, 'to': 22.0}),              # a fire in a stove
            'rake_clay': ('pot_scrape/341280', 2.6, -33, {'low': 220, 'high': 3800, 'from': 5.9, 'to': 9.6}),
        }),
    'cutting': dict(
        PLACES={
            'garlic': ('paper/164806', [(2.405, 2.74), (4.155, 4.42), (5.78, 6.08), (12.555, 12.88)], -25, dict(low=160, start=.002)),
            'seeds': ('trickle/556974', [(.55, .97), (2.62, 3.04), (3.62, 4.04), (5.12, 5.54)], -25, dict(low=250, start=.006)),      # grain, close
            'bone': ('antlers_sticks/277585', [(.040, .19), (.713, .86), (1.422, 1.57), (1.611, 1.75)], -26, dict(low=250, high=7000, start=.001)),
        }),
    'catdish': dict(
        HITS={                                                   # drops in a small bowl, cut short: a tongue in the soup
            'lap': ('splash_drip/536188', 4, .13, -34, dict(gap=.05, low=260, high=5200, long=True)),
        }),
    'burger': dict(
        HITS={
            'smash': ('food_squish/151184', 3, .45, -23, dict(gap=.04, long=True, low=80)),
        },
        PLACES={                                                 # meat pressed on hot iron: up at once, and slowly down again
            'sear': ('frying/197997', [(40.18, 42.10), (35.75, 37.70), (33.10, 35.00)], -22, dict(low=220, start=.05)),
        }),
}
if ONLY:
    HITS, PIECES, PLACES, LOOPS, KIT = (PART[ONLY].get(k, {}) for k in ('HITS', 'PIECES', 'PLACES', 'LOOPS', 'KIT'))


def find(key):
    d, i = key.split('/')
    return next(os.path.join(SRC, d, f) for f in sorted(os.listdir(os.path.join(SRC, d))) if f.startswith(i))


def load(path, to=None):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-ac', '1', '-ar', str(SR), '-f', 'f32le', '-'] if not to else ['ffmpeg', '-v', 'error', '-t', str(to), '-i', path, '-ac', '1', '-ar', str(SR), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(float)


def filt(x, e):
    x = sosfiltfilt(butter(2, e.get('low', 55), 'high', fs=SR, output='sos'), x)
    if 'high' in e:
        x = sosfiltfilt(butter(2, e['high'], 'low', fs=SR, output='sos'), x)
    for f in e.get('notch', []):                               # a jar that hums while it slides, without its hum
        x = sosfiltfilt(butter(2, [f / 1.12, f * 1.12], 'bandstop', fs=SR, output='sos'), x)
    return x


def loud(x):
    """Loudness as ears hear it (BS.1770 weighting), over the loudest 400 ms or all of it if shorter."""
    a = sosfilt([[1.53512485958697, -2.69169618940638, 1.19839281085285, 1.0, -1.69065929318241, .73248077421585]], x)
    a = sosfilt([[1.0, -2.0, 1.0, 1.0, -1.99004745483398, .99007225036621]], a)
    n = min(len(a), int(.4 * SR))
    p = np.convolve(a * a, np.ones(n) / n, 'valid').max()
    return -.691 + 10 * np.log10(p + 1e-12)


def level(x, want):
    x = x * 10 ** ((want - loud(x)) / 20)
    top = 10 ** (-1.5 / 20)
    return x * min(1.0, top / (np.abs(x).max() + 1e-9))


def fades(x, a, b):
    x = x.copy()
    a, b = (min(len(x) // 2, max(2, int(q * SR))) for q in (a, b))
    x[:a] *= np.sin(np.linspace(0, np.pi / 2, a)) ** 2
    x[-b:] *= np.cos(np.linspace(0, np.pi / 2, b)) ** 2
    return x


def env(x, w=.004):
    n = int(w * SR)
    k = len(x) // n
    return np.sqrt((x[:k * n].reshape(k, n) ** 2).mean(1) + 1e-12), n


def ring(x):
    """0..1: how much of what is left after the hit is one lasting note."""
    t = x[int(.09 * SR):]
    if len(t) < 1500 or len(x) == 0:
        return 0.0
    s = np.abs(np.fft.rfft(t * np.hanning(len(t)))) ** 2
    f = np.fft.rfftfreq(len(t), 1 / SR)
    i = np.argmax(s * (f > 180))
    near = np.abs(f - f[i]) < max(12, f[i] * .012)
    left = (t ** 2).sum() / (x ** 2).sum()                     # a note that is gone at once is no note
    return float(s[near].sum() / s[f > 100].sum() * min(1.0, left * 4))


def line(x):
    """How far a steady note stands out of the rest, in dB. Under about 8 nobody hears one."""
    fr = np.array([np.abs(np.fft.rfft(x[i:i + 4096] * np.hanning(4096))) for i in range(0, len(x) - 4096, 1024)])
    m = 20 * np.log10(np.median(fr, 0) + 1e-7)
    p = np.pad(m, 31, mode='edge')
    base = np.array([np.median(p[i:i + 63]) for i in range(len(m))])
    f = np.fft.rfftfreq(4096, 1 / SR)
    ok = (f > 250) & (f < 9000)
    return float(np.where(ok & (m > m[ok].max() - 22), m - base, 0).max())


def takes(x, long_s, e):
    v, n = env(x)
    db = 20 * np.log10(v)
    floor = np.percentile(db, 20)
    top = np.percentile(db, 99.7)
    gap = max(1, int(e.get('gap', .10) * SR / n))
    out, i = [], gap
    while i < len(db) - 4:
        before = db[i - gap:i].max()
        if db[i:i + 3].max() > max(before + 9, floor + 10, top - 26) and db[i] > before + 4:
            a = max(0, i * n - int(.004 * SR))
            m = i + 2 + int(np.argmax(db[i:i + 12]))
            peak = db[i:i + 12].max()
            end = i + int(long_s * SR / n)
            still = max(int(.05 * SR / n), 1)
            quiet = [j + still for j in range(m, min(end, len(db)) - still) if db[j:j + still].max() < max(peak - 36, floor + 4)]
            nxt = [j for j in range(m + 14, min(end, len(db) - 3)) if db[j:j + 3].max() > db[j - 6:j].max() + 9 and db[j:j + 3].max() > peak - 14]
            stop = min(quiet[:1] + ([] if e.get('long') else nxt[:1]) + [end])
            y = x[a:stop * n]
            if len(y) > .035 * SR:
                out.append(dict(at=a / SR, x=y, peak=peak, clean=peak - before, ring=ring(y), cut=bool(nxt) and not e.get('long')))
            i = max(stop, i + 1)
        i += 1
    return out


def middle(x):
    s = np.abs(np.fft.rfft(x)) ** 2
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return (s * f).sum() / s.sum()


def save(name, x):
    p = subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '1', '-i', '-', '-c:a', 'libvorbis', '-q:a', '5', '-map_metadata', '-1', '-fflags', '+bitexact', '-flags:a', '+bitexact', os.path.join(OUT, name + '.ogg')], input=x.astype(np.float32).tobytes(), capture_output=True)
    if p.returncode:
        sys.exit(p.stderr.decode())
    made[name] = x


made, used = {}, {}
os.makedirs(OUT, exist_ok=True)
for name, (key, count, long_s, want, e) in HITS.items():
    x = filt(load(find(key)), e)
    ts = [t for t in takes(x, long_s, e)]
    ok = [t for t in ts if t['ring'] < e.get('ring', .35)] or sorted(ts, key=lambda t: t['ring'])[:count]
    strong = [t for t in ok if loud(level(fades(t['x'], .012 if e.get('long') else .0015, .1), want)) > want - 2.5]      # a lone click is no sound
    ok = strong if len(strong) >= count else ok
    usual = np.median([t['peak'] for t in ok])                 # neither the wildest nor the faintest ones
    full = np.percentile([len(t['x']) for t in ok], 70)        # and not chopped short
    ok.sort(key=lambda t: -(min(t['clean'], 30) + (0 if t['cut'] else 6) - 12 * t['ring'] - abs(t['peak'] - usual) * .7 + 14 * min(1.0, len(t['x']) / full)))
    pick = []
    for t in ok:                                               # the cleanest ones that also differ from each other
        if all(abs(np.log(middle(t['x']) / middle(p['x']))) > .06 for p in pick):
            pick.append(t)
        if len(pick) == count:
            break
    pick += [t for t in ok if not any(t is p for p in pick)][:count - len(pick)]
    print('%-8s %3d takes, used' % (name, len(ts)), '  '.join('%.2f s (%.2f long, ring %.2f)' % (t['at'], len(t['x']) / SR, t['ring']) for t in pick), '' if len(pick) == count else '   ONLY %d' % len(pick))
    for i, t in enumerate(pick):
        n = '%s_%d' % (name, i)
        y = t['x']
        save(n, level(fades(y, .012 if e.get('long') else .0015, min(.16, len(y) / SR * .55)), want))
        used[n] = (key, 'from %.2f s, %.2f s long' % (t['at'], len(y) / SR))
for name, (key, count, length, want, e) in PIECES.items():
    x = filt(load(find(key)), e)
    v, n = env(x, .02)
    k = int(length / .02)
    db = 20 * np.log10(v)
    mid = np.percentile(db, 60)
    cost = np.array([db[i:i + k].std() + abs(db[i:i + k].mean() - mid) * .6 for i in range(len(db) - k)])
    near = np.argsort(cost)[:200]
    cost = np.full(len(cost), 1e9) + np.arange(len(cost))
    for i in near:
        cost[i] = max(0.0, line(x[i * n:i * n + int(length * SR)]) - 6) + np.abs(20 * np.log10(v[i:i + k])).std() * .5
    pick = []
    for i in np.argsort(cost):
        if all(abs(i - j) > k * 2 for j in pick):
            pick.append(int(i))
        if len(pick) == count:
            break
    for i, j in enumerate(pick):
        nme = '%s_%d' % (name, i)
        y = x[j * n:j * n + int(length * SR)]
        save(nme, level(fades(y, .07, .16), want))
        used[nme] = (key, 'from %.2f s, %.2f s long' % (j * .02, length))
    print('%-8s pieces at' % name, [round(j * .02, 1) for j in pick], 'lasting note', [round(line(made['%s_%d' % (name, i)]), 1) for i in range(len(pick))])
for name, (key, where, want, e) in PLACES.items():
    keys = key if isinstance(key, list) else [key] * len(where)      # one recording for all, or one for each
    xs = {k: filt(load(find(k)), e) for k in dict.fromkeys(keys)}
    for i, (a, b, *slow) in enumerate(where):
        nme = '%s_%d' % (name, i)
        y = xs[keys[i]][int(a * SR):int(b * SR)]
        if slow:
            y = resample_poly(y, 100, round(slow[0] * 100))
        save(nme, level(fades(y, e.get('start', .003), len(y) / SR * .4), want))
        used[nme] = (keys[i], 'from %.2f s, %.2f s long' % (a, b - a) + (', played at %.2f of its speed' % slow[0] if slow else ''))
    print('%-8s' % name, 'lasting note', [round(line(np.pad(made['%s_%d' % (name, i)], 4096)), 1) for i in range(len(where))])
for name, (key, length, want, e) in LOOPS.items():
    x = filt(load(find(key), e.get('to')), e)[int(e.get('from', 0) * SR):]
    over = min(1.5, length * .18)
    n, o = int(length * SR), int(over * SR)
    v, w = env(x, .05)
    db = 20 * np.log10(v)
    k = (n + o) // w
    if len(db) <= k:
        n = len(x) - o - w
        k = (n + o) // w
    j = int(np.argmin([np.abs(np.diff(db[i:i + k])).max() + abs(db[i:i + 20].mean() - db[i + k - 20:i + k].mean()) * 2 for i in range(max(1, len(db) - k))]))
    y = x[j * w:j * w + n + o]
    f = np.linspace(0, np.pi / 2, o)
    z = y[:n].copy()
    z[:o] = y[:o] * np.sin(f) + y[n:n + o] * np.cos(f)          # its end runs into its beginning
    z = z * 10 ** ((want - np.mean([loud(z[i:i + SR]) for i in range(0, len(z) - SR, SR)])) / 20)
    z *= min(1.0, 10 ** (-1.5 / 20) / np.abs(z).max())
    save(name, z)
    used[name] = (key, 'from %.1f s, %.1f s long, goes round' % (j * w / SR + e.get('from', 0), len(z) / SR))
    print('%-8s loop from %.1f s, %.1f s' % (name, j * w / SR, len(z) / SR))
for name, src in KIT.items():
    p = os.path.join(SRC, 'scrapshift-kit', src + '.ogg')
    open(os.path.join(OUT, name + '.ogg'), 'wb').write(open(p, 'rb').read())
    made[name] = load(p)

# ---- where it all comes from
rows = {}
for l in open(os.path.join(SRC, 'SOURCES.md')):
    c = [q.strip() for q in l.split('|')]
    if len(c) > 9 and re.match(r'\w[\w-]*/\d+', c[1]):
        rows['/'.join(re.match(r'([\w-]+)/(\d+)', c[1]).groups())] = c
kit = open(os.path.join(SRC, 'scrapshift-kit', 'SOURCES.md')).read()
kf, kr = {}, {}
for l in kit.split('\n'):
    c = [q.strip() for q in l.split('|')]
    if len(c) > 4 and 'ur2' in c[1]:
        for n in re.findall(r'ur2\w+', c[1]):
            kf[n] = c[3]
    elif len(c) > 5 and c[1].isdigit():
        kr[c[1]] = c
o = ['# Sounds: where every one comes from', '', 'Only real recordings, all CC0 1.0 on their own pages (Freesound, and BigSoundBank for the horse). They were cut, faded, freed of rumble and brought to one loudness by `tools/sound/cut.py`. No music, no made-up sounds, no voices.',
     '**Nobody has listened to them yet**: the takes were picked by measuring and by looking at pictures of the sound.', '', '| Sound | Cut | Recording | Title | Author | Link | Licence |', '|---|---|---|---|---|---|---|']
for n in sorted(used):
    c = rows[used[n][0]]
    o.append('| %s.ogg | %s | %s | %s | %s | %s | %s |' % (n, used[n][1], c[4], c[5], c[6], c[7], c[8]))
if KIT:
    o += ['', '## Finished cuts taken over from Scrapshift\'s kitchen', '', '| Sound | There | Made from |', '|---|---|---|']
ids = set()
for n, src in sorted(KIT.items()):
    o.append('| %s.ogg | %s | %s |' % (n, src, kf[src]))
    ids |= set(re.findall(r'\d+', kf[src]))
if KIT:
    o += ['', '| Recording | Title | Author | Link | Licence |', '|---|---|---|---|---|']
for i in sorted(ids, key=int):
    c = kr[i]
    o.append('| %s | %s | %s | %s | %s |' % (c[1], c[2], c[3], c[4], c[5]))
open(os.path.join(OUT, 'SOURCES.md'), 'w').write('\n'.join(o) + '\n')
size = sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT) if f.endswith('.ogg'))
print(len(made), 'sounds, %.0f KB' % (size / 1024))

if len(sys.argv) > 3:
    from PIL import Image, ImageDraw
    W, H = 230, 120
    names = sorted(made)
    im = Image.new('RGB', (W * 8, (H + 14) * ((len(names) + 7) // 8)), (20, 20, 24))
    d = ImageDraw.Draw(im)
    for i, n in enumerate(names):
        x = made[n][:int(SR * 1.0)]
        hop = max(1, len(x) // (W - 10))
        pad = np.pad(x, 512)
        fr = np.array([np.abs(np.fft.rfft(pad[k * hop:k * hop + 1024] * np.hanning(1024))) for k in range((len(pad) - 1024) // hop)]).T
        db = 20 * np.log10(fr + 1e-5)
        bands = np.geomspace(2, 511, H + 1).astype(int)
        g = np.array([db[a:max(a + 1, b)].max(0) for a, b in zip(bands[:-1], bands[1:])])[::-1]
        g = np.clip((g + 45) / 75, 0, 1)
        px = np.stack([g * 255, np.clip(g * 2 - .6, 0, 1) * 255, np.clip(g * 3 - 2, 0, 1) * 255], 2).astype(np.uint8)
        X, Y = (i % 8) * W, (i // 8) * (H + 14)
        im.paste(Image.fromarray(px[:, :W - 6]), (X, Y + 14))
        d.text((X + 2, Y + 1), '%s %.2fs %.0f' % (n, len(made[n]) / SR, loud(made[n])), fill=(255, 230, 160))
    im.save(sys.argv[3])
