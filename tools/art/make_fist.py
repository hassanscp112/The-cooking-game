"""How a mitten closes round a handle, worked out once for every thickness and slant: writes game/assets/hands/fist.json,
which game/core/fingers.gd reads (Fingers.fist). Run it again when make_hands.py has changed the bones:
    python3 tools/art/make_fist.py        about a minute, needs numpy and scipy
Lengths in here are centimetres. r: thickness (radius) of the handle, dl: how slanted it lies in the hand, radians."""
import os; os.environ["OPENBLAS_NUM_THREADS"]="1"
import json, pathlib, numpy as np
from scipy.optimize import minimize
HANDS=pathlib.Path(__file__).resolve().parents[2]/'game/assets/hands'
d=json.load(open(HANDS/'hand.json'))
N=['Thumb','Index','Middle','Ring','Pinky']
J=[np.array(d[n]['j'])*100 for n in N]; R=[np.array(d[n]['r'])*100 for n in N]     # cm
def rv(v):
    a=np.linalg.norm(v)
    if a<1e-9: return np.eye(3)
    x=v/a; K=np.array([[0,-x[2],x[1]],[x[2],0,-x[0]],[-x[1],x[0],0]])
    return np.eye(3)+np.sin(a)*K+(1-np.cos(a))*K@K
def chain(f,vs):
    p=[J[f][0]]; b=np.eye(3)
    for k in range(3):
        b=b@rv(vs[k]); p.append(p[k]+b@(J[f][k+1]-J[f][k]))
    return np.array(p)
T=np.linspace(0,1,6)
def samples(f,p):
    q=[];r=[]
    for k in range(3):
        for t in T[(0 if k==0 else 1):]:
            q.append(p[k]*(1-t)+p[k+1]*t); r.append(R[f][k]*(1-t)+R[f][k+1]*t)
    return np.array(q),np.array(r)
PALM=1.62
def place(r):   # the middle of the handle, seen from the hand: thick ones further towards the fingers
    return np.array([0,-(PALM+r),-2.25-.25*r])
B=[(-.05,1.7),(-.05,1.65),(-.05,1.35)]*4
def solve(r,dl,x0,y0):
    u=np.array([-np.cos(dl),0,-np.sin(dl)]); c=place(r)
    dist=lambda p: np.linalg.norm(np.cross(p-c,u),axis=-1)
    def fingers(x):
        x=x.reshape(4,3); e=0
        for i in range(4):
            q,rr=samples(i+1,chain(i+1,[u*a for a in x[i]]))
            g=dist(q)-r-rr+.12
            e+=np.sum(np.minimum(g,0)**2)*60+np.sum(np.maximum(g[4:],0)**2)
            e+=.10*np.sum((x[i]-np.array([1.0,.85,.6]))**2)
        return e+.8*np.sum((x[1:]-x[:-1])**2)
    x=minimize(fingers,x0,method='L-BFGS-B',bounds=B).x.reshape(4,3)
    fq=[];fr=[]
    for i in range(3):
        q,rr=samples(i+1,chain(i+1,[u*a for a in x[i]])); fq.append(q); fr.append(rr)
    fq=np.concatenate(fq); fr=np.concatenate(fr)
    side=np.cross(u,[0,1,0])
    def thumb(y):
        v=y.reshape(3,3); p=chain(0,v); q,rr=samples(0,p)
        g=dist(q)-r-rr+.10
        e=np.sum(np.minimum(g,0)**2)*80+np.sum(np.maximum(g[8:],0)**2)*2.0
        dd=np.linalg.norm(q[:,None]-fq[None],axis=-1)-(rr[:,None]+fr[None])*.86
        e+=np.sum(np.minimum(dd,0)**2)*20
        tip=p[3]-c
        ang=np.arctan2(tip@side,-tip[1])
        e+=1.0*min(ang**2,4)+.12*(tip@u-4.2)**2
        e+=.30*np.sum(v[0]**2)+.18*np.sum(v[1]**2)+.18*np.sum(v[2]**2)
        for k,m in ((0,1.0),(1,1.3),(2,1.2)): e+=20*max(np.linalg.norm(v[k])-m,0)**2
        return e
    best=None
    ax=np.array([-.60,-.42,.55]); ax/=np.linalg.norm(ax)
    st=[y0] if y0 is not None else []
    if y0 is None or minimize(thumb,y0,method='L-BFGS-B',options=dict(maxiter=5)).fun>2:
        st+=[np.concatenate([ax*a,ax*b,ax*q]) for a,b,q in ((.5,.8,.8),(.2,1.2,.6),(.8,.5,1.))]
    for y in st:
        m=minimize(thumb,y,method='L-BFGS-B',options=dict(maxiter=300))
        if best is None or m.fun<best.fun: best=m
    return x,best.x.reshape(3,3),best.fun
RS=[.6,.9,1.2,1.6,2.1,2.8,3.6,4.6]; DS=[-.3,0.,.25,.5]
def column(dl):
    out={}; x=np.array([[.8-.75*dl,.75-.25*dl,.7],[.8-.25*dl,.75,.7],[.8+.25*dl,.7-.3*dl,.65],[.75+.9*dl,.65-.8*dl,.6-.5*dl]]); y=None; st=None
    for order in ([1.2,1.6,2.1,2.8,3.6,4.6],[.9,.6]):
        if st: x,y=st
        for r in order:
            a,b,e=solve(r,dl,np.asarray(x).ravel(),None if y is None else np.asarray(y).ravel())
            out[r]=(a,b,e); x,y=a,b
            if st is None: st=(a,b)
    return out
if __name__=='__main__':
    from multiprocessing import Pool
    with Pool(4) as p: cols=p.map(column,DS)
    rows=[]
    for r in RS:
        for dl,c in zip(DS,cols):
            x,t,e=c[r]
            print(r,dl,'fingers',np.degrees(x).round().astype(int).tolist(),'thumb',np.degrees(np.linalg.norm(t,axis=1)).round().astype(int).tolist(),round(e,2))
            rows.append([*x.ravel().round(4).tolist(),*t.ravel().round(4).tolist()])
    json.dump(dict(r=[q/100 for q in RS],slant=DS,palm=PALM/100,z=[-.0225,-.25],rows=rows),open(HANDS/'fist.json','w'),separators=(',',':'))
