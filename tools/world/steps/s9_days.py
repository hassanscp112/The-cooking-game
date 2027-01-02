"""Helper of s9_details: the weather of single days. from_step takes the days of the weather step (s5_days: neighbours share their weather, storms cross the map). made_up is a stand-in out of what the big map says of a place, for worlds without that step. Both give the same names: WEATHER in s9_laws. The game may bring days of its own.

Wet and dry days follow each other like beads (Geng 1986: a wet day comes after a wet one with .25 + .75 of the share of wet days), rain of a wet day is a gamma draw, warmth wanders with a memory of .7 from day to day, more where storms pass; on top whole seasons are too warm or too cool (so that summers differ by .8 C, as 21,595 stations of the Americas do from 2021 to 2023). Clear days have warm noons and cold nights (Hargreaves 1985, as in s7_slopes). Warm lands get their rain after the hottest hour, cool lands at any hour."""
import numpy as np

MID = np.array([15.5, 45., 74.5, 105., 135.5, 166., 196.5, 227.5, 258., 288.5, 319., 349.5])


def smooth(m):
    """Twelve months -> 365 days, straight between the middles of the months."""
    return np.interp(np.arange(365) + .5, np.r_[MID[-1] - 365, MID, MID[0] + 365], np.r_[m[-1], m, m[0]])


def made_up(P, seed=0, years=1):
    """{name: (365, years)}. P: a place of s9_details.place."""
    g = np.random.default_rng([int(seed), int((P['lat'] + 90) * 8), int((P['lon'] + 180) * 8)]); S = (365, years); q = {k: smooth(np.asarray(P['by_month'][k], 'f8'))[:, None] for k in ('temp', 'rain', 'blow', 'gust', 'storm')}; T, R = q['temp'], np.maximum(q['rain'], 0)
    heavy = np.clip(2 + .15 * (T + 5), 1.5, 5) + .04 * R * np.clip((T - 5) / 15, 0, 1); share = np.clip(R / 30.4 / heavy, 0, .93); wet = np.zeros(S, bool); was = g.random(years) < share[0]; u = g.random(S)
    for d in range(365): was = u[d] < np.where(was, .25 + .75 * share[d], .75 * share[d]); wet[d] = was
    warm = np.clip((T - 12) / 9, 0, 1); rain = np.where(wet, np.maximum(g.gamma(.75, heavy / .75, S), .2), 0)
    sun = .85 - .5 * (1 - np.exp(-R / 90)); dry_cloud = np.clip((1 - sun - share * .85) / np.maximum(1 - share, .07), .08, .8); cloud = np.where(wet, np.clip(.85 - .2 * warm + .1 * g.standard_normal(S), .45, 1), np.clip(g.beta(1.2 * dry_cloud / .5 + .1, 1.2 * (1 - dry_cloud) / .5 + .1, S), 0, 1))
    sd = .6 + .6 * q['storm'] + .05 * P['swing'] * np.clip((5 - T) / 15, 0, 1); a = np.zeros(S); x = g.standard_normal(years); e = g.standard_normal(S)
    for d in range(365): x = .7 * x + .714 * e[d]; a[d] = x
    slow = g.standard_normal((9, years)); a = .9 * a + .42 * np.array([np.interp(np.arange(365) / 52., np.arange(9), slow[:, y]) for y in range(years)]).T * 1.2        # whole seasons too warm or too cool
    mid = T + sd * a + np.where(T > 12, -1.5, 1.) * (wet - share); spread = np.clip(((.25 + .5 * (1 - .85 * cloud)) / .17) ** 2, 2, 19) * np.clip(.6 + P['sea_km'] / 250, .6, 1) * np.where(wet, .8, 1.)
    moist = np.clip(R / np.maximum(smooth(np.asarray(P['by_month']['pet'], 'f8'))[:, None], 8), 0, 1.5); low, high = mid - spread / 2, mid + spread / 2; dew = np.minimum(low + .3 - 11 * np.clip((.8 - moist) / .8, 0, 1) ** 1.5 * np.clip((P['sea_km'] + 10) / 60, .3, 1) + 1.5 * g.standard_normal(S) + 1. * wet, high - .5)
    wind = q['gust'] * np.sqrt(-np.log(np.maximum(1 - g.random(S), 1e-9))) / .886 * np.where(wet, 1.15, .96); come = (smooth_circle(P['by_month']['from_'])[:, None] + np.degrees(g.vonmises(0, 3 * np.clip(q['blow'] / q['gust'], .02, 1), S))) % 360
    shower = g.random(S) < warm; start = np.where(shower, np.clip(15.5 + 2 * g.standard_normal(S), 10, 21), g.random(S) * 20); hours = np.clip(np.where(shower, .5 + rain / 9, 1 + rain / 1.4), .3, 24 - start)
    fog = smooth(np.asarray(P['by_month']['fog'], 'f8'))[:, None] / 100 if 'fog' in P['by_month'] else 0.
    return dict(rain0=rain, high=high, low=low, cloud=cloud, wind=wind, wind_from=come, dew_point=dew, rain_from=start, rain_hours=hours, thunder=(wet & shower & (rain > 4) & (g.random(S) < .6)) * 1., foggy=(g.random(S) < fog) * 1., dusty=np.zeros(S))


def smooth_circle(deg):
    a = np.radians(np.asarray(deg, 'f8')); return np.degrees(np.arctan2(smooth(np.sin(a)), smooth(np.cos(a)))) % 360


def from_step(places, seed=0, years=1):
    """Days of the weather step, one {name: (365, years)} for each place. Its rain falls in one piece around an hour (the same sentences as hours() there), so a start and a length say it all. Many places at once are quicker."""
    from steps.s5_days import Days, course
    w = places[0]['_world']
    if getattr(w, 'days_', None) is None or w.days_.seed != int(seed): w.days_ = Days(w, seed, sky=(getattr(w, 'weather', None) or {}).get('sky'))
    o = {k: np.asarray(v, 'f8') for k, v in w.days_.at([P['lat'] for P in places], [P['lon'] for P in places], years).items() if np.ndim(v) == 2}; h = np.arange(24) + .5; coast, cold, loud = o['coast'] > .5, o['mean'] < 2, o['thunder'] > .5; at = np.zeros(o['rain'].shape)
    for m, name in ((~loud & ~cold, 'rain'), (~loud & cold, 'snow'), (loud & coast, 'thunder coast'), (loud & ~coast, 'thunder inland')): q = np.cumsum(course(name, h)); at[m] = np.interp(o['hour'][m] * q[-1], q, h)
    n = np.clip(o['rain'] / (np.where(loud, 7., 1.1 + 4 * o['shower'] ** 2) * np.where(cold, .5, 1.)), .8, 20); d = dict(rain0=o['rain'], high=o['high'], low=o['low'], cloud=o['cloud'], wind=o['wind'], wind_from=o['wind_from'], dew_point=o['dew'], rain_from=np.clip(at - n / 2, 0, 24 - n), rain_hours=n, thunder=o['thunder'], foggy=o['fog'], dusty=o['dust'])
    return [{k: v[i].reshape(years, 365).T for k, v in d.items()} for i in range(len(places))]
