"""The whole system on one world:   python3 run.py earth      python3 run.py first     [from-step]
Heat and wind, and water and rivers, need each other, so they take turns. 's5_weather.tell' means the function tell of that step; 'first' is a short round that only feeds the next step."""
import importlib, importlib.util, os, sys, time
import numpy as np
import no_cross
from world import *

ORDER = [('s1_continents', 1), ('s2_mountains', 2), ('s3_heat.first', 3), ('s4_wind.first', 4), ('s3_heat', 3), ('s4_wind.first', 4), ('s3_heat', 3), ('s4_wind.first', 4), ('s3_heat', 3), ('s4_wind', 4), ('s5_water', 5), ('s6_rivers', 6), ('s5_water', 5), ('s5_weather', 5), ('s6_rivers', 6), ('s7_soil', 7), ('s8_life', 8), ('s5_weather.tell', 8), ('s9_details', 9)]

BESIDE = {'s3_state': 3, 's4_ground': 4, 'sky': 5, 'weather': 5, 'fine': 6, 'fine_more': 6, 'soils': 7, 'life': 8, 'details': 9}      # what steps keep beside their layers


TIDY = {'s2_mountains': ('rock',), 's6_rivers': ('form', 'rock'), 's7_soil': ('soil',)}            # maps of codes that no step of their own looks through for small plus shapes
FIXED = {'form': (9, 17, 18)}                                       # codes that stand for what another map shows (salt, ice, lakes): they stay as they are


def clean(name, start):
    """Takes away what an older run of this machine made from this step on, so that no step reads a ground or an ice that is no longer true"""
    d = f'{MINE}/{name}'
    for f in os.listdir(d) if os.path.isdir(d) else ():
        n = f.split('.')[0]; made = LAYERS[n][0] if n in LAYERS else BESIDE.get(n, 0)
        if made >= start and f.endswith(('.npy', '.npz', '.json')): os.remove(f'{d}/{f}')


def tidy(w, step):
    for n in TIDY.get(step, ()):
        a = np.array(w.get(n)); fixed = FIXED.get(n, ()); on = (w.get('land') > 0 if w.has('land') else w.get('raw') > 0); m = np.where(on, a, 0); done = 0
        for again in range(4):                                       # curing one code can make a plus of another
            k = no_cross.cure(m, on & ~np.isin(m, fixed), skip=(0,) + fixed); done += k
            if not k: break
        if done: w.put(n, np.where(on, m, a).astype(a.dtype))


def go(name, start=1):
    clean(name, start); w = World(name); real_ground = name in ('earth', 'mirror')
    for turn, (step, n) in enumerate(ORDER):
        if n < start or (real_ground and n in (1, 2)): continue        # the Earth has its mountains already
        t = time.time(); w.memory.clear(); mod, _, job = step.partition('.')
        if importlib.util.find_spec('steps.' + mod) is None: print(f'{step}: not there yet, left out', flush=True); continue
        m = importlib.import_module('steps.' + mod); getattr(m, job, m.run if job == 'first' else None)(w) if job else m.run(w)
        tidy(w, step)
        print(f'{step}: {time.time() - t:.0f} s', flush=True)

if __name__ == '__main__': go(sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 1)
