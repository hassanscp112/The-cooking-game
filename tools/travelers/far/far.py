"""What those have in common who come from far away (Hassan, 2027-01-01: "special customers that are visually different and distinguishable"). Each of them
carries the tools of one hard place on its back, much larger than what a usual traveler has, and wears one strong colour nobody else on the road has."""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'hooded'))
from common import *  # noqa

COPPER, VERDIGRIS = hexc('#bd6f3e'), hexc('#6aa08c')


def fur(a, colour, cm=15., k=1.2):
    return np.asarray(colour) * photo('curl', a['u'], a['v'], cm) ** k * (1 + .28 * np.clip(a.get('fold', np.zeros(len(a['p']))), -1, 1))[:, None]


def hoop(at, R, path, r, m=5):
    """a bent stick, its points in its own plane"""
    P = np.array([V3(x, y, z) for x, y, z in path]) @ np.asarray(R).T + at
    return rope(P, r, m)


def turned_to(v, R, at):
    return np.asarray(v, float) @ np.asarray(R, float).T + np.asarray(at, float)
