"""The flat table cart itself: body, counter, wheels, posts, roof, handles."""
import math
import numpy as np
from cartlib import Part, RNG, v3, unit, lerp, rect, ngon
from config import C, HOLES, SLOPE, tear
import roofs

X, Y, Z = v3(1, 0, 0), v3(0, 1, 0), v3(0, 0, 1)
parts = []


def new(name, pivot=(0, 0, 0), group='Base'):
    p = Part(name, pivot, group)
    parts.append(p)
    return p


# ---------------------------------------------------------------- wheels
def wheel(name, R, spokes, detail=True):
    """Built round the origin, axle along +Y (outside). Felloes, spokes, turned
    hub and a tyre made of nailed iron strips, the way medieval wheels were."""
    p = Part(name)
    w = C['wheel_w']
    tyre = 0.011
    fd = R * C['felloe']                # felloe depth
    r_out, r_in = R - tyre, R - tyre - fd
    nf = spokes // 2
    rm = (r_out + r_in) / 2
    dish = 0.018
    for f in range(nf):
        a0 = 2 * math.pi * (f - .0) / nf + .006
        a1 = 2 * math.pi * (f + 1) / nf - .006
        n = 8
        path = [v3(math.cos(lerp(a0, a1, i / n)) * rm, dish, math.sin(lerp(a0, a1, i / n)) * rm) for i in range(n + 1)]
        ups = [unit(q - v3(0, dish, 0)) for q in path]
        p.sweep(path, rect(w * .93, fd, .009), mat='oak', ups=ups, cap=.003, jit=.0008, tone=RNG.uniform(.3, .75))
        # peg across each joint
        for s in (-1, 1):
            aj = a0 + s * .06 + (0 if s > 0 else 0)
            c = v3(math.cos(aj) * rm, dish + w * .465, math.sin(aj) * rm)
            if detail:
                p.lathe([(.0075, -.002), (.0075, .003), (.005, .0045), (0, .0045)], 6, c, Y, 'dark', False)
    # iron strips: joints fall in the middle of a felloe
    for f in range(nf):
        a0 = 2 * math.pi * (f + .5) / nf + .012
        a1 = 2 * math.pi * (f + 1.5) / nf - .012
        n = 8
        rr = R - tyre / 2 - .004
        path = [v3(math.cos(lerp(a0, a1, i / n)) * rr, dish, math.sin(lerp(a0, a1, i / n)) * rr) for i in range(n + 1)]
        ups = [unit(q - v3(0, dish, 0)) for q in path]
        p.sweep(path, rect(w * 1.02, tyre + .008, .003), mat='iron', ups=ups, cap=.002)
        if detail:
            for k in range(6):
                t = [.05, .13, .37, .63, .87, .95][k]
                a = lerp(a0, a1, t)
                d = v3(math.cos(a), 0, math.sin(a))
                p.nail(d * R + v3(0, dish + (w * .22 if k % 2 else -w * .22), 0), d, .0095, .006, 5)
    # spokes
    hub = R * .175
    for s in range(spokes):
        a = 2 * math.pi * (s + .5) / spokes
        d = v3(math.cos(a), 0, math.sin(a))
        p0, p1 = d * hub * .72, d * (r_in + .006) + v3(0, dish, 0)
        prof = [(q[0], q[1]) for q in ngon(1, 8, rot=math.pi / 8)]
        def sc(t):
            wy = .031 - .010 * math.sin(math.pi * min(1, t * 1.15)) - .005 * t
            wz = .0165 + .004 * t + (.006 if t < .3 else 0)
            return wy * C['spoke'], wz * C['spoke']
        path = [lerp(p0, p1, t) for t in (0, .28, .34, .62, .93, 1)]
        p.sweep(path, prof, up=np.cross(d, Y), mat='oak', scale=sc, cap=0, tone=RNG.uniform(.3, .75))
    # hub
    L = C['hub']
    k = hub
    prof = [(0, -L * .95), (k * .70, -L * .95), (k * .76, -L * .88), (k * .80, -L * .62), (k * .88, -L * .52), (k * 1.0, -L * .34),
            (k * 1.04, -L * .05), (k * 1.02, L * .26), (k * .90, L * .42), (k * .80, L * .52), (k * .78, L * .74), (k * .72, L * .98), (k * .66, L * 1.04), (0, L * 1.04)]
    p.lathe(prof, 18, (0, 0, 0), Y, 'dark', True, tone=.45)
    for y, r, h in ((-L * .78, .80, .020), (L * .47, .90, .018), (L * .84, .80, .024), (-L * .43, .97, .014)):
        p.lathe([(k * r * .9, y - h / 2), (k * r * 1.07, y - h / 2), (k * r * 1.09, y - h / 4), (k * r * 1.09, y + h / 4), (k * r * 1.07, y + h / 2), (k * r * .9, y + h / 2)],
                18, (0, 0, 0), Y, 'iron', True)
    # axle end, washer and linch pin
    e, ax = L * 1.04, C['axle_out']
    p.lathe([(k * .50, e - .003), (k * .50, e + .006), (k * .34, e + .008), (.0215, e + .008), (.0215, e + ax - .005), (.017, e + ax), (0, e + ax)], 10, (0, 0, 0), Y, 'iron', False)
    if ax > .04:
        p.board((0, e + .024, .012), (0, e + .024, .040), .010, .010, X, 'iron', .002)      # sticks out on one side only: through the axle it draws a cross
        p.ring((0, e + .024, .046), X, .009, .0028, 8, 4)
    return p


def guard(cx, R, side, name, detail=True):
    """Arched wheel guard built like a barrel: short staves on an iron hoop."""
    p = new(name, (cx, side * C['guard_y0'], R))
    r = R + C['guard_gap']
    th = C['guard_th']
    y0, y1 = side * C['guard_y0'], side * C['guard_y1']
    n = C['guard_staves']
    a0, a1 = -.10, math.pi + .10
    for i in range(n):
        a = lerp(a0, a1, (i + .5) / n)
        d = v3(math.cos(a), 0, math.sin(a))
        t = v3(-math.sin(a), 0, math.cos(a))
        wid = (r + th / 2) * (a1 - a0) / n * 1.012
        o = v3(cx, 0, R) + d * (r + th / 2 + RNG.uniform(-.0015, .0015))
        p.board(o + Y * y0, o + Y * (y1 + side * (RNG.uniform(-.004, .003) - .009)), wid, th, d, 'ochre', .005, tone=RNG.uniform(.35, .7), jit=.0006)
    # face ring (painted red) and iron edge
    m = 22
    ang = [lerp(a0 - .02, a1 + .02, i / m) for i in range(m + 1)]
    path = [v3(cx + math.cos(a) * (r + th * .55), y1 - side * .012, R + math.sin(a) * (r + th * .55)) for a in ang]
    ups = [v3(math.cos(a), 0, math.sin(a)) for a in ang]
    p.sweep(path, rect(.030, th + .018, .006), mat='red', ups=ups, cap=.004)
    for yy in (lerp(y0, y1, .30),):
        path = [v3(cx + math.cos(a) * (r + th + .002), yy, R + math.sin(a) * (r + th + .002)) for a in ang]
        p.sweep(path, rect(.024, .005, .001), mat='iron', ups=ups, cap=0)
        if detail:
            for i in range(0, n):
                a = lerp(a0, a1, (i + .5) / n)
                d = v3(math.cos(a), 0, math.sin(a))
                p.nail(v3(cx, yy, R) + d * (r + th + .0045), d, .0065, .004, 5)
    return p


