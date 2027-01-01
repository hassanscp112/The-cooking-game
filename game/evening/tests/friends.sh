#!/bin/bash
# Four cooks on this machine, no screen, with real hands. One opens a new cart; the second comes at once and pays for what a traveler brought;
# the third comes when it is paid, cuts the rope and sets it up; the fourth comes last, takes the coins at the same moment as the second,
# gives the new page a name while somebody else is asking for that dish again, and puts the lantern out. In the morning all four must have the same evening behind them.
#   evening/tests/friends.sh        (needs `godot` on the path; about a minute. KEEP=DIR keeps the logs)
cd "$(dirname "$0")/../.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=$(mktemp -d)
play() { mkdir -p "$T/$1"; timeout 100 godot --headless --max-fps 60 res://evening/tests/friends_play.tscn -- "$T/$1" "$2" > "$T/$1.log" 2>&1; }
play a "cart save; fast 3; start; calm; until 2; coins 12; guest wanderer sack_1; guest lantern; need sits 2; serve 2; need owned sack_1; need cooks 4; need pages 1; back nest; child kid_spoon us; liked 0; liked 1; liked 2; need morning; wait 6; eve end; wait 9" &
play b "cart save; fast 3; wait 3; join 127.0.0.1; until 2; need waits 0; go -.97 1.5; aim jar .3; click; wait .9; pgo gifts -.3 -.85; aim bundle 0; down; wait 3; up; need paid 0; flag paid; empty; need heap; go .45 1.45; need cooks 4; wait 12; aim heap; click; need jar 13; need morning; wait 6; eve end" &
play c "cart save; fast 3; after paid; join 127.0.0.1; until 3; need paid 0; pgo gifts -.85 -.8; wait .5; aim bundle 0; click; need loose 0; wait 1.5; aim thing 0; click; wait 1; go -3.80 -.34; wait .3; aim flag 0; click; need owned sack_1; flag owned; need morning; wait 6; eve end" &
play d "cart save; fast 3; after owned; join 127.0.0.1; until 4; need heap; go .85 1.45; wait 2; aim heap; click; need jar 13; need pages 1; need asked; rename Old Boot Soup; go .78 1.5; wait 1; aim lamp 2; down; wait 4; up; need dark; need morning; wait 6; eve end" &
wait
grep -hE "SCRIPT ERROR|NEVER SEEN|rpc|at: .*(evening|travelers)" "$T"/*.log | sort | uniq -c | head -20
python3 - "$T" <<'P'
import json, sys
def lines(n, word): return [l[len(word):].strip() for l in open("%s/%s.log" % (sys.argv[1], n), errors="replace") if l.startswith(word)]
ends = {n: (lines(n, "EVE end") or ["{}"])[-1] for n in "abcd"}
bad = 0
host = json.loads(ends["a"])
print("host:", ends["a"])
for n in "bcd":
    e = json.loads(ends[n])
    for k in host:
        if e.get(k) != host[k]: bad += 1; print(n, "has", k, "=", e.get(k), "not", host[k])
    if lines(n, "HOME")[-1:] != ['["Old Boot Soup [2, 1, 1]"]']: bad += 1; print(n, "took home", lines(n, "HOME"))
want = dict(coins=12 - 5 + 8, heaps=[], owned=["sack_1"], asked=dict(say="Old Boot Soup again, please.", dish=[["carrot", 3], ["onion", 2]]), drew="kid_spoon same", ate=[[2, 1, 1]])
for k in want:
    if host.get(k) != want[k]: bad += 1; print("host has", k, "=", host.get(k), "not", want[k])
print("all four alike" if not bad else "%d differences" % bad)
sys.exit(bad > 0)
P
r=$?; [ -n "$KEEP" ] && mkdir -p "$KEEP" && cp "$T"/*.log "$KEEP"; rm -r "$T"; exit $r
