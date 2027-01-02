"""kind: which of our own lands stands where. Used by s8_life.

1 to 21 are the lands that are built (numbers as in the project's list of biomes, notes /channel_private/biome-list.md). 31 and up are lands that nature puts on a map as well and that nobody has built yet: the system tells which ones a world asks for.
A kind lives inside certain biomes and has soft limits like a biome does (s8_life.suits); the best one wins. Lands made by rock, fire or sea (LOCAL) lie on top wherever steps 2 and 6 say that their ground is there."""
import importlib, math
import numpy as np
from scipy.ndimage import gaussian_filter, maximum_filter, distance_transform_cdt
from world import *
from steps.s8_shapes import wide, parts, grown, uncross

ln = math.log
# number: (name, built, the real place it was looked at or that it stands for)
KINDS = {1: ('green forest', 1, 'oaks and beeches of middle Europe'), 2: ('farm meadow hills', 1, 'Cotswolds'), 3: ('autumn forest', 1, 'north Japan, New England'), 4: ('pine forest', 1, 'Finland'), 5: ('snow land', 1, 'Lapland'), 6: ('green valley and high mountains', 1, 'Lauterbrunnen, Alps'),
         7: ('misty rice terraces', 1, 'Yunnan'), 8: ('rainforest', 1, 'Borneo'), 9: ('savanna', 1, 'Serengeti'), 10: ('reed marsh', 1, 'marshes of southern Iraq'), 11: ('sunny dry hills', 1, 'Siena, Andalusia'), 12: ('wide steppe', 1, 'Mongolia'), 13: ('red canyon', 1, 'Cappadocia'), 14: ('desert', 1, 'Wadi Rum'),
         15: ('green flower hills', 1, 'Iraqi Kurdistan in spring'), 16: ('black volcanic land, hot springs', 1, 'Iceland'), 17: ('cold sea cliffs', 1, 'west coast of Scotland and Ireland'), 18: ('warm beach', 1, 'tropical coast'), 19: ('stone towers on a slow river', 1, 'Guilin'), 20: ('white salt flat', 1, 'Uyuni'), 21: ('friendly caves', 1, 'limestone hills'),
         31: ('dry warm forest, bare in the dry season', 0, 'teak forests of middle India'), 32: ('pines on warm mountains', 0, 'Sierra Madre, Mexico'), 33: ('giant conifers in the fog', 0, 'redwoods, Vancouver Island'), 34: ('cold high plateau', 0, 'Tibet, Altiplano'), 35: ('mangrove', 0, 'Sundarbans'), 36: ('cold desert', 0, 'Gobi'), 37: ('ice', 0, 'Greenland'),
         38: ('open tundra', 0, 'Taimyr, Nunavut'), 39: ('warm evergreen forest', 0, 'laurel forests of south Japan'), 40: ('fern forest that never freezes', 0, 'New Zealand, south Chile'), 41: ('tall flower prairie', 0, 'Kansas, Ukraine before the plough'), 42: ('fog desert by the sea', 0, 'Namib, Atacama'), 43: ('cloud forest', 0, 'eastern Andes, New Guinea'),
         44: ('birch and oak woods with hard winters', 0, 'middle Russia'), 45: ('wide conifer mountains', 0, 'Rocky Mountains, Altai'), 46: ('thorn savanna', 0, 'Sahel')}
RULES = [             # number, biomes it can stand in, limits, favour (for a narrow land inside a wide one)
    (8, (1,), dict(cold=(16, None), lift=(None, 7))), (43, (1, 3, 5, 7, 10), dict(lift=(7, 17), swing=(None, 9), ln_moist=(.2, None), ln_rough=(ln(500), None), cold=(5, None))),
    (7, (1, 3, 4), dict(cold=(3, 16), ln_rough=(ln(400), None), warm_rain=(.62, None), mean=(12, 22), lift=(2.5, None))), (39, (1, 4), dict(cold=(3, 16), mean=(13.5, None), lift=(None, 4))), (31, (2,), {}), (32, (3,), dict(lift=(4, None))),
    (1, (4,), dict(cold=(-6, 8), swing=(None, 22), mean=(None, 14), hot=(16.5, None))), (2, (4,), dict(cold=(0, 8), swing=(None, 16), hot=(None, 18.5), ln_rough=(None, ln(250)))),
    (3, (4,), dict(swing=(22, None), cold=(-12, 4), ln_moist=(.3, None), ln_rough=(ln(130), None))), (44, (4,), dict(cold=(None, -6), swing=(22, None), ln_moist=(None, .5))), (40, (4,), dict(cold=(1.5, 10), swing=(None, 13), ln_moist=(.5, None), ln_rough=(ln(300), None))),
    (15, (4, 5, 8, 12), dict(cold=(-4, 4.5), hot=(19, None), summer_dry=(1.5, None), ln_rough=(ln(350), None), ln_moist=(-.7, .7)), .5),                                    # snow in winter, all rain in spring, then drought: everything flowers at once
    (6, (4, 5, 10), dict(ln_rough=(ln(1100), None), ln_moist=(.5, None), heat_sea=(1850, 5200))), (33, (5,), dict(cold=(-1, None), summer_dry=(.5, None))), (45, (5,), dict(cold=(None, -4))), (45, (5,), dict(ln_moist=(None, .5))),
    (4, (6,), dict(heat=(720, None))), (5, (6,), dict(heat=(None, 720))), (5, (11,), dict(heat=(380, None), ln_rough=(ln(200), None))), (38, (11,), dict(heat=(None, 400))), (38, (11,), dict(ln_rough=(None, ln(200)))),
    (9, (7,), dict(ln_rain=(ln(520), None))), (46, (7,), dict(ln_rain=(None, ln(520)))), (12, (8,), dict(ln_moist=(None, -.3))), (12, (8,), dict(cold=(None, -12))), (41, (8,), dict(ln_moist=(-.3, None), cold=(-12, None))),
    (10, (9,), {}), (6, (10,), dict(ln_moist=(.3, None), ln_rough=(ln(700), None))), (34, (10,), dict(ln_moist=(None, .3))), (34, (10,), dict(ln_rough=(None, ln(700)))), (11, (12,), dict(cold=(3, None))),
    (14, (13,), dict(cold=(4, None))), (36, (13,), dict(cold=(None, 4))), (42, (13,), dict(sea=(None, 120), swing=(None, 10), hot=(None, 24), fog=(20, None)), .6), (35, (14,), {}), (37, (15,), {})]