# ------------------------------------------------------------------ body
def body(detail=True):
    bx, by, z0 = C['body_x'], C['body_y'], C['body_z0']
    ztop = C['counter_h'] - C['counter_th']
    sl, sr = C['stud_l'], C['stud_r']
    # frame
    f = new('Body_Frame', (0, 0, z0))
    for s in (-1, 1):
        f.board((-bx - .10, s * (by - .05), z0 + .055), (bx + .10, s * (by - .05), z0 + .055), .095, .11, Z, 'dark', .010, 4, .0015, tone=.5)
        f.board((-bx, s * (by - .035), ztop - .035), (bx, s * (by - .035), ztop - .035), .07, .07, Z, 'dark', .008, 4, .001, tone=.55)
        for x in (-bx + .045, sl, sr, bx - .045):
            f.board((x, s * (by - .035), z0 + .112), (x, s * (by - .035), ztop - .071), .085, .080, Y * s, 'dark', .009, 2, .001, tone=RNG.uniform(.4, .65))
    for x in (-bx + .05, *C['cross_x'], bx - .05):
        f.board((x, -by + .10, z0 + .05), (x, by - .10, z0 + .05), .09, .09, Z, 'dark', .008)
    for s in (-1, 1):
        f.board((s * (bx - .035), -by + .075, ztop - .035), (s * (bx - .035), by - .075, ztop - .035), .07, .07, Z, 'dark', .008)
    # joists that carry the overhanging counter, with shaped noses
    for x in (-bx + .06, sl + .0, sr, bx - .06) + (((sl + sr) / 2,) if C['mid_stud'] else ()):
        e = C['counter_y'] - .045
        f.board((x, -e, ztop - .022), (x, e, ztop - .022), .062, .044, Z, 'dark', .007, 4)
        for s in (-1, 1):
            # curved bracket under the overhang
            if abs(x) > 1.0 or C['mid_y']:
                continue
            pts = [(0, 0)] + [(0, -.19)] + [(.02 + .17 * (1 - math.cos(t)), -.19 + .165 * math.sin(t)) for t in np.linspace(0.05, math.pi / 2, 6)] + [(.20, 0)]
            f.prism(pts, .045, (x, s * (by + .002), ztop - .044), Y * s, Z, 'dark', .005)
    for s in (-1, 1):
        for y in (-C['end_bracket'], C['end_bracket']):
            pts = [(0, 0), (0, -.15), (.015, -.15)] + [(.015 + .13 * (1 - math.cos(t)), -.15 + .125 * math.sin(t)) for t in np.linspace(0.1, math.pi / 2, 6)] + [(.16, 0)]
            f.prism(pts, .045, (s * (bx + .002), y, ztop), X * s, Z, 'dark', .005)
    if detail:
        for s in (-1, 1):
            for x in (-bx + .045, sl, sr, bx - .045):
                for z in (z0 + .055, ztop - .035):
                    f.nail((x + (.0 if z > .6 else .0), s * (by - .002 + (.0)), z), Y * s, .013, .008, 6)
            for x in (sl, sr):          # pegged joints
                for dz in (.16, -.12):
                    f.lathe([(.008, -.002), (.008, .004), (0, .005)], 6, (x + .015, s * (by + .005), (z0 + ztop) / 2 + dz), Y * s, 'oak', False)
            # iron corner angles
            for sx in (-1, 1):
                x = sx * (bx - .001)
                f.strap([(x - sx * .15, s * (by + .0005), z0 + .055), (x + sx * .001, s * (by + .0005), z0 + .055)], .045, .005, Y * s)
                f.nail((x - sx * .12, s * (by + .003), z0 + .055), Y * s, .009)
                f.nail((x - sx * .075, s * (by + .003), z0 + .055), Y * s, .009)

    # painted panels. Boards stand upright inside the frame.
    def planks(p, a, b, z_lo, z_hi, y, s, n, mat='ochre', th=.022, clip=None):
        """n upright boards from x=a to x=b on side s; clip(x)->raised foot."""
        ws = np.array([RNG.uniform(.8, 1.2) for _ in range(n)])
        ws = ws / ws.sum() * (b - a)
        x = a
        for w in ws:
            lo = clip(x, x + w) if clip else z_lo
            p.board((x + w / 2, s * (y + RNG.uniform(-.002, .002)), lo), (x + w / 2, s * (y + RNG.uniform(-.002, .002)), z_hi), w - .004, th, Y * s, mat, .004, 1, .0006, tone=RNG.uniform(.35, .7))
            if detail:
                for z in (lo + .025, z_hi - .025):
                    p.nail((x + w * RNG.uniform(.4, .6), s * (y + th / 2 + .001), z), Y * s, .0065, .004, 5)
            x += w
    lo, hi = z0 + .108, ztop - .068
    yp = by - .040
    p = new('Panel_Front', (0, -by, z0))
    if not C['mid_y']:
        planks(p, sl + .043, sr - .043, lo, hi, yp, -1, 6)
    planks(p, -bx + .088, sl - .043, lo, hi, yp, -1, 6)
    planks(p, sr + .043, bx - .088, lo, hi, yp, -1, 8)
    for i, (a, b) in enumerate([(-bx + .08, sl - .020), (sr + .020, bx - .08)] if C['mid_y'] else [(-bx + .08, bx - .08)]):      # its back; none across the thin cart's shelf
        keep = RNG.getstate()
        p.board((a, -(by - .062), (lo + hi) / 2), (b, -(by - .062), (lo + hi) / 2), hi - lo + .02, .012, -Y, 'dark', .001)
        if i:
            RNG.setstate(keep)           # so that everything after it stays as it was
    p = new('Panel_Back', (0, by, z0))
    p.board((-bx + .08, by - .062, (lo + .700) / 2), (sl - .02, by - .062, (lo + .700) / 2), .700 - lo + .01, .012, Y, 'dark', .001)
    p.board((sr + .02, by - .062, (lo + hi) / 2), (bx - .08, by - .062, (lo + hi) / 2), hi - lo + .02, .012, Y, 'dark', .001)
    planks(p, -bx + .088, sl - .043, lo, .700, yp, 1, 6)
    planks(p, sr + .043, bx - .088, lo, hi, yp, 1, 8)
    p.board((-bx + .088, by - .036, .714), (sl - .043, by - .036, .714), .062, .028, Z, 'dark', .004)
    for s, nm in ((-1, 'Panel_End_Left'), (1, 'Panel_End_Right')):
        p = new(nm, (s * bx, 0, z0))
        n = C['end_boards']
        ws = np.array([RNG.uniform(.8, 1.2) for _ in range(n)])
        ws = ws / ws.sum() * (2 * by - .152)
        y = -by + .076
        p.board((s * (bx - .062), -by + .07, (lo + hi) / 2), (s * (bx - .062), by - .07, (lo + hi) / 2), hi - lo + .02, .012, X * s, 'dark', .001)
        for w in ws:
            p.board((s * (bx - .040), y + w / 2, lo), (s * (bx - .040), y + w / 2, hi), w - .004, .022, X * s, 'ochre', .004, 1, .0006, tone=RNG.uniform(.35, .7))
            if detail:
                for z in (lo + .025, hi - .025):
                    p.nail((s * (bx - .028), y + w / 2, z), X * s, .0065, .004, 5)
            y += w
        p.board((s * (bx - .05), -by + .076, z0 + .055), (s * (bx - .05), by - .076, z0 + .055), .10, .11, Z, 'dark', .008)
        if detail:                       # tie ring
            p.ring((s * (bx + .012), 0, z0 + .040), Y, .030, .0055, 12, 6)
            p.lathe([(.022, 0), (.020, .006), (.009, .010), (.009, .020), (0, .022)], 8, (s * (bx - .002), 0, z0 + .068), X * s, 'iron', False)

    if C['cart'] != 'wide':              # two eyes at the back end: what rolls behind the cart is tied to them
        for y in (-by + .035, by - .035):
            p.lathe([(.026, 0), (.024, .006), (.011, .010), (.011, .024), (0, .026)], 8, (bx - .003, y, .600), X, 'iron', False)
            p.ring((bx + .014, y, .574), Y, .030, .0060, 12, 6)

    # inside: floor and the two partitions that make the cook's shelf
    p = new('Body_Floor', (0, 0, z0))
    n = C['floor_boards']
    for i in range(n):
        w = (2 * by - .20) / n
        y = -by + .10 + w * (i + .5)
        p.board((-bx + .08, y, z0 + .107 + RNG.uniform(-.001, .001)), (bx - .08, y, z0 + .107), w - .004, .022, Z, 'oak', .004, 5, .001, tone=RNG.uniform(.3, .6))
    for x in (sl, sr):
        for i in range(5):
            h = (ztop - .075 - z0 - .12) / 5
            z = z0 + .12 + h * (i + .5)
            p.board((x, -by + .06, z), (x, by - .08, z), h - .003, .020, X, 'oak', .003, tone=RNG.uniform(.3, .6))

    if C['mid_y']:
        cupboard(planks, lo, hi, ztop, detail)

    # drawer on the cook's side, over the small wheel
    a, b = -bx + .092, sl - .047
    zc0, zc1 = .732, ztop - .074
    d = new('Drawer', ((a + b) / 2, by, (zc0 + zc1) / 2))
    depth = C['drawer']
    d.board((a, by - .034, (zc0 + zc1) / 2), (b, by - .034, (zc0 + zc1) / 2), zc1 - zc0, .026, Y, 'ochre', .006, 3, .0006, tone=.55)
    for xx in (a + .02, b - .02):
        d.board((xx, by - .048, (zc0 + zc1) / 2 - .008), (xx, by - depth, (zc0 + zc1) / 2 - .008), zc1 - zc0 - .035, .014, X, 'oak', .002)
    d.board((a + .02, by - depth, (zc0 + zc1) / 2 - .008), (b - .02, by - depth, (zc0 + zc1) / 2 - .008), zc1 - zc0 - .035, .014, Y, 'oak', .002)
    d.board(((a + b) / 2, by - .048, zc0 + .012), ((a + b) / 2, by - depth, zc0 + .012), b - a - .056, .010, Z, 'pale', .001)
    m = (a + b) / 2
    zc = (zc0 + zc1) / 2
    d.lathe([(.030, 0), (.027, .005), (.012, .010), (.010, .022), (0, .024)], 10, (m, by - .022, zc + .018), Y, 'iron', False)
    d.ring((m, by - .006, zc - .012), Y, .030, .0052, 14, 6)
    if detail:
        for xx in (a + .022, b - .022):
            for z in (zc0 + .03, zc1 - .03):
                d.nail((xx, by - .021, z), Y, .0075, .004, 5)


