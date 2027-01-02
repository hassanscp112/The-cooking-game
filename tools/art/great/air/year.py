"""One ordinary year at a place, hour by hour, from the world system's weather file into what air.gd reads.
python3 tools/art/great/air/year.py world-system/first-forest/weather-at-the-camp.json     (of the project files)"""
import json, os, sys

d = json.load(open(sys.argv[1]))
y = d["year"]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../../game/assets/great/air/year.json")


def row(s, n=1):
    return [round(float(x), n) if n else int(round(float(x))) for x in s.split()]


o = {"what": "One ordinary year at the camp of world 8, hour by hour by the sun (12: it stands highest), out of world-system/first-forest/weather-at-the-camp.json. "
             "days: sort (see sorts), wind_from in degrees (0 north, 90 east). hours: temp and dew in C, wind in m/s, rain and snow in mm an hour, base of the clouds in m, cloud, fog and thunder in %.",
     "sorts": d["sort_names"], "days": {k: row(y["days"][k], 0) for k in ("sort", "wind_from")},
     "hours": {k: row(v, 0 if k in ("base", "cloud", "fog", "thunder") else 1) for k, v in y["hours"].items()}}
json.dump(o, open(OUT, "w"), separators=(",", ":"))
