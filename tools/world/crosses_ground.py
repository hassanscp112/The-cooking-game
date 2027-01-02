"""Searches a made land (ground_land.py) from above for anything that looks like a cross or a plus: brooks that meet, ridges, hollows, soils, rock. 2 minutes for 13 x 13 squares.

    python3 crosses_ground.py LANDFOLDER NAME OUT

OUT/NAME.txt: every find with its place in m from the land's north-west corner and the length of its arms. OUT/NAME_w*.png: pictures of the water's finds, NAME_r*.png of the others, NAME_all.png the whole land.
Most finds are false alarms on purpose: somebody has to LOOK at the sheets, and at land.png and the camps' pictures as well. What counts is a plus or an X with four nearly straight arms that lies in open land."""
import sys, json, os, glob, time
import numpy as np, crosses
from concurrent.futures import ProcessPoolExecutor
from scipy.ndimage import gaussian_filter as G, maximum_filter, label
from PIL import Image, ImageDraw
F,N,OUT=sys.argv[1:4]; os.makedirs(OUT,exist_ok=True); L=json.load(open(f'{F}/land.json')); x0,z0,x1,z1=L['box']; S=2; W=int((x1-x0)/S); H=int((z1-z0)/S); A={}
def build():
    for p in sorted(glob.glob(f'{F}/*_*/ground.json')):
        j=json.load(open(p)); b=j['box']; m=int(j['margin']/j['dx']); z=np.load(p[:-4]+'npz'); n=int((b[2]-b[0])/j['dx']); k=int((b[3]-b[1])/j['dx']); r=int((b[1]-z0)/S); c=int((b[0]-x0)/S)
        for q in ('z','water','flow','bare','rock','kind','bar','floor','cliff'):
            a=z[q][m:m+k:S,m:m+n:S]; A.setdefault(q,np.zeros((H,W),a.dtype))[r:r+k//S,c:c+n//S]=a
    np.savez(f'{OUT}/{N}.npz',**A)
def one(a):
    name,m,arms,bridge=a; h,w=m.shape; P=200; q=np.zeros((h+2*P,w+2*P),bool); q[P:-P,P:-P]=m
    return [(s,name,r-P,c-P,arm) for s,r,c,arm,v in crosses.find(q,arms,('map',),.45,bridge,.9)]
if __name__=='__main__':
    t=time.time(); build(); z,wa,fl=A['z'],A['water'],A['flow']; wet=np.isfinite(wa)&(wa>z)
    print('wet share',wet.mean(),'kinds',np.unique(A['kind'])[:20],'rocks',np.unique(A['rock']))
    jobs=[]
    for d in (0,2,4): jobs.append((f'water+{d}',maximum_filter(wet,2*d+1) if d else wet,(6,10,16,24,36,54,80,120) if d else (6,10,16,24,36,54),d==0))
    for s in (8,20,50):
        e=z-G(z,s); t_=np.percentile(np.abs(e),80); jobs+= [(f'ridge{s}',e>t_,(s*.8,s*1.5,s*2.5,s*4),False),(f'hollow{s}',e<-t_,(s*.8,s*1.5,s*2.5,s*4),False)]
    for q in ('kind','rock'):
        for v in np.unique(A[q]):
            m=A[q]==v
            if .0002<m.mean()<.7: jobs.append((f'{q} {v}',m,(8,16,30,60,120),False))
    jobs.append(('bare rock',A['bare']>120,(8,16,30,60),False)); jobs.append(('cliff',A['cliff']>120,(8,16,30),False))
    out=[]
    with ProcessPoolExecutor(4) as ex:
        for r in ex.map(one,jobs): out+=r
    out.sort(key=lambda o:(not o[1].startswith('water'),-o[0])); keep=[]
    for o in out:
        if all(np.hypot(o[2]-k[2],o[3]-k[3])>.7*max(o[4],k[4]) or o[1][:4]!=k[1][:4] for k in keep): keep.append(o)
    with open(f'{OUT}/{N}.txt','w') as f:
        for o in keep: f.write(f'{o[0]:.2f} {o[1]:12s} x {o[3]*S:6.0f} z {o[2]*S:6.0f} arm {o[4]*S:4.0f} m\n')
    gy,gx=np.gradient(z,S); sh=np.clip(150+110*np.tanh((gx+gy)*1.2),40,235); im=np.repeat(sh[...,None],3,2); im[wet]=(50,90,150); im=im.astype('u1'); Image.fromarray(im).save(f'{OUT}/{N}_all.png'); T=250; M=7*5
    wat=[o for o in keep if o[1].startswith('water')][:70]; rest=[o for o in keep if not o[1].startswith('water')][:70]
    for g,(nm,l) in enumerate((('w',wat),('r',rest))):
        for k in range(0,len(l),M):
            C=Image.new('RGB',(7*T,5*T))
            for i,o in enumerate(l[k:k+M]):
                R=int(max(o[4]*2.4,45)); y,x=np.arange(int(o[2])-R,int(o[2])+R+1),np.arange(int(o[3])-R,int(o[3])+R+1); ok=((y>=0)&(y<H))[:,None]&((x>=0)&(x<W)); a=im[np.ix_(y.clip(0,H-1),x.clip(0,W-1))].copy(); a[~ok]=0
                if g:
                    q=o[1].split()
                    if q[0] in ('kind','rock'): mm=A[q[0]][np.ix_(y.clip(0,H-1),x.clip(0,W-1))]==int(q[1]); a[mm]=(a[mm]*.5+np.array((215,120,40))*.5).astype('u1')
                t_=Image.fromarray(a).resize((T-3,T-3),3); ImageDraw.Draw(t_).text((2,2),f'{o[0]} {o[1]} {o[3]*S:.0f},{o[2]*S:.0f} {o[4]*S:.0f}m',fill=(255,255,0)); C.paste(t_,((i%7)*T,(i//7)*T))
            C.save(f'{OUT}/{N}_{nm}{k//M}.png')
    print(N,len(keep),'finds',len(wat),'water',round(time.time()-t),'s')
