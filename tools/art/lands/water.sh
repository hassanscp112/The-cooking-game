#!/bin/bash
# Pictures and films of water: like see.sh, with the words of tests/waters.gd.   water.sh look OUT "sea 14; hour 10; eye 0 0 3 100 -40 64; shot a"   water.sh film OUT NAME "sea 14; ...; drift 6"
here=$(cd "$(dirname "$0")" && pwd); cd "$here/../../../game" || exit 1
show() { xvfb-run -a -s "-screen 0 1280x720x24" godot --audio-driver Dummy --resolution 1280x720 "$@"; }
mkdir -p "$2"; o=$(realpath "$2")
case $1 in
	look) show --fixed-fps 30 res://tests/waters.tscn -- "${LAND:-ocean}" "$o" "$3" 2>&1 | grep -E "draws|SCRIPT|SHADER|rror|at:" ;;
	film) export MESA_SHADER_CACHE_DIR=/tmp/mesa_$3; mkdir -p "$MESA_SHADER_CACHE_DIR"
		show --fixed-fps 30 --write-movie "$o/$3.avi" res://tests/waters.tscn -- "${LAND:-ocean}" "$o" "$4" 2>&1 | grep -E "FILM|SCRIPT|SHADER|rror"
		ffmpeg -v error -y -i "$o/$3.avi" -ss 0.1 -c:a aac -b:a 160k -c:v libx264 -crf 17 -pix_fmt yuv420p "$o/$3.mp4" && rm "$o/$3.avi" ;;
esac
