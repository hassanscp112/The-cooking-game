# The second half of rainforest.py (it runs in there): what grows in the shade, what hangs and climbs, water, what lies where, and writing it all.
B = CELLS_ = rp.CELLS
under = {}
gg = lambda s_: np.random.default_rng(s_)


def plant(name, make, seeds, paint='under', off=100):
    """make(l, g, plain): fills a Leafage; plain 0, 1: the finer and the plainer one"""
    for i_, s_ in enumerate(seeds):
        for j in (0, 1):
            l = Leafage()
            make(l, gg(s_), j)
            v, n, t, c, uv = l.got()
            land.shape('%s%d_%d' % (name, i_, j), v, n, t, paint, c, uv, kind=True)
    under[name] = len(seeds)


def fern(l, g, p_):
    ring(l, g, 6 if p_ else 9, (0, .02, 0), 1.05, .34 * (1.35 if p_ else 1), B['fern'], (.35, 1.15), 1.35, 2 if p_ else 3, fold=0 if p_ else .22)


def nest(l, g, p_):                                            # a nest fern: a bowl of straps that catches falling leaves
    ring(l, g, 7 if p_ else 12, (0, 0, 0), 1.0, .24 * (1.4 if p_ else 1), B['strap'], (.45, 1.2), .9, 2, fold=0 if p_ else .25)


def treefern(l, g, p_):
    ring(l, g, 6 if p_ else 10, (0, 2.6, 0), 2.1, .85 * (1.3 if p_ else 1), B['treefern'], (.12, .85), 1.15, 2 if p_ else 3, fold=0 if p_ else .12)
    u0, v0, u1, v1 = B['threads']
    pts = np.array([[0, -.2, 0], [.05, 1.2, .02], [0, 2.7, 0]])
    v, n, t = rp.tube(pts, [.16, .10, .11], 4 if p_ else 6)
    m = len(v) // 3
    uv = np.stack([u0 + (u1 - u0) * (.3 + .4 * (np.arange(len(v)) % m) / m), np.full(len(v), v0 + .10 * (v1 - v0))], 1)
    l.raw(v, n, uv, np.tile([.7, 0, 0, 1.], (len(v), 1)), t)


def fanpalm(l, g, p_):
    stalked(l, g, 5 if p_ else 9, 1.9, 1.05, B['fan'], 1.0, .62, 1 if p_ else 2)


def ears(l, g, p_):
    stalked(l, g, 4 if p_ else 6, 1.35, .95, B['ear'], .82, .55, 1 if p_ else 2)


def banana(l, g, p_):
    ring(l, g, 5 if p_ else 8, (0, .25, 0), 2.5, .62 * (1.2 if p_ else 1), B['banana'], (.75, 1.35), .85, 2 if p_ else 3, fold=0 if p_ else .20)


def feather(l, g, p_):
    ring(l, g, 6 if p_ else 9, (0, .10, 0), 2.7, .95 * (1.3 if p_ else 1), B['feather'], (.55, 1.25), 1.05, 2 if p_ else 3, fold=0 if p_ else .14)


def pleated(l, g, p_):
    stalked(l, g, 4 if p_ else 8, .52, .50, B['pleated'], .95, .8, 1)


def bush(l, g, p_):
    for i_ in range(3 if p_ else 5):
        a_ = i_ * 2.39996 + g.random()
        o_ = np.array([np.cos(a_), 0, np.sin(a_)])
        s_ = g.uniform(.8, 1.15) * (1.25 if p_ else 1)
        e_ = np.cross(unit(o_ + [0, 1.1, 0]), [o_[2], 0, -o_[0]])
        l.card(o_ * .28 + [0, -.10 + .22 * (i_ % 3), 0], np.array([o_[2], 0, -o_[0]]) * .55 * s_, unit(np.array([0, 1., 0]) + o_ * .55) * 1.05 * s_, B['dark'] if i_ % 2 else B['palmate'], face=unit(o_ + [0, .9, 0]), col=(.45, .1, 0, 1), top=(1, 1, 1, 1))


def seedlings(l, g, p_):
    turn_ = g.random() * 6
    for i_ in range(2 if p_ else 3):                           # (cards never go through each other: seen from above that is a cross)
        at_, side_ = side_of(i_, 2 if p_ else 3, .44, turn_)
        l.card(at_ + [0, .02, 0], side_, (0, .62 * g.uniform(.88, 1.1), 0), B['seedlings'], face=(0, 1, 0), col=(.5, .1, 0, 1), top=(1, 1, 1, 1))


def blades(l, g, p_):
    turn_ = g.random() * 6
    for i_ in range(2 if p_ else 3):
        at_, side_ = side_of(i_, 2 if p_ else 3, .38, turn_)
        l.card(at_ + [0, .02, 0], side_, (0, .40, 0), B['blades'], face=(0, 1, 0), col=(.5, .1, 0, 1), top=(1, .8, 1, 1))


def sedge(l, g, p_):
    turn_ = g.random() * 6
    for i_ in range(2 if p_ else 3):
        at_, side_ = side_of(i_, 2 if p_ else 3, .66, turn_)
        l.card(at_ - [0, .01, 0], side_, (0, 1.05 * g.uniform(.85, 1.1), 0), B['sedge'], face=(0, 1, 0), col=(.5, .05, 0, 1), top=(1, 1, 1, 1))


