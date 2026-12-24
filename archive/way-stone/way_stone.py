"""The way stone by the road, shaped like somebody in a hood. Out since 2026-12-24: Hassan, "remove the stone statue".
It was a part of tools/art/place/camp.py and stood at x 2.55, z 9.35, turned by 3.35. It needs that file's imports."""


def road_stone():
    """An old way stone where one turns off, worn into somebody in a hood with nothing in it. It stands on its own so the game can turn it."""
    s = Shape()
    m = 14
    an = 2 * np.pi * np.arange(m) / m
    #        height, half width, half depth, how far forward
    rings = np.array([[-.20, .30, .26, 0], [.02, .31, .26, 0], [.30, .325, .26, 0], [.54, .33, .25, 0], [.69, .30, .235, 0], [.785, .225, .205, .01],
                      [.88, .195, .195, .025], [1.00, .205, .205, .03], [1.12, .18, .185, .03], [1.22, .12, .135, -.005], [1.30, .05, .065, -.06]])
    g = np.random.default_rng(77)
    path = np.stack([0 * rings[:, 0], rings[:, 0], rings[:, 3]], 1)
    # tube() begins its ring at +x and turns towards -z or +z; both halves are alike, so only the size matters
    rad = 1 / np.sqrt((np.cos(an)[None] / rings[:, 1:2]) ** 2 + (np.sin(an)[None] / rings[:, 2:3]) ** 2) * (1 + .035 * g.normal(size=(len(rings), m)))
    rad[np.ix_([6, 7, 8], [10, 11])] *= .45                             # the front of the hood is hollow (10 and 11 of 14 look to +z)
    paint = lambda p, t, k: np.stack([.45 + .55 * step(-.05, .2, p[:, 1]), 0 * t, np.clip(step(.50, .62, at.N2.fbm(p + 5, 2.2, 3) + .14 * (p[:, 1] < .3) + .08 * (p[:, 1] > 1.1)), 0, 1), 1 + 0 * t], 1)
    tube(s, path, rad, m, 1., paint, 0, start=(1, 0, 0), close=True)
    # the hem of the hood round a black hole, looking to +z: pointed above, round below
    k = np.linspace(0, 2 * np.pi, 13)
    y = .995 + np.where(np.cos(k) > 0, .185, .150) * np.cos(k)
    x = .125 * np.sin(k) * (1 - .35 * np.maximum(np.cos(k), 0) ** 2)
    rim = np.stack([x, y, .222 - .055 * np.maximum(np.cos(k), 0) + .012 * np.minimum(np.cos(k), 0)], 1)
    tube(s, rim, [.036] * 13, 5, 1., paint, .10, 4)
    c = np.array([0, .99, .165])
    rim = (rim - c) * [.96, .96, 0] + c
    hole = Shape()
    for i in range(12):
        hole.tris([[c, rim[i], rim[i + 1]][::-1]], np.zeros((1, 3, 2)), np.tile([0., 0, 0, 0], (1, 3, 1)))
    s.take(hole)
    return s
