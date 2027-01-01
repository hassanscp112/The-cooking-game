import math, json, re, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
R='/home/user/the-cooking-game/'
H=(0.0,-5.5); G=(0.0,5.2)
T={
 'end_right':(-5.10,-1.70,-90,(.72,.36)),   # pantry
 'back_right':(-5.10,-4.95,-90,(.72,.36)),  # rice and dolma
 'stoves':(-5.00,-8.45,-106,(.90,.36)),     # pan, burger iron, second pot
 'cutting':(5.10,-2.40,90,(.90,.36)),
 'block':(5.26,-3.88,88,(.32,.34)),
 'back_left':(5.10,-6.05,90,(.72,.36)),
 'end_left':(4.85,-8.75,106,(.72,.36)),
 'tray_stand':(-.95,-4.62,-90,(.30,.23)),
}
def rot(v,deg):
    a=math.radians(deg); x,z=v
    return (x*math.cos(a)+z*math.sin(a), -x*math.sin(a)+z*math.cos(a))
def on(name,v):
    t=T[name]; r=rot(v,t[2]); return (round(t[0]+r[0],3),round(t[1]+r[1],3))
src=open(R+'game/core/places.gd').read()
if 'camp_fire' in src: src=__import__('subprocess').check_output(['git','-C',R,'show','origin/claude/shared-test:game/core/places.gd'],text=True)
old={}
for m in re.finditer(r'^\t(\w+) = \{at = Vector2\(([-\d.]+), ([-\d.]+)\), turn = ([-\d.]+), (.*?)\},',src,re.M):
    n,x,z,t,rest=m.groups(); d=dict(at=(float(x),float(z)),turn=float(t))
    for k in ('half','off','cook','helper'):
        q=re.search(k+r' = Vector2\(([-\d.]+), ([-\d.]+)\)',rest)
        if q: d[k]=(float(q[1]),float(q[2]))
    q=re.search(r'round = ([\d.]+)',rest)
    if q: d['round']=float(q[1])
    d['low']='low = true' in rest
    old[n]=d
Gd={}
def put(n,x,z,turn):
    o=old[n]; d=dict(o); d['at']=(x,z); d['turn']=turn
    for k in ('cook','helper'):
        if k in o:
            l=rot((o[k][0]-o['at'][0],o[k][1]-o['at'][1]),-o['turn']); r=rot(l,turn); d[k]=(round(x+r[0],2),round(z+r[1],2))
    Gd[n]=d
def by(n,table,v):
    o=old[n]; put(n,*on(table,v),T[table][2])
by('stove','back_right',(-1.16,.06)); by('tray_step','back_right',(1.02,-.03))
for l in open('/tmp/claude-0/w/ground.txt'):
    if l.strip() and l[0]!='#':
        n,x,z,t=l.split()[:4]; put(n,float(x),float(z),float(t))
Gd['trough']=dict(at=(-1.95,-10.10),turn=12.,half=(.55,.28),cook=(-1.80,-9.42),low=True)
for i,z in enumerate((1.0,-3.6,-8.2)): Gd['wagon_%d'%(i+1)]=dict(at=(8.70,z),turn=90.,half=(2.0,.95),cook=(7.35,z))
missing=set(old)-set(Gd); assert not missing,missing
Cart=(1.72,.37)
def corners(at,turn,half,off=(0,0)):
    return [tuple(np.add(at,rot((off[0]+sx*half[0],off[1]+sz*half[1]),turn))) for sx,sz in((-1,-1),(1,-1),(1,1),(-1,1))]
def gap(shape,p):
    at,turn,half,off,rd=shape; q=rot((p[0]-at[0],p[1]-at[1]),-turn)
    if rd: return max(0,math.hypot(*q)-rd)
    return math.hypot(max(0,abs(q[0]-off[0])-half[0]),max(0,abs(q[1]-off[1])-half[1]))
