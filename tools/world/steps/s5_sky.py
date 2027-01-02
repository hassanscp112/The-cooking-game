"""What a day is made of (part of s5_weather): out of the means of a month, how damp the air is, how far day and night lie apart, on how many days it rains, how cloudy, calm or windy it is.

A month of 10 C tells nothing about a morning in fog. So every quantity gets a mean and a spread, and everything else in this step asks: on how many days is this above that?
    damp     water in the air against what it could hold (relative humidity at 2 m, mean of the month): rain, sea, sun and storms decide
    range    from the night's coldest to the day's warmest (C): dry air and a clear sky let the night cool, sea and wind hold it
    wetdays  share of days with 1 mm of rain or more (New 2000: the same rain falls on more days where it is cool and stormy)
    speed    m/s, mean of the wind's strength at 10 m (the mean wind itself is weaker: days from all sides cancel out)
    cloud    share of the sky covered
    swing    how far the single days lie from the mean of their season (C, root mean square): cold and warm air drawn past by storms
Every number was found on weather stations of the Americas (GSOD, 8 years) and the ERA5 clouds of the Americas; the rest of the Earth is the test."""
import numpy as np
from scipy.ndimage import gaussian_filter, gaussian_filter1d, distance_transform_edt, uniform_filter
from world import *

DAYS = np.array([31, 28.25, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31], 'f4'); MID = np.cumsum(DAYS) - DAYS / 2
MD = ('nearest', 'wrap')


def vapour(t): return 6.112 * np.exp(17.62 * t / (243.12 + t))                                                    # hPa, air full of water
def dewpoint(e): x = np.log(np.maximum(e, 1e-3) / 6.112); return 243.12 * x / (17.62 - x)
def lin(k, **f): return sum(np.float32(v) * f[n] for n, v in k.items())


def sunlight(lat_deg):
    """(12, n): W/m2 above the air, mean of day and night; and the hours of daylight"""
    lat = np.radians(lat_deg); d = .4093 * np.sin(2 * np.pi * (MID - 80.5) / 365.25)[:, None]; h = np.arccos(np.clip(-np.tan(lat) * np.tan(d), -1, 1))
    return (1361 / np.pi * (h * np.sin(lat) * np.sin(d) + np.cos(lat) * np.cos(d) * np.sin(h))).astype('f4'), (24 / np.pi * h).astype('f4')


def smooth(a, km):
    """Mean of the land around on the globe, `km` wide. Any grid n x 2n."""
    n = a.shape[-2]; lat = lats(n); c = np.maximum(np.cos(np.radians(lat)), .05)[:, None]; d = km / 2.355 / (ROUND / 2 / n)
    g = gaussian_filter1d(a * c, d, axis=-2, mode='nearest') / gaussian_filter1d(np.broadcast_to(c, a.shape[-2:]).copy(), d, axis=0, mode='nearest')
    F = np.fft.rfft(g, axis=-1); k = np.arange(F.shape[-1]); return np.fft.irfft(F * np.exp(-.5 * (k * np.pi / n * d / c) ** 2), 2 * n, axis=-1).astype('f4')


DAMP = dict(one=2.228, t=-.319, rain=.189, thirst=-.178, dry=-.628, sea=.954, sea_far=-.481, seas=-.513, storm=-1.134, dry_storm=-1.719, h=-.333, cold=-.281)      # of log(damp / (1 - damp)). rain: of 600 km around; dry: this month, dry_storm: storms over land that is dry all the year; fitted to how far the dew point lies below the heat at stations (K)
DAMP_SEA = .80
RANGE = dict(one=25.31, damp=-16.73, cloud=-5.74, sunroot=3.02, light=-1.32, speed=-.89, swing=.75, hot=-3.79)
WET = dict(one=-1.84, lnP=.80, t=-.17, storm=.215)
CLOUD = dict(one=.774, lnP=.080, storm=-.013, stormL=-.078, L=-.540, damp=.674, stable=.185, t=-.097, tL=.036)     # stable: cool sea under warm air wears a lid of low cloud
SPEED = dict(one=1.50, flow=.463, storm=1.91, sea=.80)
SWING = dict(one=1.68, pull=2.05, cold=1.23, sea=-1.39)                                                             # pull: root of (how fast it gets colder to the side, C in 200 km) times storms: warm and cold air drawn past by the storms