def cupboard(planks, lo, hi, ztop, detail):
    """Between the wheels the thin body is as deep as the counter lets it be: boarded towards the travelers, an open shelf towards the cook."""
    by, my, z0 = C['body_y'], C['mid_y'], C['body_z0']
    a, b = C['stud_l'] - .0425, C['stud_r'] + .0425
    f = new('Body_Cupboard', (0, 0, z0))
    ups = (a + .0375, b - .0375) + (((a + b) / 2,) if C['mid_stud'] else ())
    for s in (-1, 1):
        f.board((a, s * (my - .035), z0 + .055), (b, s * (my - .035), z0 + .055), .070, .11, Z, 'dark', .010, 4, .0015, tone=.5)
        f.board((a, s * (my - .030), ztop - .035), (b, s * (my - .030), ztop - .035), .060, .07, Z, 'dark', .008, 4, .001, tone=.55)
        for x in ups:
            f.board((x, s * (my - .030), z0 + .112), (x, s * (my - .030), ztop - .071), .075, .060, Y * s, 'dark', .009, 2, .001, tone=RNG.uniform(.4, .65))
        for x in (a + .012, b - .012):       # its short sides, next to the wheels
            f.board((x, s * (by - .03 + my - .06) / 2, z0 + .02), (x, s * (by - .03 + my - .06) / 2, ztop - .002), my - .06 - by + .03, .022, X, 'ochre', .003, tone=RNG.uniform(.35, .7))
        w = 2 * (my - .064) / 5             # the shelf: five boards right across, a little over the body's own floor. Two of them on this side, the middle one once
        for i, y in enumerate((s * w * 2, s * w, 0)):
            if i == 2 and s > 0:
                break
            keep = RNG.getstate()
            f.board((a + .02, y, z0 + .110), (b - .02, y, z0 + .110), w - .003, .022, Z, 'dark', .003, 5, .0008, tone=RNG.uniform(.3, .6))      # dark: lamplight comes through the counter in the game
            if i:
                RNG.setstate(keep)
        if detail:
            for x in ups:
                for z in (z0 + .055, ztop - .035):
                    f.nail((x, s * (my + .001), z), Y * s, .013, .008, 6)
    if C['mid_stud']:
        planks(f, a + .076, (a + b) / 2 - .0385, lo, hi, my - .034, -1, 5)
        planks(f, (a + b) / 2 + .0385, b - .076, lo, hi, my - .034, -1, 5)
    else:
        planks(f, a + .076, b - .076, lo, hi, my - .034, -1, 6)
    f.board((a + .07, -(my - .056), (lo + hi) / 2), (b - .07, -(my - .056), (lo + hi) / 2), hi - lo + .02, .012, -Y, 'dark', .001)