def ginger(l, g, p_):                                          # torch ginger: its flowers stand on bare stalks beside the leaves
    ring(l, g, 4 if p_ else 6, (0, .1, 0), 2.3, .60, B['feather'], (.95, 1.35), .75, 2, fold=0)
    u0, v0, u1, v1 = B['torch']
    um = (u0 + u1) / 2
    for i_ in range(2 if p_ else 3):
        a_ = i_ * 2.2 + .6
        o_ = np.array([np.cos(a_), 0, np.sin(a_)]) * (.35 + .12 * i_)
        h_ = .85 + .22 * i_
        for r_, box_ in ((a_ - .95, (um, v0, u1, v1)), (a_ + .95, (um, v0, u0, v1))):      # one picture folded along its stalk: from above a bent line, no cross
            e_ = np.array([np.cos(r_), 0, np.sin(r_)]) * .0575
            l.card(o_ + e_, e_, (0, h_, 0), box_, face=(0, .6, .8), col=(.7, .1, 0, 1), top=(1, .3, 1, 1))


def litter(l, g, p_):                                          # single big leaves that have come down, lying on the ground
    for i_ in range(2 if p_ else 4):
        a_, r_ = g.random() * 6.28, .18 + .32 * g.random()
        c_, s_ = np.cos(a_), np.sin(a_)
        x_ = np.array([c_, .05 * g.normal(), s_]) * .19
        y_ = np.array([-s_, .10 * g.normal(), c_]) * .34
        m_ = np.array([np.cos(i_ * 2.4) * r_, .035, np.sin(i_ * 2.4) * r_])
        l.card(m_ - y_ / 2, x_, y_, B['fallen'], face=(0, 1, 0), col=(.9, 0, 0, 1), top=(1, 0, 0, 1))


def jugs(l, g, p_):
    ring(l, g, 5 if p_ else 7, (0, .05, 0), .72, .17, B['strap'], (.35, .8), 1.0, 2, fold=0)
    for i_ in range(2 if p_ else 4):
        a_ = i_ * 2.39996 + .5
        v, n, uv, c, t = rp.jug(g.uniform(.34, .50), g.uniform(.19, .26), 5 if p_ else 8)
        c_, s_ = np.cos(a_), np.sin(a_)
        r_ = np.array([[c_, 0, s_], [0, 1, 0], [-s_, 0, c_]])
        u0, v0, u1, v1 = B['skin']
        o_ = np.array([s_, 0, c_]) * g.uniform(.42, .62)
        l.raw(v @ r_.T + o_, n @ r_.T, np.stack([u0 + (u1 - u0) * uv[:, 0], v0 + (v1 - v0) * uv[:, 1]], 1), c, t)


plant('fern', fern, (1, 2))
plant('treefern', treefern, (3, 4))
plant('fanpalm', fanpalm, (5, 6))
plant('ears', ears, (7, 8))
plant('banana', banana, (9,))
plant('feather', feather, (10, 11))
plant('pleated', pleated, (12,))
plant('bush', bush, (13, 14, 15))
plant('seedlings', seedlings, (16, 17), 'low')
plant('blades', blades, (18,), 'low')
plant('sedge', sedge, (19,))
plant('ginger', ginger, (20,))
plant('litter', litter, (21, 22), 'low')
plant('jugs', jugs, (23, 24), 'lone_leaves')
plant('nest', nest, (25, 26), 'lone_leaves')

