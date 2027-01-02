"""A world as one sees it from above: bare ground, grass, woods, snow, sea, rivers.   python3 paint.py earth OUT.png [real|ours]     in a program: paint(w) -> picture 4096 x 2048
near(w, row, col, km) -> one corner of it from close, 37 m of the game in every point (needs the fine ground of step 6).
Only for looking. Colours come from warmth and water, not from the biome's number, so that lands fade into each other as they do in nature."""
import sys
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter as G0, map_coordinates, distance_transform_edt as D
from world import *

S = 2; N = H; M = W; BIG = 1                                            # points per cell; cells of what is painted; how much larger than the whole world's picture
MD = ('nearest', 'wrap')
def G(a, s): return G0(np.asarray(a, 'f4'), s, mode=MD)


def up(a, o=1):
    """2048 wide to 4096 wide"""
    a = np.asarray(a, 'f4'); y = np.clip((np.arange(N * S) + .5) / S - .5, 0, N - 1); x = (np.arange(M * S) + .5) / S - .5 + 4
    return map_coordinates(np.pad(a, ((0, 0), (4, 4)), mode='wrap' if MD[1] == 'wrap' else 'edge'), np.meshgrid(y, x, indexing='ij'), order=o).astype('f4')


def fb(seed, s, n=5, p=1.7):
    """Uneven ground: sum of noises from size s down, mean 0, spread 1"""
    r = np.random.default_rng(seed); a = 0; s = s * BIG
    for i in range(n): b = G(r.standard_normal((N * S, M * S)).astype('f4'), max(s / 2 ** i, .55)); a = a + b / b.std() / p ** i
    return a / a.std()


def ball(seed, km, n=5, p=1.7):
    """Uneven ground of the same grain all over the planet, also at the poles: read out of a block of noise along the surface of a ball. km: size of the biggest bumps; mean 0, spread 1"""
    la, lo = np.meshgrid(np.radians(90 - (np.arange(N * S) + .5) * 180 / (N * S)), np.radians((np.arange(M * S) + .5) * 360 / (M * S)), indexing='ij'); at = np.array([np.cos(la) * np.cos(lo), np.cos(la) * np.sin(lo), np.sin(la)], 'f4') * 6371; r = np.random.default_rng(seed); a = 0
    for i in range(n): a = a + map_coordinates(r.standard_normal((64, 64, 64)).astype('f4'), at / (km / 2 ** i) + 11.3 * i, order=1, mode='grid-wrap') / p ** i
    return a / a.std()


def soft(a):
    """Sea ice from the coarse grid: near the poles neighbours along a row are mixed over the same real width everywhere, so no bricks can be seen"""
    a = np.asarray(a, 'f4'); lat = np.abs(90 - (np.arange(CH) + .5) * 180 / CH); a = G(a, (1.3, 1.3)); f = np.fft.rfft(a, axis=1); k = np.arange(f.shape[1]); wide = 1.6 / np.maximum(np.cos(np.radians(lat)), .012)
    a = np.fft.irfft(f * np.exp(-.5 * (2 * np.pi * k / CW * wide[:, None]) ** 2), CW, axis=1).astype('f4'); return G(a, (1.2, 0))