def undercarriage(detail=True):
    p = new('Undercarriage', (0, 0, C['body_z0']))
    for R, x in ((C['big_r'], C['big_x']), (C['small_r'], C['small_x'])):
        e = C['wheel_y'] - C['hub']
        p.board((x, -e - .01, R), (x, e + .01, R), .095, .095, Z, 'dark', .012, 2, .001, tone=.4)
        if R < C['body_z0']:
            for s in (-1, 1):
                p.board((x - .17, s * (C['body_y'] - .05), C['body_z0'] - .012), (x + .17, s * (C['body_y'] - .05), C['body_z0'] - .012), .10, .05, Z, 'dark', .010)
        for s in (-1, 1):
            p.lathe([(.055, 0), (.055, .012), (.040, .020), (.030, .022), (.030, .06 * min(1, C['hub'] / .115))], 10, (x, s * (e - .005), R), Y * s, 'iron', False)
            if R < C['body_z0'] and detail:
                p.strap([(x + q, s * (C['body_y'] - .07), z) for q, z in ((-.062, C['body_z0'] + .03), (-.056, R - .052), (.056, R - .052), (.062, C['body_z0'] + .03))], .030, .006, Y)
    # long centre beam and two diagonals under the floor
    z = C['body_z0'] + .02
    p.board((-C['beam_x'], 0, z), (C['beam_x'], 0, z), .10, .08, Z, 'dark', .010, 4, .001)


# --------------------------------------------------------------- counter
def counter(detail=True):
    h, th, cx, cy = C['counter_h'], C['counter_th'], C['counter_x'], C['counter_y']
    rf, re, rc = C['rail_front'], C['rail_end'], C['rail_cross']
    zc = h - th / 2
    mid = ((2 * (cx - re) - 2 * rc) / 3 + rc) / 2   # makes the three bays exactly equal
    f = new('Counter_Frame', (0, 0, h))
    for s in (-1, 1):                    # front and back: two long boards each, one thick lip
        y = s * (cy - rf / 2)
        f.board((-cx, y, zc), (cx, y, zc), rf - .003, th, Z, 'pale', .011, 8, .0011, tone=.5 + .08 * s)
        for k in (0, 1):                 # ends: two short boards
            w = re / 2
            x = s * (cx - w * (k + .5))
            f.board((x, -cy + rf, zc), (x, cy - rf, zc), w - .003, th, Z, 'pale', .009, 4, .0011, tone=RNG.uniform(.4, .65))
        x = s * mid
        f.board((x, -cy + rf, zc), (x, cy - rf, zc), rc - .003, th, Z, 'pale', .008, 4, .001, tone=.4)
    # moulding under the lip
    for s in (-1, 1):
        f.board((-cx + .03, s * (cy - .030), h - th - .014), (cx - .03, s * (cy - .030), h - th - .014), .036, .030, Z, 'red', .010, 6)
        f.board((s * (cx - .030), -cy + .05, h - th - .014), (s * (cx - .030), cy - .05, h - th - .014), .036, .030, Z, 'red', .010, 3)
    if detail:
        for sx in (-1, 1):
            for sy in (-1, 1):           # iron corner shoes wrap over the edge
                xx, yy = sx * cx, sy * cy
                t = .003
                for (a, w) in ((.16, .040),):
                    f.strap([(xx - sx * a, yy + sy * t, zc), (xx + sx * t, yy + sy * t, zc)], w, .005, Y * sy)
                    f.strap([(xx + sx * t, yy - sy * a, zc), (xx + sx * t, yy + sy * t, zc)], w, .005, X * sx)
                    for q in (.045, .12):
                        f.nail((xx - sx * q, yy + sy * (t + .002), zc), Y * sy, .0085)
                        f.nail((xx + sx * (t + .002), yy - sy * q, zc), X * sx, .0085)
            for yy in (-cy + rf / 2, cy - rf / 2):
                for q in (.05, .10):     # pegs in the corner joints
                    f.lathe([(.009, -.002), (.009, .0012), (0, .0016)], 7, (sx * (cx - q * 2 + .03), yy + (.03 if q > .06 else -.03), h), Z, 'dark', False)
            for sy in (-1, 1):
                for dx in (-.022, .022):
                    f.lathe([(.008, -.002), (.008, .0012), (0, .0016)], 7, (sx * mid + dx, sy * (cy - rf + .05), h), Z, 'dark', False)
    # three lift-out tops: take one out and a stove, sink or pot drops in
    x0, x1 = mid + rc / 2, cx - re
    bays = {'Left': (-x1, -x0), 'Centre': (-mid + rc / 2, mid - rc / 2), 'Right': (x0, x1)}
    n = C['bay_boards']
    for nm, (a, b) in bays.items():
        t = new('Counter_Top_' + nm, ((a + b) / 2, 0, h))
        y0, y1 = -cy + rf, cy - rf
        ws = np.array([RNG.uniform(.88, 1.12) for _ in range(n)])
        ws = ws / ws.sum() * (y1 - y0 - .004)
        y = y0 + .002
        for w in ws:
            t.board((a + .003, y + w / 2, zc + RNG.uniform(-.0012, .0004)), (b - .003, y + w / 2, zc + RNG.uniform(-.0012, .0004)), w - .0035, th - .004, Z, 'pale', .006, 3, .0008, tone=RNG.uniform(.35, .75))
            y += w
        for x in (a + .12, b - .12):     # battens hold the boards together
            t.board((x, y0 + .03, h - th - .012), (x, y1 - .03, h - th - .012), .06, .024, Z, 'oak', .004)
            if detail:
                yy = y0 + .002
                for w in ws:
                    t.nail((x, yy + w / 2, h - .0045), Z, .006, .0025, 5)
                    yy += w
    return bays


