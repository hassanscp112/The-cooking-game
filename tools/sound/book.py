"""Cuts the sounds of the notebook out of a CC0 recording (listed in game/assets/sound/SOURCES.md): turning pages, opening, closing.
   Only cutting, loudness, a low and a high cut; nothing is made or mixed in.   python3 tools/sound/book.py RECORDINGS_DIR"""
import subprocess, sys, numpy as np
R, OUT, SR = sys.argv[1] + "/", "game/assets/sound/", 32000
BOOK, PENCIL = "paper/164806_page-turns-book-open-close.mp3", "paper/530190_pencil-on-paper.mp3"

# name, recording, from s, length s, loudness dB, low cut Hz
CUTS = [("page_0", BOOK, 2.25, .60, -27, 160), ("page_1", BOOK, 3.90, .68, -27, 160), ("page_2", BOOK, 5.55, .64, -27, 160), ("page_3", BOOK, 9.10, .64, -27, 160), ("page_4", BOOK, 12.40, .55, -27, 160),
        ("book_shut", BOOK, 21.38, .55, -24, 110), ("book_open", BOOK, 25.35, .60, -26, 130),
        ("nib_0", PENCIL, 19.94, .13, -31, 300), ("nib_1", PENCIL, 27.62, .22, -31, 300), ("nib_2", PENCIL, 79.61, .13, -31, 300)]

for name, p, at, long, rms, low in CUTS:
    b = subprocess.run(["ffmpeg", "-v", "error", "-ss", str(at), "-t", str(long), "-i", R + p, "-ac", "1", "-ar", str(SR), "-af", "highpass=f=%d,highpass=f=%d,lowpass=f=9000" % (low, low), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    a = np.frombuffer(b, "f4").astype(float).copy()
    n = int(.012 * SR); a[:n] *= np.linspace(0, 1, n)
    m = int(len(a) * .4); a[-m:] *= np.linspace(1, 0, m) ** 1.5
    a = a * 10 ** (rms / 20) / np.sqrt((a ** 2).mean())
    a = a * min(1.0, .9 / np.abs(a).max())
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", "-map_metadata", "-1", OUT + name + ".ogg"], input=a.astype("f4").tobytes(), check=True)
    f = np.abs(np.fft.rfft(a * np.hanning(len(a)))) ** 2; q = np.fft.rfftfreq(len(a), 1 / SR); i = f.argmax()
    print("%s %.2f s, peak %.2f, middle %d Hz, strongest %d Hz, one note %.0f %%" % (name, len(a) / SR, np.abs(a).max(), (f * q).sum() / f.sum(), q[i], 100 * f[np.abs(q - q[i]) < 12].sum() / f.sum()))
