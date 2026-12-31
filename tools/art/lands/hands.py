# a real mouse and keyboard on the X display: plays the game as a person does
import sys,time,subprocess
from Xlib import X,XK,display
from Xlib.ext import xtest
from PIL import Image
out,cmd=sys.argv[1],sys.argv[2:]
g=subprocess.Popen(cmd,stdout=open(out+'/log.txt','w'),stderr=subprocess.STDOUT)
d=display.Display(); root=d.screen().root
def shot(n):
    a=root.get_image(0,0,1280,720,X.ZPixmap,0xffffffff); Image.frombytes('RGB',(1280,720),a.data,'raw','BGRX').save(f'{out}/{n}.png')
def key(k,down): xtest.fake_input(d,X.KeyPress if down else X.KeyRelease,d.keysym_to_keycode(XK.string_to_keysym(k))); d.sync()
def tap(k): key(k,1); time.sleep(.15); key(k,0); time.sleep(.8)
def move(x,y,n=20):
    for i in range(n): xtest.fake_input(d,X.MotionNotify,True,x=x,y=y); d.sync(); time.sleep(.03)
    time.sleep(1)
def click(x=None,y=None):
    if x is not None: xtest.fake_input(d,X.MotionNotify,False,x=x,y=y); d.sync(); time.sleep(.3)
    xtest.fake_input(d,X.ButtonPress,1); d.sync(); time.sleep(.12); xtest.fake_input(d,X.ButtonRelease,1); d.sync(); time.sleep(1)
for i in range(120):
    time.sleep(1)
    if 'paints ready' in open(out+'/log.txt').read(): break
time.sleep(8)
shot('a_start'); move(25,0); shot('b_right'); move(0,-10); shot('c_up'); move(0,10)
key('w',1); time.sleep(4); key('w',0); shot('d_ridden'); tap('e'); move(-20,0); shot('e_onfoot')
tap('m'); shot('f_map'); click(500,300); time.sleep(5); shot('g_jumped'); move(25,0); shot('h_right')
tap('Escape'); shot('i_esc'); move(10,0); click(); move(-25,0); shot('j_back')
g.terminate(); print('done')
