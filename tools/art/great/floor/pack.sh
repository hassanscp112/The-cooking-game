#!/bin/bash
# A small Windows file to walk through the first forest: only what it needs, in a project of its own.
#   pack.sh WORK_DIR [NAME]    needs Godot's export templates. The result: WORK_DIR/out/NAME.exe. Every file that goes to a PC gets a name of its own
set -e
here=$(cd "$(dirname "$0")/../../../../game" && pwd); w=$1/p; rm -rf "$w"; mkdir -p "$w/look" "$w/great" "$w/assets/great" "$1/out"
cp -r "$here/great/floor" "$here/great/trees" "$here/great/air" "$here/great/planet.gdshaderinc" "$w/great/"; rm -rf "$w/great/trees/tests"; cp -r "$here/assets/great/floor" "$here/assets/great/trees" "$here/assets/great/air" "$w/assets/great/"
cp "$here"/look/{pixel_view.gd,tone.gdshader,ink.gdshader} "$w/look/"
printf 'class_name Settings\nextends RefCounted\n## stands in for the game settings\nstatic func hear(f: Callable) -> void:\n\tf.call("")\nstatic func light() -> float:\n\treturn 1.0\n' > "$w/settings.gd"
python3 - "$here/project.godot" "$w/project.godot" <<'P'
import re, sys
s = open(sys.argv[1]).read()
part = lambda n: re.search(r"(?ms)^\[" + n + r"\]\n.*?(?=^\[|\Z)", s).group(0)
open(sys.argv[2], "w").write('config_version=5\n\n[application]\n\nconfig/name="First forest"\nrun/main_scene="res://great/floor/walk.tscn"\nconfig/features=PackedStringArray("4.8", "GL Compatibility")\nrun/max_fps=0\nboot_splash/bg_color=Color(0.05, 0.07, 0.05, 1)\nboot_splash/show_image=false\nrun/flush_stdout_on_print=true\n\n'
    + part("display") + part("rendering").replace("textures/vram_compression/import_etc2_astc=true\n", "") + part("shader_globals"))
P
cat > "$w/export_presets.cfg" <<'P'
[preset.0]
name="Windows"
platform="Windows Desktop"
runnable=true
export_filter="all_resources"
include_filter="*.bin,*.json"
exclude_filter=""
export_path=""
[preset.0.options]
binary_format/embed_pck=true
binary_format/architecture="x86_64"
texture_format/s3tc_bptc=true
P
godot --headless --path "$w" --import 2>&1 | grep -i "error" || true
godot --headless --path "$w" --export-debug Windows "$1/out/${2:-FirstForest}.exe" 2>&1 | grep -i "error" || true
ls -la "$1/out"