# ------------------------------------------------------------ where they grow
dry_ = step(.5, 1.2, wet) * (1 - things.mask(q)) * step(1.5, 4, np.abs(scarp + 3))
seen_ = 1 - np.exp(-(np.linalg.norm(q - [-8, 19.], axis=-1) / 5.5) ** 4) - np.exp(-(np.linalg.norm(q - [-13, -2.], axis=-1) / 4.) ** 4)      # one sees the bridge
dry_ = dry_ * np.clip(.12 + seen_, 0, 1)
lookout = np.linalg.norm(q - LOOK, axis=-1)
near_way = step(70, 26, d)
patch = lambda long_, s_, a_=-.05, b_=.35: step(a_, b_, noise(q, long_, s_, 3))
light_ = np.clip(sky * 1.2 + ndimage.gaussian_filter(open_, 3 / CELL_NEAR), 0, 1)
GROW = {                                                       # gap, how likely, smallest and biggest, seen up to
    'fern': (1.5, step(1.75, 2.7, d) * dry_ * (.42 + .58 * patch(17, 101)) * (.10 + .90 * near_way), .60, 1.55, (8, 32)),
    'treefern': (7.5, step(2.9, 4.4, d) * dry_ * (.25 + .7 * patch(40, 102)) * near_way, .75, 1.45, (16, 52)),
    'fanpalm': (5.0, step(2.5, 3.6, d) * dry_ * patch(34, 103, .02, .35) * near_way, .7, 1.45, (15, 46)),
    'ears': (2.6, step(2.0, 2.9, d) * dry_ * np.clip(patch(26, 104, .12, .4) + .8 * step(5, 1.5, wet), 0, 1) * near_way, .7, 1.7, (14, 40)),
    'banana': (6., step(2.9, 4.2, d) * dry_ * light_ * patch(48, 105, .0, .3) * near_way, .8, 1.35, (16, 55)),
    'feather': (4.6, step(2.8, 4.2, d) * dry_ * (.25 + .65 * patch(30, 106)) * near_way, .55, 1.35, (15, 48)),
    'pleated': (1.3, step(1.7, 2.3, d) * dry_ * patch(15, 107, .16, .4) * step(40, 16, d), .7, 1.4, (11, 26)),
    'bush': (2.7, step(2.0, 3.0, d) * dry_ * (.32 + .6 * patch(21, 108)) * (.25 + .75 * near_way), .7, 1.7, (14, 44)),
    'seedlings': (1.05, step(1.35, 1.9, d) * dry_ * (.10 + .50 * patch(11, 109)) * step(44, 18, d), .7, 1.7, (10, 24)),
    'blades': (.75, (step(1.1, 1.5, d) * step(3.2, 2.0, d) * .55 + .8 * light_ * step(1.3, 2., d)) * dry_ * step(30, 16, d) * patch(7, 110, -.2, .3), .6, 1.4, (9, 20)),
    'sedge': (1.0, step(1.8, 2.6, d) * step(-.35, .1, wet) * step(1.9, .7, wet) * patch(10, 111, -.05, .25) * (X < 40) * near_way, .6, 1.25, (14, 40)),
    'ginger': (9., step(2.7, 3.6, d) * dry_ * step(9, 4, d) * .55, .8, 1.15, (16, 46)),
    'litter': (1.25, step(.9, 1.4, d) * dry_ * .55 * step(34, 14, d), .6, 1.3, (8, 20)),
}
g = np.random.default_rng(77)
big_, stand_ = [], []
for k_, (name, (gap_, how_, a_, b_, until_)) in enumerate(GROW.items()):
    pl = strew(NEAR - 10, gap_, np.clip(how_, 0, 1), 200 + k_, 1.3, over=NEAR - 10)
    pl = pl[apart(pl, 1.7 if name in ('litter', 'seedlings', 'blades') else 2.4)]
    if name in ('treefern', 'banana', 'feather', 'fanpalm') and stand_:       # two big ones do not grow through each other
        o_ = np.concatenate(stand_)
        pl = pl[np.linalg.norm(pl[:, None] - o_[None], axis=-1).min(1) > 1.9]
    if name in ('treefern', 'banana', 'feather', 'fanpalm'):
        stand_.append(pl)
    kk_ = g.integers(0, under[name], len(pl))
    sz_ = a_ + (b_ - a_) * g.random(len(pl)) ** 1.5
    low_ = at(np.exp(-(lookout / 17) ** 4), pl, NEAR)
    sz_ *= 1 - .55 * low_
    big_.append((name, len(pl)))
    for i in range(under[name]):
        m = kk_ == i
        land.crowd('%s%d' % (name, i), up(pl[m], -.03), [['%s%d_%d' % (name, i, j)] for j in (0, 1)], list(until_), sz_[m], seed=300 + 7 * k_ + i, cell=8 if until_[0] < 12 else 12)
say(big_)

# on the ledges: whatever finds a hold there
led, chn = solid['ledge'], solid['channel']
ok = (chn < .05) & (at(d, led[:, [0, 2]], NEAR) > 3)
led = led[ok]
led = led[g.permutation(len(led))]


def thin_out(p_, gap_):
    keep = rp.np.zeros(len(p_), bool)
    got = np.zeros((0, 3))
    for i_, a_ in enumerate(p_):
        if not len(got) or np.linalg.norm(got - a_, axis=1).min() > gap_:
            keep[i_] = True
            got = np.concatenate([got, a_[None]])
    return p_[keep]


led1 = thin_out(led[:2600], 1.35)
third = np.arange(len(led1)) % 7
for nm, ids, a_, b_, un in (('fern0', (0, 1, 2), .5, 1.15, (16, 46)), ('bush1', (3,), .6, 1.2, (16, 60)), ('nest0', (4,), .6, 1.1, (16, 46)), ('ears0', (5,), .5, .95, (16, 46)), ('treefern0', (6,), .5, .9, (18, 80))):
    m = np.isin(third, ids)
    land.crowd('on_ledge_' + nm, led1[m] - [0, .04, 0], [[nm + '_0'], [nm + '_1']], list(un), g.uniform(a_, b_, m.sum()), seed=400, cell=24)

# ------------------------------------------------------------ what sits on trunks and climbs them
near_t = (at(d, places, NEAR) < 42)
nests, sleeves = [], {i: [] for i in range(4)}
rt = [lambda y, o=o: o for o in range(4)]
RAD = [(1.25, 6.0), (.92, 3.6), (.74, 3.3), (1.55, 7.4)]
for i_ in np.nonzero(near_t)[0]:
    r_, hg = RAD[kind[i_]]
    s_ = size[i_]
    y0 = hg * 1.2
    rr = lambda y: r_ * (.62 + .38 * np.exp(-y / (hg * 1.6))) * (1 - .30 * y / 50)
    if g.random() < .60:
        for _ in range(g.integers(1, 4)):
            y, a_ = g.uniform(y0 * .8, y0 + 11), g.random() * 6.28
            nests.append([*(feet[i_] + np.array([np.cos(a_) * (rr(y) + .02), y, np.sin(a_) * (rr(y) + .02)]) * s_), g.uniform(.8, 1.7)])
    if g.random() < .55 and i_ >= 0:
        sleeves[kind[i_]].append(i_)
