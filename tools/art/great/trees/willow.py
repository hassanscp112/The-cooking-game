"""The grey willow of the river's edge: no tree, a round grey-green heap as high as a room and wider, of many bent stems out of one place.
   python3 willow.py [shapes] [NAMES]    grows like the thorns (thorns.py). leaves: only its sheet of leaves"""
import sys
import beech, hornbeam, sprays, thorns
from beech import Age, OUT

GROWN = dict(limbs=(0, 1), deep=1, rise=(0, 0), roots=False, fat=1., grow=thorns.grow, place=thorns.place, round_=hornbeam.ROUND)
AGES = dict(
    willow_0=Age(1011, (4.6, 4.9), (.9, 1.), (3.3, 3.5), .070, fs=.6, spray=(.52, .78), gap=.20, grid=.014, leaves=(99999, 520, 150), levels=((1600, .003), (260, .010), (60, .024)), **GROWN,
                 more=dict(skin=True, stems=(13, .85), air=2300, low=(1.2, .15), lumps=.13, dome=.42, lean=.35, hold=.15, trunk=.4)),
    willow_1=Age(1027, (2.5, 2.7), (.5, .6), (1.75, 1.9), .036, fs=.45, spray=(.42, .60), gap=.15, grid=.009, leaves=(99999, 280, 80), levels=((700, .0025), (120, .008), (30, .016)), **GROWN,
                 more=dict(skin=True, stems=(8, .45), air=1100, low=(.6, .10), lumps=.16, dome=.40, lean=.2, hold=.15, trunk=.2)))

if __name__ == '__main__':
    only = [x for x in sys.argv[1:] if x in AGES]
    if only or 'leaves' not in sys.argv:
        beech.make(AGES, only)
    if 'leaves' in sys.argv or len(sys.argv) < 2:
        sprays.willow(OUT + '/willow_leaves.png')
