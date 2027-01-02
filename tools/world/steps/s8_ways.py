"""The ways that animals take through the year: herds, birds, salmon. Used by s8_life for life.json.

Herds: grass grows with warmth and water, old grass is tough, snow hides it (packed hard by the wind in the open, soft in the woods). A herd belongs to a region and stands, each month, where the region's food is best; its way is the middle of that, month after month. Nobody tells it where to go. Walls of sea, ice and forest hold, because the region is spread over the land like heat in a plate. Close to the models that found the wildebeest of the Serengeti (Holdo 2009: herds look 80 km and more around them for young green grass) and the green wave of deer (Merkle 2016).
Three ways of living: northern herds (tundra, and woods with lichen in winter), dry herds (steppe, desert), warm herds (savanna, wet plains).
Birds: a land with a hard season has more food in its good season than those that stay there can eat. Travellers live on that gap: they breed in one and spend the winter in another, far enough to be fed and no farther (Somveille 2018). Big soaring birds need warm air that rises from land, so they go round the sea and cross it where it is narrow. Those places are the gates of the sky. On the Earth Panama, Veracruz, Batumi, Suez, Bab el Mandeb and the neck of Malaya come out by themselves.
Salmon: climb rivers that reach a cool sea (their own kin in every land).
Two ways that failed first: the best round trip for one animal alone (everybody walks to the best place of the continent, because nobody is in the way), and moving the crowd as water flows (the herds of the steppe went backwards)."""
import os, sys
import numpy as np
from scipy.ndimage import maximum_filter, distance_transform_edt, label
from scipy.sparse import coo_matrix, diags
from scipy.sparse.linalg import splu
from scipy.sparse.csgraph import dijkstra
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from world import *

REGION = 300.         # km: how far a herd knows its land. The west (five herds of caribou, pronghorn) fits 250 to 400
CHOOSY = 2            # twice the food draws four times the herd
GROUND = 150.         # mm of water the ground can keep
OLD, HAY, LICHEN = 1., .1, .05                                          # months of growth after which grass is half as good; what dry grass and lichen are worth against fresh green
SNOW_OPEN, SNOW_WOOD = 40., 120.                                        # mm of water in the snow that leave a third of the food, in the open and in the woods
LIVES = {'north': {6: .5, 11: 1, 10: .7}, 'dry': {8: 1, 13: 1, 12: .5, 10: .7, 7: .3, 4: .2}, 'warm': {7: 1, 9: 1, 2: .6, 13: .6, 8: .6, 12: .4}}                    # how much of a biome is good ground for each way of living
WOODS = (2, 4, 5, 6)
LONG, WORTH = 150, .08                                                  # km from end to end, and how much better than staying, for a migration
SEA = 6.              # a km over open sea costs a soaring bird as much as so many over land (flapping against gliding)
FLY = 25000.          # km of way that are as bad as a winter without food
FLOCKS = 240          # birds are followed in so many flocks
COOL = (.5, 15.5, 22) # C: the sea's mean of the year for salmon, and its warmest month at most
SALMON = 150.         # m3/s a river needs
DAYS = 30.44
MONTHS = 'January February March April May June July August September October November December'.split()
HERDS = {'europe': ('reindeer', 'saiga', 'gazelles'), 'east asia': ('reindeer', 'Mongolian gazelles', 'sika deer'), 'south asia': ('kiang wild asses', 'blackbucks', 'elephants'), 'africa': ('black wildebeest and blesbok', 'oryx and springbok', 'wildebeest and zebras'),
         'north america': ('caribou', 'bison and pronghorn', 'white-tailed deer'), 'south america': ('guanacos', 'guanacos and vicunas', 'rheas and pampas deer'), 'australia': (None, 'emus', 'red kangaroos')}                                            # nobody wanders far in the cold hills of Australia
BIRDS = {'europe': 'white storks, honey buzzards, cranes', 'east asia': 'grey-faced buzzards, white-naped cranes', 'south asia': 'demoiselle cranes', 'africa': 'Abdim\'s storks, bee-eaters', 'north america': 'broad-winged hawks, sandhill cranes, turkey vultures', 'south america': 'swallow-tailed kites, flycatchers', 'australia': 'bee-eaters, harriers'}