# ------------------------------------------------------------ posts, roof
NOTCH_H, NOTCH_W, NOTCH_D = .050, .038, .026        # a notch: how high, wide and deep
CATCH = (.055, .022)                               # from the pin of a tongue to the post, and how far it reaches into it


def notched(V, F, UV, E, q, uv, cuts, beside, into, h):
    """One face of a post between two of its rows (q: corners from below left, round), with notches cut into it: flat on top, where the tongue
    carries the post, and sloped below, so that a rising post lifts the tongue by itself. `beside`: the face next to it, left -1 or right 1 of
    its own middle, which only gets the same points on the shared edge, so that nothing gapes."""
    A, B, D, G = (np.array(V[i], float) for i in q)
    (u0, u1, v0, v1), z0, z1 = uv, V[q[0]][2], V[q[3]][2]
    def at(z, a, deep=0):                # a: 0 left to 1 right
        t = (z - z0) / (z1 - z0)
        V.append(tuple(lerp(lerp(A, G, t), lerp(B, D, t), a) + into * deep))
        return len(V) - 1, (u0 + z - z0, lerp(v0, v1, a) + deep)
    def face(ps, end=False):
        F.append([p[0] for p in ps]); UV.append([p[1] for p in ps]); E.append(end)
    lows, tops = [h + t - NOTCH_H for t in cuts], [h + t for t in cuts]
    a0, b0, b1, a1 = ((q[0], (u0, v0)), (q[1], (u0, v1)), (q[2], (u1, v1)), (q[3], (u1, v0)))
    if beside:
        side = [at(z, 1 if beside > 0 else 0) for pair in zip(lows, tops) for z in pair]
        face([a0, b0] + side + [b1, a1] if beside > 0 else [a0, b0, b1, a1] + side[::-1])
        return
    half = NOTCH_W / 2 / np.linalg.norm(B - A)
    last = [a0, b0]
    for lo, hi in zip(lows, tops):
        l0, l1, r0, r1 = at(lo, 0), at(lo, .5 - half), at(lo, .5 + half), at(lo, 1)
        face(last + [r1, r0, l1, l0])
        t0, t1, s0, s1 = at(hi, 0), at(hi, .5 - half), at(hi, .5 + half), at(hi, 1)
        face([l0, l1, t1, t0]); face([r0, r1, s1, s0])
        m1, m0 = at(hi - .018, .5 - half, NOTCH_D), at(hi - .018, .5 + half, NOTCH_D)
        d1, d0 = at(hi, .5 - half, NOTCH_D), at(hi, .5 + half, NOTCH_D)
        face([l1, r0, m0, m1], True)     # the slope
        face([m1, m0, d0, d1])           # the back
        face([d1, d0, s0, t1], True)     # the flat top
        face([l1, m1, d1, t1], True); face([r0, s0, d0, m0], True)
        last = [t0, t1, s0, s1]
    face(last + [b1, a1])


def post(i, sx, sy, detail=True):
    h, w = C['counter_h'], C['post_w']
    x, y = sx * C['post_x'], sy * C['post_y']
    nm = 'Post_' + ('Front' if sy < 0 else 'Back') + ('_Left' if sx < 0 else '_Right')
    p = new(nm, (x, y, h))
    top = C['post_top']
    # square foot, chamfered shaft, square head
    prof = rect(1, 1, .02)
    full = [(-.5, -.5), (.5, -.5), (.5, .5), (-.5, .5)]
    def oct_(c):
        a = .5
        return [(-a + c, -a), (a - c, -a), (a, -a + c), (a, a - c), (a - c, a), (-a + c, a), (-a, a - c), (-a, -a + c)]
    rows = [(0, 1.0, .05), (.20, 1.0, .05), (.235, .93, .22), (.70, .90, .24), (1.02, .92, .22), (1.055, 1.0, .05), (top - h, 1.0, .05)]
    V, F, UV, E = [], [], [], []
    for (z, s, c) in rows:
        for q in oct_(c):
            V.append((x + q[0] * w * s, y + q[1] * w * s, h + z))
    for r in range(len(rows) - 1):
        cuts = [t for t in C['notches'] if rows[r][0] < t - NOTCH_H and t < rows[r + 1][0]]
        for k in range(8):
            k2 = (k + 1) % 8
            u0, u1, v0, v1 = rows[r][0], rows[r + 1][0], k * w * .5, (k + 1) * w * .5
            if cuts and k in ((7, 0, 1) if sy > 0 else (3, 4, 5)):
                notched(V, F, UV, E, [r * 8 + k, r * 8 + k2, (r + 1) * 8 + k2, (r + 1) * 8 + k], (u0, u1, v0, v1), cuts, k % 4 and (1 if k in (3, 7) else -1), v3(0, sy, 0), h)
                continue
            F.append([r * 8 + k, r * 8 + k2, (r + 1) * 8 + k2, (r + 1) * 8 + k])
            UV.append([(u0, v0), (u0, v1), (u1, v1), (u1, v0)])
            E.append(False)
    F.append(list(range(8))[::-1]); UV.append([(0, 0)] * 8); E.append(True)
    F.append([(len(rows) - 1) * 8 + k for k in range(8)]); UV.append([(q[0] * w, q[1] * w) for q in oct_(.05)]); E.append(True)
    p.add(V, F, UV, 'oak', E, tone=RNG.uniform(.4, .6))
    # turned-looking red collars
    for z in (.215, 1.042):
        p.sweep([(x, y, h + z - .012), (x, y, h + z + .012)], rect(w * 1.10, w * 1.10, .012), Y, 'red', cap=.004)
    # iron shoe
    p.sweep([(x, y, h + .001), (x, y, h + .055)], rect(w + .012, w + .012, .008), Y, 'iron', cap=.003)
    b = w / 2 + .007
    if detail:
        for d in (X, -X, Y, -Y):
            p.nail(v3(x, y, h + .028) + d * (b - .001), d, .009, .006, 6)
    # curved knees up to the beams
    for (d, sg, r) in ((X, -sx, .52), (Y, -sy, C['knee_y'])):
        d = d * sg
        path = []
        for t in np.linspace(0, math.pi / 2, 7):
            path.append(v3(x, y, top - r + .03) + d * (w / 2 - .012 + r * (1 - math.cos(t))) + Z * (r * math.sin(t)))
        ups = []
        for t in np.linspace(0, math.pi / 2, 7):
            ups.append(d * -math.cos(t) + Z * math.sin(t))
        p.sweep(path, rect(.054, .070, .009), mat='oak', ups=ups, cap=.002, jit=.0006, scale=lambda s: (1, 1 + .25 * abs(s - .5) * 2), tone=.45)
        if detail:
            for q in (path[1], path[5]):
                side = np.cross(d, Z)
                for s in (-1, 1):
                    p.lathe([(.0075, -.002), (.0075, .004), (0, .005)], 6, q + side * s * .0245, side * s, 'dark', False)
    return p


