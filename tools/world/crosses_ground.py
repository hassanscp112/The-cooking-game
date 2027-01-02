"""Searches a made land (ground_land.py) from above for anything that looks like a cross or a plus: brooks that meet, ridges, hollows, soils, rock. 2 minutes for 13 x 13 squares.

    python3 crosses_ground.py LANDFOLDER NAME OUT

OUT/NAME_knots.txt: sure faults of the water, short: loops (a brook that leaves another and comes back, or runs over it; nature has none) and old bends whose water sticks out of both banks of a river opposite each other (reads like a plus). `python3 crosses_ground.py LANDFOLDER NAME OUT knots` makes only this list, 20 seconds.
OUT/NAME.txt: every find with its place in m from the land's north-west corner and the length of its arms. OUT/NAME_w*.png: pictures of the water's finds, NAME_r*.png of the others, NAME_all.png the whole land.
Most finds are false alarms on purpose: somebody has to LOOK at the sheets, and at land.png and the camps' pictures as well. What counts is a plus or an X with four nearly straight arms that lies in open land."""
import sys, json, os, glob, time
import numpy as np, crosses
from concurrent.futures import ProcessPoolExecutor
from scipy.ndimage import gaussian_filter as G, maximum_filter, label, find_objects, distance_transform_edt as far
from PIL import Image, ImageDraw
F,N,OUT=sys.argv[1:4]; os.makedirs(OUT,exist_ok=True); L=json.load(open(f'{F}/land.json')); x0,z0,x1,z1=L['box']; S=2; W=int((x1-x0)/S); H=int((z1-z0)/S); A={}
def build():
    for p in sorted(glob.glob(f'{F}/*_*/ground.json')):
        j=json.load(open(p)); b=j['box']; m=int(j['margin']/j['dx']); z=np.load(p[:-4]+'npz'); n=int((b[2]-b[0])/j['dx']); k=int((b[3]-b[1])/j['dx']); r=int((b[1]-z0)/S); c=int((b[0]-x0)/S)
        for q in ('z','water','flow','bare','rock','kind','bar','floor','cliff'):
            a=z[q][m:m+k:S,m:m+n:S]; A.setdefault(q,np.zeros((H,W),a.dtype))[r:r+k//S,c:c+n//S]=a
    np.savez(f'{OUT}/{N}.npz',**A)
def knots(wet,flow,small=4000,near=8,arm=10):
    """[(what, x, z, size)] in m from the land's corner. small: larger islands (m2) are left alone; near: how close (m) old water comes to a river to read as its arm; arm: how long (m) it must be."""
    out=[]; run=wet&(flow>0); h,w=wet.shape; L,n=label(~wet)
    for i,o in enumerate(find_objects(L),1):
        r,c=o; a=L[o]==i; m2=int(a.sum())*S*S
        if not 24<=m2<small or r.start<3 or c.start<3 or r.stop>h-3 or c.stop>w-3: continue
        q=slice(r.start-2,r.stop+2),slice(c.start-2,c.stop+2); ring=maximum_filter(L[q]==i,3)&wet[q]                                  # an island beside old, standing water is none of a brook's loops
        if run[q][ring].mean()>.9: out.append(('loop',(c.start+c.stop)*S/2,(r.start+r.stop)*S/2,m2))
    O,n=label(wet&~run,np.ones((3,3))); d,(fr,fc)=far(~run,return_indices=True); ends=[]
    for i,o in enumerate(find_objects(O),1):
        rr,cc=np.nonzero(O[o]==i); rr=rr+o[0].start; cc=cc+o[1].start
        if len(rr)*S*S>6000 or len(rr)<4: continue                                                                                     # lakes and ponds
        k=d[rr,cc].argmin(); e=d[rr,cc]
        if e[k]*S<=near and np.hypot(rr-rr[k],cc-cc[k]).max()*S>=arm: ends.append((rr[k],cc[k],rr.mean()-rr[k],cc.mean()-cc[k],np.hypot(rr-rr[k],cc-cc[k]).max()*S))
    for i,a in enumerate(ends):
        for b in ends[i+1:]:
            v=np.array((b[0]-a[0],b[1]-a[1]),float); l=np.hypot(*v)
            if not 0<l*S<70: continue
            t=np.linspace(0,1,int(l)+2); line=run[np.rint(a[0]+v[0]*t).astype(int),np.rint(a[1]+v[1]*t).astype(int)]; v/=l; u=np.array(a[2:4])/max(np.hypot(*a[2:4]),1e-6); g=np.array(b[2:4])/max(np.hypot(*b[2:4]),1e-6)
            if line.mean()>.5 and -u@v>.5 and g@v>.5: out.append(('both banks',(a[1]+b[1])*S/2,(a[0]+b[0])*S/2,int(a[4]+b[4]+l*S)))
    return sorted(out,key=lambda o:(o[0],-o[3]))
def one(a):
    name,m,arms,bridge=a; h,w=m.shape; P=200; q=np.zeros((h+2*P,w+2*P),bool); q[P:-P,P:-P]=m
    return [(s,name,r-P,c-P,arm) for s,r,c,arm,v in crosses.find(q,arms,('map',),.45,bridge,.9)]
if __name__=='__main__':
    t=time.time(); build(); z,wa,fl=A['z'],A['water'],A['flow']; wet=np.isfinite(wa)&(wa>z)
    K=knots(wet,fl); print(N,len(K),'knots'); open(f'{OUT}/{N}_knots.txt','w').write(''.join(f'{k[0]:10s} x {k[1]:6.0f} z {k[2]:6.0f} {k[3]:6d} {"m2" if k[0]=="loop" else "m from end to end"}\n' for k in K))
    if sys.argv[4:]==['knots']: sys.exit()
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
