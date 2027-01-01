"""Pictures of layers.   python3 look.py earth rain OUT.png [real|ours|both] [month 1-12 or year]     from a step: look.save(a, 'rain', 'x.png')"""
import sys
import numpy as np
from PIL import Image, ImageDraw
from world import *

def ramp(*c): return np.array([p for p, _ in c], 'f4'), np.array([[int(h[i:i + 2], 16) for i in (0, 2, 4)] for _, h in c], 'f4')
HEAT = ramp((-45, '2b1a4a'), (-25, '3b4fa0'), (-10, '5fa3d0'), (0, 'd5e6ea'), (8, 'b9d08a'), (16, 'e8d36a'), (24, 'e38b3a'), (32, 'b8322a'), (40, '5a0f1e'))
RAIN = ramp((0, 'd9b98a'), (15, 'ead9a8'), (40, 'cfdc9c'), (80, '7fb87a'), (150, '3c8f86'), (250, '2a5f9c'), (450, '2b2a6e'))
BLUE = ramp((0, '1b2230'), (1, 'd8ecff'))
LAND = ramp((-9000, '0a1430'), (-4000, '16305c'), (-200, '2f6a98'), (-1, '8cc3d6'), (0, '5f8f4e'), (300, '9aaa62'), (1000, 'c9b271'), (2200, 'a07a52'), (3800, '8a7468'), (5200, 'f2f2f2'))
RAMPS = {'temp': HEAT, 'air': HEAT, 'sst': HEAT, 'rain': RAIN, 'rain_rough': RAIN, 'evap': RAIN, 'runoff': RAIN, 'height': LAND, 'raw': LAND, 'base': LAND}
COLORS = {0: '16305c', 1: '1f6b3a', 2: 'b39b3c', 3: '7d8c3a', 4: '5fa044', 5: '3f7f6a', 6: '2f5a4a', 7: 'd8c25a', 8: 'bcc27a', 9: '5aa59a', 10: 'a79a86', 11: '9fb0b8', 12: 'c98d4b', 13: 'ecd3a0', 14: '2f7f78', 15: 'f4f8fa'}


def color(a, name):
    a = np.asarray(a)
    if name == 'biome': return np.array([[int(COLORS[i][j:j + 2], 16) for j in (0, 2, 4)] for i in range(16)], 'u1')[np.clip(a, 0, 15)]
    if a.dtype.kind in 'ub' and a.max() < 60 or LAYERS.get(name, (0, '', (), 'f4'))[3] == 'i2':
        p = np.random.default_rng(5).integers(60, 240, (997, 3)); p[0] = (22, 48, 92); return p[a.astype("i4") % 997].astype('u1')
    a = a.astype('f4')
    x, c = RAMPS.get(name) or (np.linspace(*np.percentile(a, (1, 99)), 5), ramp((0, '1b2a49'), (1, '3c7f94'), (2, 'd9dcae'), (3, 'e2903c'), (4, '8e2620'))[1])
    return np.stack([np.interp(a, x, c[:, i]) for i in range(3)], -1).astype('u1')


def save(a, name, path, month=None, wide=1400, text=''):
    a = np.asarray(a)
    while a.ndim > 2: a = (a[month - 1] if month and a.shape[0] == 12 else np.hypot(a[0], a[1]) if a.shape[0] == 2 else a.mean(0)); 
    im = Image.fromarray(color(a, name)).resize((wide, wide // 2), Image.NEAREST if name in ('biome',) else Image.BILINEAR); ImageDraw.Draw(im).text((8, wide // 2 - 16), text or name, fill=(255, 255, 255)); im.save(path); return im


if __name__ == '__main__':
    world, name, out = sys.argv[1:4]; which = (sys.argv[4:] or ['ours'])[0]; m = int(sys.argv[5]) if len(sys.argv) > 5 and sys.argv[5] != 'year' else None; w = World(world)
    pics = [save(x, name, out, m, text=f'{name} {t}') for t, x in (('ours', w.get(name) if which != 'real' else None), ('real', w.real(name) if which != 'ours' else None)) if x is not None]
    im = Image.new('RGB', (pics[0].width, sum(p.height for p in pics) + 6 * (len(pics) - 1))); y = 0
    for p in pics: im.paste(p, (0, y)); y += p.height + 6
    im.save(out)
