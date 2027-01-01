"""A painted world as a turning planet.   python3 globe.py MAP.png OUT.mp4 [seconds] [tilt]     or OUT.png for one picture ([longitude] [tilt])"""
import subprocess, sys
import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates

N, WIDE, TALL = 860, 1280, 960


def ready(path, tilt=18, n=N):
    m = np.asarray(Image.open(path).convert('RGB'), 'f4'); y, x = np.mgrid[0:TALL, 0:WIDE]; r = n / 2; X = (x - WIDE / 2 + .5) / r; Y = -(y - TALL / 2 + .5) / r; d = np.hypot(X, Y); on = d < 1
    Z = np.sqrt(np.maximum(1 - d * d, 0)); t = np.radians(tilt); Y2 = Y * np.cos(t) + Z * np.sin(t); Z2 = Z * np.cos(t) - Y * np.sin(t)
    lat = np.arcsin(np.clip(Y2, -1, 1)); lon = np.arctan2(X, Z2); L = np.array((-.52, .42, .74)); lit = np.clip((X * L[0] + Y * L[1] + Z * L[2]) * 1.05 + .30, .10, 1)
    edge = np.clip((1 - d) * r, 0, 1); rim = np.exp(-np.maximum(d - 1, 0) * 26) * (d >= 1 - 1.5 / r) * np.clip(.5 + .9 * (X * L[0] + Y * L[1]) / np.maximum(d, .01), .05, 1); air = (1 - Z) ** 3.2 * lit
    stars = np.zeros((TALL, WIDE)); q = np.random.default_rng(3); k = 420; stars[q.integers(0, TALL, k), q.integers(0, WIDE, k)] = q.random(k) ** 3 * 190
    return m, lat[on], lon[on], lit[on], air[on], on, edge[on], rim, stars


def frame(R, turn):
    m, lat, lon, lit, air, on, edge, rim, stars = R; h, w = m.shape[:2]; y = np.clip((90 - np.degrees(lat)) / 180 * h - .5, 0, h - 1); x = ((np.degrees(lon) + turn + 180) / 360 * w - .5) % w
    back = stars[..., None] * np.ones(3) + np.array((6, 9, 16)) + rim[..., None] * np.array((70, 120, 190)) * .8; p = np.stack([map_coordinates(m[..., i], [y, x], order=1, mode='grid-wrap') for i in range(3)], -1)
    p = p * lit[:, None] * 1.08 + air[:, None] * np.array((120, 165, 220)) * .75; back[on] = back[on] * (1 - edge[:, None]) + p * edge[:, None]; return np.clip(back, 0, 255).astype('u1')


if __name__ == '__main__':
    src, out = sys.argv[1:3]; a = [float(v) for v in sys.argv[3:]]
    if out.endswith('.png'): Image.fromarray(frame(ready(src, a[1] if len(a) > 1 else 18), a[0] if a else 0)).save(out); sys.exit()
    sec = a[0] if a else 14; R = ready(src, a[1] if len(a) > 1 else 18); n = int(sec * 30)
    from multiprocessing import get_context
    def one(i): return frame(R, i * 360 / n).tobytes()
    f = subprocess.Popen(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{WIDE}x{TALL}', '-r', '30', '-i', '-', '-c:v', 'libx264', '-crf', '19', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', out], stdin=subprocess.PIPE)
    with get_context('fork').Pool(4) as p:
        for b in p.imap(one, range(n), 4): f.stdin.write(b)
    f.stdin.close(); f.wait()
