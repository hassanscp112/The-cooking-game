# runs the floor's wood.py into a throwaway folder and keeps its tables
import sys,os,numpy as np,pickle
sys.path.insert(0,'.'); src=open('wood.py').read().replace('OUT = os.path.join(HERE, "../../../../game/assets/great/floor/wood")','OUT = "/root/w/ref/wood"').replace('if "map" in sys.argv:','if False:')
g={'__file__':os.path.abspath('wood.py'),'__name__':'w'}
exec(compile(src,'wood.py','exec'),g)
k='H W shore bog rush bend trod sky LAYERS MORE full hollow slope beside moss bare bar litter foot_ damp cover fernish sorrelish grassish young sedgish'.split()
np.savez('/root/w/ref/fields.npz',**{a:np.asarray(g[a],'f4') for a in k})
pickle.dump({a:g[a] for a in 'TREES TURN K WIDE THROWS THICK TALL_ LIES ROOTED IVY FEET WAYS ROAD BROOK RUN turn RIFFLE CAMP LEVEL GIANT LOGS COUNT STONES KIND'.split() if a in g}|{'stone_low':[float(g['SHAPES'][f'stone_{i}']['v'][:,1].min()) for i in range(7)],'closed':float(np.median(g['cover'])),'crowd':{a:np.array(b,'f4') for a,b in g['CROWD'].items()}},open('/root/w/ref/shared.pkl','wb'))
