#!/bin/bash
# The speed test as a Windows program: pack.sh GAME_COPY OUT_DIR [TEMPLATES]. GAME_COPY is a copy after forward.py, clash.py, bend_lands.py and centre_lands.py, with tests/globe/ filled by
# globe_world/pictures.py. Takes only what the test needs, so nothing of the kitchen is in it. TEMPLATES: a folder with windows_release_x86_64.exe and linux_release.x86_64 of this Godot.
set -eu
H=$(cd "$(dirname "$0")" && pwd); G=$1; O=$2; T=${3:-$HOME/.local/share/godot/export_templates/4.8.stable}; P=${WORK:-$HOME/speed}; GODOT=${GODOT:-godot}
rm -rf "$P/assets" "$P/.godot"; mkdir -p "$P/tests/globe" "$P/tests/forest" "$O"
rm -rf "$P/lands" "$P/look"; cp -r "$G/lands" "$G/look" "$P/"; rm -rf "$P/lands/roam"
cp "$G"/tests/globe/*.bin "$P/tests/globe/"; cp "$H"/../globe_world/*.{gd,tscn,gdshader,gdshaderinc} "$P/tests/globe/"; cp "$H"/../forest/*.{gd,tscn,gdshader,gdshaderinc} "$P/tests/forest/"; cp "$H"/*.{gd,tscn} "$P/"; rm "$P/pack_lands.gd"
python3 - "$G/project.godot" "$P/project.godot" <<'PY'
import re, sys
t = open(sys.argv[1]).read(); part = lambda n: re.search(r'^\[%s\]\n.*?(?=^\[|\Z)' % n, t, re.M | re.S)
out = 'config_version=5\n\n[application]\n\nconfig/name="Speed test"\nrun/main_scene="res://speed.tscn"\nrun/max_fps=0\nconfig/features=PackedStringArray("4.8", "GL Compatibility")\n\n'
for n in ('display', 'physics', 'rendering', 'shader_globals'):
    if part(n): out += part(n).group(0)
open(sys.argv[2], 'w').write(out)
PY
for w in "Windows:Windows Desktop:windows_release_x86_64.exe" "Linux:Linux:linux_release.x86_64"; do IFS=: read n f e <<< "$w"; [ $n = Windows ] && i=0 || i=1
printf '[preset.%d]\n\nname="%s"\nplatform="%s"\nrunnable=true\nexport_filter="all_resources"\ninclude_filter="tests/globe/*.bin,lands.pck"\nexclude_filter=""\n\n[preset.%d.options]\n\ncustom_template/release="%s"\nbinary_format/embed_pck=true\nbinary_format/architecture="x86_64"\n\n' $i $n "$f" $i "$T/$e"; done > "$P/export_presets.cfg"
timeout 600 "$GODOT" --headless --path "$P" --import > "$O/import.log" 2>&1 || true
grep -hE "SCRIPT ERROR|Parse|SHADER ERROR" "$O/import.log" | sort | uniq -c | head || true
"$GODOT" --headless --path "$H" -s pack_lands.gd -- "$G" "$P/lands.pck" green meadow | tail -1      # a pack in the pack: the program stays one single file
mkdir -p "$O/win" "$O/linux"; "$GODOT" --headless --path "$P" --export-release Windows "$O/win/SpeedTest.exe" > "$O/export.log" 2>&1; "$GODOT" --headless --path "$P" --export-release Linux "$O/linux/SpeedTest" >> "$O/export.log" 2>&1
ls -la "$O/win" "$O/linux"
