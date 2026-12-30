#!/bin/bash
# Build a land, look at it, film it. Needs godot, xvfb-run and ffmpeg; GODOT names the program if it is not in the path.
#   see.sh build LAND                        builder and import
#   see.sh look LAND OUT "hour 9.5; cam ..." pictures, and what each view costs
#   see.sh film LAND OUT NAME "cam ...; fly SECONDS X Y Z TX TY TZ FOV [HOUR]"    OUT/NAME.mp4, 30 pictures a second, about 0.25 s of work for each
#   see.sh seconds OUT NAME                  every two thirds of a second of that film on one sheet: OUT/NAME.png
here=$(cd "$(dirname "$0")" && pwd); game=$here/../../../game; godot=${GODOT:-godot}
show() { xvfb-run -a -s "-screen 0 1280x720x24" "$godot" --audio-driver Dummy --resolution 1280x720 "$@"; }
case $1 in
	build) cd "$here" && python3 -W ignore "$2.py" | awk '/CROSS FROM|STEP OF/ { print } { l[NR] = $0 } END { for (i = NR - 2; i <= NR; i++) print l[i] }' && cd "$game" && "$godot" --headless --import . 2>&1 | grep -E "SCRIPT|ERROR" | head -5 ;;
	look) mkdir -p "$3"; cd "$game" && show res://tests/lands.tscn -- "$2" "$(realpath "$3")" "$4" 2>&1 | grep -E "draws|MISSING|SCRIPT|SHADER|error" ;;
	film) mkdir -p "$3"; o=$(realpath "$3"); cd "$game" || exit 1
		export MESA_SHADER_CACHE_DIR=/tmp/mesa_$4 LP_NUM_THREADS=2; mkdir -p "$MESA_SHADER_CACHE_DIR"      # several films at once need a cache each
		show --fixed-fps 30 --write-movie "$o/$4.avi" res://tests/lands.tscn -- "$2" "$o" "$5" 2>&1 | grep -E "FILM|SCRIPT"
		ffmpeg -v error -y -i "$o/$4.avi" -vf "select=gte(n\,3),setpts=N/30/TB" -an -c:v libx264 -crf 17 -pix_fmt yuv420p "$o/$4.mp4" && rm "$o/$4.avi" ;;      # the first ones are from before the flight
	seconds) n=$(ffprobe -v error -count_packets -select_streams v -show_entries stream=nb_read_packets -of csv=p=0 "$2/$3.mp4")
		ffmpeg -v error -y -i "$2/$3.mp4" -vf "select=not(mod(n\,20)),scale=640:-1,tile=3x$(((n + 59) / 60))" -frames:v 1 "$2/$3.png" ;;
	*) sed -n 2,7p "$0" ;;
esac
