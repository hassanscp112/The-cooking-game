"""One sheet that shows a world to whoever has to choose: the whole map with the green forest's place ringed, that place from close with the lands around it, and the planet from space.
    python3 card.py NAME OUT.jpg [row column]       (needs a world that went through all steps)"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from scipy.ndimage import distance_transform_edt as D, label
from world import *
import first, globe, paint
from steps.s8_kinds import KINDS

ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../archive/first-menu/'); KM = 300 / W
font = lambda size, name='text.ttf': ImageFont.truetype(ART + name, size)


def write(im, at, text, size, fill=(255, 250, 238), anchor='mm', name='text.ttf'):
    """Light letters on a soft dark breath, to be read on snow and on sea"""
    f = font(size, name); m = Image.new('L', im.size, 0); ImageDraw.Draw(m).text(at, text, font=f, fill=255, anchor=anchor, align='center', stroke_width=max(2, size // 9)); b = m.getbbox()
    if not b: return
    b = (max(0, b[0] - 20), max(0, b[1] - 20), min(im.width, b[2] + 20), min(im.height, b[3] + 20)); m = m.crop(b).filter(ImageFilter.GaussianBlur(size / 9)).point(lambda v: min(215, int(v * 1.15))); im.paste(Image.new('RGB', m.size, (12, 18, 24)), b[:2], m)
    ImageDraw.Draw(im).text(at, text, font=f, fill=fill, anchor=anchor, align='center')


def ring(im, x, y, r, wide=3):
    """A round thin ring, smooth"""
    k = 4; n = int(r + 12) * 2; m = Image.new('L', (n * k, n * k)); d = ImageDraw.Draw(m); c = n * k / 2
    for a, w, col in ((110, wide + 5, (10, 16, 22)), (255, wide, (255, 244, 214))):
        m.paste(0, (0, 0, n * k, n * k)); d.ellipse([c - r * k, c - r * k, c + r * k, c + r * k], outline=a, width=w * k); s = m.resize((n, n), Image.LANCZOS); im.paste(Image.new('RGB', s.size, col), (int(x - n / 2), int(y - n / 2)), s)


def names(im, w, r, c, km, least=1.3, most=13):
    """Every wide land around with its name, where it has the most room"""
    n = int(round(km / 300 * W / 2)) * 2; p = paint.Part(w, r, c, n); k = np.where(p.get('land') == 1, p.get('kind'), 0).astype(int); z = im.width / n; put = []
    for v in np.unique(k[k > 0]):
        on = np.pad(k == v, 1); d = D(on)[1:-1, 1:-1]; lab, many = label(k == v)
        for _ in range(2):
            i = int(d.argmax()); y, x = divmod(i, n); deep = d[y, x] * KM
            if deep < least * (1 if _ == 0 else 2.4): break
            put.append((deep, y, x, KINDS[int(v)][0] if int(v) in KINDS else '?')); yy, xx = np.ogrid[:n, :n]; d = np.where(np.hypot(yy - y, xx - x) * KM < 14, 0, d)
    size = im.width // 44; h = im.width / 2; done = [(h - size * 3.4, h - size * .8, h + size * 3.4, h + size * .8)]; write(im, (h, h), 'green forest', int(size * 1.15), (255, 236, 190)); put = [q for q in put if q[3] != 'green forest']
    for deep, y, x, t in sorted(put, reverse=True):
        words = t.split(','); t = words[0]; q = t.split(' ')
        if len(t) > 16 and len(q) > 2: h = len(q) // 2 + (len(q) % 2); t = ' '.join(q[:h]) + '\n' + ' '.join(q[h:])
        X, Y = (x + .5) * z, (y + .5) * z; wide = max(len(a) for a in t.split('\n')) * size * .27; tall = size * .62 * (t.count('\n') + 1); X = min(max(X, wide + 14), im.width - wide - 14); Y = min(max(Y, tall + 14), im.height - tall - 14); box = (X - wide, Y - tall, X + wide, Y + tall)
        if any(box[0] < b[2] and b[0] < box[2] and box[1] < b[3] and b[1] < box[3] for b in done) or len(done) >= most: continue
        done.append(box); write(im, (X, Y), t, size)


def card(w, out, at=None, km=40, big=None):
    s = [(*at, 1)] if at else first.spots(w, 1); r, c, g = s[0]; full = big or paint.paint(w); Z = 2400; gap = 24; half = (Z - gap) // 2
    top = full.resize((Z, Z // 2), Image.LANCZOS); ring(top, (c + .5) / W * Z, (r + .5) / H * Z / 2, km / 300 * Z / 2)
    near = paint.near(w, r, c, km).resize((half, half), Image.LANCZOS); ride = first.TROT / km * half; ring(near, half / 2, half / 2, ride, 2); ring(near, half / 2, half / 2, first.MUST / km * half, 4); names(near, w, r, c, km); write(near, (half / 2, half / 2 - ride - half // 44), 'one hour of riding', half // 52, (255, 236, 190))
    R = ready(full, max(-35, min(35, lats(H)[r] * .55))); ball = Image.fromarray(globe.frame(R, lons(W)[c])); ball = ball.crop(((ball.width - ball.height) // 2, 0, (ball.width + ball.height) // 2, ball.height)).resize((half, half), Image.LANCZOS)
    im = Image.new('RGB', (Z, Z // 2 + gap + half), (10, 13, 18)); im.paste(top, (0, 0)); im.paste(near, (0, Z // 2 + gap)); im.paste(ball, (half + gap, Z // 2 + gap)); im.save(out, quality=90); return r, c, g


def ready(full, tilt):
    import tempfile
    with tempfile.NamedTemporaryFile(suffix='.png') as f: full.save(f.name, compress_level=1); return globe.ready(f.name, tilt)


if __name__ == '__main__':
    w = World(sys.argv[1]); at = tuple(int(v) for v in sys.argv[3:5]) or None; big = os.environ.get('PAINTED'); print(card(w, sys.argv[2], at, big=Image.open(big).convert('RGB') if big else None))
