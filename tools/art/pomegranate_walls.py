"""Which walls of the pomegranate may stay, so that no cut through it shows four arms like a cross.   python pomegranate_walls.py PICTURE.png
It cuts the fruit 3000 times at random, with the rooms of game/cutting/rooms.gdshaderinc, and prints the numbers for WALL there. Then it cuts it 3000
times more to check them, and draws the 24 worst cuts and 24 others."""
import os, re, sys
import numpy as np
from PIL import Image
src=open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../game/cutting/rooms.gdshaderinc')).read()
i=src.index('ROOM[11] ='); R=np.array([[float(q) for q in m.split(',')] for m in re.findall(r'vec3\((-?[\d.]+, -?[\d.]+, -?[\d.]+)\)', src[i:src.index(';',i)])])
st=lambda l,h,x:(lambda t:t*t*(3-2*t))(np.clip((x-l)/(h-l),0,1))
W=.049; N=110
F0,F1=.34,.62                                                      # as in the shader: from here on inwards a wall ends
MANY=3000
g=np.linspace(-1,1,N); A,B=np.meshgrid(g,g); TH=np.arctan2(B,A); RR=np.hypot(A,B); BIN=((TH+np.pi)/(2*np.pi)*72).astype(int)%72
ring=(RR>.28)&(RR<.72)
tot=np.bincount(BIN[ring],minlength=72)
def planes(n,seed,N=N):
    r=np.random.default_rng(seed)
    for k in range(n):
        n0=r.normal(size=3); n0/=np.linalg.norm(n0); off=r.uniform(-.88,.88)
        u=np.cross(n0,[.3,.5,.8]); u/=np.linalg.norm(u); v=np.cross(n0,u); D=np.sqrt(1-off*off)
        q=off*n0+D*(A[...,None]*u+B[...,None]*v); p=q*W
        nn=q+.055*np.sin(p[...,[1,2,0]]*130+[0,1.3,2.1])+.03*np.sin(p[...,[2,0,1]]*310)
        d=np.linalg.norm(nn[...,None,:]-R,axis=-1); o=np.argsort(d,-1)[...,:3]; s=np.take_along_axis(d,o,-1)
        deep=1-np.linalg.norm(q,axis=-1)
        wall=.056*st(.05,.22,s[...,2]-s[...,0])*(1-st(F0,F1,deep))-.024
        m=((s[...,1]-s[...,0])/2-wall<.008)&(RR<1)&(deep>.075)
        a,b=np.minimum(o[...,0],o[...,1]),np.maximum(o[...,0],o[...,1])
        yield m, np.where(m,a*11+b,-1), off
def arms(h):
    """72 directions, how much of each is wall: is there one direction with all four of a cross?"""
    h=h/np.maximum(tot,1)
    w=np.stack([np.roll(h,k,-1) for k in range(-3,4)],0).max(0) if h.ndim==1 else np.max([np.roll(h,k,-1) for k in range(-3,4)],0)      # +-15 degrees
    return np.min([np.roll(w,k*18,-1) for k in range(4)],0).max(-1)
if __name__=='__main__':
    P=list(planes(MANY,3)); pairs=sorted({int(k) for _,w,_ in P for k in np.unique(w) if k>=0})
    H=np.zeros((len(P),len(pairs),72)); area=np.zeros(len(pairs))
    for i,(m,w,_) in enumerate(P):
        for j,k in enumerate(pairs):
            z=(w==k); area[j]+=z.sum(); z=z&ring
            if z.any(): H[i,j]=np.bincount(BIN[z],minlength=72)
    LIM=.22
    print(len(pairs),'walls; with all of them', (arms(H.sum(1))>LIM).mean())
    best=None; r=np.random.default_rng(0)
    for t in range(200):
        order=np.argsort(-area*r.uniform(.3,1.7,len(pairs))); have=[]; sumh=np.zeros((len(P),72))
        for j in order:
            n=sumh+H[:,j]
            if (arms(n)>LIM).sum()<=3: sumh=n; have.append(j)
        sc=area[have].sum()/area.sum()
        if best is None or sc>best[0]: best=(sc,sorted(have)); print('keeps',round(sc,2),len(have))
    keep=[pairs[j] for j in best[1]]; mask=[0]*11
    for k in keep: a,b=divmod(k,11); mask[a]|=1<<b; mask[b]|=1<<a
    print('mask',mask)
    # check on other cuts, the worst as a picture
    keep=set(keep); out=[]
    for m,w,off in planes(MANY,99):
        z=np.isin(w,list(keep)); h=np.bincount(BIN[z&ring],minlength=72); out.append((arms(h),z,off))
    v=np.array([o[0] for o in out]); print('other cuts over the limit',(v>LIM).mean(),'worst',v.max())
    ix=np.argsort(-v); ix=np.concatenate([ix[:24],np.arange(24)])
    O=Image.new('L',(12*112,4*112))
    for j,i in enumerate(ix): O.paste(Image.fromarray(np.where(out[i][1],255,np.where(RR<1,80,0)).astype(np.uint8)),((j%12)*112,(j//12)*112))
    O.resize((12*150,4*150)).save(sys.argv[1])
