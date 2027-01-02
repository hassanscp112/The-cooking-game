#!/bin/bash
# The whole first forest as a small Windows game of its own, to ride through: only what it needs, in a project of its own. Nothing of it goes into the cooking game.
#   pack.sh WORK_DIR LAND [NAME]    needs Godot's export templates and ./build.sh before. The result: the folder WORK_DIR/out/NAME with NAME.exe and wood_maker.dll, both needed.
#   Every file that goes to a PC gets a name of its own
set -e
here=$(cd "$(dirname "$0")" && pwd); game=$(cd "$here/../../../../game" && pwd); w=$1/p; n=${3:-FirstForest-whole}; rm -rf "$w" "$1/out/$n"
mkdir -p "$w"/{look,great,assets/great/wood,assets/sound,travelers} "$1/out/$n"
cp -r "$game"/great/{floor,trees,air,wood,planet.gdshaderinc} "$w/great/"; rm -rf "$w/great/trees/tests"; cp -r "$game"/assets/great/{floor,trees,air} "$w/assets/great/"; rm -rf "$w"/assets/great/floor/wood/{near,far}_*
cp "$2" "$w/assets/great/wood/first.land"; cp "$here"/build/wood_maker.{gdextension,so,dll} "$w/great/wood/"
cp -r "$game/horse" "$w/"; rm -rf "$w"/horse/{tests,stable.gd,visit.gd}; cp -r "$game/assets/horse" "$w/assets/"; cp "$game"/assets/sound/hoof_?.ogg* "$w/assets/sound/"; cp "$game"/travelers/{soft.gd,traveler.gdshader} "$w/travelers/"
cp "$game"/look/{pixel_view.gd,tone.gdshader,ink.gdshader} "$w/look/"
printf 'class_name Settings\nextends RefCounted\n## stands in for the game settings\nstatic func hear(f: Callable) -> void:\n\tf.call("")\nstatic func light() -> float:\n\treturn 1.0\n' > "$w/settings.gd"
python3 - "$game/project.godot" "$w/project.godot" <<'P'
import re, sys
s = open(sys.argv[1]).read()
part = lambda n: re.search(r"(?ms)^\[" + n + r"\]\n.*?(?=^\[|\Z)", s).group(0)
open(sys.argv[2], "w").write('config_version=5\n\n[application]\n\nconfig/name="First forest, the whole land"\nrun/main_scene="res://great/wood/ride.tscn"\nconfig/features=PackedStringArray("4.8", "GL Compatibility")\nrun/max_fps=0\nrun/flush_stdout_on_print=true\nboot_splash/show_image=false\nboot_splash/bg_color=Color(0.08, 0.10, 0.08, 1)\n\n'
    + part("display") + part("rendering").replace("textures/vram_compression/import_etc2_astc=true\n", "") + part("shader_globals"))
P
cat > "$w/export_presets.cfg" <<'P'
[preset.0]
name="Windows"
platform="Windows Desktop"
runnable=true
export_filter="all_resources"
include_filter="*.bin,*.json,*.land"
exclude_filter=""
export_path=""
[preset.0.options]
binary_format/embed_pck=true
binary_format/architecture="x86_64"
texture_format/s3tc_bptc=true
P
godot --headless --path "$w" --import 2>&1 | grep -i "error" || true
godot --headless --path "$w" --export-debug Windows "$1/out/$n/$n.exe" 2>&1 | grep -i "error" || true
ls -la "$1/out/$n"