S={'cart':((0,0),0,Cart,(0,0),None)}
for n,t in T.items(): S[n]=((t[0],t[1]),t[2],t[3],(0,0),None)
for n,d in Gd.items(): S[n]=(d['at'],d['turn'],d.get('half',(0,0)),d.get('off',(0,0)),d.get('round'))
S['hearth']=(H,0,None,None,.72); S['camp_fire']=(G,0,None,None,.72)
def edge(s):
    at,turn,half,off,rd=s
    if rd: return [(at[0]+rd*math.cos(a),at[1]+rd*math.sin(a)) for a in np.arange(24)*math.pi/12]
    c=corners(at,turn,half,off); return [tuple(np.array(c[i])*(1-u)+np.array(c[(i+1)%4])*u) for i in range(4) for u in np.arange(16)/16]
if __name__=='__main__':
    names=list(S); tight=[]
    for i,a in enumerate(names):
        for b in names[i+1:]:
            g=min(gap(S[b],p) for p in edge(S[a]))
            if g<1.2: tight.append((round(g,2),a,b))
    print('closer than 1.2:',sorted(tight))
    stand={n:tuple(np.add(t[:2],rot((0,-t[3][1]-.36),t[2]))) for n,t in T.items()}
    for n,d in Gd.items():
        for k in('cook','helper'):
            if k in d: stand[n+('' if k=='cook' else '_2')]=d[k]
    for n,p in stand.items():
        near=min((gap(s,p),m) for m,s in S.items() if m!=n.replace('_2',''))
        print('%-14s stand %6.2f %6.2f  nearest other %.2f %s   hearth %.1f m'%(n,*p,*near,math.hypot(p[0]-H[0],p[1]-H[1])-.9))
    # picture
    K=42; X1,Z0,Z1=11.5,-20.5,16.; W=int(23*K);Hh=int((Z1-Z0)*K)
    im=Image.new('RGB',(W,Hh),'#3b4a34'); dr=ImageDraw.Draw(im)
    P=lambda x,z:((X1-x)*K,(Z1-z)*K)
    L=json.load(open(R+'tools/art/place/layout.json')) 
    dr.polygon([P(*p) for p in L['clearing']],fill='#8a7857')
    dr.line([P(*p) for p in L['road']],fill='#b0b0a4',width=3*K,joint='curve')
    dr.line([P(*p) for p in L['cart_track']],fill='#74644a',width=2*K,joint='curve')
    for q in L['trails'].values(): dr.line([P(*p) for p in q['line']],fill='#9b8860',width=int(q['wide']*K*.8))
    dr.line([P(*p) for p in L['stream']],fill='#5f9aa3',width=int(1.1*K),joint='curve')
    p=L['pool']; a,b=P(p[0]+p[2],p[1]+p[3]),P(p[0]-p[2],p[1]-p[3]); dr.ellipse([*a,*b],fill='#5f9aa3')
    for x,z,s in L['trees']+[L['great_oak'][:3]]:
        r=.62*s if s!=L['great_oak'][2] or x!=L['great_oak'][0] else 1.25; dr.ellipse([*P(x+r,z+r),*P(x-r,z-r)],fill='#26351f',outline='#111')
    for x,z,w in L['rocks']: dr.ellipse([*P(x+w/2,z+w/2),*P(x-w/2,z-w/2)],fill='#8b8f88')
    for l in L['logs']: dr.line([P(*l['from']),P(*l['to'])],fill='#5e4226',width=int(l['thick']*K))
    f=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',13)
    for n,s in S.items():
        dr.polygon([P(*q) for q in (edge(s) if s[4] else corners(*s[:4]))],fill={'cart':'#d9a24e','hearth':'#ff7a22','camp_fire':'#ff7a22'}.get(n,'#cfcabc'),outline='#222')
        dr.text(P(*s[0]),n,font=f,fill='#000',anchor='mm')
    for n,p in stand.items(): dr.ellipse([*P(p[0]+.12,p[1]+.12),*P(p[0]-.12,p[1]-.12)],fill='#d33')
    for z in range(-20,16,5): dr.text((4,P(0,z)[1]),'z%d'%z,font=f,fill='#fff')
    for x in range(-10,12,5): dr.text((P(x,0)[0],4),'x%d'%x,font=f,fill='#fff')
    im.save('plan.png')
