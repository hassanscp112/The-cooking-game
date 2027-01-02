"""realm: who shares plants and animals. Used by s8_life.

A plant or an animal wanders easily through the climate it knows and hardly through another one. So the way from A to B costs its length, and more for every degree and every step of drought that changes on the way. That makes barriers of deserts, high mountains and cold without naming one. Over deep water hardly anything gets across; water shallower than SHELF was dry land in the ice ages (Bering, Sunda, the Channel), so it was a bridge.
The longer the way, the fewer kinds two lands have in common: what they don't share is 1 - exp(-way / FADE), the decay of likeness with distance (Nekola and White 1999). Lands are joined from below by that number (average linkage, as Holt 2013 and Kreft and Jetz 2010 do it with real lists of animals) until two groups share less than 1 - APART.
On the real Earth this finds the realms of Wallace by itself: Eurasia north of the Himalaya, Africa, North and South America (cut in Mexico), south-east Asia, Australia with New Guinea up to the Wallace line, Antarctica. The Sahara goes to Africa here; books share it out."""
import numpy as np
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates, label
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import dijkstra
from scipy.cluster.hierarchy import linkage, fcluster
from scipy.spatial.distance import squareform
from world import *

SHELF = 120          # m: how far the sea fell in the ice ages
DEEP = 15            # a km of deep water is as hard as so many km of land
SHALLOW = 1.5        # a km of shallow sea
WARMTH = 80          # km for every C that the coldest month changes on the way
FROST = 4000         # km for the step from where it never freezes to where it does: most warm-country families never learned to live with frost (Wiens and Donoghue 2004)
DROUGHT = 350        # km for every step of e (2.7 times) in rain against thirst
FADE = 5000          # km of way after which a third of the life is still shared
APART = .93          # two groups of lands that differ more than this are realms of their own
POINTS, DRAWS, OF = 700, 30, 250                    # lands are joined 30 times, each time with 250 of 700 points; who is together in most of them stays together (one draw alone changes the map too much)
LONELY = 1500        # km of way to the next big land, from which an island has kinds that live nowhere else
ALONE = 18000        # km of way at which two thirds of an island's kinds live nowhere else (Hawaii has 90 %, New Zealand 80, Socotra 37); cold islands lay under ice and have hardly any


def graph(w, cold, dry, on, n):
    """Ways between the cells of a grid with n rows. cold, dry: (H, W), only good where `on`."""
    k = H // n; mean = lambda a: np.asarray(a, 'f4').reshape(n, k, 2 * n, k).mean((1, 3)); z = np.asarray(w.get('height'), 'f4'); land = w.get('land') > 0; share = mean(on); m = n // 4; wide = lambda a: np.pad(a, ((0, 0), (m, m)), mode='wrap')
    hard = mean(np.where(land, 1., np.where(z > -SHELF, SHALLOW, DEEP))); i = distance_transform_edt(~wide(share > .05), return_distances=False, return_indices=True)
    fill = lambda a: wide(mean(np.where(on, a, 0)) / np.maximum(share, 1e-3))[tuple(i)][:, m:-m]
    c, d = fill(WARMTH * cold + FROST / (1 + np.exp(-(cold - 8) / 3))), fill(DROUGHT * dry); dy, dx = w.cell(n); idx = np.arange(2 * n * n).reshape(n, 2 * n); R, C, V = [], [], []
    for a, b in ((0, 1), (1, 0), (1, 1), (1, -1)):
        s = lambda x: np.roll(x, -b, 1)[a:]; t = lambda x: x[:n - a]
        km = np.hypot(a * dy, b * dx[:n - a])[:, None]; v = km * (t(hard) + s(hard)) / 2 + abs(t(c) - s(c)) + abs(t(d) - s(d)); R.append(t(idx).ravel()); C.append(s(idx).ravel()); V.append(v.ravel())
    return coo_matrix((np.concatenate(V), (np.concatenate(R), np.concatenate(C))), (2 * n * n,) * 2).tocsr(), share > .3


def join(M, limit): np.fill_diagonal(M, 0); return fcluster(linkage(squareform(M, checks=False), 'average'), limit, 'distance')