nests = np.array(nests)
for i in range(2):
    m = np.arange(len(nests)) % 2 == i
    land.crowd('nests%d' % i, nests[m, :3], [['nest%d_0' % i], ['nest%d_1' % i]], [20, 60], nests[m, 3], seed=410 + i, cell=16)
for i in range(4):
    r_, hg = RAD[i]
    for j in (0, 1):
        l = Leafage()
        g3 = gg(500 + i)
        m_ = 9 if j else 17
        for k_ in range(m_):
            y = hg * 1.05 + 9. * (k_ + .3) / m_
            a_ = k_ * 2.39996 * .55 + g3.normal(0, .3)
            o_ = np.array([np.cos(a_), 0, np.sin(a_)])
            rr = r_ * (.62 + .38 * np.exp(-y / (hg * 1.6))) * (1 - .30 * y / 50)
            s_ = g3.uniform(.8, 1.15) * (1.4 if j else 1)
            l.card(o_ * (rr + .07) + [0, y + .6 * s_, 0], np.array([o_[2], 0, -o_[0]]) * .72 * s_, np.array([0, -1.5 * s_, 0]) + o_ * .10, B['creeper'], face=unit(o_ + [0, .5, 0]), col=(1, .15, 1, 1), top=(.7, .3, 0, 1))
        v, n, t, c, uv = l.got()
        land.shape('sleeve%d_%d' % (i, j), v, n, t, 'lone_leaves', c, uv, kind=True)
    w_ = np.array(sleeves[i], int)
    if len(w_):
        land.crowd('sleeves%d' % i, feet[w_], [['sleeve%d_0' % i], ['sleeve%d_1' % i]], [24, 70], size[w_], yaw[w_], seed=420 + i, cell=16)
say(len(nests), 'nest ferns', sum(map(len, sleeves.values())), 'climbers')

# lianas: ropes that hang down from the crowns, and some that swing from one trunk to the next
for i in range(3):
    g3 = gg(520 + i)
    for j, (m_, s_) in enumerate(((15, 5), (9, 3))):
        k_ = np.linspace(0, 1, m_)
        w_ = np.column_stack([(.42 + .10 * i) * (np.sin(k_ * (15 + 2 * i) + i) + 1.1 * np.sin(k_ * 5 + 2 * i)), 26 * k_ - .2, .50 * (np.cos(k_ * (12 - i) + 2 * i) + .8 * np.cos(k_ * 6 + i))])
        v, n, t = rp.tube(w_, (.055 + .035 * (i == 0) + .014 * np.sin(k_ * 9)) * (1.4 if j else 1), s_)
        land.shape('rope%d_%d' % (i, j), v, n, t, 'liana', np.tile([1.15, .30, 0, 1.], (len(v), 1)), kind=True)
rp_ = strew(NEAR - 20, 5.5, step(1.7, 2.4, d) * step(30, 12, d) * step(1, 2, wet) * (1 - things.mask(q)) * .22 * step(24, 34, lookout) * (scarp > 12), 24, 1.2, over=NEAR - 20)
rp_ = rp_[apart(rp_, 1.6)]
rk = g.integers(0, 3, len(rp_))
for i in range(3):
    m = rk == i
    land.crowd('ropes%d' % i, up(rp_[m]), [['rope%d_0' % i], ['rope%d_1' % i]], [13, 34], g.uniform(.8, 1.05, m.sum()), seed=430 + i, cell=16)
swing, used = [], set()
order = np.argsort(at(d, places, NEAR))
hang_at = []
for a_ in order[:90]:
    for b_ in order[:90]:
        if a_ >= b_ or a_ in used or b_ in used:
            continue
        gap_ = np.linalg.norm(places[a_] - places[b_])
        if not 8 < gap_ < 15 or len(swing) >= 16:
            continue
        ya, yb = feet[a_][1] + g.uniform(13, 18), feet[b_][1] + g.uniform(12, 17)
        pa, pb = np.array([places[a_][0], ya, places[a_][1]]), np.array([places[b_][0], yb, places[b_][1]])
        k_ = np.linspace(0, 1, 12)
        sag = gap_ * g.uniform(.38, .52)
        mid_ = pa + (pb - pa) * k_[:, None]
        mid_[:, 1] -= sag * 4 * k_ * (1 - k_)
        gr = at(near, mid_[:, [0, 2]], NEAR)
        if (mid_[:, 1] - gr).min() < 4.4:
            continue
        others = np.delete(np.arange(len(places)), [a_, b_])
        if np.linalg.norm(mid_[:, None, [0, 2]] - places[others][None], axis=-1).min() < 3.2:      # it never runs before another trunk that stands close
            continue
        used |= {a_, b_}
        r_ = g.uniform(.045, .085)
        v, n, t = rp.tube(mid_, r_ * (1 + .25 * np.sin(k_ * 17)), 5)
        swing.append((v, n, t, np.column_stack([np.full(len(v), .85), np.full(len(v), .45), 0 * v[:, 0], np.clip((v[:, 1] - at(near, v[:, [0, 2]], NEAR)) / 30, 0, 1)])))
        for m_ in range(2, 10):
            if g.random() < .75:
                hang_at.append([*(mid_[m_] - [0, .02, 0]), np.arctan2(-(pb - pa)[2], (pb - pa)[0]), g.uniform(.55, 1.15)])
