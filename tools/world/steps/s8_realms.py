"""realm: who shares plants and animals. Used by s8_life.

A plant or an animal wanders easily through the climate it knows and hardly through another one. So the way from A to B costs its length, and more for every degree and every step of drought that changes on the way. That makes barriers of deserts, high mountains and cold without naming one. Over deep water hardly anything gets across; water shallower than SHELF was dry land in the ice ages (Bering, Sunda, the Channel), so it was a bridge.
The longer the way, the fewer kinds two lands have in common: what they don't share is 1 - exp(-way / FADE), the decay of likeness with distance (Nekola and White 1999). Lands are joined from below by that number (average linkage, as Holt 2013 and Kreft and Jetz 2010 do it with real lists of animals) until two groups share less than 1 - APART.
On the real Earth this finds America cut at Panama, Africa, Eurasia, south and east Asia, Australia with New Guinea up to the Wallace line, Madagascar, New Zealand, by itself. It is not sharp inside deserts: the Sahara falls half to Africa."""
import numpy as np
from scipy.ndimage import distance_transform_edt, label
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import dijkstra
from scipy.cluster.hierarchy import linkage, fcluster
from scipy.spatial.distance import squareform
from world import *

SHELF = 120          # m: how far the sea fell in the ice ages
DEEP = 15            # a km of deep water is as hard as so many km of land
SHALLOW = 1.5        # a km of shallow sea
WARMTH = 160         # km for every C that the coldest month changes on the way
DROUGHT = 700        # km for every step of e (2.7 times) in rain against thirst
FADE = 5000          # km of way after which a third of the life is still shared
APART = .955         # two groups of lands that differ more than this are realms of their own
POINTS = 260
LONELY = 1500        # km of way to the next big land, from which an island has kinds that live nowhere else
ALONE = 18000        # km of way at which two thirds of an island's kinds live nowhere else (Hawaii has 90 %, New Zealand 80, Socotra 37); cold islands lay under ice and have hardly any


def graph(w, cold, dry, on):
    """Ways between the cells of grid c. cold, dry: (H, W), only good where `on`."""
    z = np.asarray(w.get('height'), 'f4'); land = w.get('land') > 0; share = to_c(on)
    hard = to_c(np.where(land, 1., np.where(z > -SHELF, SHALLOW, DEEP)))
    i = distance_transform_edt(~np.pad(share > .05, ((0, 0), (60, 60)), mode='wrap'), return_distances=False, return_indices=True)
    fill = lambda a: np.pad(to_c(np.where(on, a, 0)) / np.maximum(share, 1e-3), ((0, 0), (60, 60)), mode='wrap')[tuple(i)][:, 60:-60]
    c, d = fill(cold), fill(dry); dy, dx = w.cell(CH); idx = np.arange(CH * CW).reshape(CH, CW); R, C, V = [], [], []
    for a, b in ((0, 1), (1, 0), (1, 1), (1, -1)):
        s = lambda x: np.roll(x, -b, 1)[a:]; t = lambda x: x[:CH - a]
        km = np.hypot(a * dy, b * dx[:CH - a])[:, None]; v = km * (t(hard) + s(hard)) / 2 + WARMTH * abs(t(c) - s(c)) + DROUGHT * abs(t(d) - s(d)); R.append(t(idx).ravel()); C.append(s(idx).ravel()); V.append(v.ravel())
    return coo_matrix((np.concatenate(V), (np.concatenate(R), np.concatenate(C))), (CH * CW,) * 2).tocsr(), share > .3


def realms(w, cold, moist, on, seed=0):
    """(H, W) of realm numbers from 1, the biggest first; how much two realms share (n, n); list of lonely islands"""
    G, mine = graph(w, cold, np.log(np.clip(moist, .04, 2)), on); cells = np.where(mine.ravel())[0]; area = np.broadcast_to(w.area(CH)[:, None], (CH, CW)).ravel(); land = w.get('land') > 0
    if len(cells) < 2: return land.astype('u1'), np.ones((1, 1)), []
    pick = np.random.default_rng(seed).choice(cells, min(POINTS, len(cells)), False, p=area[cells] / area[cells].sum())
    D = dijkstra(G, directed=False, indices=pick); who = D.argmin(0); M = D[:, pick]; M = (M + M.T) / 2; np.fill_diagonal(M, 0); differ = 1 - np.exp(-M / FADE)
    g = fcluster(linkage(squareform(differ, checks=False), 'average'), APART, 'distance'); size = np.bincount(g[who], area * mine.ravel()); order = [k for k in np.argsort(-size) if k > 0]
    new = np.zeros(len(size), 'i4'); new[order] = np.arange(1, len(order) + 1); g = new[g]; n = len(order); share = np.array([[1 - differ[np.ix_(g == a, g == b)].mean() for b in range(1, n + 1)] for a in range(1, n + 1)])
    a = g[who].reshape(CH, CW); out = np.repeat(np.repeat(a, 4, 0), 4, 1) * land
    # islands: how hard is it to get there from a big land
    part, m = label(land, np.ones((3, 3))); edge = np.where((part[:, 0] > 0) & (part[:, -1] > 0))[0]
    for r in edge: part[part == part[r, -1]] = part[r, 0]
    A = np.bincount(part.ravel(), np.broadcast_to(w.area()[:, None], part.shape).ravel()); A[0] = 0; big = np.where(A > 2.5e6)[0]; lonely = []
    if len(big):
        src = np.where((to_c(np.isin(part, big)) > .3).ravel())[0]; way = np.repeat(np.repeat(dijkstra(G, directed=False, indices=src, min_only=True).reshape(CH, CW), 4, 0), 4, 1)
        rows, cols = np.where((part > 0) & ~np.isin(part, big)); ids = part[rows, cols]; o = np.argsort(ids, kind='stable'); rows, cols, ids = rows[o], cols[o], ids[o]
        for k, r, c in zip(*(lambda u, i: (u, np.split(rows, i[1:]), np.split(cols, i[1:])))(*np.unique(ids, return_index=True))):
            far = float(np.median(way[r, c]))
            if A[k] > 1500 and far > LONELY: lonely.append(dict(lat=round(float(lats(H)[r].mean()), 1), lon=round(float(lons(W)[c[len(c) // 2]]), 1), km2=int(A[k]), way=int(far), own=round(1 - float(np.exp(-far / ALONE)), 2) if np.median(cold[r, c]) > 2 else 0., realm=int(np.bincount(out[r, c]).argmax())))
    return out.astype('u1'), share, sorted(lonely, key=lambda x: -x['way'])
