# The packed forest under a real mouse and keyboard, as a person sits before it. Before every file that is given away: twice Hassan got one in which
# the mouse did not turn the view, because a Control as wide as the window swallowed it. Needs python-xlib.
#   xvfb-run -a -s "-screen 0 1280x720x24" python3 hands.py OUT_DIR WORK_DIR/out/NAME.exe all     (a slower scene: SIZE=640x360 before it; one minute; each step says how much the picture changed: 1 to 2 is only wind)
import os, sys, time, subprocess, numpy as np
from Xlib import X, XK, display, protocol
from Xlib.ext import xtest
from PIL import Image
out, pack = sys.argv[1], sys.argv[2]; size = os.environ.get("SIZE", "1280x720"); W, H = map(int, size.split("x"))
d = display.Display(); root = d.screen().root; atoms = [d.intern_atom(n) for n in ("WM_PROTOCOLS", "WM_DELETE_WINDOW")]; d.sync()      # these names must be there before the program starts, or its X does nothing
g = subprocess.Popen(["godot", "--main-pack", pack, "--audio-driver", "Dummy", "--resolution", size, "--position", "0,0"], stdout=open(out + "/log.txt", "w"), stderr=subprocess.STDOUT)
def grab():
    a = root.get_image(0, 0, W, H, X.ZPixmap, 0xffffffff); return Image.frombytes("RGB", (W, H), a.data, "raw", "BGRX")
def far(a, b): return float(np.abs(np.asarray(a.crop((0, H * 5 // 18, W, H)), float) - np.asarray(b.crop((0, H * 5 // 18, W, H)), float)).mean())
def key(k, down): xtest.fake_input(d, X.KeyPress if down else X.KeyRelease, d.keysym_to_keycode(XK.string_to_keysym(k))); d.sync()
def tap(k, hold=1.8): key(k, 1); time.sleep(hold); key(k, 0); time.sleep(3.5)
def move(x, y, n=10):
    for i in range(n): xtest.fake_input(d, X.MotionNotify, True, x=x, y=y); d.sync(); time.sleep(.05)
    time.sleep(5)
def step(name, do):
    a = grab(); do(); b = grab(); b.save(f"{out}/{name}.png"); print("%-34s picture changed by %5.1f" % (name, far(a, b)), flush=True)
def window(): return next((c for c in root.query_tree().children if c.get_attributes().map_state == X.IsViewable and c.get_geometry().width > 100), None)
for i in range(60):                                          # until the forest stands there
    time.sleep(1); w = window()
    if w and i % 4 == 2: w.set_input_focus(X.RevertToParent, X.CurrentTime); d.sync()      # there is nobody here who gives a new window the keys
    if np.asarray(grab(), float)[H * 5 // 18:].mean() > 25: break
time.sleep(5); print("there after", i, "s"); grab().save(out + "/a_start.png")
step("b_nothing_done", lambda: time.sleep(5))
step("c_mouse_right", lambda: move(30, 0))
step("d_mouse_up", lambda: move(0, -15))
def walk(): key("w", 1); time.sleep(6); key("w", 0); time.sleep(3)
if len(sys.argv) > 3:
    step("e_walk", walk); step("f_to_the_ford", lambda: tap("0")); step("g_mouse_left", lambda: move(-30, 0)); step("h_night", lambda: tap("n")); step("i_escape", lambda: tap("Escape", .3))
# another window comes to the front: the forest must rest, wake at a click, and close without falling over
def busy(secs=6):
    def used(): a = open(f"/proc/{g.pid}/stat").read().rsplit(")", 1)[1].split(); return int(a[11]) + int(a[12])
    a = used(); time.sleep(secs); return (used() - a) / secs
w = window()
w.set_input_focus(X.RevertToParent, X.CurrentTime); d.sync(); time.sleep(4); b = busy()
d.set_input_focus(X.NONE, X.RevertToNone, X.CurrentTime); d.sync(); time.sleep(8 if W > 1000 else 20); r = busy(); print("rests behind another window: %d %% of a core, before %d %%   %s" % (r, b, "ok" if r < 20 < b else "WRONG"), flush=True)
xtest.fake_input(d, X.MotionNotify, x=W // 2, y=H // 2); xtest.fake_input(d, X.ButtonPress, 1); d.sync(); time.sleep(.4); xtest.fake_input(d, X.ButtonRelease, 1); d.sync(); w.set_input_focus(X.RevertToParent, X.CurrentTime); d.sync(); time.sleep(5)
b = busy(); print("wakes: %d %%   %s" % (b, "ok" if b > 20 else "WRONG")); step("j_mouse_after_it", lambda: move(30, 0))
w.send_event(protocol.event.ClientMessage(window=w, client_type=atoms[0], data=(32, [atoms[1], X.CurrentTime, 0, 0, 0])), event_mask=0); d.sync()
for i in range(60):
    if g.poll() is not None: break
    time.sleep(.5)
print("closes: ended with", g.poll(), "" if g.poll() == 0 else "  WRONG")
if g.poll() is None: g.terminate()