if swing:
    land.shape('swings', *rp.join(*swing)[:3], 'liana_lone', rp.join(*swing)[3])
for nm, cell_, w_, h_ in (('beard0', 'moss', .55, 1.1), ('beard1', 'vines', .70, 1.9), ('beard2', 'threads', .5, 1.5)):
    l = Leafage()
    l.card((0, 0, 0), (w_, 0, 0), (0, -h_, 0), B[cell_], face=(0, .6, .8), col=(.9, .9, 0, 1), top=(.8, .05, 0, 1))
    c_ = land.shape(nm, *(lambda r: (r[0], r[1], r[2]))(l.got()), 'lone_leaves', l.got()[3], l.got()[4], kind=True)
hang_at = np.array(hang_at)
k_ = g.integers(0, 3, len(hang_at))
for i in range(3):
    m = k_ == i
    land.crowd('beards%d' % i, hang_at[m, :3], [['beard%d' % i]], [60], hang_at[m, 4], hang_at[m, 3], seed=440 + i, cell=16)
# at the gate and over the bridge they hang down thick
o_, D3, E3 = solid['gate_frame']
gate_h = []
for i in range(34):
    a_, b_ = g.uniform(-1.6, 1.6), g.uniform(-1.9, 1.9)
    gate_h.append([*(o_ + D3 * a_ + E3 * b_ + [0, 5.6 - .55 * abs(b_) + .4 * g.random(), 0]), np.arctan2(-E3[2], E3[0]) + g.normal(0, .35), g.uniform(.45, .95)])
gate_h = np.array(gate_h)
for i, nm in enumerate(('beard0', 'beard2')):
    m = np.arange(len(gate_h)) % 2 == i
    land.crowd('gate_beard%d' % i, gate_h[m, :3], [[nm]], [70], gate_h[m, 4], gate_h[m, 3], seed=450 + i, cell=32)
gn = []
for i in range(16):
    a_ = i * 2.4
    gn.append([*(o_ + (D3 * np.cos(a_) + E3 * np.sin(a_)) * 1.25 + [0, 7.6 + 5.5 * (i / 16), 0]), g.uniform(.8, 1.5)])
gn = np.array(gn)
land.crowd('gate_nests', gn[:, :3], [['nest0_0'], ['nest1_1']], [22, 70], gn[:, 3], seed=452, cell=32)
say(len(swing), 'swinging lianas', len(hang_at), 'beards', len(rp_), 'ropes')

# ------------------------------------------------------------ boulders the river has left, moss on them
for i in range(3):
    flat = np.array([1.2, .72, 1.]) * [1, 1.2, .8][i]
    f = lambda p, i=i, flat=flat: np.maximum((np.linalg.norm(p / flat, axis=-1) - 1) * .7 + .26 * noise(p, 1.3, 80 + i, 3, kind='lump'), -.45 - p[..., 1])
    v, n, t = kit.carve(f, (-2, -.5, -2), (2, 1.6, 2), .08, .015)
    c = np.stack([.4 + .6 * kit.nooks(f, v, n, .7, 4), step(.05, .6, n[:, 1] * .8 + .5 * noise(v, .6, 88, 2)) * step(-.2, .15, v[:, 1]), 0 * v[:, 0], 0 * v[:, 0] + 1], 1)
    for j, off in enumerate((.035, .11, .22)):
        t2, v2, n2, c2 = kit.thin_more(v, n, c, t, off)
        land.shape('stone%d_%d' % (i, j), v2, n2, t2, 'boulder', c2, kind=True)
st = strew(NEAR - 20, 2.1, np.clip(step(2.2, 3.4, d) * (step(2.6, .5, wet) * step(-1.8, -.2, wet) * .75 + .05 * step(3, 6, wet) * near_way) + .5 * step(-14, -5, front) * step(1.0, -1.5, front) * (np.abs(Z - 4) < 26) * (X > 5), 0, 1), 60, 1., over=NEAR - 20)
st = st[apart(st, 2.3)]
sk_ = g.choice(3, len(st))
ssz = g.uniform(.30, 1.25, len(st)) ** 1.4 * (1 + .6 * (at(front, st, NEAR) > -9) * (np.abs(st[:, 1] - 4) < 26))
base = np.where((st[:, 0] < 34) & (at(wet, st, NEAR) < 0), np.maximum(at(near, st, NEAR), POOL - .45 * ssz), at(near, st, NEAR))
for i in range(3):
    m = sk_ == i
    land.crowd('stones%d' % i, np.column_stack([st[m, 0], base[m] - .06, st[m, 1]]), [['stone%d_0' % i], ['stone%d_1' % i], ['stone%d_2' % i]], [9, 26, 80], ssz[m], seed=460 + i, cell=10)

