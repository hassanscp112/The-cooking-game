import re,subprocess
from plan2 import T,Gd,old
p='/home/user/the-cooking-game/game/core/places.gd'
s=subprocess.check_output(['git','-C','/home/user/the-cooking-game','show','origin/claude/shared-test:game/core/places.gd'],text=True)
head='''class_name Places
## The plan of the whole camp kitchen: where every station stands, so that they form one kitchen and nobody has to look for room.
## Hassan, 2026-12-27, after playing in VR: "make it like real restaurants does it, the cooking is in the back and the serving infront",
## "The place still feels croweded and small so the entire thing needs to be bigger, i want the camp side to be clear",
## "make the kitchen centered on a tripod pot at the back that only the chef uses".
##
## x runs along the cart, z from the pool in the forest (minus) over the cart to the road (plus). At the counter you look to +z, so +x is at your left.
##   in front (+z)   nothing but the travelers' fire, their logs and the road. Gifts and a traveler's horse stand at its edges
##   the cart        serving: one pot, a small board, bread, bowls, tea. 0.74 m deep, everything on it is reached with a real arm
##   behind it       four metres of empty ground, then the tripod over the cooks' own fire, in the middle of the kitchen
##   at your left    knives and boards, the butcher's block, mortar, flour, tannour, oven
##   at your right   pantry, rice and dolma, pan and burgers, manqal, big pot
##   behind those    split wood at the left, whole animals and our horse at the right: large things that are rarely used. A row for three wagons along the left edge
## So food goes one way: pantry, knives, tripod, cart, travelers. Rules, measured by tests/places.tscn:
##   - every station's own -z, where you work, looks into the kitchen: a straight line from the tripod and from the counter ends where you stand
##   - 1.05 m and more between two stations that aren't one, and nothing on the ground between counter, tripod and stations
##   - from the counter to the tripod it is less than 4 m: in VR one walks slowly
##   - all of it is measured from the cart and leans on nothing of this forest, so the kitchen can be set up elsewhere
## A station that isn't bought yet is not there at all, and nothing else moves when it comes.
## Players may put a station somewhere else, see moves/. TABLES and GROUND are where everything stands in the beginning; where it stands now say line(),
## ground(), at(), stand() and on_table(), so ask those and never the lists themselves.
## The same numbers stand in `stations` in tools/art/place/layout.json, where the ground is made level for them.
'''
notes={'end_right':'the pantry','back_right':'rice and dolma, with the clay stove at its outer end','stoves':'pan, burger iron and the second pot, each on its coals. 1.80 m long','cutting':'the knives, two big boards, the trays. 1.80 m long','block':"the butcher's block, at the end of the knives' table",'back_left':'mortar and cold food','end_left':'flour, dough and noodles','tray_stand':'where a tray is set down beside the tripod, at the left hand of who cooks there'}
v=lambda q:'Vector2(%.3f, %.3f)'%tuple(q)
rows=[]
for n,t in T.items():
    ex='' if t[3]==(.72,.36) else ', '+v(t[3])
    if n=='block': ex+=', "cutting"'
    rows.append(('\t%s = [Vector2(%.2f, %.2f), %.1f * PI / 180.0%s],'%(n,t[0],t[1],t[2],ex)).ljust(82)+'# '+notes[n])
tab="## tables: middle, turned by (radians round Y). 1.44 x 0.72 m, see table.gd, or half of its size after that; one that may touch another says which.\n## Each table's own -z is the side you stand at, see stand()\nconst TABLES := {\n"+'\n'.join(rows)+'\n}\n'
g=s[s.index('## what stands on the ground'):s.index('## round the camp fire')]
out=[]
for l in g.split('\n'):
    m=re.match(r'\t(\w+) = \{',l)
    if m:
        n=m[1]; d=Gd[n]
        l=re.sub(r'at = Vector2\([^)]*\)','at = Vector2(%.2f, %.2f)'%d['at'] if n not in('stove','tray_step') else 'at = '+v(d['at']),l,1)
        l=re.sub(r'turn = [-\d.]+','turn = %.1f'%d['turn'],l,1)
        for k in('cook','helper'):
            if k in d: l=re.sub(r'\b'+k+r' = Vector2\([^)]*\)','%s = Vector2(%.2f, %.2f)'%(k,*d[k]),l,1)
        if n=='stove':
            d=Gd['trough']; out.append('\ttrough = {at = Vector2(%.2f, %.2f), turn = %.1f, half = Vector2(%.2f, %.2f), low = true, cook = Vector2(%.2f, %.2f)},      # water for the pots, now that the pool is far away'%(*d['at'],d['turn'],*d['half'],*d['cook']))
    out.append(l)
w=''.join('\twagon_%d = {at = Vector2(%.2f, %.2f), turn = %.1f, half = Vector2(%.2f, %.2f), cook = Vector2(%.2f, %.2f)},%s\n'%(i,*Gd['wagon_%d'%i]['at'],90,*Gd['wagon_%d'%i]['half'],*Gd['wagon_%d'%i]['cook'],'      # the wagon row at the left edge: a straight lane from the road. Kept free until somebody has wagons' if i==1 else '') for i in(1,2,3))
j=max(i for i,l in enumerate(out) if l.startswith('\tguest_horse')); out.insert(j+1,w.rstrip('\n'))
rest=s[s.index('## round the camp fire'):]
rest=rest.replace('## round the camp fire: degrees seen from its middle, 0 is towards the cart and 90 at the cook\'s left, and how far out','## round the cooks\' fire: degrees seen from its middle, 0 is away from the cart, 180 towards it, 90 at the left; and how far out. The half towards the cart stays free')
rest=re.sub(r'fish_1 = .*\n',"fish_1 = [86.0, 0.98], fish_2 = [58.0, 0.98], fish_3 = [30.0, 0.98],\n",rest,1)
rest=re.sub(r'roast = \[305.0, 0.970\]','roast = [312.0, 0.970]',rest); rest=re.sub(r'roast_pole = \[283.3, 2.30\]','roast_pole = [290.3, 2.30]',rest)
i=re.search(r'const EMBERS := Rect2\([^)]*\)',rest); rest=rest.replace(i[0],'const EMBERS := Rect2(0.73, -4.96, 0.50, 0.36)')
open(p,'w').write(head+'\n'+tab+'\n'+'\n'.join(out)+rest)
