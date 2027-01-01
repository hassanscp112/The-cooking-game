"""Sun, moon and stars for every latitude and day, for step 3 and for everybody who needs light. Plain geometry of a leaning globe, nothing is measured or tuned.

    sun(lat, month) -> mean sunlight above the air (W/m2), length of the day (hours)
    sky() -> what sky.json holds: tables for the game, and how to use them
Day 0 is the start of 1 January; angles are in degrees unless a name says otherwise. All works on single numbers and on arrays."""
import numpy as np

SUN = 1361.                    # W/m2     sunlight above the air
LEAN = 23.44                   # degrees  how far the Earth leans: makes the seasons
OVAL = .0167                   # -        how far its path is from a circle; nearest to the sun on 3 January
YEAR = 365.25                  # days
MOON_LEAN = 5.14               # degrees  how far the moon's path leans against the sun's
MOON = 29.53                   # days     from full moon to full moon
MONTHS = np.array([31, 28.25, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]); MID = np.cumsum(MONTHS) - MONTHS / 2


def orbit(day):
    """How far north the sun stands (radians) and how strong it is (1 = mean)."""
    m = 2 * np.pi * (np.asarray(day, 'f8') - 2.5) / YEAR; lam = m + 2 * OVAL * np.sin(m) + 1.25 * OVAL ** 2 * np.sin(2 * m) + np.radians(282.9)
    return np.arcsin(np.sin(np.radians(LEAN)) * np.sin(lam)), (1 + OVAL * np.cos(m + 2 * OVAL * np.sin(m))) ** 2 / (1 - OVAL ** 2) ** 2


def sunlight(lat, day):
    """Mean light of a day above the air in W/m2, hours of day, mean height of the sun (sine) while it shines."""
    p = np.radians(np.clip(lat, -89.9, 89.9)); d, q = orbit(day); h = np.arccos(np.clip(-np.tan(p) * np.tan(d), -1, 1))
    s = np.maximum(SUN * q / np.pi * (h * np.sin(p) * np.sin(d) + np.cos(p) * np.cos(d) * np.sin(h)), 0)
    return s, 24 * h / np.pi, np.clip(s / (SUN * q * np.maximum(h / np.pi, .02)), .02, 1)


def sun(lat, month):
    """Mean sunlight above the air in W/m2 and length of the day in hours, in the middle of a month (0 to 11)."""
    s, h, _ = sunlight(lat, MID[month]); return s, h


def hours(lat, decl, low=0.):
    """Hours a day in which something that stands `decl` north of the equator is more than `low` above the horizon."""
    p, d = np.radians(np.clip(lat, -89.9, 89.9)), np.radians(decl); return np.degrees(np.arccos(np.clip((np.sin(np.radians(low)) - np.sin(p) * np.sin(d)) / (np.cos(p) * np.cos(d)), -1, 1))) / 7.5


def top(lat, decl):
    """Height at which it crosses the middle of the sky, and on which side: 1 to the south, -1 to the north."""
    return 90 - np.abs(np.asarray(lat, 'f8') - decl), np.where(np.asarray(lat) >= decl, 1, -1)


def place(lat, decl, hour):
    """Where it stands, `hour` hours after it crossed the middle of the sky: height, and direction (0 north, 90 east, 180 south, 270 west)."""
    p, d, t = np.radians(lat), np.radians(decl), np.radians(np.asarray(hour) * 15.); h = np.arcsin(np.clip(np.sin(p) * np.sin(d) + np.cos(p) * np.cos(d) * np.cos(t), -1, 1))
    return np.degrees(h), np.degrees(np.arctan2(-np.cos(d) * np.sin(t), np.sin(d) * np.cos(p) - np.cos(d) * np.cos(t) * np.sin(p))) % 360


def rising(lat, decl):
    """Direction where it rises (90 is east); it sets as far on the other side. None: it does not rise or never sets."""
    x = np.sin(np.radians(decl)) / np.cos(np.radians(np.clip(lat, -89.9, 89.9))); return np.where(np.abs(x) < 1, np.degrees(np.arccos(np.clip(x, -1, 1))), np.nan)


def sky():
    la = np.arange(90, -91, -5); d = np.degrees(orbit(MID)[0]); L, D = la[:, None], d[None]; r = lambda a, k=1: [[None if x != x else round(float(x), k) for x in q] for q in np.broadcast_to(a, (len(la), 12))]
    day = hours(L, D, -.83); full = -D                                                     # the sun counts as up when its rim is, and air lifts it a little; the full moon stands where the sun stood half a year ago
    lo, hi = np.minimum(top(L, full - MOON_LEAN)[0], top(L, full + MOON_LEAN)[0]), np.minimum(90, np.maximum(top(L, full - MOON_LEAN)[0], top(L, full + MOON_LEAN)[0]))
    return {
        'about': 'Sun, moon and stars by latitude (rows: latitudes) and month (columns: January to December, middle of the month). Degrees and hours; heights below 0 are under the horizon. Exact places at any time: place(), in s3_sky.py.',
        'latitudes': la.tolist(), 'lean': LEAN, 'days_in_a_year': YEAR,
        'sun_north_of_equator': [round(float(x), 2) for x in d],
        'day_hours': r(day), 'dusk_hours': r((hours(L, D, -6) - day) / 2, 2), 'dark_hours': r(24 - hours(L, D, -18)),
        'noon_height': r(top(L, D)[0]), 'noon_side': 'the sun stands in the south at noon where the latitude is larger than sun_north_of_equator, else in the north; it always rises in the east',
        'sunrise_direction': r(rising(L, D)), 'sunset_direction': '360 minus sunrise_direction',
        'light': r(sunlight(L, MID[None])[0], 0),
        'moon': {'days_from_full_to_full': MOON, 'full_moon_height_lowest': r(lo), 'full_moon_height_highest': r(hi), 'full_moon_hours': r(hours(L, full)),
                 'rules': ['The full moon rises when the sun sets and stands highest at midnight; every day later it rises about 49 minutes later. New moon: it goes with the sun and is not seen. Waxing half moon: highest at sunset. Waning half moon: highest at sunrise.',
                           'In summer the full moon goes low, in winter high: the other way round than the sun.',
                           'North of the tropics the waxing moon is lit on its right side, south of them on its left, at the equator from below.']},
        'stars': {'day_of_the_sky_hours': 23.934, 'rules': ['The pole of the sky stands above the horizon as high as the latitude: in the north on the northern half, in the south on the southern half. All stars turn round it, against the clock when one looks north, with the clock when one looks south.',
                           'Stars nearer to that pole than the latitude never set. At the equator every star rises and sets, straight up and straight down.',
                           'Every night a star rises 4 minutes earlier, so every month shows a new part of the sky at midnight: midnight_hour_angle is the part (in hours, 0 to 24) that stands in the middle.',
                           'The band of the milky way is a great circle that leans 63 degrees against the equator of the sky; its bright middle stands 29 degrees south of that equator at hour 17.8, so it is seen best from the south in the middle of the year.'],
                  'midnight_hour_angle': [round(float(x), 1) for x in ((MID - 79.3) / YEAR * 24 + 12) % 24]},
        'tides': {'hours_between_high_waters': 12.42, 'rules': ['High water comes 50 minutes later every day. The range is greatest one to two days after full and new moon (the layer tide), and at half moon about 0.4 times as much where tides come twice a day.']},
    }