# ------------------------------------------------------------ on the fallen giant: what lives from it. Mushrooms, some of which glow at night
for i, s_ in enumerate((3, 4)):
    for j in (0, 1):
        v, n, t, c = rp.caps(s_, 9, .24, plain=j > 0)
        land.shape('caps%d_%d' % (i, j), v, n, t, 'glow', c, kind=True)
v, n, t, c = rp.shelves(5, 5)
land.shape('shelves', v, n, t, 'shelf', c, kind=True)
lt_, ls_, ln_ = solid['log_top'], solid['log_side'], solid['log_side_n']
pk = thin_out(lt_[g.permutation(len(lt_))][:900], .62)
q3 = np.arange(len(pk)) % 6
jl_ = np.nonzero(q3 == 4)[0]
q3[jl_[3:]] = 0                                                 # three jug plants and no more: a whole row of them looks like little people
for nm, ids, a_, b_, un in (('fern1', (0, 3), .40, .85, (14, 40)), ('nest1', (1,), .45, .8, (14, 40)), ('seedlings0', (2,), .6, 1.3, (12, 26)), ('jugs0', (4,), .6, .85, (8, 15))):
    m = np.isin(q3, ids)
    land.crowd('on_log_' + nm, pk[m] - [0, .03, 0], [[nm + '_0'], [nm + '_1']], list(un), g.uniform(a_, b_, m.sum()), seed=470, cell=32)
mush = [pk[q3 == 5] - [0, .02, 0]]
ds = g.permutation(len(ls_))[:700]
sd = thin_out(ls_[ds], .9)
i_ = np.array([np.argmin(np.linalg.norm(ls_ - a_, axis=1)) for a_ in sd])
nn_ = ln_[i_]
land.crowd('shelves', sd - nn_ * .05, [['shelves']], [20], g.uniform(.8, 1.7, len(sd)), np.arctan2(nn_[:, 0], nn_[:, 2]), seed=471, cell=32)
# and at the feet of the giants and on the banks
roots = []
for i_ in np.nonzero(at(d, places, NEAR) < 26)[0]:
    for _ in range(g.integers(1, 5)):
        a_, r_ = g.random() * 6.28, RAD[kind[i_]][0] * size[i_] * g.uniform(1.5, 3.2)
        roots.append(places[i_] + [np.cos(a_) * r_, np.sin(a_) * r_])
roots = np.array(roots)
roots = roots[(at(d, roots, NEAR) > 1.7) & (at(wet, roots, NEAR) > .8)]
mush.append(up(roots, -.01))
by_way = strew(NEAR - 20, 1.15, np.clip(step(1.75, 2.0, d) * step(3.6, 2.6, d) * step(.6, 1.2, wet) * step(.10, .34, noise(q, 19, 141, 2)) * (scarp > 10), 0, 1), 61, 1.4, over=NEAR - 20)      # whole troops beside the way, where the wood is dampest
mush.append(up(by_way, -.01))
mush = np.concatenate(mush)
for i in range(2):
    m = np.arange(len(mush)) % 2 == i
    land.crowd('mushrooms%d' % i, mush[m], [['caps%d_0' % i], ['caps%d_1' % i]], [5, 17], g.uniform(1.0, 2.3, m.sum()), seed=480 + i, cell=8)
land.told['glows'] = np.round(mush, 2).tolist()
jp = np.array([[a_ + 0., b_] for a_, b_ in ((-19.5, -20.), (-41.5, -36.5))])      # only a few: standing in a row along the way they look like little people
for i in range(2):
    m = np.arange(len(jp)) % 2 == i
    land.crowd('jug_plants%d' % i, up(jp[m]), [['jugs%d_0' % i], ['jugs%d_1' % i]], [8, 15], g.uniform(.7, 1.0, m.sum()), seed=490 + i, cell=16)
say(len(st), 'boulders', len(mush), 'mushrooms', len(jp), 'jug plants')

# ------------------------------------------------------------ water: the pool with its mirror, the brook over the ledges and down to the low land, the sea
step_ = 2
qs, ws, ls, ns = q[::step_, ::step_], wet[::step_, ::step_], lev[::step_, ::step_], near[::step_, ::step_]
calm = (qs[..., 0] < 33.5) & (qs[..., 0] > -31.5) & (np.abs(qs[..., 1] - 4) < 40) & (ws < 1.3)
cell_ = calm[:-1, :-1] & calm[:-1, 1:] & calm[1:, :-1] & calm[1:, 1:]
i_ = np.arange(ws.size).reshape(ws.shape)
t = np.concatenate([np.stack([i_[:-1, :-1][cell_], i_[1:, 1:][cell_], i_[:-1, 1:][cell_]], -1), np.stack([i_[:-1, :-1][cell_], i_[1:, :-1][cell_], i_[1:, 1:][cell_]], -1)])
u, back = np.unique(t, return_inverse=True)
v = np.column_stack([qs.reshape(-1, 2)[u, 0], np.full(len(u), POOL), qs.reshape(-1, 2)[u, 1]])
fall_x = solid['rims'][0]
foam = np.exp(-((v[:, 0] - fall_x[0] + 1.2) / 3.2) ** 2) * step(fall_x[3] + 2.5, fall_x[3] - 1, np.abs(v[:, 2] - fall_x[2]))
c = np.column_stack([np.clip((POOL - ns.reshape(-1)[u]) / 1.1, 0, 1), np.clip(foam, 0, 1) * .85, 0 * u, 0 * u + 1.])
land.shape('pool', v, np.tile([0, 1., 0], (len(v), 1)), back.reshape(-1, 3), 'pool', c)


