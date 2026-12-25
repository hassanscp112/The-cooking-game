"""Lamb and the white fat of a fat-tailed sheep, for the knife.   python tools/art/kebab_food.py SCANS game/kebab
Built with the tools of make_food.py: a closed skin, a picture of what is inside, and the line for the shapes in game/kebab/part.gd, which it prints."""
import os
import sys

_here = os.path.dirname(os.path.abspath(__file__))
exec(open(os.path.join(_here, 'make_food.py')).read().split('\ncarrot()\n')[0].replace('__file__', repr(os.path.join(_here, 'make_food.py'))))  # its tools, without making its foods again

even = lambda q, k: q - ndimage.gaussian_filter(q, k, mode='wrap')
pick1 = lambda q, x, y: ndimage.map_coordinates(q, [y % 1024, x % 1024], order=1, mode='grid-wrap')
hide = read(folder('leather_cracked'))
wood = read(folder('wood_oiled-dark'))
veins, soft = even(lum(hide), 14), ndimage.gaussian_filter(lum(hide), 26, mode='wrap')
fibre = even(lum(wood), 9)
flour = lum(read(folder('food_flour-close')))
TALLOW = hexc('#a99a86'), hexc('#e4dccb')                                      # tail fat is a cool cream white: never pink, and any warmer it looks like bread in lamplight


def red(tone, vein):
    """lamb: a clear dark red, lighter than beef, with broad veins of white fat"""
    flesh = mix(hexc('#4a0f0e'), hexc('#9c3226'), step(-1.6, 1.6, tone)[..., None])
    return mix(flesh, mix(hexc('#b87458'), hexc('#dfc7a4'), step(.4, 1, vein)[..., None]), (vein * .92)[..., None])


def tallow(tone):
    return mix(TALLOW[0], TALLOW[1], step(-2.4, 1.8, tone)[..., None])