def half(a, how='mean'):
    """The fine ground (8192 wide) at the size of the picture"""
    a = np.asarray(a)
    if S == 4: return a.astype('f4')
    a = a.reshape(a.shape[0] // 2, 2, a.shape[1] // 2, 2); return a.max((1, 3)) if how == 'max' else a.astype('f4').mean((1, 3))


def mix(a, c, t): return a + (np.array(c, 'f4') - a) * np.clip(t, 0, 1)[..., None]
def step(x, a, b): return np.clip((x - a) / (b - a), 0, 1)


def paint(w, month=6):
    fine = w._where('fine') and w._where('fine_more', '.npz')
    z = w.get('height').astype('f4'); land = w.get('land'); T = w.get('temp').astype('f4'); R = w.get('rain').astype('f4')
    # water against thirst, warmth of the growing time
    thirst = np.clip(T, 0, None) * 5.2 + 8 * (T > 0); year = R.sum(0); wet = year / np.maximum(thirst.sum(0), 90); cold = T.min(0); warm = T.max(0); mean = T.mean(0)
    low = np.minimum(R / np.maximum(thirst, 12), 1).mean(0)                                             # share of the year with water enough
    sea = land == 0; fill = D(sea, return_distances=False, return_indices=True)
    U = lambda a: up(np.asarray(a, 'f4')[fill[0], fill[1]])                                             # land's numbers run on a little way into the sea, so no dark rims
    n1, n2, n3 = fb(1, 60), fb(2, 14), fb(3, 3, 3); wet, low, cold, warm, mean = U(wet) * np.exp(.10 * n2 + .05 * n3), U(low), U(cold), U(warm), U(mean)
    more = np.load(w._where('fine_more', '.npz')) if fine else None; more = {k: w.cut4(more[k]) for k in ('q', 'lake', 'sea', 'ice') if k in more} | {'down': more['down']} if isinstance(w, Part) else more; Zs = half(w.fine()) if fine else up(z); rough = np.sqrt(np.maximum(G((Zs - G(Zs, 3)) ** 2, 4), 0)); Z = Zs + np.clip(rough, 0, 500) * .55 * fb(4, 3.5, 4) * (Zs > 0); L = G(1 - half(more['sea']), .55) + .05 * n3 > .47 if fine else up(G(~sea, .75)) + .05 * n3 > .47
    # ground
    sand = step(fb(5, 70), -.2, .9); im = np.ones(Z.shape + (3,), 'f4') * np.array((196, 168, 124), 'f4'); im = mix(im, (214, 184, 132), sand); im = mix(im, (150, 112, 84), step(rough, 60, 260) * .75); im = mix(im, (176, 118, 78), step(fb(6, 90), .5, 1.4) * .6)
    im = mix(im, (150, 142, 126), step(-mean, -9, -1) * .8)                                              # cold deserts are grey
    grass = step(wet, .10, .48); g = mix(mix(np.ones(im.shape, 'f4') * np.array((158, 146, 92), 'f4'), (118, 126, 68), step(wet, .35, .75)), (142, 132, 76), step(mean, 17, 24) * (1 - step(wet, .8, 1.2))); im = mix(im * (1 - 0), (0, 0, 0), 0) * (1 - grass[..., None]) + g * grass[..., None]
    # woods: warm wet ones deep green, northern ones dark and bluish, leafy ones lighter
    wood = step(wet + .10 * n2, .50, 1.05) * step(warm, 9.5, 12.5) * step(low, .35, .62); leaf = np.array((70, 92, 48), 'f4'); t = mix(np.ones(im.shape, 'f4') * leaf, (40, 74, 36), step(mean, 17, 23)); t = mix(t, (54, 70, 52), step(-mean, -6.5, -1.5)); im = mix(im, (128, 124, 72), 0 * wood); im = im * (1 - .93 * wood[..., None]) + t * .93 * wood[..., None]
    tundra = step(-warm, -11.5, -8.5); im = mix(im, (128, 122, 98), tundra * .8); im *= 1 + (.035 * n1 + .05 * n2 + (.03 + .07 * wood) * n3)[..., None]
    rock = step(rough, 190, 420) * step(Zs, 900, 2200); im = mix(im, (122, 113, 103), rock * .7)
    # snow that stays in the warmest month, ice
    peak = warm - np.clip(Z - Zs, -900, 1500) * .0062; snow = step(-peak, -3.6, -.4)
    if fine and 'ice' in more: thick = G(half(more['ice']), .7 * BIG); snow = np.maximum(snow, step(thick * (1 + .25 * n3), 15, 90))
    elif w.has('glacier'): snow = np.maximum(snow, step(U(w.get('glacier')), 30, 150))
    im = mix(im, (236, 240, 244), snow)
    # light from the north-west
    gy, gx = np.gradient(Z); a = (gx + gy) / 260.; gy2, gx2 = np.gradient(G(Zs, 5)); b = (gx2 + gy2) / 120.; im *= np.clip(1 + .42 * np.tanh(a) + .30 * np.tanh(b), .42, 1.5)[..., None]
    # sea by depth
    d = np.clip(-Zs, 0, 7000); s = np.ones(im.shape, 'f4') * np.array((14, 36, 62), 'f4'); s = mix(s, (24, 58, 88), np.exp(-d / 2500)); s = mix(s, (52, 112, 128), np.exp(-d / 90) * .8); s *= (1 + .02 * n1 + np.clip(.10 * np.tanh((gx2 + gy2) / 300.), -.1, .1))[..., None]
    i2, i3 = (n2, n3) if isinstance(w, Part) else (ball(2, 320), ball(3, 70, 3))                       # noise of the flat map would be drawn out like hair round the poles
    if w.has('ice'): s = mix(s, (226, 234, 240), step(up(w.ice8() if isinstance(w, Part) else to_f(soft(w.get('ice')[8]))) + .04 * i2 + .02 * i3, .15, .42) * (.95 + .02 * i2))
    im = np.where(L[..., None], im, s); lk = more['lake'] if fine else None; lake = (G(half((lk == 1) | (lk == 2)), .6) > .42) & L if fine else up(G(land == 2, .6)) > .46; im[lake] = (30, 62, 84)
    if w.has('lake'): im = mix(im, (222, 214, 198), step(G(half(lk == 3), 1.1) + .05 * n3 if fine else up(G(w.get('lake') == 3, .9)), .25, .5))
    if fine: return Image.fromarray(np.clip(streams(im, w, more, lake | ~L), 0, 255).astype('u1'))
    im = Image.fromarray(np.clip(im, 0, 255).astype('u1')); rivers(im, w); return im


class Part:
    """A piece of a world, for near()"""
    def __init__(self, w, r, c, n): self.w, self.n = w, n; self.rows = np.clip(np.arange(r - n // 2, r + n // 2), 0, H - 1); self.cols = np.arange(c - n // 2, c + n // 2) % W
    def cut(self, a): return np.asarray(a)[..., self.rows[:, None], self.cols[None]]
    def cut4(self, a): r = (self.rows[:, None] * 4 + np.arange(4)).ravel(); c = (self.cols[:, None] * 4 + np.arange(4)).ravel(); return np.asarray(a)[r[:, None], c[None]]
    def has(self, name): return self.w.has(name)
    def get(self, name): return self.cut(self.w.get(name))
    def ice8(self): return self.cut(to_f(soft(self.w.get('ice')[8])))
    def fine(self): return self.cut4(self.w.fine())
    def _where(self, *a): return self.w._where(*a)


def near(w, r, c, km=40):
    """A square of so many km (of the game) around a cell, as from a high mountain of clouds"""
    global S, N, M, BIG, MD
    n = int(round(km / 300 * W / 2)) * 2; keep = S, N, M, BIG, MD; S, N, M, BIG, MD = 4, n, n, 2, ('nearest', 'nearest')
    try: return paint(Part(w, r, c, n))
    finally: S, N, M, BIG, MD = keep


def streams(im, w, more, water, least=90):
    """The fine ground's own rivers, drawn twice as large and then halved, so they are soft and wind as they really do"""
    if isinstance(w, Part): return brooks(im, w, more, water)
    q, down = more['q'].ravel(), more['down']; n = 2 * W * S; i = np.flatnonzero((q > least) & (down >= 0))          # also through arms of the sea one square wide, which would else be painted as dry land; open sea is left out below
    if 'ice' in more: i = i[more['ice'].ravel()[i] == 0]
    elif w.has('glacier'): g = w.get('glacier'); i = i[g[i // n // 4, i % n // 4] < 60]
    j = down[i]; y, x = np.divmod(i, n); y2, x2 = np.divmod(j, n); ok = abs(x - x2) < 3; r = np.random.default_rng(8); jit = (r.random((2, 1 << 16)) - .5) * .8; dr = ImageDraw.Draw(m := Image.new('L', (n, n // 2)))
    o = np.argsort(q[i]); o = o[ok[o]]; k, l = i % 65521, j % 65521
    for a in o: f = q[i[a]]; dr.line([x[a] + jit[0, k[a]], y[a] + jit[1, k[a]], x2[a] + jit[0, l[a]], y2[a] + jit[1, l[a]]], fill=int(70 + 185 * min(1, np.log(f / least) / 4.5)), width=1 if f < 3000 else 2 if f < 20000 else 3 if f < 80000 else 5)
    t = half(np.asarray(m)) / 255; return mix(im, (40, 80, 102), np.where(water, 0, np.minimum(t * 1.5, .92)))



def brooks(im, w, more, water, least=12):
    """The same from close"""
    n = 4 * M; full = 4 * W; down = more['down']; rr = (w.rows[:, None] * 4 + np.arange(4)).ravel(); cc = (w.cols[:, None] * 4 + np.arange(4)).ravel(); q = more['q']; y, x = np.nonzero((q > least) & (more['ice'] == 0 if 'ice' in more else True)); i = rr[y] * full + cc[x]; j = down[i]; ok = j >= 0
    y, x, i, j = y[ok], x[ok], i[ok], j[ok]; dy = j // full - i // full; dx = (j % full - i % full + full // 2) % full - full // 2; f = q[y, x]; jit = (np.random.default_rng(8).random((2, 65521)) - .5) * .8; k, l = i % 65521, j % 65521; z = 4; dr = ImageDraw.Draw(m := Image.new('L', (n * z, n * z)))
    P = lambda a, t, e: (a + .5 + jit[t, e]) * z
    for a in np.argsort(f): r = max(1, .55 * np.log2(f[a] / least + 1)) * z / 4; A = P(x[a], 0, k[a]), P(y[a], 1, k[a]); B = P(x[a] + dx[a], 0, l[a]), P(y[a] + dy[a], 1, l[a]); dr.line([*A, *B], fill=int(90 + 165 * min(1, np.log(f[a] / least) / 5)), width=max(1, int(round(2 * r)))); dr.ellipse([B[0] - r, B[1] - r, B[0] + r, B[1] + r], fill=int(90 + 165 * min(1, np.log(f[a] / least) / 5)))
    t = np.asarray(m.resize((n, n), Image.LANCZOS), 'f4') / 255; return mix(im, (40, 80, 102), np.where(water, 0, np.minimum(t * 1.3, .95)))


def rivers(im, w, least=250):
    """Rivers as soft lines, wider with more water"""
    if not (w.has('down') and w.has('flow')): return
    q, down = w.get('flow'), w.get('down').ravel(); i = np.flatnonzero((q.ravel() > least) & (down >= 0) & (w.get('land').ravel() == 1) & ((w.get('glacier').ravel() < 60) if w.has('glacier') else True)); j = down[i]; r = np.random.default_rng(8); jy, jx = (r.random((2, H * W)) - .5) * .7
    y, x = np.divmod(i, W); y2, x2 = np.divmod(j, W); ok = abs(x - x2) < 3; dr = ImageDraw.Draw(im)
    for a, b, c, e, f, g, h in zip(y[ok], x[ok], y2[ok], x2[ok], q.ravel()[i][ok], i[ok], j[ok]):
        dr.line([(b + .5 + jx[g]) * S, (a + .5 + jy[g]) * S, (e + .5 + jx[h]) * S, (c + .5 + jy[h]) * S], fill=(44, 84, 104), width=1 if f < 6000 else 2 if f < 40000 else 3)


if __name__ == '__main__':
    w = World(sys.argv[1], (sys.argv[3:] or ['ours'])[0]); paint(w).save(sys.argv[2])
