#!/bin/bash
# Keeps core/paints.gd right, so that the start stays quick. After a shader was changed or a new one came, before a build:
#   bash tests/paints.sh            what the engine calls every paint in the graphics card's store. One or two minutes
#   bash tests/paints.sh ways       before that, how each paint is used, from all the checks: an hour. Without it a new paint is prepared in every way
# Needs libegl1, libgles2 and libegl-mesa0 (the phone's kind of graphics) and xvfb.
cd "$(dirname "$0")/.."
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
if [ "$1" = ways ]; then
	mkdir "$T/seen"; cp -r . "$T/game"; cp tests/paints_seen.gd "$T/game/seen.gd"
	sed -i 's|^Reader=|Seen="*res://seen.gd"\nReader=|' "$T/game/project.godot"
	godot --headless --path "$T/game" --import >/dev/null 2>&1; godot --headless --path "$T/game" --import >/dev/null 2>&1
	one() { f=$(echo "$2" | tr '/:.' ___); : > "$1/seen/$f"; REC=$1/seen/$f XDG_DATA_HOME=$1/$f timeout 420 godot --headless --path "$1/game" --fixed-fps 60 "$2" >/dev/null 2>&1; echo "$2 $(wc -l < "$1/seen/$f")"; }
	export -f one
	grep -o 'res://[a-z/_]*\.tscn[^#]*' README.md | grep -vE 'OUT|play\.tscn|-- check|_real_soup|film|same|bake|walk|map|turn|paints' | awk '{print $1}' | sort -u | xargs -P3 -I{} bash -c "one $T {}"
fi
name() { mkdir "$T/$1"; XDG_DATA_HOME=$T/$1 MESA_SHADER_CACHE_DIR=$T/$1 xvfb-run -a -s "-screen 0 640x360x24" godot --rendering-driver "$2" --resolution 64x64 res://tests/paints.tscn 2>&1 | grep -E ' paints$|SCRIPT ERROR'; }
name gl opengl3 & name gles opengl3_es & wait
python3 - "$T" <<'P'
import collections, glob, os, re, sys
t = sys.argv[1]; file = "core/paints.gd"; s = open(file).read()
for k in ("gl", "gles"):
	names = sorted(os.path.basename(f)[:40] for f in glob.glob(f"{t}/{k}/godot/app_userdata/*/shader_cache/SceneShaderGLES3/*/*.cache")
		if os.path.getsize(f) > 28)                          # 28: only laid there by core/reader.gd, nothing was painted with it
	assert names, "nothing was drawn for " + k
	s = re.sub(r'\t%s = "[0-9a-f]*"' % k, '\t%s = "%s"' % (k, "".join(names)), s)
	print(k, len(names))
ways = collections.defaultdict(set)
for f in glob.glob(t + "/seen/*"):
	for l in open(f):
		a, b = l.rsplit(" ", 1)
		if a.endswith(".gdshader") and "/tests/" not in a and os.path.exists(a[6:]):
			ways[a[6:]].add(int(b) & (~8 if "shadows_disabled" in open(a[6:]).read() else ~0))
if ways:                                                  # a way that throws a shadow holds the same one without
	line = lambda k: '\t"%s": %s,\n' % (k, sorted(b for b in ways[k] if b & 8 or b | 8 not in ways[k]))
	s = re.sub(r"(const USED := \{\n).*?\n\}", lambda m: m[1] + "".join(map(line, sorted(ways))) + "}", s, flags=re.S)
open(file, "w").write(s)
P
