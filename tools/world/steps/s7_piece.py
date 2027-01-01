"""Helper of s7_soil: soil, damp, sun and the rest for a whole piece of ground that ground.py has made out of a spot of the map.

    from steps.s7_piece import lay
    t = lay(w, row, col, f['z'], f['dx'], water=f['water'], bare=f['bare'], depth=f['soil'], floor=f['floor'])      f: what ground.finish gives (margin included). With a folder: m = Made(folder), m.table('z') and so on
    t['kind']       u1, which soil (numbers and names in s7_kinds.SOILS, WR is water)
    t['damp']       0 to 1, water in reach of roots, mean of the months when things grow           t['lack']    mm a year that plants lack
    t['sun']        1 is as much as open flat ground gets in those months, .3 deep shade           t['heat']    C of the skin of bare ground at one o'clock in the warmest month
    t['cold']       K that a hollow is colder at dawn                                              t['wind']    m/s at 2 m, mean of the year
    t['deep']       m of loose ground over the rock                                                t['above']   m above the nearest water
All tables are as big as z. The laws are worked out every `step` metres (4: a land of 1 km takes about half a minute) and laid smoothly over the finer ground; the soil's borders are roughened so that no squares show.
colours(t): red, green, blue of the bare ground (0 to 1, as the eye sees it), darker where it is damp, the rock's own colour left to whoever paints the rock."""
import os, sys
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from steps.s7_kinds import CODE, SOILS
from steps.s7_slopes import Ground, climate_at
from steps.s7_soil import soil_on

DARK = .45            # how much darker soaked earth is than dry earth (Lobell and Asner 2002: a third to a half)
HIGH = 8.             # m of the Earth in one metre up of the game (ground.UP)
ROUGH = 5.            # m: how far the soils' borders waver


def lay(w, row, col, z, dx=1., water=None, bare=None, depth=None, floor=None, step=4., seed=7, high=HIGH):
    """tables for a piece of ground. water: its level, nan where dry (or True where water lies); bare: 0 to 1 rock showing; depth: m of loose ground as the maker of the ground has it; floor: 0 to 1 flat ground laid by a river"""
    z = np.asarray(z, 'f4'); k = max(1, int(round(step / dx))); n, m = (s // k for s in z.shape); few = lambda a: np.asarray(a, 'f4')[:n * k, :m * k].reshape(n, k, m, k).mean((1, 3))
    wet = None if water is None else (np.asarray(water) if np.asarray(water).dtype == bool else np.isfinite(water)); g = Ground(few(z), dx * k, climate_at(w, row, col), water=None if wet is None or not wet.any() else few(wet) > .25)
    g.lift = ((g.c['up'] - g.z * high) * 6e-3).astype('f4')        # a hill of the game stands for one eight times as high, and is as cold on top
    grows = [i for i in range(12) if g.T[i] > 5] or [int(np.argmax(g.T))]; hot = int(np.argmax(g.T)); mean = lambda f, months: np.mean([f(i) for i in months], 0)
    t = dict(damp=mean(g.damp, grows), lack=g.lack, sun=mean(g.share, grows), heat=g.warm(hot, 13, 1.), cold=g.cold_air(hot), wind=mean(g.windy, range(12)), deep=g.deep, above=g.above); patch = int(w.get('soil')[row, col]) if w.has('soil') else None
    kind = soil_on(w, row, col, g, patch=patch, floor=None if floor is None else few(floor)); r = np.random.default_rng(seed); i, j = (a * 1. for a in np.meshgrid((np.arange(z.shape[0]) + .5) / k - .5, (np.arange(z.shape[1]) + .5) / k - .5, indexing='ij'))
    out = {a: map_coordinates(np.asarray(np.broadcast_to(b, (n, m)), 'f4'), [i, j], order=1, mode='nearest') for a, b in t.items()}
    for a in (i, j):
        for long in (12., 3.): q = gaussian_filter(r.standard_normal(z.shape, 'f4'), long / dx, mode='wrap'); a += q / q.std() * ROUGH * (long / 12) ** .7 / 2 / step
    out['kind'] = map_coordinates(kind, [i, j], order=0, mode='nearest')
    if wet is not None:                                       # the fine table knows the shore better
        dry = ~wet & (out['kind'] == CODE['WR']); out['kind'][dry] = _dry(kind); out['kind'][wet] = CODE['WR']
    if depth is not None: out['deep'] = np.minimum(out['deep'], np.maximum(depth, .02) * 2)
    if bare is not None: out['deep'] = out['deep'] * (1 - np.clip(bare, 0, 1))
    return out


def _dry(kind):
    """the commonest soil beside water: what lies on a bank where the coarse table says water"""
    a = kind[kind != CODE['WR']]; return np.bincount(a).argmax() if a.size else CODE['FL']


def colours(t):
    """colour of the bare ground, 0 to 1"""
    look = np.zeros((256, 3), 'f4')
    for c, s in SOILS.items(): look[c] = [int(s[2].lstrip('#')[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    c = look[t['kind']]; wet = np.clip((t['damp'] - .5) / .5, 0, 1); return c * (1 - DARK * wet[..., None] ** 2)