# ------------------------------------------------------------ a boned piece of shoulder, along Z: rolled muscles with a coat of white fat over its back
def lamb():
    K, L = 22, .118
    ts = [0, .0, .02, .07, .15, .25, .37, .50, .62, .73, .83, .91, .96, .988, 1, 1]
    sh = [0, .62, .72, .84, .95, 1.03, 1.06, 1.03, 1.00, 1.02, .98, .86, .74, .66, .58, 0]
    R = .0305
    mid = lambda t: np.array([.006 * np.sin(t * 5 + .6), R * .84, 0])
    back = .62                                                                # the fat lies on one side, so most of what you see is red
    edge = lambda t: .16 * np.sin(t * 6 + 1) + .08 * np.sin(t * 15)
    cap = lambda a, t: step(-.14, .14, np.cos(a - back) - .60 + edge(t))
    crease = lambda a, t: np.exp(-((((a - 3.9 - .35 * np.sin(t * 5)) + np.pi) % (2 * np.pi) - np.pi) / .22) ** 2)       # where two muscles meet
    rings = []
    for t, s in zip(ts, sh):
        a = turn(K)
        r = R * s * (1 + wob(a, (2, .07, t * 3), (3, .055, 2 + t * 3), (5, .020, t * 7))) * (1 + .05 * cap(a, t)) * (1 - .11 * crease(a, t))
        flat = np.where(np.sin(a) < 0, np.minimum(1, .80 / np.maximum(-np.sin(a), .01)), 1)
        rings.append((mid(t) + [0, 0, (t - .5) * L], [1.22, 0, 0], [0, .90, 0], r * flat))
    b = Body(rings, K)
    b.cut_ends()
    low = b.v[:, 1].min()
    b.v[:, 1] -= low
    # the cut face
    n = 512
    Y, X = np.meshgrid(np.linspace(-1.06, 1.06, n), np.linspace(-1.06, 1.06, n), indexing='ij')
    s, a = np.hypot(X, Y), np.arctan2(Y, X)
    x, y = 300 + X * 120 + 16 * np.sin(Y * 2.1 + 1.6), 420 + Y * 120
    v = pick1(veins, x, y) / veins.std()
    tone = (pick1(soft, x, y) - soft.mean()) / soft.std() * .6 + pick1(even(lum(hide), 5), x, y) / veins.std() * .55
    ruff = ndimage.gaussian_filter(v, 5) * .03
    seams = np.zeros((n, n))
    side = np.ones((n, n))
    for cx, cy, r0, wide in ((-.95, -.80, 1.12, .036), (.95, .62, .86, .032)):                       # three muscles with white fat between them: one long seam, and one that ends at it. They never cross
        d = np.hypot(X - cx, Y - cy) - r0 + ruff + .04 * np.sin(np.arctan2(Y - cy, X - cx) * 5 + cx * 9)
        seams = np.maximum(seams, np.exp(-(d / wide) ** 2) * side * step(-1.5, .6, ndimage.gaussian_filter(v, 9) * 5 + .6))
        side = step(-.02, .03, d)
    vein = np.clip(np.maximum(step(1.0, 2.8, ndimage.gaussian_filter(v, 1.6)) * .8, seams), 0, 1)
    inside = red(tone, vein) * [.86, .78, .78]
    rim = 1.12 - .22 * cap(a, .5) * (1 + .25 * np.sin(a * 7)) + ruff
    inside = mix(inside, inside * .66, step(.88, .98, s)[..., None])
    inside = mix(inside, tallow(v), step(-.014, .014, s - rim)[..., None])
    # the outside: the grain runs along it, silver skin and fat over its back
    H, W = 256, 512
    T, U = np.meshgrid((np.arange(H) + .5) / H, np.arange(W) / W, indexing='ij')
    A = U * 2 * np.pi
    grain = pick1(fibre, T * 380 + 300, U * 1024 + 30 * np.sin(T * 5 + 2 * np.sin(A))) / fibre.std()
    v = pick1(veins, U * 1024 + 30 * np.sin(T * 6), T * 300 + 520) / veins.std()
    skin = red(grain * .8 + (pick1(soft, U * 1024, T * 500 + 300) - soft.mean()) / soft.std() * .5, step(1.6, 3.6, ndimage.gaussian_filter(v, (2.2, 1.0), mode='wrap')) * .85) * .88
    skin = mix(skin, mix(hexc('#a88a80'), skin, .45), (step(.25, .9, np.sin(A * 1.0 + 2.4 + T * 3) * .5 + .5) * step(.2, 1.6, grain) * .55)[..., None])              # silver skin
    skin = skin * (1 - .45 * crease(A, T))[..., None]
    band = cap(A, T + .010 * np.sin(A * 19) + .030 * np.tanh(grain) + .02 * np.tanh(v))
    skin = mix(skin, tallow(v * .9 + grain * .4), (band * step(2.6, 1.2, grain * .7 + v * .4))[..., None] * .96)              # the red shines through in streaks
    skin = mix(skin, skin * hexc('#b05c48'), (np.exp(-((band - .45) / .25) ** 2) * .5)[..., None])
    e = [np.append((mid(t) - [0, low, 0])[:2], R * np.interp(t, ts[1:-1], sh[1:-1])) for t in np.linspace(0, 1, 16)]
    write('Lamb', b, size(skin, S, S // 2), size(inside, 128, 128), (-L / 2, L / 2, e), ', wide = Vector2(1.22, 0.90)')


# ------------------------------------------------------------ tail fat: a thick soft slab, cut straight at both ends, along Z
def tail_fat():
    K, L = 20, .098
    ts = [0, .0, .02, .07, .16, .30, .46, .62, .78, .90, .97, 1, 1]
    sh = [0, .84, .92, .98, 1.02, 1.05, 1.03, .99, 1.01, .97, .90, .82, 0]
    R = .0235
    mid = lambda t: np.array([.004 * np.sin(t * 4 + 2), R * .78, 0])
    rings = []
    for t, s in zip(ts, sh):
        a = turn(K)
        r = R * s * (1 + wob(a, (2, .06, t * 2 + 1), (3, .045, t * 4), (5, .020, 1 + t * 5)))
        flat = np.where(np.sin(a) < 0, np.minimum(1, .74 / np.maximum(-np.sin(a), .01)), 1)
        rings.append((mid(t) + [0, 0, (t - .5) * L], [1.52, 0, 0], [0, .74, 0], r * flat * (1 + .10 * np.cos(4 * a))))                 # its corners are soft, but they are corners
    b = Body(rings, K)
    b.cut_ends()
    low = b.v[:, 1].min()
    b.v[:, 1] -= low
    n = 512
    Y, X = np.meshgrid(np.linspace(-1.06, 1.06, n), np.linspace(-1.06, 1.06, n), indexing='ij')
    s = np.hypot(X, Y)
    x, y = 500 + X * 170 + 20 * np.sin(Y * 3), 200 + Y * 170
    grit = pick1(even(flour, 20), X * 300 + 512, Y * 300 + 512) / even(flour, 20).std()
    v = pick1(veins, x, y) / veins.std()
    inside = tallow(grit * .5 + 1.1 + (pick1(soft, x, y) - soft.mean()) / soft.std() * .5)
    inside = mix(inside, hexc('#a2775a'), (step(1.1, 3.0, ndimage.gaussian_filter(v, 1.8)) * .55)[..., None])          # fine threads run through it
    inside = mix(inside, inside * [.90, .84, .78], step(.84, 1.0, s)[..., None])
    H, W = 256, 512
    T, U = np.meshgrid((np.arange(H) + .5) / H, np.arange(W) / W, indexing='ij')
    A = U * 2 * np.pi
    v = pick1(veins, U * 1024, T * 340 + 100) / veins.std()
    grit = pick1(even(flour, 20), U * 1024, T * 420) / even(flour, 20).std()
    skin = tallow(grit * .35 + .7 + (pick1(soft, U * 1024, T * 500 + 600) - soft.mean()) / soft.std() * .8) * .97
    skin = mix(skin, hexc('#a05a4e'), (step(.7, 2.0, ndimage.gaussian_filter(v, (1.5, 1.5), mode='wrap')) * .75)[..., None])                    # little veins under its skin
    lean = np.exp(-((((A - .35 - .25 * np.sin(T * 6)) + np.pi) % (2 * np.pi) - np.pi) / (.16 + .07 * np.sin(T * 11 + 1))) ** 2) * step(-1.6, .4, v)
    skin = mix(skin, red(v * .6, 0 * v) * 1.05, (lean * .85)[..., None])                                    # a thin streak of meat stayed on it
    skin = mix(skin, skin * [.78, .72, .66], (step(.3, -.6, np.sin(A)) * .6)[..., None])
    e = [np.append((mid(t) - [0, low, 0])[:2], R * np.interp(t, ts[1:-1], sh[1:-1])) for t in np.linspace(0, 1, 16)]
    write('Tail_Fat', b, size(skin, S, S // 2), size(inside, 128, 128), (-L / 2, L / 2, e), ', wide = Vector2(1.52, 0.74)')


lamb()
tail_fat()
glb.save(os.path.join(OUT, 'food.glb'))
print('\n'.join(notes))