def ribbon(name, a_, b_, wide_, every=1.6):
    """the brook from a to b (metres along it) as a strip that follows its level"""
    s_ = np.arange(a_, b_, every)
    xz = np.stack([np.interp(s_, arc_s, STREAM[:, i]) for i in (0, 1)], 1)
    ds_ = unit(np.gradient(xz, axis=0))
    e_ = np.stack([-ds_[:, 1], ds_[:, 0]], 1)
    y_ = np.interp(s_, arc_s, LEVEL)
    m_ = 7
    k_ = np.linspace(-1, 1, m_)
    w_ = np.broadcast_to(wide_(s_), len(s_))
    v = np.zeros((len(s_), m_, 3))
    v[..., 0] = xz[:, None, 0] + e_[:, None, 0] * k_ * w_[:, None]
    v[..., 2] = xz[:, None, 1] + e_[:, None, 1] * k_ * w_[:, None]
    v[..., 1] = y_[:, None]
    deep_ = np.clip((v[..., 1] - at(near, v[..., [0, 2]], NEAR)) / .8, 0, 1)
    slope_ = np.clip(np.abs(np.gradient(y_, s_)) * 5, 0, 1)[:, None] * np.ones(m_)
    ix = np.arange(len(s_) * m_).reshape(len(s_), m_)
    t = np.concatenate([np.stack([ix[:-1, :-1], ix[1:, 1:], ix[:-1, 1:]], -1).reshape(-1, 3), np.stack([ix[:-1, :-1], ix[1:, :-1], ix[1:, 1:]], -1).reshape(-1, 3)])
    vv = v.reshape(-1, 3)
    w3 = np.cross(vv[t[:, 1]] - vv[t[:, 0]], vv[t[:, 2]] - vv[t[:, 0]])[:, 1]
    t[w3 < 0] = t[w3 < 0][:, ::-1]
    uv = np.stack([np.broadcast_to(k_ * w_[:, None], v.shape[:2]), np.broadcast_to(s_[:, None], v.shape[:2])], -1)
    land.shape(name, vv, np.tile([0, 1., 0], (len(vv), 1)), t, 'brook', np.column_stack([deep_.ravel(), slope_.ravel(), 0 * deep_.ravel(), 0 * deep_.ravel() + 1]), uv.reshape(-1, 2))


wl = lambda s_: np.interp(s_, arc_s, 2.6 + .9 * noise(np.stack([arc_s, 0 * arc_s], -1), 22, 48, 2)) + .9
x_s = lambda x_: arc_s[np.argmin(np.abs(STREAM[:, 0] - x_))]
ribbon('brook_low', x_s(-30.5), arc_s[-1], wl)
ribbon('brook_top', x_s(240), x_s(48.4), lambda s_: np.minimum(wl(s_), 3.4))
ribbon('brook_mid', x_s(48.6), x_s(38.6), lambda s_: 4.2 + 0 * s_, 1.)
ribbon('brook_edge', x_s(39.4), x_s(29.6), lambda s_: 6.4 + 0 * s_, 1.)
sx = np.concatenate([[-9000, -5000, -3400], np.linspace(-2600, -600, 26)])
sz = np.concatenate([[-9000, -5000, -3000], np.linspace(-2200, 2200, 23), [3000, 5000, 9000]])
gx, gz = np.meshgrid(sx, sz)
v = np.stack([gx.ravel(), 0 * gx.ravel(), gz.ravel()], 1)
i_ = np.arange(gx.size).reshape(gx.shape)
t = np.concatenate([np.stack([i_[:-1, :-1], i_[1:, 1:], i_[:-1, 1:]], -1).reshape(-1, 3), np.stack([i_[:-1, :-1], i_[1:, :-1], i_[1:, 1:]], -1).reshape(-1, 3)])
inside = (np.abs(v[:, 0]) < 2040) & (np.abs(v[:, 2]) < 2040)
sd_ = np.where(inside, np.clip(-at(far, v[:, [0, 2]], FAR) / 9, 0, 1), 1.)
land.shape('sea', v, np.tile([0, 1., 0], (len(v), 1)), t, 'sea', np.column_stack([sd_, 0 * sd_, 0 * sd_, 0 * sd_ + 1]))
say('water')

