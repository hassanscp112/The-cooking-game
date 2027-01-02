# The packed forest under a real mouse and keyboard, as a person sits before it. Before every file that is given away: twice Hassan got one in which
# the mouse did not turn the view, because a Control as wide as the window swallowed it. Needs python-xlib.
#   xvfb-run -a -s "-screen 0 1280x720x24" python3 hands.py OUT_DIR WORK_DIR/out/NAME.exe all     (one minute; each step says how much the picture changed: 1 to 2 is only wind)
import sys, time, subprocess, numpy as np
from Xlib import X, XK, display
from Xlib.ext import xtest
from PIL import Image
out, pack = sys.argv[1], sys.argv[2]
g = subprocess.Popen(["godot", "--main-pack", pack, "--audio-driver", "Dummy", "--resolution", "1280x720", "--position", "0,0"], stdout=open(out + "/log.txt", "w"), stderr=subprocess.STDOUT)
d = display.Display(); root = d.screen().root
def grab():
    a = root.get_image(0, 0, 1280, 720, X.ZPixmap, 0xffffffff); return Image.frombytes("RGB", (1280, 720), a.data, "raw", "BGRX")
def far(a, b): return float(np.abs(np.asarray(a.crop((0, 200, 1280, 720)), float) - np.asarray(b.crop((0, 200, 1280, 720)), float)).mean())
def key(k, down): xtest.fake_input(d, X.KeyPress if down else X.KeyRelease, d.keysym_to_keycode(XK.string_to_keysym(k))); d.sync()
def tap(k): key(k, 1); time.sleep(1.8); key(k, 0); time.sleep(3.5)
def move(x, y, n=10):
    for i in range(n): xtest.fake_input(d, X.MotionNotify, True, x=x, y=y); d.sync(); time.sleep(.05)
    time.sleep(5)
def step(name, do):
    a = grab(); do(); b = grab(); b.save(f"{out}/{name}.png"); print("%-34s picture changed by %5.1f" % (name, far(a, b)), flush=True)
for i in range(60):                                          # until the forest stands there
    time.sleep(1)
    if np.asarray(grab(), float)[200:].mean() > 25: break
time.sleep(5); print("there after", i, "s"); grab().save(out + "/a_start.png")
step("b_nothing_done", lambda: time.sleep(5))
step("c_mouse_right", lambda: move(30, 0))
step("d_mouse_up", lambda: move(0, -15))
def walk(): key("w", 1); time.sleep(6); key("w", 0); time.sleep(3)
if len(sys.argv) > 3:
    step("e_walk", walk); step("f_to_the_ford", lambda: tap("0")); step("g_mouse_left", lambda: move(-30, 0)); step("h_night", lambda: tap("n")); step("i_escape", lambda: tap("Escape"))
g.terminate()