class Sky:
    """All fields (12, 1024, 2048), f4, made when asked for."""
    def __init__(s, w):
        s.w = w; s.land = w.get('land') > 0; s.h = np.where(s.land, np.maximum(w.get('height'), 0), 0).astype('f4'); s.made = {}
        s.lat = lats(H); s.sun_, s.light = (x[:, :, None] for x in sunlight(s.lat)); s.d = DAYS[:, None, None]

    def __getattr__(s, n):
        if n.startswith('_') or not hasattr(type(s), 'make_' + n): raise AttributeError(n)
        if n not in s.made: s.made[n] = np.asarray(getattr(s, 'make_' + n)(), 'f4')
        return s.made[n]

    def drop(s, *names):
        for n in names: s.made.pop(n, None)

    def make_t(s): return s.w.get('temp')
    def make_sst(s): return to_f(s.w.get('sst'))
    def make_storm(s): return to_f(s.w.get('storms')) / 5
    def make_rain(s): return np.maximum(s.w.get('rain'), 0) / s.d                                                    # mm a day
    def make_u(s): return to_f(s.w.get('wind')[:, 0])
    def make_v(s): return to_f(s.w.get('wind')[:, 1])
    def make_flow(s): return np.hypot(s.u, s.v)                                                                      # speed of the mean wind
    def make_coast(s):
        """km to the sea"""
        d, x = s.w.cell(); p = 80; a = distance_transform_edt(np.pad(s.land, ((0, 0), (p, p)), mode='wrap'), sampling=(d, float(x[H // 4])))[:, p:-p]; return np.minimum(a, 1500)
    def make_sea(s): return np.exp(-s.coast / 60)[None] * np.ones((12, 1, 1), 'f4')
    def make_lnP(s): return np.log(np.maximum(s.rain, .03))

    def features(s):
        t = s.t; pet = np.maximum(s.sun_ * .5 - 60, 5) * .0353 * (.4 + .02 * np.clip(t, 0, 30)); year = s.rain.mean(0) / np.maximum(pet.mean(0), .3)      # pet: mm a day, rough: what sun and heat could dry up
        return dict(one=np.float32(1), t=t / 10, rain=np.log(smooth(s.rain, 600) + .03), thirst=np.log(pet), dry=np.exp(-s.rain / np.maximum(pet, .3) / .3), sea=s.sea, sea_far=np.exp(-s.coast / 300), seas=s.sea * np.clip(s.sst - t, -10, 10) / 10,
                    storm=s.storm, dry_storm=s.storm * np.exp(-year / .3), h=s.h[None] / 1000, cold=np.maximum(-t, 0) / 10)

    def make_damp(s):
        a = lin(DAMP, **s.features()); return np.where(s.land, np.clip(1 / (1 + np.exp(-a)), .06, .97), DAMP_SEA)
    def make_dew(s): return dewpoint(np.maximum(s.damp, .05) * vapour(s.t))
    def make_range(s):
        a = lin(RANGE, one=1, damp=s.damp, cloud=s.cloud, sunroot=np.sqrt(s.sun_ / 300), light=s.light / 12, speed=s.speed, swing=s.swing, hot=np.maximum(s.t - 25, 0) / 10); return np.where(s.land, np.clip(a, 3, 22), 1.5)
    def make_wetdays(s):
        return np.where(s.rain > .01, 1 - np.exp(-np.exp(lin(WET, one=1, lnP=s.lnP, t=s.t / 10, storm=s.storm))), 0)

    def make_cloud(s):
        g = s.w; L = to_c(s.land); wide = smooth(g.get('air'), 3000); sst = g.get('sst'); t = to_c(s.t); st = g.get('storms') / 5; damp = to_c(s.damp); calm = np.clip(wide - sst, -15, 15) / 10 * (1 - L) * (1 - np.clip(g.get('ice'), 0, 1))
        return to_f(np.clip(lin(CLOUD, one=1, lnP=np.log(to_c(s.rain) + .05), storm=st, stormL=st * L, L=L, damp=damp * L, stable=calm, t=t / 10, tL=t / 10 * L), .03, .98))
    def make_speed(s): return np.maximum(lin(SPEED, one=1, flow=s.flow, storm=s.storm, sea=np.where(s.land, s.sea, 1)), .8)
    def make_swing(s):
        a = smooth(s.w.get('air'), 600); d = ROUND / 2 / CH; x = d * np.maximum(np.cos(np.radians(lats(CH))), .1)[:, None]; g = to_f(np.hypot(np.gradient(a, axis=1) / d, (np.roll(a, -1, 2) - np.roll(a, 1, 2)) / 2 / x) * 200)
        return np.maximum(lin(SWING, one=1, pull=np.sqrt(g * s.storm), cold=np.maximum(5 - s.t, 0) / 10, sea=np.where(s.land, s.sea, 1)), .5)

    def make_low(s):
        """How deep a place lies among its neighbours, -1 a ridge to 1 a valley or basin (within 60 km), and how steep the land is: cold air and fog gather where it is low"""
        m = uniform_filter(s.h, 3, mode=MD); r = np.sqrt(np.maximum(gaussian_filter(s.h ** 2, 1.5, mode=MD) - gaussian_filter(s.h, 1.5, mode=MD) ** 2, 0)); return np.clip((gaussian_filter(s.h, 1.5, mode=MD) - s.h) / (r + 60), -1.5, 1.5)
    def make_open(s): return 1 - gaussian_filter(s.land.astype('f4'), 2, mode=MD)                                     # share of water within 40 km
    def make_rough(s): return np.sqrt(np.maximum(gaussian_filter(s.h ** 2, 1.5, mode=MD) - gaussian_filter(s.h, 1.5, mode=MD) ** 2, 0))