CLIMBERS = {'europe': 'Atlantic salmon', 'east asia': 'chum and cherry salmon', 'north america': 'sockeye and king salmon', 'south asia': 'golden mahseer', 'south america': 'puye, the whitebait of the south', 'australia': 'southern grayling and whitebait', 'lonely islands': 'whitebait'}        # true salmon are only in the north of the real Earth; in the south small silver fish climb in their place


def thirst(T, year):
    """The thirst of a year shared among its months by warmth"""
    a = np.maximum(T + 2, 0) ** 1.3; return year * a / np.maximum(a.sum(0), 1e-6)


def pool(a, n, on):
    """Means of n x n cells over the land in them, and how much land that is"""
    s = lambda x: x.reshape(x.shape[:-2] + (x.shape[-2] // n, n, x.shape[-1] // n, n)).sum((-3, -1)); m = s(on.astype('f4')); return s(np.asarray(a, 'f4') * on) / np.maximum(m, 1), m / n / n


def green(T, P, pet):
    """(12, ...) each: what grows (0 to 1), how much grass stands, snow in mm of water. Rain and melted snow fill a bucket, the air drinks from it."""
    snow = np.zeros_like(T[0]); wet = snow + GROUND / 2; stand = snow.copy(); out = np.zeros((3,) + T.shape, 'f4')
    for m in range(36):
        t, p = T[m % 12], P[m % 12]; cold = np.clip((2 - t) / 4, 0, 1); snow = snow + p * cold; melt = np.minimum(snow, np.maximum(t + 2, 0) * 2 * DAYS); snow = snow - melt
        have = wet + p * (1 - cold) + melt; use = np.minimum(have, pet[m % 12]); wet = np.minimum(have - use, GROUND)
        grow = np.clip((t - 1) / 9, 0, 1) * use / np.maximum(pet[m % 12], 5); stand = .75 * stand + grow
        if m >= 24: out[:, m - 24] = grow, stand, snow
    return out


def half(a): return a.reshape(a.shape[:-2] + (CH, 2, CW, 2)).sum((-3, -1))
def place(r, c): return [round(float(90 - (r + .5) * 180 / CH), 1), round(float(((c + .5) * 360 / CW - 180 + 180) % 360 - 180), 1)]


def spread(w, on, reach):
    """A function that spreads things over the land `on` (grid c) as far as `reach` km and never across a wall"""
    dy, dx = w.cell(CH); N = int(on.sum()); idx = -np.ones((CH, CW), int); idx[on] = np.arange(N); area = np.broadcast_to((dy * dx)[:, None], (CH, CW))[on]; I, J, V = [], [], []
    for down in (1, 0):
        j = np.vstack([idx[1:], -np.ones((1, CW), int)]) if down else np.roll(idx, -1, 1); ok = (idx >= 0) & (j >= 0); edge = (dx + np.append(dx[1:], dx[-1])) / 2 / dy if down else dy / np.maximum(dx, 6)
        I.append(idx[ok]); J.append(j[ok]); V.append(np.broadcast_to(edge[:, None], (CH, CW))[ok])
    I, J, V = map(np.concatenate, (I, J, V)); A = coo_matrix((V, (I, J)), (N, N)).tocsr(); A = A + A.T; lu = splu((diags(area) + reach ** 2 / 4 * (diags(np.asarray(A.sum(1)).ravel()) - A)).tocsc())

    def go(f):
        v = lu.solve(half(f)[:, on].T.astype('f8'))
        for _ in range(3): v = lu.solve(v * area[:, None])
        return v.T
    return go


def herds(w, t, share, grown, wide, life):
    """For every spot of grid c where such herds can live (`on`): their row and column in each month, how much better they eat than if they stayed, how many they are"""
    grow, stand, snow = grown; n = H // 2; good = sum(v * wide[k] for k, v in LIVES[life].items()); free = (share > .4) & (good > .08) & ((t.min(0) > 5) | (life != 'warm')); on = half(free.astype('f8')) > 0
    if on.sum() < 50: return None
    raw = good * (grow / (1 + stand / OLD) + HAY * stand) + (LICHEN * (wide[6] + wide[11]) if life == 'north' else 0); wood = sum(wide[k] for k in WOODS)
    s = np.where(free, raw * np.exp(-snow / (SNOW_OPEN + (SNOW_WOOD - SNOW_OPEN) * wood)), 0); dy, dx = w.cell(n); a = (dy * dx)[:, None]; draw = lambda x: (x + 1e-3 * free) ** CHOOSY * a
    Y, X = np.meshgrid((np.arange(n) + .5) / 2 - .5, ((np.arange(2 * n) + .5) / 2 - .5) * 2 * np.pi / CW, indexing='ij'); go = spread(w, on, REGION); q = draw(s); m = np.maximum(go(q), 1e-12)
    r = go(q * Y) / m; c = np.angle(go(q * np.cos(X)) / m + 1j * go(q * np.sin(X)) / m) * CW / 2 / np.pi % CW; mean = s.mean(0)[None]
    return on, r, c, (go(q * s) / m).mean(0) / np.maximum(go(draw(mean) * mean) / np.maximum(go(draw(mean)), 1e-12), 1e-9)[0] - 1, go(s.mean(0)[None] * a)[0]


def reach(w, r, c):
    """km between the two months that lie farthest apart, for ways (12, n)"""
    dy, dx = w.cell(CH); x = dx[np.clip(np.rint(r.mean(0)).astype(int), 0, CH - 1)]; best = np.zeros(r.shape[1])
    for m in range(1, 7): best = np.maximum(best, np.hypot((np.roll(r, -m, 0) - r) * dy, ((np.roll(c, -m, 0) - c + CW / 2) % CW - CW / 2) * x).max(0))
    return best


def pick_herds(w, found, life, most=40):
    """The great migrations out of all: where many animals win much, each region once"""
    on, r, c, better, many = found; far = reach(w, r, c); R, C = np.where(on); ok = (far > LONG) & (better > WORTH); worth = np.where(ok, many * np.minimum(better, .4) * np.minimum(far, 600), 0); dy, dx = w.cell(CH); out = []
    i = distance_transform_edt(~on, return_distances=False, return_indices=True)
    while worth.max() > 0 and len(out) < most:
        k = int(worth.argmax()); rr, cc = np.clip(np.rint(r[:, k]).astype(int), 0, CH - 1), np.rint(c[:, k]).astype(int) % CW; rr, cc = i[0][rr, cc], i[1][rr, cc]                                   # the middle of a region can lie in a bay: then the nearest ground
        out.append(dict(life=life, r=rr, c=cc, km=int(far[k]), better=round(float(better[k]), 2), worth=float(worth[k]))); near = np.hypot((R - R[k]) * dy, ((C - C[k] + CW / 2) % CW - CW / 2) * dx[R[k]]) < max(3.5 * REGION, far[k]); worth[near] = 0
    return out


def sky(w, on_land):
    """Ways of soaring birds on grid c"""
    dy, dx = w.cell(CH); z = to_c(np.maximum(w.get('height'), 0) * on_land); hard = 1 + (SEA - 1) * np.clip((1 - to_c(on_land)) * 1.3 - .3, 0, 1) + 1.5 * np.clip((z - 2500) / 2000, 0, 1); idx = np.arange(CH * CW).reshape(CH, CW); R, C, V = [], [], []
    for a, b in ((0, 1), (1, 0), (1, 1), (1, -1), (1, 2), (2, 1), (1, -2), (2, -1)):
        s = lambda x: np.roll(x, -b, 1)[a:]; u = lambda x: x[:CH - a]; R.append(u(idx).ravel()); C.append(s(idx).ravel()); V.append((np.hypot(a * dy, b * dx[:CH - a])[:, None] * (u(hard) + s(hard)) / 2).ravel())
    return coo_matrix((np.concatenate(V), (np.concatenate(R), np.concatenate(C))), (CH * CW,) * 2).tocsr()


def birds(w, t, share, grow, ice, seed=0):
    """(how many flocks pass each cell of grid c, list of (cells from summer to winter, month in the middle of summer))"""
    dy, dx = w.cell(CH); area = (dy * dx)[:, None]; g = half(grow * share * (1 - ice)) / 4; gap = g - g.min(0); m = np.maximum(half((share > 0) * 1.), .1); T = half(np.where(share > 0, t, 0)) / m; warm = T.argmax(0); at = lambda a, k: np.take_along_axis(a, (k % 12)[None], 0)[0]
    summer = (at(gap, warm - 1) + at(gap, warm) + at(gap, warm + 1)) / 3; src = np.where(((T.min(0) < 4) & (summer > .2)).ravel())[0]; size = np.zeros((CH, CW)); out = []
    if len(src) == 0: return size, out
    much = (summer * area).ravel()[src]; start = np.random.default_rng(seed).choice(src, FLOCKS, True, p=much / much.sum()); each = much.sum() / FLOCKS
    left = {k: (gap[k - 1] + gap[k] + gap[(k + 1) % 12]) / 3 for k in range(12)}; D, back = dijkstra(sky(w, w.get('land') > 0), directed=False, indices=start, return_predecessors=True, limit=FLY); rr, cc = np.ogrid[:CH, :CW]
    for i in range(FLOCKS):
        k = int(warm.ravel()[start[i]] + 6) % 12; want = left[k].ravel() - D[i] / FLY; d = int(want.argmax()); r, c = divmod(d, CW); p = [d]
        eat = np.exp(-((np.minimum(abs(cc - c), CW - abs(cc - c)) * dx[r]) ** 2 + ((rr - r) * dy) ** 2) / 2 / 400. ** 2); left[k] = np.maximum(left[k] - eat * each * .5 / (eat * area).sum(), 0)                          # a winter place feeds only so many
        while p[-1] != start[i]: p.append(int(back[i, p[-1]]))
        size.ravel()[p] += 1; out.append((np.array(p[::-1]), (k + 6) % 12, float(D[i, d])))
    return size, out


def gates(w, size):
    """Necks and straits where many birds come together: [(row, column, share of all)]"""
    dy, dx = w.cell(CH); land = to_c(w.get('land') > 0); edge = maximum_filter(land, 5, mode=('nearest', 'wrap')) - land > .5; s = size * (maximum_filter(edge, 3, mode=('nearest', 'wrap'))); R, C = np.where(s >= .03 * FLOCKS); o = np.argsort(-s[R, C], kind='stable'); out = []
    for r, c in zip(R[o], C[o]):
        if all(np.hypot((r - a) * dy, ((c - b + CW / 2) % CW - CW / 2) * dx[r]) > 900 for a, b, _ in out): out.append((int(r), int(c), round(float(s[r, c]) / FLOCKS, 2)))
    return out


def salmon(w, flow):
    """Rivers that salmon climb. flow: m3/s on grid f"""
    if not (w.has('sst') and w.has('ice')): return []
    s = np.asarray(w.get('sst'), 'f4'); cool = (s.mean(0) > COOL[0]) & (s.mean(0) < COOL[1]) & (s.max(0) < COOL[2]); water = label(w.get('land') == 0)[0]; sea = (water > 0) & (np.bincount(water.ravel(), np.broadcast_to(w.area()[:, None], water.shape).ravel())[water] > 1e6); mouth = (flow >= SALMON) & (w.get('land') > 0) & maximum_filter(sea, 3, mode=('nearest', 'wrap')); R, C = np.where(mouth); o = np.argsort(-flow[R, C], kind='stable'); out = []; dy, dx = w.cell()
    for r, c in zip(R[o], C[o]):
        if cool[r // 4, c // 4] and all(np.hypot((r - a) * dy, ((c - b + W / 2) % W - W / 2) * dx[r]) > 120 for a, b, _ in out): out.append((int(r), int(c), float(flow[r, c])))
    return out


def ways(w, T, P, pet, b, stream, flow, realm, family, seed=0):
    """All of it, ready for life.json. T, P, pet (12, H, W), pet by month; b biomes; realm (H, W); family {realm: family}"""
    land = w.get('land') == 1; t, share = pool(T, 2, land); p, _ = pool(P, 2, land); e, _ = pool(pet, 2, land); grow, stand, snow = green(t, p, e); wide = np.stack([pool(b == k, 2, land)[0] for k in range(16)])
    wet = np.clip((t - 1) / 9, 0, 1) * .8 * (pool(np.where(land, stream, -9), 2, land)[0] > 2); grown = np.maximum(grow, wet), stand, snow                                                                                  # a wide wet plain stays green when the rain is over
    who = lambda r, c: int(realm[min(r * 4 + 2, H - 1), c * 4 + 2]) or int(np.bincount(realm[max(r * 4 - 8, 0):r * 4 + 12, max(c * 4 - 8, 0):c * 4 + 12].ravel(), minlength=1)[1:].argmax() + 1 if realm[max(r * 4 - 8, 0):r * 4 + 12, max(c * 4 - 8, 0):c * 4 + 12].any() else 0)
    fam = lambda k: family.get(k, 'lonely islands').split(' and '); H_, B_ = [], []
    for life in LIVES:
        found = herds(w, t, share, grown, wide, life)
        for h in (pick_herds(w, found, life) if found else []):
            k = who(h['r'][6], h['c'][6]); i = list(LIVES).index(life); two = fam(k); name = [n for n in (HERDS.get(f, (None,) * 3)[i] for f in two[::-1 if i == 1 else 1]) if n]                          # a mixed land: one animal from the one, the next from the other
            if name: H_.append(dict(who=name[0], realm=k, km=h['km'], better=h['better'], path=[place(r, c) for r, c in zip(h['r'], h['c'])], worth=h['worth']))
    H_.sort(key=lambda h: -h['worth']); top = {h['who']: h['worth'] for h in H_[::-1]}; seen = {}; keep = []
    for h in H_:                                                                                                                      # of every animal in every realm the three greatest
        k = h['who'], h['realm']; seen[k] = seen.get(k, 0) + 1
        if seen[k] <= 3 and h['worth'] > .08 * top[h['who']]: keep.append({x: v for x, v in h.items() if x != 'worth'})
    H_ = keep; size, flocks = birds(w, t, share, grow, wide[15], seed); groups = {}
    for f in flocks: groups.setdefault((who(*divmod(int(f[0][0]), CW)), who(*divmod(int(f[0][-1]), CW))), []).append(f)
    for (a, z), fs in sorted(groups.items(), key=lambda g: -len(g[1])):
        if len(fs) < .02 * FLOCKS: continue
        f = max(fs, key=lambda f: size.ravel()[f[0]].mean()); cells = f[0][np.unique(np.linspace(0, len(f[0]) - 1, 24).astype(int))]; s = f[1]                                                                             # the one that flies with most others stands for all
        B_.append(dict(who=BIRDS.get(fam(a)[0], 'sea birds'), share=round(len(fs) / FLOCKS, 2), summer=a, winter=z, leave=MONTHS[(s + 2) % 12], back=MONTHS[(s + 9) % 12], path=[place(*divmod(int(x), CW)) for x in cells]))
    G_ = [dict(at=place(r, c), share=x) for r, c, x in gates(w, size)]; fish = lambda r, c: next((CLIMBERS[f] for f in fam(who(r // 4, c // 4)) if f in CLIMBERS), None); rivers = [dict(mouth=[round(float(lats(H)[r]), 1), round(float(lons(W)[c]), 1)], flow=int(q), who=fish(r, c)) for r, c, q in salmon(w, flow) if fish(r, c)]
    return dict(herds=H_, birds=B_, gates=G_, salmon=rivers), size


# Real herds, where they are in which months: (side, name, way of living, place, months, other place, months). The west was for tuning
KNOWN = [('west', 'Porcupine caribou', 'north', (69.3, -142), (5, 6), (65.5, -138), (0, 1, 2)), ('west', 'Western Arctic caribou', 'north', (69, -160), (5, 6), (65.5, -160), (0, 1, 2)), ('west', 'Bathurst caribou', 'north', (66.8, -108.5), (5, 6), (62, -113), (0, 1, 2)),
         ('west', 'Qamanirjuaq caribou', 'north', (63.5, -96), (5, 6), (59, -100), (0, 1, 2)), ('west', 'Ungava caribou', 'north', (58.5, -69), (5, 6), (54.5, -70), (0, 1, 2)), ('west', 'pronghorn of Montana', 'dry', (50.5, -107), (5, 6, 7), (47.8, -107), (0, 1)),
         ('east', 'Serengeti wildebeest', 'warm', (-3, 35.2), (0, 1, 2), (-1.5, 34.9), (6, 7, 8)), ('east', 'white-eared kob', 'warm', (6.2, 33), (4, 5, 6), (8, 33.5), (0, 1, 2)), ('east', 'zebras of Botswana', 'warm', (-20.2, 24.7), (0, 1, 11), (-17.9, 24), (6, 7, 8)),
         ('east', 'saiga, Betpak-Dala', 'dry', (49, 67), (5, 6, 7), (44.8, 68.5), (11, 0, 1)), ('east', 'saiga, Ustyurt', 'dry', (48, 57), (5, 6, 7), (43.8, 57), (11, 0, 1)), ('east', 'saiga, Ural', 'dry', (50, 49.5), (5, 6, 7), (47.5, 49), (11, 0, 1)),
         ('east', 'Taimyr reindeer', 'north', (74, 97), (6,), (66, 97), (0, 1, 2)), ('east', 'Yamal reindeer', 'north', (71, 69), (6,), (65.5, 71), (0, 1, 2)), ('east', 'Indigirka reindeer', 'north', (71.5, 148), (6,), (68, 149), (0, 1, 2)),
         ('east', 'oryx of Chad', 'dry', (16.5, 19), (7, 8), (13.5, 19), (2, 3, 4)), ('east', 'emus of West Australia', 'dry', (-27, 118), (0, 1, 2), (-30.5, 118), (6, 7, 8))]


def proof(w, found):
    """Do our herds go where the real ones go? cos 1: same direction, -1: the other way round"""
    dy, dx = w.cell(CH); rc = lambda p: ((90 - p[0]) * CH / 180 - .5, (p[1] + 180) * CW / 360 - .5)
    for side, name, life, a, ma, b, mb in KNOWN:
        on, r, c, better, _ = found[life]; (ra, ca), (rb, cb) = rc(a), rc(b); i = int(np.argmin(np.hypot(np.where(on)[0] - (ra + rb) / 2, np.where(on)[1] - (ca + cb) / 2))); x = dx[int((ra + rb) / 2)]; at = lambda v, m: v[list(m), i].mean()
        ours = np.array([(at(r, ma) - at(r, mb)) * dy, ((at(c, ma) - at(c, mb) + CW / 2) % CW - CW / 2) * x]); real = np.array([(ra - rb) * dy, (ca - cb) * x]); l, n = np.hypot(*ours), np.hypot(*real); print(f'  {side}  {name:24} direction {ours @ real / l / n:5.2f}   way {l:5.0f} km, real {n:4.0f}   eats {100 * better[i]:3.0f} % better than who stays')


if __name__ == '__main__':
    from steps.s8_life import grounds
    w = World('earth', 'real'); X, row, col = grounds(w); full = lambda v, f=0.: (lambda a: (a.__setitem__((row, col), v), a)[1])(np.full((H, W), f, 'f4')); land = w.get('land') == 1; b = World('earth').get('biome')
    t, share = pool(w.get('temp'), 2, land); p, _ = pool(w.get('rain'), 2, land); e, _ = pool(thirst(np.asarray(w.get('temp'), 'f4'), full(X['pet'])), 2, land); g = green(t, p, e); wide = np.stack([pool(b == k, 2, land)[0] for k in range(16)])
    wet = np.clip((t - 1) / 9, 0, 1) * .8 * (pool(full(X['stream'], -9), 2, land)[0] > 2); proof(w, {k: herds(w, t, share, (np.maximum(g[0], wet), g[1], g[2]), wide, k) for k in LIVES})
