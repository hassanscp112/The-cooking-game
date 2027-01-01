"""Proof of step 9 on dated sightings of living things, and the tuning of the measured rules.   python3 -m steps.s9_proof          python3 -m steps.s9_proof tune

What it is measured on: 174 million sightings of iNaturalist (through GBIF, 2027-01-01), each with place, day and minute, and the real weather of the nearest station (GHCN daily, 2021 to 2023). For every sighting of a kind (up to 9,000 in the Americas, 9,000 in the rest of the world) there are four others, of anything, from the same half degree of the Earth. So where people live and what lives there can't help; only the day, the hour and the weather tell them apart.
Two numbers: `right`, how often the rule gives the real sighting more than another one beside it (.5 is luck, 1 is perfect), and `times`, how many times as often one meets it when the rule says yes (over .5) than when it says no (under .2).
Tuned on the Americas (west of 30 W) only. Conditions that no station reports (cloud, wind, dew) stay as they are in the books and take no part here.
The table: /mnt/project-files/world-system/details/sightings.npz. People look more on fine days and in daylight; comparing with other sightings of the same place takes most of that out, not all."""
import copy, os, sys
import numpy as np
from steps.s9_book import RULES

TABLE = os.environ.get('SIGHTINGS', '/mnt/project-files/world-system/details/sightings.npz')
WHO = {'mushrooms': 'mushrooms_after_rain', 'morels': 'the_first_mushrooms_of_spring', 'jelly fungi': 'jelly_on_dead_twigs', 'earthstars': 'stars_that_open_in_the_rain', 'slime moulds': 'yellow_threads_that_wander', 'slugs and snails': 'snails_on_the_path', 'earthworms': 'worms_on_the_path', 'salamanders': 'salamanders_in_the_rain', 'frogs': 'the_frogs_begin',
       'fireflies': 'lights_in_the_grass', 'cicadas': 'cicadas_in_the_heat', 'crickets': 'crickets_tell_the_heat', 'bush crickets': 'crickets_tell_the_heat', 'butterflies': 'butterflies_wait_for_the_sun', 'bumblebees': 'bees_have_their_hours', 'honey bees': 'bees_have_their_hours', 'dragonflies': 'dragonflies_hunt_at_noon', 'moths': 'moths_round_the_lamp', 'bats': 'bats_come_out', 'barn swallow': 'the_swallows_are_back',
       'marmots': 'the_whistle', 'lizards and snakes': 'lizards_on_the_warm_wall', 'mayflies': 'dancing_clouds_over_the_water', 'spring wood flowers': 'flowers_before_the_roof_closes', 'geese and cranes': 'arrows_in_the_sky', 'deer': 'the_edge_at_dusk', 'vultures': 'circles_in_the_sky', 'orb webs': 'webs_of_pearls'}


def load():
    z = np.load(TABLE); return {k: z[k] for k in z.files}


def rows(T, group, rule):
    """Sightings of this kind in lands where the rule can be: index arrays west, east"""
    j = list(T['names']).index(group); m = (T['gr'] == j) & (np.isin(T['biome'][:, 0], rule['biomes']) if rule['biomes'] else True); west = T['lon'][:, 0] < -30; return np.where(m & west)[0], np.where(m & ~west)[0]


def worth(T, rule, idx):
    s = 1.
    for q, p in rule['when'].items():
        if q in T: x = T[q][idx].astype('f4'); v = np.interp(np.nan_to_num(x, nan=-999), *zip(*p)).astype('f4'); s = s * np.where(np.isfinite(x), v, np.nan)
    return np.broadcast_to(s, T['lat'][idx].shape)


def score(s):
    ok = np.isfinite(s[:, 0]); a, b = s[ok, :1], s[ok, 1:]; f = np.isfinite(b); right = ((a > b) + .5 * (a == b))[f].mean(); no = .2 if (b[f] < .2).mean() > .02 else .5; hi, lo = (a >= .5).mean() / max((b[f] >= .5).mean(), 1e-4), (a < no).mean() / max((b[f] < no).mean(), 1e-4); return right, hi / max(lo, 1e-3), int(ok.sum())


def good(s):
    """What the tuning raises: how much more the rule gives to the real one than to its neighbours"""
    ok = np.isfinite(s).all(1); s = s[ok] + .06; return np.log(s[:, 0] / s.mean(1)).mean()


NICE = {'rain': 1, 'warm_sum': 10, 'dry_days': .5, 'high': 1, 'low': 1, 'week': 1, 'sun': 1, 'dusk': .1, 'dawn': .1, 'length': .1, 'since_cold': 5, 'chill': .5}
def tune(T, rule, groups, rounds=3):
    """Moves the points of a rule along their quantity, one after the other, on the west only."""
    idx = np.concatenate([rows(T, g, rule)[0][:6000] for g in groups]); r = copy.deepcopy(rule); qs = [q for q in r['when'] if q in T]
    part = lambda q, p: np.where(np.isfinite(T[q][idx]), np.interp(np.nan_to_num(T[q][idx].astype('f4'), nan=-999), *zip(*p)), np.nan); P = {q: part(q, r['when'][q]) for q in qs}; best = good(np.prod([P[q] for q in qs], 0))
    for n in range(rounds):
        for q in qs:
            unit = next((v for k, v in NICE.items() if q.startswith(k)), 1); rest = np.prod([P[k] for k in qs if k != q], 0) if len(qs) > 1 else 1.; pts = r['when'][q]; lo, hi = np.nanpercentile(T[q][idx].astype('f4'), [1, 99]); wide = (hi - lo)
            for i in range(len(pts)):
                for step in (.2, .1, .05, .025):
                    for way in (-1, 1):
                        while True:
                            new = copy.deepcopy(pts); new[i][0] = round(round((pts[i][0] + way * max(step * wide, unit)) / unit) * unit, 3)
                            if any(a[0] >= b[0] for a, b in zip(new, new[1:])) or not lo - .1 * wide <= new[i][0] <= hi + .1 * wide: break
                            v = part(q, new); g = good(rest * v)
                            if g <= best + 2e-4: break
                            best, pts, P[q] = g, new, v
            r['when'][q] = pts
    return r, best


def main(do_tune=False, only=None):
    T = load(); R = {r['id']: r for r in RULES}; print(f'{"kind":22}{"rule":34}  Americas: right times      n   | rest of the Earth: right times      n')
    for n, rid in enumerate(dict.fromkeys(WHO.values())):
        if only is not None and n % 4 != only: continue
        groups = [g for g in WHO if WHO[g] == rid]; r = R[rid]
        if do_tune:
            new, _ = tune(T, r, groups); print(rid, {q: p for q, p in new['when'].items() if p != r['when'][q]}); r = new
        for g in groups:
            (a, b, n), (c, d, m) = (score(worth(T, r, i)) for i in rows(T, g, r)); print(f'{g:22}{rid:34}  {a:15.2f} {b:5.1f} {n:6}   | {c:24.2f} {d:5.1f} {m:6}', flush=True)


if __name__ == '__main__': main('tune' in sys.argv, int(sys.argv[2]) if len(sys.argv) > 2 else None)
