#!/usr/bin/env python3
"""Plays the finished program as a person does, with a real mouse and real keys on the screen: test.gd goes past both, and so nobody noticed that the mouse turned nothing.
  xvfb-run -a -s "-screen 0 640x360x24" python3 play.py OUT_DIR PROGRAM [ARGS]      needs python-xlib, pillow, numpy
At the end another window comes to the front and then it is closed: does it rest, wake and end without falling over?
Says for every step how much of the picture changed, and fails where something should have moved and didn't."""
import os, subprocess, sys, time
import numpy as np
from PIL import Image
from Xlib import X, XK, display, protocol
from Xlib.ext import xtest
out, cmd = sys.argv[1], sys.argv[2:]; os.makedirs(out, exist_ok=True); 
d = display.Display(); root = d.screen().root; W, H = d.screen().width_in_pixels, d.screen().height_in_pixels; atoms = [d.intern_atom(n) for n in ('WM_PROTOCOLS', 'WM_DELETE_WINDOW')]; d.sync(); g = subprocess.Popen(cmd, stdout=open(f'{out}/log.txt', 'w'), stderr=subprocess.STDOUT); bad = []; SLOW = 'wine' in ' '.join(cmd)
def look(): a = root.get_image(0, 0, W, H, X.ZPixmap, 0xffffffff); return Image.frombytes('RGB', (W, H), a.data, 'raw', 'BGRX')
def still(least):
    """waits until the picture has caught up: without a graphics card it is slow. Up to 12 s until something has changed by `least`, then until it rests"""
    t = time.time(); time.sleep(3)
    while time.time() - t < 12 and abs(world(look()) - world(was)).mean() < least: time.sleep(.5)
    p = look()
    for _ in range(4):
        time.sleep(2.5 if SLOW else 1.2); q = look(); c = abs(world(q) - world(p)).mean(); p = q
        if c < 1.5: break
    return p
def key(k, down): xtest.fake_input(d, X.KeyPress if down else X.KeyRelease, d.keysym_to_keycode(XK.string_to_keysym(k))); d.sync()
def tap(k): key(k, 1); time.sleep(.5); key(k, 0); time.sleep(.5)
def mouse(x, y, n=10):
    for _ in range(n): xtest.fake_input(d, X.MotionNotify, True, x=x, y=y); d.sync(); time.sleep(.05)
def click(): xtest.fake_input(d, X.ButtonPress, 1); d.sync(); time.sleep(.4); xtest.fake_input(d, X.ButtonRelease, 1); d.sync()
world = lambda p: np.asarray(p.convert('L').crop((0, H * 18 // 100, W * 78 // 100, H * 72 // 100)).resize((160, 49)), float)      # without the lines of words, and without most of the horse
def step(name, do, moves=True, least=6.0):
    global was
    do(); p = still(least if moves else 0); p.save(f'{out}/{name}.png'); c = abs(world(p) - world(was)).mean(); ok = c > least if moves else c < least; bad.extend([] if ok else [name]); print(f'{"ok   " if ok else "WRONG"} {name}: changed by {c:.1f}, should {"" if moves else "not "}move', flush=True); was = p
t = time.time()
while time.time() - t < 120:
    time.sleep(2); p = np.asarray(look().convert('L'), float)
    if p.std() > 25 and g.poll() is None and time.time() - t > 12: break
time.sleep(5); was = look(); was.save(f'{out}/0_start.png'); print('started after', round(time.time() - t), 's')
step('1_nothing', lambda: None, False)
step('2_mouse_right', lambda: mouse(40, 0))
step('3_mouse_left_back', lambda: mouse(-40, 0))
step('4_mouse_up', lambda: mouse(0, -20))
step('5_mouse_down_back', lambda: mouse(0, 20))
def rides(): key('w', 1); time.sleep(5); key('w', 0); time.sleep(1.5)
step('6_rides', rides, least=1.5)      # it may be a metre only, at two pictures a second
step('7_looks_while_riding', lambda: (key('w', 1), time.sleep(1), mouse(-30, 0), time.sleep(1), key('w', 0)))
step('8_down', lambda: (tap('e'), time.sleep(2)), least=2.0)
step('9_mouse_on_foot', lambda: mouse(40, 0))
step('a_jump_to_hill', lambda: (tap('3'), time.sleep(2)))
step('b_mouse_on_hill', lambda: mouse(-40, 0))
step('c_big_map', lambda: tap('m'))
step('d_small_again', lambda: tap('m'))
step('e_escape', lambda: tap('Escape'), False, 30.0)
step('f_click_then_mouse', lambda: (click(), time.sleep(4), mouse(40, 0)))
# another window comes to the front: it must rest, wake at a click, and close without falling over
def window():
    for w in root.query_tree().children:
        if w.get_attributes().map_state == X.IsViewable and w.get_geometry().width > 100: return w
def busy(secs=8):
    def used():
        n = 0
        for q in os.listdir('/proc'):
            try:
                if q.isdigit() and os.path.basename(cmd[-3] if SLOW else cmd[0]).split('\\')[-1] in open(f'/proc/{q}/cmdline').read(): a = open(f'/proc/{q}/stat').read().rsplit(')', 1)[1].split(); n += int(a[11]) + int(a[12])
            except OSError: pass
        return n
    a = used(); time.sleep(secs); return (used() - a) / secs
def says(name, ok, what): bad.extend([] if ok else [name]); print(f'{"ok   " if ok else "WRONG"} {name}: {what}', flush=True)
w = window(); w.set_input_focus(X.RevertToParent, X.CurrentTime); d.sync(); time.sleep(4); b = busy(); d.set_input_focus(X.NONE, X.RevertToNone, X.CurrentTime); d.sync(); time.sleep(13); r = busy(); look().save(f'{out}/g_rests.png')
says('g_rests', r < 20 < b, f'{b:.0f} % of a core before, {r:.0f} % behind another window')
xtest.fake_input(d, X.MotionNotify, x=W // 2, y=H // 2); click(); time.sleep(6); b = busy(); says('h_wakes_at_a_click', b > 20, f'{b:.0f} %')
w.send_event(protocol.event.ClientMessage(window=w, client_type=atoms[0], data=(32, [atoms[1], X.CurrentTime, 0, 0, 0])), event_mask=0); d.sync(); t = time.time()
while g.poll() is None and time.time() - t < 60: time.sleep(.5)
says('i_closes', g.poll() == 0, f'ended with {g.poll()}'); g.poll() is None and g.terminate(); print('WRONG: ' + ', '.join(bad) if bad else 'all right'); sys.exit(bool(bad))
