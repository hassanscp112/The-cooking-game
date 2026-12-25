#!/bin/bash
# Pictures of every tool in the hand, put together on sheets with their names. Look at each one large before you show a new tool to anybody.
#   tests/hands_sheet.sh OUT_DIR                     every tool there is, some minutes
#   tests/hands_sheet.sh OUT_DIR "fan skewer"        only these. More groups in quotes run at the same time
#   tests/hands_sheet.sh check ["fan skewer" ...]    no pictures, but every frame is measured; ends with an error when an arm goes through a table,
#                                                    a wrist is twisted or a hand jumps
# `walk`, `left` or `eat` in front of the names: running with it and setting it down, carried in the left hand, or eaten.
cd "$(dirname "$0")/.." || exit 1
out=$1; shift
logs=$(mktemp -d)
if [ $# = 0 ]; then
	kinds=$(timeout 60 godot --headless --fixed-fps 60 res://tests/hands_sheet.tscn -- check none 2>/dev/null | sed -n 's/^TOOLS //p')
	i=0; for k in $kinds; do g[i % 4]="${g[i % 4]} $k"; i=$((i + 1)); done
	set -- "${g[@]}"
fi
n=0
for k in "$@"; do
	n=$((n + 1))
	if [ "$out" = check ]; then
		timeout 900 godot --headless --fixed-fps 60 res://tests/hands_sheet.tscn -- check $k > "$logs/$n" 2>&1 &
	else
		timeout 900 xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --disable-vsync res://tests/hands_sheet.tscn -- "$out" $k > "$logs/$n" 2>&1 &
	fi
done
wait
grep -hE "^FAULT|SCRIPT ERROR|could not be taken|HANDS CHECKED" "$logs"/*
if [ "$out" = check ]; then
	[ "$(grep -h "HANDS CHECKED: 0 faults" "$logs"/* | wc -l)" = "$n" ]
	exit
fi
python3 - "$out" <<'P'
import glob, os, sys
from PIL import Image, ImageDraw
out = sys.argv[1]
files = [f for f in sorted(glob.glob(out + '/*.png')) if not os.path.basename(f).startswith('sheet')]
for page in range(0, len(files), 8):
    ims = [Image.open(f).convert('RGB') for f in files[page:page + 8]]
    sheet = Image.new('RGB', (max(i.width for i in ims), sum(i.height for i in ims)))
    y = 0
    for f, i in zip(files[page:], ims):
        name = os.path.basename(f)[:-4]
        d = ImageDraw.Draw(i)
        d.rectangle((0, 0, 8 + 7 * len(name), 16), fill=(0, 0, 0))
        d.text((4, 2), name, fill=(255, 255, 255))
        sheet.paste(i, (0, y))
        y += i.height
    sheet.save('%s/sheet-%d.png' % (out, page // 8 + 1))
print('%d pictures on %d sheets in %s' % (len(files), (len(files) + 7) // 8, out))
P
