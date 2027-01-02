#!/bin/bash
# Puts the grey ride together as a small program of its own: pack.sh GAME_DIR DATA_DIR WORK_DIR [OUT_DIR]. GAME_DIR is the game (only read: horse, cart, fire, picture),
# DATA_DIR comes from squeeze.py. With OUT_DIR it is exported for Windows and Linux.
set -eu
H=$(cd "$(dirname "$0")" && pwd); G=$1; D=$2; P=$3; O=${4:-}; T=${TEMPLATES:-$HOME/.local/share/godot/export_templates/4.8.stable}; GODOT=${GODOT:-godot}
mkdir -p "$P/data"; cp -u "$D"/* "$P/data/"; cp "$H"/*.{gd,tscn,gdshader,gdshaderinc} "$P/"; mkdir -p "$P/stubs"; cp "$H"/stubs/*.gd "$P/stubs/"
take() { for f in "$@"; do mkdir -p "$P/$(dirname "$f")"; for g in "$G"/$f "$G"/$f.import "$G"/$f.uid; do if [ -e "$g" ]; then cp -u "$g" "$P/$(dirname "$f")/"; fi; done; done; }
cd "$G"; take horse/horse.gd horse/horse_bones.gd travelers/soft.gd travelers/traveler.gdshader assets/horse/horse.glb assets/horse/horse.png assets/horse/horse_grey.png assets/horse/horse_dun.png assets/horse/horse_black.png assets/horse/saddle.glb assets/horse/saddle.png \
 world/thin_cart.gd assets/cart/thin.glb assets/cart/thin_parts.glb assets/cart/thin.json assets/cart/thin.png assets/cart/kit.png assets/cart/kit.glb look/paint.gd look/world.gdshader look/aimed.tres look/aimed.gdshader look/pixel_view.gd look/ink.gdshader look/tone.gdshader \
 fire/hearth.gd fire/burning.gdshader fire/flame.gdshader fire/coal.gdshader fire/sparks.gdshader fire/smoke.gdshader wood/timber.gd wood/wood.png assets/scans/stone.png assets/scans/ash.png assets/ui/chalk.ttf \
 $(ls assets/sound/hoof_*.ogg assets/sound/wind.ogg)
cat > "$P/project.godot" <<'X'
config_version=5

[application]

config/name="Grey ride"
run/main_scene="res://main.tscn"
run/max_fps=0
config/features=PackedStringArray("4.8", "GL Compatibility")

[display]

window/size/viewport_width=1280
window/size/viewport_height=720
window/stretch/mode="disabled"

[rendering]

renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
textures/canvas_textures/default_texture_filter=0
lights_and_shadows/directional_shadow/size=4096
lights_and_shadows/directional_shadow/soft_shadow_filter_quality=1
environment/defaults/default_clear_color=Color(0.3, 0.3, 0.3, 1)

[shader_globals]

X
g() { printf '%s={\n"type": "%s",\n"value": %s\n}\n' "$1" "$2" "$3" >> "$P/project.godot"; }
g g_zero vec2 "Vector2(0, 0)"; g g_eye vec3 "Vector3(0, 0, 0)"; g world_bent float 0.0; for n in g_sun g_sun_col g_amb g_near_sky g_top_sky g_by_sun; do g $n vec3 "Vector3(0.5, 0.5, 0.5)"; done; g g_haze float 0.0001; g g_trees float 1.0; g g_world vec4 "Vector4(0, 0, 1, 1)"
for n in world_noise g_puffs t_near t_wet t_steep t_roof t_far t_world; do g $n sampler2D '""'; done
timeout 900 "$GODOT" --headless --path "$P" --import > "$P/../import.log" 2>&1 || true
grep -hE "SCRIPT ERROR|Parse|SHADER ERROR|ERROR" "$P/../import.log" | sort | uniq -c | head -20 || true
timeout 20 "$GODOT" --headless --path "$P" --check-only -s res://test.gd 2>&1 | grep "Parse Error" | tee -a "$P/../import.log" || true
if grep -q "Parse Error" "$P/../import.log"; then echo "does not parse"; exit 1; fi
[ -z "$O" ] && exit 0
for w in "Windows:Windows Desktop:windows_release_x86_64.exe" "Linux:Linux:linux_release.x86_64"; do IFS=: read n f e <<< "$w"; [ $n = Windows ] && i=0 || i=1
printf '[preset.%d]\n\nname="%s"\nplatform="%s"\nrunnable=true\nexport_filter="all_resources"\ninclude_filter="data/*"\nexclude_filter=""\n\n[preset.%d.options]\n\ncustom_template/release="%s"\nbinary_format/embed_pck=true\nbinary_format/architecture="x86_64"\ntexture_format/s3tc_bptc=true\n\n' $i $n "$f" $i "$T/$e"; done > "$P/export_presets.cfg"
mkdir -p "$O/win" "$O/linux"; "$GODOT" --headless --path "$P" --export-release Windows "$O/win/GreyRide.exe" > "$O/export.log" 2>&1; "$GODOT" --headless --path "$P" --export-release Linux "$O/linux/GreyRide" >> "$O/export.log" 2>&1
ls -la "$O/win" "$O/linux"