def realms(w, cold, moist, on, seed=0):
    """(H, W) of realm numbers from 1, the biggest first; how much two realms share (n, n); list of lonely islands"""
    n_ = CH // 2; dry = np.log(np.clip(moist, .04, 2)); G, mine = graph(w, cold, dry, on, n_); cells = np.where(mine.ravel())[0]; area = np.broadcast_to(w.area(n_)[:, None], mine.shape).ravel(); land = w.get('land') > 0; rng = np.random.default_rng(seed)
    if len(cells) < 2: return land.astype('u1'), np.ones((1, 1)), []
    pick = rng.choice(cells, min(POINTS, len(cells)), False, p=area[cells] / area[cells].sum()); D = dijkstra(G, directed=False, indices=pick); who = D.argmin(0); M = D[:, pick]; M = (M + M.T) / 2; differ = 1 - np.exp(-M / FADE); N = len(pick); same = np.zeros((N, N))
    for _ in range(DRAWS): s = rng.choice(N, min(OF, N), False); g = join(differ[np.ix_(s, s)], APART)[M[:, s].argmin(1)]; same += g[:, None] == g[None]
    g = join(1 - same / DRAWS, .5); size = np.bincount(g[who], area * mine.ravel()); order = [k for k in np.argsort(-size, kind='stable') if k > 0][:250]
    new = np.full(len(size), 250, 'i4'); new[order] = np.arange(1, len(order) + 1); g = new[g]; n = len(order); share = np.array([[1 - differ[np.ix_(g == a, g == b)].mean() for b in range(1, n + 1)] for a in range(1, n + 1)])
    out = np.repeat(np.repeat(g[who].reshape(mine.shape), 8, 0), 8, 1) * land
    # islands: how hard is it to get there from a big land
    part, m = label(land, np.ones((3, 3))); edge = np.where((part[:, 0] > 0) & (part[:, -1] > 0))[0]
    for r in edge: part[part == part[r, -1]] = part[r, 0]
    A = np.bincount(part.ravel(), np.broadcast_to(w.area()[:, None], part.shape).ravel()); A[0] = 0; big = np.where(A > 2.5e6)[0]; lonely = []
    if len(big):                                                                           # the cells of this map are 160 km wide: on the big lands the border between two realms winds softly between them
        y, x = np.mgrid[0:H, 0:W].astype('f4'); wave = lambda: (lambda a: a / a.std() * .45)(gaussian_filter(rng.standard_normal((H, W)).astype('f4'), 7, mode=('nearest', 'wrap'))); at = np.stack([np.clip((y + .5) / 8 - .5 + wave(), 0, n_ - 1), ((x + .5) / 8 - .5 + wave()) % (2 * n_) + 3]); g8 = g[who].reshape(mine.shape); main = np.isin(part, big); best = np.zeros((H, W), 'f4')
        for k in np.unique(out[main]):
            v = map_coordinates(np.pad(gaussian_filter((g8 == k).astype('f4'), .7, mode=('nearest', 'wrap')), ((0, 0), (3, 3)), mode='wrap'), at, order=1, mode='nearest'); go = main & (v > best); out[go] = k; best[go] = v[go]
        src = np.where((to_c(np.isin(part, big)) > .3).ravel())[0]; G = graph(w, cold, dry, on, CH)[0]; way = np.repeat(np.repeat(dijkstra(G, directed=False, indices=src, min_only=True).reshape(CH, CW), 4, 0), 4, 1)
        rows, cols = np.where((part > 0) & ~np.isin(part, big)); ids = part[rows, cols]; o = np.argsort(ids, kind='stable'); rows, cols, ids = rows[o], cols[o], ids[o]
        for k, r, c in zip(*(lambda u, i: (u, np.split(rows, i[1:]), np.split(cols, i[1:])))(*np.unique(ids, return_index=True))):
            far = float(np.median(way[r, c]))
            if A[k] > 1500 and far > LONELY: lonely.append(dict(lat=round(float(lats(H)[r].mean()), 1), lon=round(float(lons(W)[c[len(c) // 2]]), 1), km2=int(A[k]), way=int(far), own=round(1 - float(np.exp(-far / ALONE)), 2) if np.median(cold[r, c]) > 2 else 0., realm=int(np.bincount(out[r, c]).argmax())))
    return out.astype('u1'), share, sorted(lonely, key=lambda x: -x['way'])
