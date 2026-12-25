#!/bin/bash
# Three players, no screen: one pours chickpeas into the mortar and crushes them, a second one crushes in the same mortar with the other pestle,
# a third one comes when it is half done. In the end all three must have the same in it.
#   tests/mortar_two.sh      (about 45 seconds)
cd "$(dirname "$0")/.."
T=$(mktemp -d)
play() { timeout 70 godot --headless --max-fps 60 res://tests/mortar_play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; until 2; stand 0.25; wait .5; on deep_bowl#1 .3; click; wait .7; on stone_mortar .3 0 .06 0; down; wait 2.4; up; wait .3; at .3 -.05; click; wait 1; bed; on stone_pestle#0 .3; click; wait .7; on stone_mortar .3 .02 .06 0; down; wait 7; circle 9 5; up; wait 1.2; bed; wait 4; bed; wait 4" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; stand -0.5; wait 9.5; on stone_pestle#1 .3; click; wait .7; on stone_mortar .3 -.02 .06 0; down; wait 9; up; wait 3; bed; wait 3; bed; wait 2" b &
sleep 13
play "wait .2; join 127.0.0.1; until 3; go 0 1.4; wait 13; bed; wait 4" c &
wait
grep -hE "SCRIPT ERROR|rpc" -A3 "$T/a" "$T/b" "$T/c" | head
for p in a b c; do echo "$p"; grep "^BED" "$T/$p" | cut -c1-230; done
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import re, sys
def last(f, n=-1):
    l = [l for l in open(f) if l.startswith("BED")]
    if not l: sys.exit("nothing from " + f + "\n" + open(f).read()[-1500:])
    l = l[n]
    fine = sum(float(x) for x in re.findall(r": ([\d.]+)", re.search(r"fine \{(.*?)\}", l)[1]))
    return int(re.search(r"pieces (\d+)", l)[1]), fine, float(re.search(r"volume ([\d.]+)", l)[1])
first, all_ = last(sys.argv[1], 0), [last(f) for f in sys.argv[1:]]
print("poured in: %d pieces. In the end: %s" % (first[0], all_))
ok = first[0] > 10 and all(abs(x[0] - all_[0][0]) <= 1 and abs(x[1] - all_[0][1]) < 1 and abs(x[2] - all_[0][2]) < 2 for x in all_) and all_[0][1] > 15
sys.exit(0 if ok else "They do not have the same in the mortar.")
P
r=$?; [ -n "$KEEP" ] && cp -r "$T" "$KEEP"; rm -r "$T"; exit $r
