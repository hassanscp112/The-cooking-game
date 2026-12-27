"""Gets the travelers' surfaces ready from the shared CC0 photo scans.
    python3 tools/travelers/scans.py /mnt/project-files/cc0/scans/
Every photo becomes one small tile: big uneven patches of light taken out, colour taken out where the photo is only used for its
structure, the relief of its normal map laid in as soft shade. Also writes scans/SOURCES.md with the makers and links."""
import sys, os, re
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'scans')
# our name: (folder, size, colour kept 0..1, evened out 0..1, relief, contrast, turned light to dark)
USE = dict(
    skin=('leather_cracked', 512, .0, .8, .5, .85, True),
    blotch=('bark_pale-peeling', 256, .3, .5, .2, 1., False),
    linen=('cloth_burlap-open', 256, .2, .8, .5, 1., False),
    wool=('cloth_felt-dirty', 256, .5, .8, .8, 1.2, False),
    herringbone=('cloth_wool-herringbone', 256, .0, .8, .8, 1.4, False),
    felt=('cloth_felt-dirty', 256, .2, .8, 1., 1.1, False),
    burlap=('cloth_burlap-dense', 256, .4, .7, 1., 1.4, False),
    horn=('wood_grey-raw', 256, .3, .6, .8, 1.3, False),
    hair=('reed_thatch', 512, .3, .8, .6, 1., False),
    curl=('fur_curly', 256, .3, .8, .8, 1., False),
    bark=('bark_dead-trunk', 256, .4, .7, .8, 1.1, False),
    leather=('leather_cracked', 256, .5, .7, .6, 1., False),
    leather_old=('leather_worn-dark', 256, .4, .7, .8, 1.3, False),
    barrel=('wood_barrel', 512, .5, .4, .8, 1.1, False),
    planks=('wood_beam-rough', 256, .4, .6, .8, 1.1, False),
    rust=('iron_rust-smooth', 256, .5, .5, .8, 1., False),
    moss=('moss_ground', 256, .6, .7, .8, 1.1, False),
    thatch=('reed_thatch', 512, .45, .7, 1., 1.35, False),
    peel=('wood_paint-peeling-mixed', 256, .0, .5, .7, 1.5, False),
    wicker=('wicker_basket', 256, .3, .7, .8, 1.2, False),
    flour=('food_flour-close', 256, .4, .8, 1., 1.4, False),
    autumn=('leaves_maple-autumn', 256, .7, .6, .7, 1.1, False),
)


# one thing cut out of a sheet: our name: (folder, size, left, top, side) in parts of the sheet
CUT = dict(carrot=('food_carrot-cut', 128, .012, .016, .30))


def tile(folder, size, colour, even, relief, contrast, turned):
    im = Image.open(os.path.join(folder, 'colour.jpg')).convert('RGB').resize((size, size), Image.LANCZOS)
    a = np.asarray(im, float) / 255.
    low = np.stack([gaussian_filter(a[..., i], size / 7, mode='wrap') for i in range(3)], -1)
    a = a * (1 - even) + even * np.clip(a / np.maximum(low, .02), 0, 3) * a.mean((0, 1))
    g = (a @ [.3, .59, .11])[..., None]
    m = g.mean()
    a = g + (a - g) * colour
    if turned:
        a = 2 * m - a
    f = os.path.join(folder, 'normal_gl.jpg')
    if relief and os.path.exists(f):
        n = np.asarray(Image.open(f).convert('RGB').resize((size, size), Image.LANCZOS), float) / 127.5 - 1
        shade = n[..., 1] * .8 - n[..., 0] * .4
        a = a * (1 + relief * (shade - shade.mean()))[..., None]
    a = a / a.mean() * .5
    a = .5 + (a - .5) * contrast
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype('uint8'))


if __name__ == '__main__':
    src = sys.argv[1]
    os.makedirs(OUT, exist_ok=True)
    rows = {}
    for l in open(os.path.join(src, 'SOURCES.md')):
        if l.startswith('| ') and ' | ' in l:
            rows[l.split('|')[1].strip()] = l.strip()
    out = ['# Where the travelers\' surfaces come from', '', 'Real CC0 photo scans, made small and graded by `scans.py`.', '',
           '| Tile | Folder | What it is | Id | Title | Author | How | Link | Licence |', '|---|---|---|---|---|---|---|---|---|']
    for k, v in USE.items():
        tile(os.path.join(src, v[0]), *v[1:]).save(os.path.join(OUT, k + '.png'))
        out.append(f'| {k} ' + rows[v[0]])
    for k, (folder, size, x, y, w) in CUT.items():
        im = Image.open(os.path.join(src, folder, 'colour.jpg')).convert('RGB')
        W = im.size[0]
        im.crop((int(x * W), int(y * W), int((x + w) * W), int((y + w) * W))).resize((size, size), Image.LANCZOS).save(os.path.join(OUT, k + '.png'))
        out.append(f'| {k} ' + rows[folder])
    open(os.path.join(OUT, 'SOURCES.md'), 'w').write('\n'.join(out) + '\n')
    print(len(USE), 'tiles')
