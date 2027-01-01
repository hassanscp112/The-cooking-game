import json
p='/home/user/the-cooking-game/tools/art/place/layout.json'
import subprocess
raw=subprocess.check_output(['git','-C','/home/user/the-cooking-game','show','origin/claude/shared-test:tools/art/place/layout.json'],text=True)
L=json.loads(raw)
import math
def sm(a,b,x):
    t=max(0,min(1,(x-a)/(b-a))); return t*t*(3-2*t)
bump=lambda x: 2.7*sm(-19,-9,x)*(1-sm(6.5,10.0,x))
shift=lambda q:[[p[0],round(p[1]+bump(p[0]),2)]+p[2:] for p in q]
L['road']=[[p[0],round(p[1]+(bump(p[0]) if p[1]<17 else 0),2)] for p in L['road']]
L['bounds']=[[p[0],round(p[1]+bump(p[0])*(1 if p[1]>10 else 0),2),p[2]] for p in L['bounds']]
L['fire']=[0.0,-5.5]; L['camp_fire']=[0.0,5.2]
f=(0,4.16)
def out(p,k=1.28,to=(0,5.2)): return [round(to[0]+(p[0]-f[0])*k,2),round(to[1]+(p[1]-f[1])*k,2)]
for l in L['logs']:
    a,b=out(l['from']),out(l['to']); 
    # keep the length of a log, only its middle moves out
    m=[(a[0]+b[0])/2,(a[1]+b[1])/2]; h=[(l['to'][i]-l['from'][i])/2 for i in(0,1)]
    l['from']=[round(m[i]-h[i],2) for i in(0,1)]; l['to']=[round(m[i]+h[i],2) for i in(0,1)]
L['logs'][2]['from'][1]-=.35; L['logs'][2]['to'][1]-=.35; L['logs'][3]['from'][1]-=.45; L['logs'][3]['to'][1]-=.45
L['embers']=[0.98,-4.78]
L['path_in']=[[0.55,13.7],[0.60,11.4],[0.48,9.6],[0.17,7.9]]
L['cart_track']=[[-11.6,15.6],[-10.4,13.4],[-10.0,10.6],[-9.4,7.0],[-7.4,3.4],[-4.2,1.0],[-1.8,0.15],[1.1,0.0]]
L['clearing']=[[-6.2,-14.4],[-3.4,-15.9],[0,-16.9],[3.4,-15.6],[6.6,-14.4],[9.6,-13.0],[10.6,-9.6],[10.7,-4.0],[10.7,0.6],[10.6,5.0],[10.4,9.6],[8.6,12.4],[3.0,13.2],[0,12.8],[-3.4,11.5],[-7.0,12.3],[-9.6,10.8],[-9.8,6.0],[-9.4,1.4],[-11.4,-2.6],[-11.8,-6.6],[-10.6,-10.0],[-8.4,-12.0]]
L['great_oak']=[13.2,6.6,1.0,2.6]
new={(-4.9,-4.9):(-14.4,-5.0),(-1.2,-5.7):(-3.6,-21.2),(2.3,-5.2):(10.6,-16.6),(6.1,-3.9):(13.0,-8.8),(8.6,-.6):(12.9,-3.4),(-8.0,-2.3):(-13.6,-1.4),(-10.6,1.6):(-12.0,1.4)}
for t in L['trees']:
    k=(t[0],t[1])
    if k in new: t[0],t[1]=new[k]
    elif t[1]>14 and -16<t[0]<8: t[1]=round(t[1]+2.7,2)
L['rocks']=[[-12.3,-9.3,.95],[-12.9,-8.3,.55],[11.8,0.6,.8],[12.5,1.3,.5],[-3.6,14.9,.6],[4.35,16.05,.75]]
L['fallen']={'from':[-11.4,12.0],'to':[-16.4,7.0],'thick':.95}
L['stream']=[[13.4,-38.0],[11.6,-32.5],[9.9,-28.0],[7.4,-24.0],[4.6,-21.6],[2.6,-20.4],[0.4,-19.3],[-1.4,-19.6],[-3.4,-18.9],[-5.6,-16.6],[-8.0,-14.4],[-10.6,-12.4],[-13.6,-10.2],[-16.8,-8.2],[-21.5,-8.4]]
L['pool']=[0.4,-19.3,1.9,1.25]; L['dip']=[0.0,0.8,-18.02]
L['steps']=[[0.05,-16.3,.42],[0.35,-17.0,.46]]
for q in L['trails'].values(): pass
tr=L['trails']
tr['pond']['line']=[[-8.4,4.4],[-10.4,4.2],[-12.4,3.5],[-14.4,1.4],[-16.4,-.6]]
tr['north']['line']=[[0.3,-15.2],[2.4,-16.0],[5.2,-16.6],[7.6,-17.6],[9.6,-20.6],[11.6,-24.6],[11.9,-27.4]]
tr['dip']['line']=[[-1.0,-15.2],[-4.0,-15.6],[-8.4,-16.4],[-14.6,-18.6],[-21.0,-19.6],[-26.6,-19.8]]
tr['windfall']['line']=[[7.2,-1.2],[9.4,-1.3],[12.4,-0.9],[14.8,-4.6],[18.0,-7.0],[21.4,-5.6]]
tr['walnut']['line'][-1]=[10.6,17.4]
at={('penny_bun',7.6):[13.0,-12.2],('sorrel',-8.4):[-11.6,4.9],('mint',-14.6):[-15.4,-6.2],('garlic',11.4):[13.4,-15.0]}
for g in L['gather']:
    k=(g['kind'],g['at'][0])
    if k in at: g['at']=at[k]
L['wood_place']=[7.6,-11.2,1.7]
L['wood']={'block':[7.9,-11.6,0],'rounds':[8.4,-10.4,0],'stack':[7.6,-13.3,0]}
L['cart_deep']=.74
import sys; sys.argv=['']
from plan2 import T,Gd
names={'end_right':'pantry','back_right':'rice','back_left':'mortar','end_left':'flour','split_wood':'wood','big_pot':'big pot','animal_bench':'animal bench','animal_cart':'animal cart','horse':'our horse','guest_horse':'guest horse'}
st=[]
for n,t in T.items(): st.append(dict(name=names.get(n,n),at=[t[0],t[1]],half=list(t[3]),turn=t[2]))
from plan2 import rot
for n,d in Gd.items():
    if n in('chopping',): continue
    o=rot(d.get('off',(0,0)),d['turn']); h=list(d['half']) if 'half' in d else [d['round']]*2
    st.append(dict(name=names.get(n,n),at=[round(d['at'][0]+o[0],3),round(d['at'][1]+o[1],3)],half=h,turn=d['turn']))
L['stations']=st
# keep the file's own look: one line for every small thing
def show(v,d=0):
    if isinstance(v,dict) and (d==0 or any(isinstance(x,dict) for x in v.values())):
        return '{\n'+',\n'.join(' '*(d+1)+json.dumps(k)+': '+show(x,d+1) for k,x in v.items())+'\n'+' '*d+'}'
    if isinstance(v,list) and v and isinstance(v[0],dict): return '[\n'+',\n'.join(' '*(d+1)+json.dumps(x) for x in v)+'\n'+' '*d+']'
    return json.dumps(v)
open(p,'w').write(show(L)+'\n')