def roof_pt(face, a, t, lift=0.0):
    """Canopy surface. face 0 front(-y) 1 right 2 back 3 left; a in -1..1 along
    the eave, t 0 at the ridge and 1 at the eave."""
    rx, ry, ex = C['roof_x'], C['roof_y'], C['ridge_x']
    z = lerp(C['ridge_z'], C['eave_z'], t) - C['roof_dip'] * math.sin(math.pi * t) * (1 - .35 * t)
    if face in (0, 2):
        s = -1 if face == 0 else 1
        n = 5
        fr = ((a + 1) / 2 * n) % 1
        x, y = a * lerp(ex, rx, t), s * t * ry
        if face == 2:
            x = -x
    else:
        s = 1 if face == 1 else -1
        n = 3
        fr = ((a + 1) / 2 * n) % 1
        x, y = s * lerp(ex, rx, t), s * a * t * ry
    if C['roof'] == 'cloth':             # only cloth hangs through between the rafters
        z -= C['roof_sag'] * math.sin(math.pi * fr) * min(1, t * 1.6) * (1 - .55 * max(0, t - .6) / .4)
    nn = unit(v3(0, (-1 if face == 0 else 1) * .52, 1)) if face in (0, 2) else unit(v3((1 if face == 1 else -1) * .52, 0, 1))
    return v3(x, y, z) + nn * lift


def roof(detail=True):
    pt = C['post_top']
    px, py, pw = C['post_x'], C['post_y'], C['post_w']
    rx, ry = C['roof_x'], C['roof_y']
    f = new('Roof_Frame', (0, 0, pt))
    bz = pt + .055
    for s in (-1, 1):                    # plates end flush at the corners: running on past each other they would draw a cross over every post
        f.board((-px - .036, s * py, bz), (px + .036, s * py, bz), .095, .11, Z, 'dark', .012, 6, .0012, tone=.5)
        f.board((s * px, -py - .040, bz + .012), (s * px, py + .040, bz + .012), .088, .105, Z, 'dark', .012, 4, .001, tone=.55)
        f.board((s * C['ridge_x'], -py, bz + .02), (s * C['ridge_x'], py, bz + .02), .075, .085, Z, 'dark', .010, 2, .001)
        # king post and knees
        x = s * C['ridge_x']
        f.board((x, 0, bz + .06), (x, 0, C['ridge_z'] - .01), .075, .075, Y, 'oak', .012)
        for q in (-1, 1):
            f.board((x, q * C['king_foot'], bz + .055), (x, q * .03, bz + .30), .045, .045, X, 'oak', .007)
        f.board((x - s * .03, 0, bz + .20), (x - s * .30, 0, C['ridge_z'] - .10), .045, .045, Y, 'oak', .007)
    f.board((-C['ridge_x'], 0, C['ridge_z'] - .062), (C['ridge_x'], 0, C['ridge_z'] - .062), .060, .085, Z, 'dark', .010, 4, .001)
    if C['cart'] != 'wide':              # the posts are taller under the steeper roof, so the lanterns hang on short rods, where they hung before
        for lx in (-C['lamp_x'], C['lamp_x']):
            for s in (-1, 1):
                f.lathe([(.020, 0), (.020, .004), (.007, .010), (.0065, C['lamp_rod'] + .004), (0, C['lamp_rod'] + .004)], 8, (lx, s * py, pt + .001), -Z, 'iron', False)
    # bent rafters fan out under the cloth
    def rafter(face, a, w=.042, t=.046, t0=.0):
        # above the plate and below it they stand beside each other, never in one line across it: that would be a row of crosses
        at = py / ry if face in (0, 2) else (px - C['ridge_x']) / (rx - C['ridge_x'])
        half = .2 if face in (0, 2) else 1 / 3
        nn = roof_pt(face, a, .5, 1) - roof_pt(face, a, .5, 0)
        tone = RNG.uniform(.35, .6)
        f.sweep([roof_pt(face, a, q, -.034) for q in np.linspace(t0, at + .008, 5)], rect(w, t, .007), nn, 'oak', cap=.004, tone=tone)
        for b in ([a - half, a + half] if a == last else [a - half]):
            f.sweep([roof_pt(face, b, q, -.034) for q in np.linspace(at - .008, .985, 3)], rect(w, t, .007), nn, 'oak', cap=.004, tone=1 - tone)
    for face in (0, 2):
        last = -1 + 2 * 4 / 5
        for i in range(1, 5):
            rafter(face, -1 + 2 * i / 5)
    for face in (1, 3):
        last = -1 + 2 * 2 / 3
        for i in range(1, 3):
            rafter(face, -1 + 2 * i / 3)
    for face, a in ((0, 1), (0, -1), (2, 1), (2, -1)):
        ts = np.linspace(0, .99, 7)
        path = [roof_pt(face, a, q) + v3(0, 0, -.040) for q in ts]
        f.sweep(path, rect(.052, .052, .009), Z, 'dark', cap=.004)
    # ring at the eave
    ez = C['eave_z'] - .040
    ex_, ey_ = rx - .030, ry - .030
    cs = [(-ex_, -ey_), (ex_, -ey_), (ex_, ey_), (-ex_, ey_)]
    for i in range(4):
        a, b = cs[i], cs[(i + 1) % 4]
        f.board((*a, ez + (.0 if i % 2 else .002)), (*b, ez + (.0 if i % 2 else .002)), .040, .046, Z, 'dark', .008, 8, .001)

    rise = cloth(detail) if C['roof'] == 'cloth' else getattr(roofs, C['roof'])(new, roof_pt)
    finials(rise)


