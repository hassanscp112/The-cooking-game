"""Do the soils and the other tables of a made land (ground_land.py) jump where its pieces meet?

    python3 seams_ground.py LANDFOLDER OUT.png [OLDER_LANDFOLDER]

Prints for every table how much it changes from spot to spot: usually, near the lines where pieces meet, and at the worst line anywhere. A seam shows as a number near a line that is far above the worst one elsewhere. OUT.png: the soils in their own colours (the older land on the left)."""
import sys, json, glob, numpy as np
from PIL import Image
from steps.s7_kinds import SOILS
def get(F):
    T=[json.load(open(p)) for p in glob.glob(F+'/*_*/ground.json')]; x0=min(t['box'][0] for t in T); z0=min(t['box'][1] for t in T); n=int(max(t['box'][2] for t in T)-x0); A={q:np.zeros((n//2,n//2),'f4') for q in ('kind','damp','lack','sun','heat','cold','wind','deep','above','z')}; lines=set()
    for t,p in zip(T,glob.glob(F+'/*_*/ground.json')):
        b=t['box']; m=int(t['margin']); g=np.load(p[:-4]+'npz'); r,c=int(b[1]-z0)//2,int(b[0]-x0)//2; h,w=int(b[3]-b[1])//2,int(b[2]-b[0])//2; lines|={int(b[0]-x0),int(b[1]-z0)}
        for q in A: A[q][r:r+h,c:c+w]=g[q][m:m+h*2:2,m:m+w*2:2]
    return A,sorted(lines-{0})
def told(A,lines):
    for q,a in A.items():
        if q=='z': continue
        d=(np.diff(a,axis=1)!=0) if q=='kind' else np.abs(np.diff(a,axis=1)); e=(np.diff(a,axis=0)!=0) if q=='kind' else np.abs(np.diff(a,axis=0)); d,e=d.mean(0),e.mean(1)
        top=lambda v: max((float(v[max(0,l//2-45):l//2+45].max()),int((max(0,l//2-45)+v[max(0,l//2-45):l//2+45].argmax()+1)*2)) for l in lines)
        print(f'{q:6} usual {np.median(d):.4f} {np.median(e):.4f}  worst near a seam: x {top(d)[0]:.4f} at {top(d)[1]}, z {top(e)[0]:.4f} at {top(e)[1]};  worst anywhere {d.max():.4f} at {2*d.argmax()+2}, {e.max():.4f} at {2*e.argmax()+2}')
def paint(A):
    look=np.zeros((256,3)); 
    for c,s in SOILS.items(): look[c]=[int(s[2].lstrip('#')[i:i+2],16) for i in (0,2,4)]
    k=A['kind'].astype(int); z=A['z']; gy,gx=np.gradient(z,2.); sh=np.clip(1+.55*np.tanh((gx+gy)*1.2),.35,1.5); im=look[k]*sh[...,None]; im[k==31]=(50,90,150); return Image.fromarray(np.clip(im,0,255).astype('u1'))
if __name__=='__main__':
    A,l=get(sys.argv[1]); print(sys.argv[1],'seams at',l); told(A,l); im=paint(A); u,c=np.unique(A['kind'],return_counts=True); print(' '.join(f'{SOILS[int(v)][1]} {100*n/c.sum():.0f}%' for v,n in sorted(zip(u,c),key=lambda q:-q[1])[:12] if int(v) in SOILS))
    if len(sys.argv)>3: B,l=get(sys.argv[3]); told(B,l); jm=paint(B); u,c=np.unique(B['kind'],return_counts=True); print(' '.join(f'{SOILS[int(v)][1]} {100*n/c.sum():.0f}%' for v,n in sorted(zip(u,c),key=lambda q:-q[1])[:12] if int(v) in SOILS)); C=Image.new('RGB',(im.size[0]*2+40,im.size[1]),'white'); C.paste(jm,(0,0)); C.paste(im,(im.size[0]+40,0)); im=C
    im.save(sys.argv[2])
