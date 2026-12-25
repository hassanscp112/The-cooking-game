"""Cuts the sounds of the forest work (axe, saws, wheelbarrow, firewood, gathering) out of CC0 recordings, listed in game/wood/sound/SOURCES.md
   and game/gather/sound/SOURCES.md. Only cutting, loudness, a low and a high cut; nothing is made or mixed in. A loop is laid over its own end.   python3 tools/sound/wood.py RECORDINGS_DIR [NAMES]"""
import subprocess, sys, os, numpy as np
R, WOOD, GATHER, SR = sys.argv[1] + "/", "game/wood/sound/", "game/gather/sound/", 32000
for d in (WOOD, GATHER):
    os.makedirs(d, exist_ok=True)
AXE, SMALL, STICKS, KNOCK, CRACK, FALL = ("axe_saw/445782_wood-chopping.ogg", "axe_saw/521449_small-wooden-piece-chop.ogg", "antlers_sticks/213066_wood-jostling.ogg",
    "wood_set-down-knock/463651_wood-board-hit.ogg", "forest_branch/538455_wood-cracking.ogg", "antlers_sticks/389679_falling-sticks.ogg")

# name, recording, from s, length s, loudest dB, high cut Hz
CUTS = [("axe_hit_%d" % i, AXE, t - .012, .62, -4, 9000) for i, t in enumerate((.925, 3.49, 6.745, 9.8, 11.89, 15.075))]
CUTS += [("axe_crack_0", SMALL, .185, .60, -6, 9000), ("axe_crack_1", CRACK, 4.385, .34, -6, 9000), ("axe_crack_2", CRACK, 7.14, .42, -6, 9000)]
CUTS += [("wood_knock_%d" % i, STICKS, t - .008, .17, -9, 7000) for i, t in enumerate((2.685, 4.035, 5.89, 8.665, 11.335, 19.675))]
CUTS += [("wood_fall_0", FALL, 1.20, 1.00, -7, 8000), ("wood_fall_1", FALL, 2.76, .95, -7, 8000), ("wood_fall_2", FALL, 4.25, 1.05, -7, 8000)]
SAW, WHEELS, TURNING = "axe_saw/383725_hand-saw-sawing-wood.ogg", "cart_wheel/389687_squeaky-wheels.ogg", "cart_wheel/715478_mechrolr-turning-a-wooden-wheel.ogg"
CUTS += [("saw_pull_%d" % i, SAW, t, .25, -8, 8000, .3) for i, t in enumerate((12.10, 13.00, 13.43, 13.88))]
CUTS += [("saw_push_%d" % i, SAW, t, .21, -11, 8000, .3) for i, t in enumerate((12.34, 12.80, 13.23, 13.67))]
CUTS += [("barrow_squeak_%d" % i, WHEELS, t, l, -12, 6000, .4) for i, (t, l) in enumerate(((.55, .22), (1.47, .20), (2.03, .24), (3.20, .25)))]
CUTS += [("barrow_roll", TURNING, 49.75, 4.0, -8, 2600, 0)]                       # goes round and round
CUTS += [("whoosh_%d" % i, "cloth/435293_cloth-rustle-6.ogg", t, .36, -14, 7000, .5) for i, t in enumerate((.72, 2.14, 3.52))]        # your sleeves as the axe comes down
CELERY, LEAVES, BAG, APPLE, TRAY, SAND, DOOR = ("vegetable_snap/574752_bone-breaks-celery-snaps.ogg", "leaves_rustle/437356_rustling-leaves.ogg", "sack_drop/382642_bag-of-flour-dropped-on-counter.ogg",
    "vegetables_drop/209012_fruit-impact-1.ogg", "vegetables_drop/389429_wooden-tray-misc-objects-falling.ogg", "trickle/627070_sand-pour.ogg", "knuckles_wood/114254_knocking.ogg")
G = [("pluck_%d" % i, CELERY, t, .13, -10, 5000) for i, t in enumerate((.325, .580, 2.485, 7.025, 7.705))]
G += [("pluck_leaf_%d" % i, LEAVES, t, l, -12, 9000) for i, (t, l) in enumerate(((5.34, .36), (2.48, .30), (3.60, .30)))]
G += [("leaves_shake_0", LEAVES, 5.28, 1.90, -9, 9000), ("leaves_shake_1", LEAVES, 2.42, 1.80, -9, 9000)]
G += [("into_trug_0", APPLE, .078, .26, -9, 3000)] + [("into_trug_%d" % (i + 1), BAG, t, .34, -9, 3000) for i, t in enumerate((.225, 1.750, 3.460))]
G += [("tumble_%d" % i, TRAY, t, l, -10, 4000) for i, (t, l) in enumerate(((1.53, .60), (3.36, .32), (.62, .22)))]
G += [("dig_%d" % i, SAND, t, .42, -9, 6000) for i, t in enumerate((11.95, 13.05, 24.00, 28.00))]
G += [("tree_thud_%d" % i, DOOR, t, .24, -6, 1400) for i, t in enumerate((.180, .415, .700))]

only = sys.argv[2:]                                                               # and names of the ones to cut again, or nothing: all
for name, p, at, long, loud, high, *tail in CUTS + G:
    if only and not name.rstrip("_0123456789") in only:
        continue
    OUT = GATHER if (name, p, at) in [g[:3] for g in G] else WOOD
    loop = .4 if tail == [0] else 0
    b = subprocess.run(["ffmpeg", "-v", "error", "-ss", str(at), "-t", str(long + loop), "-i", R + p, "-ac", "1", "-ar", str(SR), "-af", "highpass=f=%d,lowpass=f=%d" % (220 if p == SAW else 70, high), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    a = np.frombuffer(b, "f4").astype(float).copy()
    if loop:
        n = int(loop * SR); w = np.linspace(0, 1, n)
        a[:n] = a[:n] * np.sqrt(w) + a[-n:] * np.sqrt(1 - w); a = a[:-n]
    else:
        n = int((.02 if tail else .003) * SR); a[:n] *= np.linspace(0, 1, n)
        m = int(len(a) * (tail or [.5])[0]); a[-m:] *= np.linspace(1, 0, m) ** (1 if tail else 1.6)
    a *= 10 ** (loud / 20) / np.abs(a).max()
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", "-map_metadata", "-1", OUT + name + ".ogg"], input=a.astype("f4").tobytes(), check=True)
    f = np.abs(np.fft.rfft(a * np.hanning(len(a)))) ** 2; q = np.fft.rfftfreq(len(a), 1 / SR); i = f.argmax()
    e = np.array([np.abs(a[k:k + 320]).max() for k in range(0, len(a) - 320, 320)])
    print("%-13s %.2f s, loudest at %.3f s, average %.0f dB, middle %d Hz, one note %.0f %%" % (name, len(a) / SR, np.abs(a).argmax() / SR, 20 * np.log10(np.sqrt((a ** 2).mean())), (f * q).sum() / f.sum(), 100 * f[np.abs(q - q[i]) < 12].sum() / f.sum()))
