"""All insides of the village's houses, found by their files: room_NAME.py. Nothing to change here for a new one."""
import glob
import importlib
import os

from hand import place                                          # noqa: F401 (make.py asks for it here)
from room import finished

ALL = {}
for _f in sorted(glob.glob(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'room_*.py'))):
    _n = os.path.basename(_f)[5:-3]
    if _n == 'washer':                                         # it has tiles of its own and bakes itself: room_washer.py. Loaded here it would put its tiles under all the others
        continue
    ALL[_n] = finished(importlib.import_module('room_' + _n).build, _n)
