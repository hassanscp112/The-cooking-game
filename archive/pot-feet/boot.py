"""The pot's three feet, shaped like small worn boots. Taken off on 2026-12-24: a pot with shoes looks enchanted,
and magic is out of this game (Hassan). A pot that hangs needs no feet. They were part of tools/art/tripod.py."""


def boot(at, a):
    """a stubby worn boot, toes out: the pot's three feet"""
    p = Part()
    # sections across the foot: how far out, half width, sole height, top height
    rows = [(-.034, .019, .000, .034), (-.030, .024, .000, .062), (.004, .026, .003, .060), (.030, .027, .001, .036), (.055, .026, .003, .029), (.071, .014, .012, .025)]
    P = []
    for z, w, y0, y1 in rows:
        m = (y0 + y1) / 2
        P.append([V(-w, y0, z), V(w, y0, z), V(w * 1.05, m, z), V(w * .62, y1, z), V(-w * .62, y1, z), V(-w * 1.05, m, z), V(-w, y0, z)])
    P = np.array(P)
    U = np.stack([P[..., 0] + P[..., 1], P[..., 2]], -1) / TILE
    C = iron(P, None, .72 + .28 * (P[..., 1] > .02), .10, .30, 1.)
    p.grid(P, U, C, soft=False, flip=False)
    for k, o in ((0, V(0, 0, -1)), (-1, V(0, 0, 1))):
        ends(p, P[k], o, (.8, .1, .3, 1))
    # the shaft stands up into the pot's belly, a little crumpled
    ring = lambda y, w, d, z: [V(math.cos(t) * w, y, z + math.sin(t) * d) for t in np.arange(8) * 2 * math.pi / 7 * (7 / 7)]
    S = np.array([[V(math.cos(t) * w, y, z + math.sin(t) * d) for t in list(np.arange(7) * 2 * math.pi / 7) + [0]] for y, w, d, z in ((.045, .023, .027, -.010), (.060, .029, .031, -.013), (.068, .025, .028, -.013), (.105, .029, .032, -.013))])
    p.grid(S, np.stack([S[..., 0] + S[..., 2], S[..., 1]], -1) / TILE, iron(S, None, .8, .12, .25, 1.), soft=False, flip=True)
    c, s = math.cos(a), math.sin(a)                   # +Z of the boot looks along `a`
    M = np.array([[s, 0, c], [0, 1, 0], [-c, 0, s]])
    return p.moved(M, at)
