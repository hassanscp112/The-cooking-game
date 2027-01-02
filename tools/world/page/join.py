import json,sys,os
S='/tmp/claude-0/-home-user/8aa80b90-ddf7-585f-b983-dace07a204de/scratchpad/page/'
W=json.load(open(S+'../words.json')) if os.path.exists(S+'../words.json') else {}
o=[]
for n in sys.argv[1:]:
    d=json.load(open(S+n+'.json'));d.update(title='World '+n[5:],says='Placeholder words.',short='Placeholder.',points=[['Around the forest','x'],['What is special','y'],['What is still wrong','z']]);d.update(W.get(n,{}));[d.pop(k,None) for k in('around','row','col','score')];o.append(d)
open(S+'worlds.json','w').write('[\n'+',\n'.join(json.dumps(x,ensure_ascii=False) for x in o)+'\n]\n')
