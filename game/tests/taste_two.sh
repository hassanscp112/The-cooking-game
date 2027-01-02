#!/bin/bash
# Two players, no screen: one tastes the soup, the other must see the face in their friend's hood. Then new ingredients come, for both.
#   tests/taste_two.sh      (about 25 seconds)
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=$(mktemp -d)
play() { timeout 50 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; only carrot salt spoon; until 2; go -0.05 -1.05; wait 1.5; on tasting_spoon; wait .2; click; wait .9; to 0 1.02 -.22; wait .3; click; wait 2; meet plain 2; faces plain; wait 3; season pot 400; wait .3; to 0 1.02 -.22; wait .2; click; wait 2; meet salted 2; faces salted; wait 3.2; bring garlic oil potato; wait 1; meet after 2; faces after; wait 4" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; go .3 1.2; friend; meet plain 2; faces plain; meet salted 2; faces salted; meet after 2; faces after" b &
wait
grep -hE "SCRIPT ERROR|rpc" -A2 "$T/a" "$T/b"
echo "the one who tastes"; grep FACES "$T/a"; echo "the friend"; grep FACES "$T/b"
python3 - "$T/a" "$T/b" <<'P'
import re, sys
def says(f): return {m[1]: (m[2], m[3], m[4]) for m in re.finditer(r"FACES (\w+) spoon \[(.*?)\] hoods \[(.*?)\] pantry (.*)", open(f).read())}
a, b = says(sys.argv[1]), says(sys.argv[2])
ok = "bland:food+salt" in a["plain"][0] and "salty:sea" in a["salted"][0] and "food+salt" in b["plain"][0] and "sea" in b["salted"][0] and "bland" in b["plain"][1] and "salty" in b["salted"][1]
ok = ok and a["after"][2] == b["after"][2] and "oil" in b["after"][2] and "onion" not in b["after"][2]
print("fine" if ok else "They do not see the same.")
sys.exit(0 if ok else 1)
P
r=$?; rm -r "$T"; exit $r
