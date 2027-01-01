"""What a day is made of (part of s5_weather): out of the means of a month, how damp the air is, how far day and night lie apart, on how many days it rains, how cloudy, calm or windy it is.

A month of 10 C tells nothing about a morning in fog. So every quantity gets a mean and a spread, and everything else in this step asks: on how many days is this above that?
    damp     water in the air against what it could hold (relative humidity at 2 m, mean of the month): rain, sea, sun and storms decide
    range    from the night's coldest to the day's warmest (C): dry air and a clear sky let the night cool, sea and wind hold it
    wetdays  share of days with 1 mm of rain or more (New 2000: the same rain falls on more days where it is cool and stormy)
    speed    mean speed of the wind; its days follow Weibull's law with shape `k`
    cloud    share of the sky
    high     heat of the air at 5,500 m: it knows only the wide land around (3,000 km), not the single valley. Ground warmer than that: thunder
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


DAMP = dict(one=.944, lnE=.029, lnP=.058, lnPet=-.042, t=-.091, t2=.013, cold=-.016, sea=.081, seas=-.153, storm=-.246, h=-.083)
DAMP_SEA = .80
RANGE = dict(one=27.9, damp=-23.0, sun=-.5, sunroot=.8, sea=-2.5, wind=-1.8, h=-.3)
WET = dict(one=-1.84, lnP=.80, t=-.17, storm=.215)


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
        t = s.t; pet = np.maximum(s.sun_ * .5 - 60, 5) * .0353 * (.4 + .02 * np.clip(t, 0, 30))                      # mm a day, rough: what sun and heat could dry up
        return dict(one=np.float32(1), lnE=np.log(np.maximum(s.w.get('evap') / s.d, .05)), lnP=s.lnP, lnPet=np.log(pet), t=t / 10, t2=np.maximum(t - 20, 0) / 10, cold=np.maximum(-t, 0) / 10, sea=s.sea, seas=s.sea * np.clip(s.sst - t, -10, 10) / 10,
                    storm=s.storm, h=s.h[None] / 1000)

    def make_damp(s):
        a = lin(DAMP, **s.features()); return np.where(s.land, np.clip(a, .12, .97), DAMP_SEA)
    def make_dew(s): return dewpoint(np.maximum(s.damp, .05) * vapour(s.t))
    def make_range(s):
        a = lin(RANGE, one=1, damp=s.damp, sun=s.sun_ / 300, sunroot=np.sqrt(s.sun_ / 300), sea=s.sea, wind=s.flow, h=s.h[None] / 1000); return np.where(s.land, np.clip(a, 3, 22), 1.5)
    def make_wetdays(s):
        return np.where(s.rain > .01, 1 - np.exp(-np.exp(lin(WET, one=1, lnP=s.lnP, t=s.t / 10, storm=s.storm))), 0)

    def make_low(s):
        """How deep a place lies among its neighbours, -1 a ridge to 1 a valley or basin (within 60 km), and how steep the land is: cold air and fog gather where it is low"""
        m = uniform_filter(s.h, 3, mode=MD); r = np.sqrt(np.maximum(gaussian_filter(s.h ** 2, 1.5, mode=MD) - gaussian_filter(s.h, 1.5, mode=MD) ** 2, 0)); return np.clip((gaussian_filter(s.h, 1.5, mode=MD) - s.h) / (r + 60), -1.5, 1.5)
    def make_open(s): return 1 - gaussian_filter(s.land.astype('f4'), 2, mode=MD)                                     # share of water within 40 km
    def make_rough(s): return np.sqrt(np.maximum(gaussian_filter(s.h ** 2, 1.5, mode=MD) - gaussian_filter(s.h, 1.5, mode=MD) ** 2, 0))
