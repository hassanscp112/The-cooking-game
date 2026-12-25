"""The icon: the pepper cook by the camp fire, very happy. It is a picture of the game itself, taken with
    godot res://tests/menu_play.tscn -- OUT_DIR "start; wait 2; glass 0; nobody; sit cook_1 1 delighted; wait 1; cam 0.45 1.2 5.0 1.33 1.27 5.32 74; wait .3; shot icon"
at 1280 x 720.   python make_icon.py icon.png X Y      (X Y: the middle of the head in the small picture, 640 x 360)"""
import sys
from pathlib import Path

from PIL import Image

OUT = Path(__file__).resolve().parents[2] / "game" / "assets" / "ui"
shot = Image.open(sys.argv[1]).convert("RGB")
small = shot.resize((shot.width * 360 // shot.height, 360), Image.NEAREST)      # one dot is one dot again
small = small.point(lambda v: min(255, round(v * 1.30)))                         # it has to stand out when it is tiny
x, y = int(sys.argv[2]), int(sys.argv[3])


def cut(wide, times):
    a = wide // 2
    return small.crop((x - a, y - a, x + a, y + a)).resize((wide * times, wide * times), Image.NEAREST)


cut(128, 4).save(OUT / "icon.png")
cut(216, 2).convert("RGBA").save(OUT / "icon_front.png")         # Android cuts its own shape out: the middle two thirds stay
Image.new("RGB", (432, 432), (24, 38, 42)).save(OUT / "icon_back.png")