# ------------------------------------------------------------ what lies where
slope = lambda h, c: np.hypot(*np.gradient(h, c))
sf = slope(ndimage.gaussian_filter(far, 1), CELL_FAR)
coast = np.exp(-((far - .8) / 1.6) ** 2) * (x < -500)
lies_far = np.dstack([step(.2, .5, noise(p, 60, 121, 3)) * .5 * (np.hypot(x, z) < 420), 0 * far, 1 - np.clip(coast * 1.5, 0, 1), np.clip(coast * 1.6, 0, 1)])
trod = step(1.75, .85, d) * (.80 + .5 * noise(q, 6, 122, 3))
rut = np.exp(-((d - .74) / .24) ** 2) * (.55 + .7 * noise(q, 7, 123, 3)) * step(12, 6, wet * 0 + 7)
bank = step(3.2, .4, wet) * step(-1.5, 0, wet)
red = np.clip(trod + .75 * step(.18, .48, noise(q, 13, 124, 3)) * step(16, 4, d) + .7 * step(.35, .8, slope(ndimage.gaussian_filter(near, 1), CELL_NEAR)), 0, 1)
down = step(-12, -20, scarp)                                    # under the lower trees everything is green, one sees it only from above
lies_near = np.dstack([red * (1 - down), np.clip(rut * step(.5, 0, np.abs(noise(q, 30, 125, 2))) + .85 * bank, 0, 1),
                       np.clip(.62 * step(.05, .45, noise(q, 7, 126, 4) + .12 * step(6, 1, wet) + .05 * light_) * step(1.3, 2.3, d) + .45 * step(.95, 1.4, d) * step(2.4, 1.7, d) * step(0, .3, noise(q, 5, 127, 2)) + down, 0, 1),
                       np.clip(step(.25, -.45, wet), 0, 1)])
dark_n = np.ones_like(near)
for (a_, b_), k_, s_ in zip(places, kind, size):
    r_ = RAD[k_][0] * s_ * 2.6 / CELL_NEAR
    cx, cz = (a_ / NEAR + .5) * (N - 1), (b_ / NEAR + .5) * (N - 1)
    m_ = int(r_ * 2.2)
    i0, i1, j0, j1 = int(max(cz - m_, 0)), int(min(cz + m_, N)), int(max(cx - m_, 0)), int(min(cx + m_, N))
    if i0 < i1 and j0 < j1:
        zz, xx = np.mgrid[i0:i1, j0:j1]
        dark_n[i0:i1, j0:j1] *= 1 - .50 * np.exp(-((zz - cz) ** 2 + (xx - cx) ** 2) / r_ ** 2)
reach = np.maximum(np.hypot(x, z) - 60, 40)
land.ground(far, near, .0085 * reach * np.where(far < -2, 30, 1) * np.where(x > 1500, 2, 1), np.clip(.028 + .011 * np.maximum(d - 3, 0), .028, .75) * np.where(wet < -1.5, 5, 1))
say('triangles', land.tris['near'], land.tris['far'])
top_far = far.copy()
stamp(top_far, far, FAR, fp, fs * sizes[fk] * .8 + (fk > 4) * 8, np.where(fk > 5, 26., 18.))
land.pictures(far, near, lies_far, lies_near, top_far, None, dark_near=dark_n)
say('shade')

clouds.puffs(land.file('puffs.png'), low=1000, high=1500, cover=.55, long=1300, flat=.45, seed=37, dense=.010)
land.png_import('puffs.png')
clouds.horizon(land.file('horizon.png'), [(.92, .050, 6, .9), (.72, .042, 7, .8), (.5, .030, 9, .6)], 29, 9.)
land.png_import('horizon.png')
hz = np.asarray(Image.open(land.file('horizon.png'))).copy()          # over the sea in the west there is nothing behind the edge of the world
sink = step(.33, .40, np.arange(2048) / 2048) * step(.68, .61, np.arange(2048) / 2048)
for i_ in np.nonzero(sink > 0)[0]:
    k_ = int(round(sink[i_] * 90))
    hz[k_:, i_] = hz[:len(hz) - k_, i_].copy()
    hz[:k_, i_] = 0
Image.fromarray(hz, 'RGBA').save(land.file('horizon.png'))
land.told['water'] = POOL
veils = []
for i_, (a_, b_, w_, h_, th_) in enumerate(((27, 3, 13, 5.5, .62), (25.5, 7, 10, 4.5, .55), (37.5, 5, 6, 2.6, .40), (47.5, 8, 5, 2.4, .40))):
    veils.append([a_, (POOL if a_ < 30 else (32 if a_ < 40 else 38)) + h_ * .30, b_, w_, h_, (i_ * .37) % 1, th_, 1 if i_ == 0 else 0])
g = np.random.default_rng(90)
for i_ in range(26):                                           # morning mist over the low land's crowns
    a_, b_ = g.uniform(-900, -270), g.uniform(-620, 460)
    w_ = g.uniform(130, 330)
    veils.append([a_, max(at(far, np.array([[a_, b_]]), FAR)[0], 0) + g.uniform(24, 40), b_, w_, w_ * g.uniform(.10, .20), g.random(), g.uniform(.45, .85), 0])
land.told['veils'] = np.round(np.array(veils, float), 2).tolist()
for name, (a_, b_) in dict(way=(41, 190), eye=(39, 172), gate=(40, 146), bridge=(-5, 22), pool=(-3, -4), look=(LOOK[0] + 2, LOOK[1])).items():
    land.told['spots'][name] = [a_, h_at(a_, b_), b_]
land.told['line'] = np.round(np.column_stack([WAY[:, 0], at(near, WAY, NEAR), WAY[:, 1]]), 2).tolist()
land.save(solid['walk'])
say('done')