def cloth(detail=True):
    rx, ry = C['roof_x'], C['roof_y']
    c = new('Canopy_Top', (0, 0, C['eave_z']))
    for face in range(4):
        L = (lambda t: lerp(C['ridge_x'], rx, t)) if face in (0, 2) else (lambda t: t * ry)
        nu, nv = (30, 9) if face in (0, 2) else (18, 9)
        slope = 1.36
        def fn(u, v, face=face):
            t = lerp(0.0, 1.0, v)
            q = roof_pt(face, u * 2 - 1, t, .006)
            return q
        off = face * 7.0
        def uvf(u, v, face=face, L=L):
            return ((u * 2 - 1) * L(v) + face * 10.0 + 5.0, v * slope + 2.0)
        # flip so the normal looks outward
        holes = []
        for side, al, m, w, h, p in HOLES:
            if side == face:
                ring = []
                for k in range(13):
                    th = 2 * math.pi * k / 13
                    r = tear(th, p) * (1.12 if k % 2 else .86)
                    x, t = al + w * r * math.cos(th), (m + h * r * math.sin(th)) / SLOPE
                    ring.append(((x / L(t) * (1 if face in (0, 1) else -1) + 1) / 2, 1 - t))
                holes.append(ring)
        c.cloth(lambda u, v, f=fn: f(u, 1 - v), nu, nv, .007, 'canvas', lambda u, v, g=uvf: g(u, 1 - v), True, seed=.31 + face * .13, holes=holes)
    # rolled hems along hips and ridge
    for face, a in ((0, 1), (0, -1), (2, 1), (2, -1)):
        path = [roof_pt(face, a, q) + v3(0, 0, .010) for q in np.linspace(0, 1.005, 9)]
        c.sweep(path, ngon(.014, 6), Z, 'red_cloth', smooth=True, cap=.003)
    c.sweep([(-C['ridge_x'], 0, C['ridge_z'] + .010), (0, 0, C['ridge_z'] + .008), (C['ridge_x'], 0, C['ridge_z'] + .010)], ngon(.017, 6), Z, 'red_cloth', smooth=True, cap=.003)

    # scalloped edge
    vl = new('Canopy_Valance', (0, 0, C['eave_z']))
    drop = C['valance']
    runs = [(cs_a, cs_b) for cs_a, cs_b in zip([(-rx, -ry), (rx, -ry), (rx, ry), (-rx, ry)], [(rx, -ry), (rx, ry), (-rx, ry), (-rx, -ry)])]
    for k, (a, b) in enumerate(runs):
        a, b = np.array(a), np.array(b)
        L = np.linalg.norm(b - a)
        d = (b - a) / L
        out = v3(d[1], -d[0], 0)
        n = max(3, round(L / C['scallop']))
        nu = n * 6
        ph = RNG.uniform(0, 6)
        def fn(u, v, a=a, d=d, L=L, out=out, n=n, ph=ph):
            s = u * L
            fr = (u * n) % 1.0
            if u >= 1:
                fr = 0.0
            sc = math.sin(math.pi * fr) ** .55
            dz = lerp(.62, 1.0, sc) * drop
            edge = min(1, 8 * min(u, 1 - u) * L / .4)
            wav = (.020 * math.sin(math.pi * fr) + .010 * math.sin(s * 5.1 + ph)) * v * edge + .012 * v
            q = v3(a[0] + d[0] * s, a[1] + d[1] * s, C['eave_z'] + .004 - dz * v)
            # at the corners the cloth reaches out sideways too, so it closes with its neighbour
            side = max(0, 1 - s / .10) * -1 + max(0, 1 - (L - s) / .10)
            return q + (out + v3(d[0], d[1], 0) * side) * (.006 + wav)
        vl.cloth(lambda u, v, f=fn: f(u, 1 - v), nu, 5, .008, 'valance',
                 lambda u, v, L=L, n=n, k=k: (u * n + k * 20.0, 1 - v), True, seed=.2 + k * .17)
        # rope that ties the edge to the ring
        path = [v3(a[0] + d[0] * s, a[1] + d[1] * s, C['eave_z'] + .012) + out * .012 for s in np.linspace(-.006, L + .006, 2)]
        vl.sweep(path, ngon(.013, 6), Z, 'rope', smooth=True, cap=.002)

    return 0


def finials(rise):
    """Turned finials with an iron spike and pennant; rise: how much the roof stands above its frame."""
    for s, nm in ((-1, 'Finial_Left'), (1, 'Finial_Right')):
        x = s * C['ridge_x']
        z = C['ridge_z'] + .012 + rise
        q = new(nm, (x, 0, z))
        q.lathe([(.060, -.012), (.060, .012), (.034, .026), (.026, .046), (.040, .062), (.062, .092), (.064, .116), (.048, .148), (.022, .172), (.016, .190), (0, .192)],
                12, (x, 0, z), Z, 'red', True)
        q.lathe([(.029, .040), (.033, .044), (.033, .052), (.029, .056)], 12, (x, 0, z), Z, 'brass', True)
        q.lathe([(.011, .180), (.010, .43), (0, .462)], 6, (x, 0, z), Z, 'iron', False)
        def fl(u, v, s=s, x=x, z=z):
            w = lerp(.055, .008, u ** 1.0)
            return v3(x + .006 + u * .27, .018 * math.sin(u * 7 + s) * u ** .5, z + .355 - u * .03 + (v - .5) * 2 * w)
        q.cloth(fl, 8, 2, .004, 'red_cloth', lambda u, v: (u * .3, v * .1))


def handles(detail=True):
    p = new('Push_Handles', (-C['body_x'], 0, .74))
    bx, hy, ht, bar = C['body_x'], C['handle_y'], C['handle_tip'], C['handle_bar']
    for s in (-1, 1):
        path = [(-bx + .02, s * hy, .700), (-bx - .16, s * hy, .715), (-bx - .36, s * lerp(hy, ht, 1 / 6), .765), (-bx - .54, s * lerp(hy, ht, .5), .842), (-bx - .70, s * lerp(hy, ht, 5 / 6), .900), (-bx - .84, s * ht, .920)]
        p.sweep(path, ngon(1, 8, rot=math.pi / 8), Z, 'oak', scale=lambda t: (lerp(.034, .024, t), lerp(.034, .024, t)), cap=.004, jit=.0008, smooth=False, tone=.55)
        # iron holder on the body
        p.strap([(-bx - .004, s * hy, .600), (-bx - .004, s * hy, .800)], .075, .008, X * -1)
        p.ring((-bx - .030, s * hy, .702), X, .036, .007, 12, 4)
        p.ring((-bx - .10, s * hy, .710), X, .0345, .006, 12, 4)
        if detail:
            for z in (.62, .642, .762, .784):
                p.nail((-bx - .008, s * hy + (.018 if z in (.62, .784) else -.018), z), -X, .008)
        # knob
        p.lathe([(.022, 0), (.028, .008), (.032, .022), (.026, .036), (0, .042)], 8, (-bx - .835, s * ht, .920), (-1, 0, .12), 'oak', True)
    p.sweep([(-bx - .76, -bar, .912), (-bx - .76, 0, .914), (-bx - .76, bar, .912)], ngon(.021, 8), Z, 'oak', cap=.004)
    # leather grip wound round the bar
    for i in range(15):
        y = -.17 + i * .0243
        p.lathe([(.0225, -.012), (.0265, -.005), (.0265, .005), (.0225, .012)], 8, (-bx - .76, y, .9135), Y, 'leather', True, seed=.4 + (i % 3) * .1)


