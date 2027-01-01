"""Helper of s6_rivers: how much water runs off, when the water cycle's step has not said so yet (then only rain and temp are there).
A bucket of ground water by month: rain falls, snow waits until it melts, plants and sun take what they can, the rest runs off."""
import numpy as np
from world import *

DAYS = np.array([31, 28.25, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31])
MID = np.array([16, 45, 75, 105, 136, 166, 197, 228, 258, 289, 319, 350])


def sky(lat):
    """Sunlight at the top of the air, MJ per m2 and day, by month and latitude in degrees."""
    p = np.radians(lat)[None]; d = 0.409 * np.sin(2 * np.pi * MID / 365 - 1.39)[:, None]; near = 1 + .033 * np.cos(2 * np.pi * MID / 365)[:, None]
    s = np.arccos(np.clip(-np.tan(p) * np.tan(d), -1, 1)); return 37.6 * near * (s * np.sin(p) * np.sin(d) + np.cos(p) * np.cos(d) * np.sin(s))


def thirst(temp, lat):
    """What the air would take from wet ground, mm a month (Oudin 2005: sunlight and heat only)."""
    return sky(lat)[:, :, None].astype('f4') / 2.45 * np.clip(temp + 5, 0, None) / 100 * DAYS[:, None, None].astype('f4')


def bucket(rain, temp, lat, hold=150., quick=.15, years=4):
    """runoff, evap, snow by month, mm. hold: water the ground keeps (mm). quick: share of rain on full ground that never sinks in."""
    pet = thirst(temp, lat); s = np.full(rain.shape[1:], hold * .5, 'f4'); snow = np.zeros_like(s); run, ev, lie = (np.zeros_like(rain) for _ in range(3))
    for y in range(years):
        for m in range(12):
            t, p = temp[m], rain[m]; white = np.clip((1.5 - t) / 5, 0, 1); snow += p * white; melt = np.minimum(snow, np.clip(t + 2, 0, None) * 2.5 * DAYS[m]); snow -= melt
            inn = p * (1 - white) + melt; q = inn * quick * (s / hold); inn -= q; full = np.clip(s / hold, 0, 1)
            e = np.minimum(pet[m], inn + s * (1 - np.exp(-pet[m] / hold * (0.5 + full)))); s = s + inn - e; over = np.maximum(s - hold, 0); s -= over
            run[m], ev[m], lie[m] = q + over, e, snow
        snow = np.minimum(snow, 2000)
    return run, ev, lie, pet
