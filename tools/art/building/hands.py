# The packed house corner under a real mouse and keyboard, as a person sits before it. It reads where it stands from what the program says ("-- talk") and
# steers by that, but everything it does goes through the window: mouse, buttons, keys. Needs python-xlib.
#   xvfb-run -a -s "-screen 0 1280x720x24" python3 hands.py OUT_DIR WORK_DIR/out/NAME.exe
import sys, time, subprocess, math, re
from Xlib import X, XK, display
from Xlib.ext import xtest
from PIL import Image
out, pack = sys.argv[1], sys.argv[2]
start = ["godot", "--main-pack", pack] if pack.endswith((".exe", ".pck")) else ["godot", "--path", pack, "res://building/corner.tscn"]
log = out + "/log.txt"
g = subprocess.Popen(start + ["--audio-driver", "Dummy", "--resolution", "1280x720", "--position", "0,0", "--", "talk", "small"], stdout=open(log, "w"), stderr=subprocess.STDOUT)
d = display.Display(); root = d.screen().root
d.change_keyboard_control(auto_repeat_mode=X.AutoRepeatModeOff); d.sync()      # a slow picture must not turn one press into ten
bad = []


def large(yes):                                              # the program draws small while it is steered, and its real picture when one is kept
    while (says()["drawn"] > 400000) != yes: key("F9", 1); time.sleep(.05); key("F9", 0); pictures(3)


def grab(name):
    large(True); pictures(1)
    a = root.get_image(0, 0, 1280, 720, X.ZPixmap, 0xffffffff)
    Image.frombytes("RGB", (1280, 720), a.data, "raw", "BGRX").save(f"{out}/{name}.png"); large(False)


def says():
    with open(log, errors="replace") as f:
        l = [x for x in f.read().splitlines() if x.startswith("AT ")]
    if not l:
        return None
    w = l[-1].split()
    return dict(n=len(l), x=float(w[1]), y=float(w[2]), z=float(w[3]), yaw=float(w[5]), pitch=float(w[6]), over=w[8], held=w[10], a=float(w[12]), b=float(w[13]), tall=float(w[15]), done=float(w[17]), drawn=int(w[25]), t=int(w[23]))


def pictures(n):
    a = says()["n"]; t = time.time()
    while says()["n"] < a + n and time.time() - t < 20: time.sleep(.03)
    return says()


def fake(kind, k): xtest.fake_input(d, kind, k); d.sync()
def key(k, down): fake(X.KeyPress if down else X.KeyRelease, d.keysym_to_keycode(XK.string_to_keysym(k)))
def tap(k): key(k, 1); time.sleep(.05); key(k, 0); pictures(3)
def button(b, down): fake(X.ButtonPress if down else X.ButtonRelease, b)


def turn(yaw, pitch):
    for i in range(5):
        s = says(); dx = (s["yaw"] - yaw + math.pi) % (2 * math.pi) - math.pi; dy = s["pitch"] - pitch
        mx, my = round(dx / .0024), round(dy / .0024)
        if abs(mx) < 2 and abs(my) < 2: break
        for k in range(8): xtest.fake_input(d, X.MotionNotify, True, x=round(mx * (k + 1) / 8) - round(mx * k / 8), y=round(my * (k + 1) / 8) - round(my * k / 8)); d.sync(); time.sleep(.01)
        pictures(3)
    return says()


def at(x, y, z):
    s = says(); dx, dy, dz = x - s["x"], y - s["y"], z - s["z"]
    return math.atan2(-dx, -dz), math.atan2(dy, math.hypot(dx, dz))


C = (24.5, -51.0); YAW = 2.5
def world(x, z): return C[0] + x * math.cos(YAW) + z * math.sin(YAW), C[1] - x * math.sin(YAW) + z * math.cos(YAW)


def go(x, z, near=.35):
    key("w", 1)
    for i in range(400):
        s = says()
        if math.hypot(x - s["x"], z - s["z"]) < near: break
        turn(at(x, s["y"], z)[0], -0.05); pictures(1)
    key("w", 0); return pictures(2)


def check(what, ok, more=""):
    print(("ok     " if ok else "WRONG  ") + what, more, flush=True)
    if not ok: bad.append(what)


for i in range(90):
    time.sleep(.5)
    if says() and says()["n"] > 3: break
s = says(); base = s["y"]; print("there after %.0f s" % (i / 2)); grab("a_start")
x, z = world(4.6, -3.2); s = go(x, z); grab("b_walked"); check("walks", math.hypot(x - s["x"], z - s["z"]) < 1, (s["x"], s["z"]))
# pull wall 0 longer, by its end
def pull(what, wx, wy, wz, tx, ty, tz, steps=5):
    a = says(); turn(*at(wx, wy, wz)); s = pictures(2); grab(what + "_1_looks")
    check(what + ": it can be taken", s["over"] != "-", s["over"])
    button(1, 1); s = pictures(2); check(what + ": it is held", s["held"] != "-", s["held"])
    for k in range(1, steps + 1): turn(*at(wx + (tx - wx) * k / steps, wy + (ty - wy) * k / steps, wz + (tz - wz) * k / steps)); pictures(1)
    s = pictures(8); grab(what + "_2_pulled"); button(1, 0); e = pictures(3); check(what + ": let go", e["held"] == "-"); return a, e
e0, e1 = world(4.3, -.05), world(6.1, -.05)
a, e = pull("longer", e0[0], base - 1.1, e0[1], e1[0], base - 1.1, e1[1]); check("wall pulled longer", e["a"] > a["a"] + 1.2 and abs(e["b"] - a["b"]) < .001, (a["a"], e["a"]))
e0, e1 = world(e["a"], -.05), world(3.0, -.05)
a, e = pull("shorter", e0[0], base - 1.1, e0[1], e1[0], base - 1.1, e1[1]); check("and shorter, not under the least", 3.05 < e["a"] < 3.5, e["a"])
e0 = world(1.6, -.47); eave = base - 1.65 + .42 + e["tall"] - .37
a, e = pull("higher", e0[0], eave + .05, e0[1], e0[0], eave + .85, e0[1]); check("walls pulled higher", e["tall"] > a["tall"] + .4, (a["tall"], e["tall"]))
x, z = world(-2.6, -3.2); go(x, z); turn(*at(*[world(1, 1)[0], base + .2, world(1, 1)[1]])); grab("c_after")
tap("b"); s = pictures(4); check("B builds", s["done"] < 420, s["done"]); grab("d_builds")
button(5, 1); button(5, 0); s = pictures(3); d0 = s["done"]
for i in range(6): button(4, 1); button(4, 0)
s = pictures(3); check("the wheel goes through the work", s["done"] > d0 + 20, (d0, s["done"])); grab("e_wheel")
for i in range(45): button(4, 1); button(4, 0); time.sleep(.01)
tap("f"); tap("n"); grab("f_night"); tap("1"); grab("g_morning")
key("w", 1); x, z = world(1.5, 1.5); turn(at(x, base, z)[0], 0); pictures(25); key("w", 0); s = pictures(1)
check("nobody walks through the wall", math.hypot(s["x"] - x, s["z"] - z) > 1.2, (s["x"], s["z"])); grab("h_wall")
ms = [float(l.split()[-1]) for l in open(log, errors="replace") if l.startswith("AT ")]
err = [l for l in open(log, errors="replace") if "ERROR" in l or "Parse" in l]; check("no errors", not err, err[:3])
g.terminate(); print("ALL WELL" if not bad else "WRONG: %s" % bad)