def catch(i, sx, sy, detail=True):
    """What holds the roof up: an iron tongue on the counter, at the foot of each post on the side of the cart's middle. It lies on its block and in
    a notch of the post, and tips up when the post rises. It only comes from one side: a pin through the post would draw a cross."""
    x, z, d = sx * C['post_x'], C['counter_h'] + C['notches'][0] - .008, v3(0, sy, 0)
    y = sy * (C['post_y'] - C['post_w'] / 2 - CATCH[0])
    o = v3(x, y, z)
    f = new(f'Counter_Frame_Catch_{i + 1}', (x, y, C['counter_h']))
    f.board((x, y - sy * .026, C['counter_h'] + .003), (x, y + sy * .034, C['counter_h'] + .003), .060, .006, Z, 'iron', .0015)
    f.board((x, y + sy * .023, C['counter_h'] + .004), (x, y + sy * .023, z - .0075), .020, .030, X, 'iron', .003)      # the block that carries it
    for s in (-1, 1):                    # two cheeks hold its pin. They end with the top of the tongue: a tongue across a taller cheek would draw a cross
        f.board((x + s * .0165, y, C['counter_h'] + .004), (x + s * .0165, y, z + .007), .030, .007, X * s, 'iron', .002)
    f.lathe([(.007, 0), (.006, .003), (0, .004)], 8, (x + .020, y, z), X, 'iron', False)
    if detail:
        for s in (-1, 1):
            f.nail((x + s * .0235, y - sy * .019, C['counter_h'] + .006), Z, .005, .003, 6)
    t = new(f'Catch_{i + 1}', o)
    tip = CATCH[0] + CATCH[1]
    pts = [(-.034, -.026), (-.026, -.028), (-.010, -.009), (.004, -.007), (tip - .010, -.007), (tip, .001), (tip, .007), (-.010, .007), (-.020, .001)]      # a thumb on its tail tips it
    t.prism(pts, .024, o, d, Z, 'iron', .002)


def irons(detail=True):
    """For the road. Under the floor four rings in which the horse's two poles lie while the cart stands; in front two forks, open above, in which their ends lie
    while it pulls."""
    p = new('Body_Irons', (0, 0, C['body_z0']))
    for x, y, z in LOOPS():
        r = C['loop_r'] + .007
        p.ring((x, y, z), X, r, .007, 16, 8)
        axle = C['small_r'] if x < 0 else C['big_r']
        p.board((x, y, z + r), (x, y, axle - .0465), .030, .008, X, 'iron', .0015)
        p.board((x - .036, y, axle - .0505), (x + .024, y, axle - .0505), .044, .007, Z, 'iron', .0015)
    for x, y, z in HOLDERS():
        r, wall = C['holder_r'] + .005, -C['body_x'] + .029
        path = [(x, y - r, z + .040)] + [(x, y - r * math.cos(t), z - r * math.sin(t)) for t in np.linspace(0, math.pi, 7)] + [(x, y + r, z + .040)]
        p.sweep(path, rect(.032, .010, .0015), Y, 'iron', cap=.0015, ups=[v3(0, -math.cos(t), -math.sin(t)) for t in (0, *np.linspace(0, math.pi, 7), math.pi)])
        low = z - r - .012
        p.board((wall + .003, y, z - .160), (wall + .003, y, z + .010), .040, .008, X, 'iron', .0015)
        p.board((wall, y, low), (x - .016, y, low), .026, .016, Z, 'iron', .003)
        p.board((wall, y, z - .140), (x + .070, y, low - .006), .022, .012, Z, 'iron', .002)
        if detail:
            for q in (-.148, -.092, -.002):
                p.nail((wall - .001, y + .010 * (1 if q > -.1 else -1), z + q), -X, .007, .004, 6)


def LOOPS():
    return [(x, s * C['pole_y'], C['pole_z']) for x in C['loop_x'] for s in (1, -1)]


def HOLDERS():
    return [(-C['holder_x'], s * C['holder_y'], C['holder_z']) for s in (1, -1)]


def chocks():
    """Wedges whose sloped face follows the curve of the big wheels."""
    for s, nm in ((-1, 'Wheel_Chock_Front'), (1, 'Wheel_Chock_Back')):
        R, x0 = C['big_r'], C['big_x'] + .125
        p = new(nm, (x0 + .10, s * C['wheel_y'], 0))
        rim = lambda o: max(.012, R - math.sqrt(R * R - (.125 + o) ** 2) - .004)
        pts = [(0, 0), (.215, 0), (.215, .085), (.190, .112), (.165, rim(.165))] + [(o, rim(o)) for o in (.12, .08, .04, 0)]
        p.prism(pts, .085, (x0, s * C['wheel_y'], .001), X, Z, 'oak', .004)
        p.ring((x0 + .222, s * C['wheel_y'], .050), Y, .022, .0045, 12, 5, 'rope')


def build(detail=True):
    parts.clear()
    RNG.seed(C['seed'])
    body(detail)
    undercarriage(detail)
    bays = counter(detail)
    for i, (sx, sy) in enumerate(((-1, -1), (1, -1), (-1, 1), (1, 1))):
        post(i, sx, sy, detail)
    st = RNG.getstate()                  # so that another roof changes nothing below it
    roof(detail)
    RNG.setstate(st)
    for s in (-1, 1):
        n = 'Front' if s < 0 else 'Back'
        guard(C['big_x'], C['big_r'], s, 'Guard_Big_' + n, detail)
        guard(C['small_x'], C['small_r'], s, 'Guard_Small_' + n, detail)
    handles(detail)
    chocks()
    big = wheel('Wheel_Big', C['big_r'], C['big_spokes'], detail)
    small = wheel('Wheel_Small', C['small_r'], C['small_spokes'], detail)
    if C['notches']:                     # last, so that everything before it stays as it was
        irons(detail)
        for i, (sx, sy) in enumerate(((-1, 1), (-1, -1), (1, 1), (1, -1))):      # in the order of `posts` in thin.json
            catch(i, sx, sy, detail)
    placed = []
    for w, x, r, nm in ((big, C['big_x'], C['big_r'], 'Wheel_Big'), (small, C['small_x'], C['small_r'], 'Wheel_Small')):
        placed.append((w, nm + '_Front', (x, -C['wheel_y'], r), math.pi, .13))
        placed.append((w, nm + '_Back', (x, C['wheel_y'], r), 0.0, .31))
    return parts, placed, bays
