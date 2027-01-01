"""Makes the game's paints look in Forward+ (and Mobile) as they do in Compatibility: forward.py GAME_COPY
   Compatibility takes ALBEDO as it is written and adds no curve at the end (our colours were mixed for that); Forward+ takes it as linear light and puts a curve over the
   finished picture, so everything gets paler. Here every paint hands over what the curve turns back into the colour it meant, and pictures marked source_color are no longer
   decoded while they are read, because all our arithmetic was written for undecoded ones. In Compatibility nothing changes."""
import re, sys, os, glob
G = sys.argv[1]
INC = '''#ifndef AS_WRITTEN
#define AS_WRITTEN
vec3 as_written(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return c;
#else
	c = max(c, vec3(0.0));
	return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
#endif
}
#endif
'''
open(G + '/look/as_written.gdshaderinc', 'w').write(INC)

def body_end(t, name):
    m = re.search(r'^void ' + name + r'\(\)\s*\{', t, re.M)
    if not m: return -1
    d, i = 1, m.end()
    while d:
        if t[i:i + 2] == '//': i = t.index('\n', i)
        d += (t[i] == '{') - (t[i] == '}'); i += 1
    return i - 1

n = m_ = 0
for f in glob.glob(G + '/**/*.gdshader*', recursive=True):
    if f.endswith('.uid') or '/addons/' in f or 'as_written' in f: continue
    t = o = open(f).read()
    if 'shader_type canvas_item' in t or 'as_written' in t: continue
    t, k = re.subn(r':\s*source_color\s*,\s*', ': ', t); t, k2 = re.subn(r'\s*:\s*source_color\s*(?=[=;])', ' ', t); t, k3 = re.subn(r',\s*source_color\b', '', t); m_ += k + k2 + k3
    e = body_end(t, 'fragment')
    if e > 0 and re.search(r'\b(ALBEDO|EMISSION)\b', t):
        add = ''.join(f'\t{w} = as_written({w});\n' for w in ('ALBEDO', 'EMISSION') if re.search(r'\b' + w + r'\b\s*[*+]?=', t))
        t = t[:e] + add + t[e:]; n += 1
        at = re.search(r'^render_mode[^;]*;[^\n]*\n|^shader_type[^;]*;[^\n]*\n(?!\s*render_mode)', t, re.M); inc = '#include "res://look/as_written.gdshaderinc"\n'
        t = t[:at.end()] + inc + t[at.end():] if at else inc + t
    if t != o: open(f, 'w').write(t)
f = G + '/look/ink.gdshader'; t = open(f).read()                # black over a colour in linear light leaves more of it than we are used to
if '2.2' not in t:
    e = body_end(t, 'fragment'); open(f, 'w').write(t[:e] + '#if CURRENT_RENDERER != RENDERER_COMPATIBILITY\n\tALPHA = 1.0 - pow(1.0 - ALPHA, 2.2);\n#endif\n' + t[e:])
print(n, 'paints hand over what they mean,', m_, 'pictures and colours no longer decoded')