def words(step, name):
    """{code: word} that another step gives for its codes, {} if it isn't there yet"""
    try: return {int(k): str(v).lower() for k, v in getattr(importlib.import_module('steps.' + step), name).items()}
    except Exception: return {}


def local(w, X, row, col, b):
    """Lands that the ground makes, over those that the climate makes: {number: bool for every spot}. Few and wide: rock like that is common (soft limestone is a sixth of all land), but a land of stone towers is rare."""
    get = lambda n: w.get(n)[row, col] if w.has(n) else None; out = {}
    form, shore, rock, volcano, lake = (get(n) for n in ('form', 'shore', 'rock', 'volcano', 'lake')); none = np.zeros(len(row), bool)
    is_ = lambda layer, table, *w_: none if layer is None else np.isin(layer, [k for k, v in table.items() if any(x in v for x in w_)])
    F, S = words('s6_rivers', 'FORMS'), words('s6_rivers', 'SHORES'); dry = X['moist'] < .65; at = b[row, col]; on = np.zeros((H, W), bool); on[row, col] = True
    full = lambda m: (lambda a: (a.__setitem__((row, col), m), a)[1])(np.zeros((H, W), bool)); big = lambda m, **how: wide(full(m), on, **how)[row, col]
    def along(m, n=6):                                                                     # a coast is a line: beaches with small gaps are one, single spots are left to the small details
        m = full(m); m = maximum_filter(m, 3, mode=('nearest', 'wrap')) & on & (distance_transform_cdt(on, 'chessboard') == 1); part, size = parts(m); return (size >= n)[part][row, col]
    out[18] = along(is_(shore, S, 'beach') & (X['cold'] > 17)); out[17] = along(is_(shore, S, 'cliff') & (X['mean'] < 14) & (X['mean'] > 1))
    if rock is not None:
        level = X['mean']
        out[13] = big(dry & (is_(form, F, 'canyon') | (np.isin(rock, (3, 7)) & (X['ln_rough'] > ln(350)))) & (level > 5), share=.012); out[19] = big(is_(form, F, 'tower') & (level > 12), share=.008); out[21] = big(is_(form, F, 'cave') & (level > 3) & ~dry, share=.01)
    if volcano is not None: out[16] = big(grown(full(volcano >= 2), 3)[row, col] & (X['mean'] < 12) & (at != 15), full=.3, least=20, share=.006)
    if lake is not None: out[20] = big(grown(full(lake == 3), 2)[row, col] & dry, full=.35, least=12)
    return out


def kinds(w, X, row, col, b, suits):
    """(H, W) of numbers"""
    X = dict(X, sea=X['to_sea'], fog=w.get('fog')[:, row, col].sum(0, dtype='f4') * .3044 if w.has('fog') else np.full(len(row), 60., 'f4'));      # days a year, if step 5 has told them
    S = np.full((len(row), max(KINDS) + 1), -99., 'f4'); at = b[row, col]
    for n, homes, limits, *favour in RULES: S[:, n] = np.maximum(S[:, n], np.where(np.isin(at, homes), suits(X, limits) + sum(favour), -99))
    best = np.zeros((H, W), 'f4') - 1e9; out = np.zeros((H, W), 'u1'); on = np.zeros((H, W), 'f4'); on[row, col] = 1; md = ('nearest', 'wrap')
    for n in KINDS:                                                                      # wide again: the mean wish of the land around, but only among the kinds this biome can have
        have = S[:, n] > -90
        if not have.any(): continue
        a = np.zeros((H, W), 'f4'); k = a.copy(); k[row[have], col[have]] = 1; a[row[have], col[have]] = np.maximum(S[have, n], -12); a = gaussian_filter(a, 2, mode=md) / np.maximum(gaussian_filter(k, 2, mode=md), 1e-3)
        mine = np.zeros((H, W), bool); mine[row[have], col[have]] = True; go = mine & (a > best); out[go] = n; best[go] = a[go]
    rock_lands = local(w, X, row, col, b)
    for n, m in rock_lands.items(): out[row[m], col[m]] = n
    uncross(out, [n for n in KINDS if (out == n).any()], on > 0); return out
