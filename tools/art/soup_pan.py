"""Iron and coals for the pan of embers under the test pot, cut from photo scans (CC0).  python3 tools/art/soup_pan.py SCANS_DIR"""
import sys
from PIL import Image
S, OUT = sys.argv[1], "game/liquid/art/"
for name, scan, box in [("iron", "iron_worn-dark", (0, 0, 640, 640)), ("coals", "ash_fire-pit", (340, 420, 720, 800))]:
    im = Image.open(f"{S}/{scan}/colour.jpg").convert("RGB")
    im = im.crop(box) if box else im
    im.resize((128, 128), Image.LANCZOS).save(OUT + name + ".png")
