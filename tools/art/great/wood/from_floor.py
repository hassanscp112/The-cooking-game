"""Runs the floor's wood.py (200 m round the camp) into a throwaway folder and keeps what the whole wood needs of it: its trees, its brook, its ways, where each kind of tree
stands on the ground, what lives on fallen trunks.    cd ../floor; python3 ../wood/from_floor.py WORK_FOLDER     -> shared.pkl, fields.npz (every table, for comparing)"""
import sys,os
TO=os.path.abspath(sys.argv[1]); sys.argv=sys.argv[:1]; os.makedirs(TO+'/wood',exist_ok=True)
import sys,os,numpy as np,pickle
sys.path.insert(0,'.'); src=open('wood.py').read().replace('OUT = os.path.join(HERE, "../../../../game/assets/great/floor/wood")','OUT = TO_ + "/wood"').replace('if "map" in sys.argv:','if False:')
g={'TO_':TO,'__file__':os.path.abspath('wood.py'),'__name__':'w'}
exec(compile(src,'wood.py','exec'),g)
k='H W shore bog rush bend trod sky LAYERS MORE full hollow slope beside moss bare bar litter foot_ damp cover fernish sorrelish grassish young sedgish'.split()
np.savez(TO+'/fields.npz',**{a:np.asarray(g[a],'f4') for a in k})
pickle.dump({a:g[a] for a in 'TREES TURN K WIDE THROWS THICK TALL_ LIES ROOTED IVY FEET WAYS ROAD BROOK RUN turn RIFFLE CAMP LEVEL GIANT LOGS COUNT STONES KIND'.split() if a in g}|{'stone_low':[float(g['SHAPES'][f'stone_{i}']['v'][:,1].min()) for i in range(7)],'closed':float(np.median(g['cover'])),'crowd':{a:np.array(b,'f4') for a,b in g['CROWD'].items()}},open(TO+'/shared.pkl','wb'))
