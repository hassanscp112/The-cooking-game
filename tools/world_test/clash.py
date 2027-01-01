"""Names used both for a uniform and for a variable inside a function: fine in Compatibility, no picture at all in Forward+ and Mobile.
   clash.py GAME_FOLDER [fix]"""
import re, sys, os, glob
G = sys.argv[1]; fix = 'fix' in sys.argv
def parts(f, seen=None):
    """a shader and everything it includes, as [(file, text)]"""
    seen = [] if seen is None else seen
    if f in [s[0] for s in seen] or not os.path.exists(f): return seen
    t = open(f).read(); seen.append((f, t))
    for m in re.finditer(r'#include\s+"([^"]+)"', t):
        p = m[1]; parts(os.path.join(G, p[6:]) if p.startswith('res://') else os.path.normpath(os.path.join(os.path.dirname(f), p)), seen)
    return seen
T = r'(?:float|int|uint|bool|vec[234]|ivec[234]|mat[234])'
found = {}
for f in glob.glob(G + '/**/*.gdshader', recursive=True):
    if '/addons/' in f: continue
    ps = parts(f); names = set()
    for _, t in ps: names |= set(re.findall(r'^uniform\s+(?:highp |mediump |lowp )?\w+\s+(\w+)', t, re.M))
    for p, t in ps:
        code = re.sub(r'//[^\n]*', '', t)
        local = set(re.findall(r'^[ \t]+(?:const\s+)?' + T + r'\s+(\w+)', code, re.M)) | set(re.findall(r'[(,]\s*(?:in |out |inout )?' + T + r'\s+(\w+)\s*(?=[,)])', code))
        for n in local & names: found.setdefault((p, n), []).append(os.path.relpath(f, G))
for (p, n), who in sorted(found.items()): print(os.path.relpath(p, G), n, '|', ' '.join(sorted(set(who)))[:200])

if fix:
    byfile = {}
    for (p, n) in found: byfile.setdefault(p, set()).add(n)
    for p, ns in byfile.items():
        t = open(p).read()
        for n in ns:
            if re.search(r'^uniform\s+(?:\w+ )?\w+\s+' + n + r'\b', t, re.M): print('BY HAND', p, n); continue
            t = '\n'.join((lambda a: re.sub(r'(?<![\w.])' + n + r'\b', n + '_l', a[0]) + ('//' + a[1] if len(a) > 1 else ''))(l.split('//', 1)) for l in t.split('\n'))
        open(p, 'w').write(t)
