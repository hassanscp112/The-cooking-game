"""Cuts the kebab's sounds out of CC0 recordings (listed in game/kebab/sound/SOURCES.md).
   Only cutting, loudness, a low cut and held down clicks, with the tools of pan.py; nothing is made or mixed in.   python3 tools/sound/kebab.py RECORDINGS_DIR"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pan
pan.OUT = "game/kebab/sound/"
pan.PRESSED = ("fan_0", "coal_0", "coal_1", "coal_2", "coal_3", "mash_0", "mash_1", "mash_2", "mash_3")
FIN, WOOD, OATS = "fan/788416_whoosh-plastic-diving-fin.mp3", "antlers_sticks/213066_wood-jostling.ogg", "food_squish/151184_moist-oatmeal.ogg"

pan.shot("fan_0", FIN, 90, .06, .56, -22, .6)                                  # something flat and wide swung once through the air
for n, at in enumerate([10.90, 15.90, 6.62, 20.40]):                           # many small light pieces knocking against each other
    pan.shot("coal_%d" % n, WOOD, 260, at, .62, -25, .5)
for n, at in enumerate([1.26, 2.66, 24.98, 29.88]):                            # a hand in something wet and stiff
    pan.shot("mash_%d" % n, OATS, 200, at, .42, -26, .5)
