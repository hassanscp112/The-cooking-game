#!/bin/bash
# Somebody orders one meal and no other: does a friend at the same cart see it on the slip, and one who comes later, with what was right?
#   evening/tests/orders_two.sh        (needs `godot` on the path; half a minute. KEEP=DIR keeps the logs)
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { mkdir -p "$T/$1"; timeout 90 godot --headless --max-fps 60 res://evening/tests/friends_play.tscn -- "$T/$1" "$2" > "$T/$1.log" 2>&1; }
play a "cart save; fast 3; start; calm; until 2; order wanderer double; order lantern margherita; need sits 2; flag laid; wait 1; orders; wait 3; answer 2; flag said; need cooks 3; wait 4; orders; wait 8" &
play b "cart save; fast 3; wait 2; join 127.0.0.1; until 2; after laid; wait 1; orders; after said; need cooks 3; wait 4; orders; wait 2" &
play c "cart save; fast 3; after said; wait 1; join 127.0.0.1; until 3; wait 4; orders; wait 2" &
wait
grep -hE "SCRIPT ERROR|NEVER SEEN|rpc" "$T"/*.log | sort | uniq -c | head
python3 - "$T" <<'P'
import json, sys
said = {n: [json.loads(l[7:]) for l in open("%s/%s.log" % (sys.argv[1], n), errors="replace") if l.startswith("ORDERS ")] for n in "abc"}
host = said["a"]
bad = len(host) != 2 or len(host[-1]) != 2 or not any(False in o[3] for o in host[-1]) or any(o[3] for o in host[0])
bad = bad or said["b"] != host or said["c"] != host[-1:]
print("all three read the same" if not bad else "DIFFERENT %s" % json.dumps(said, indent=1))
sys.exit(bad)
P
r=$?; [ -n "$KEEP" ] && mkdir -p "$KEEP" && cp "$T"/*.log "$KEEP"; rm -r "$T"; exit $r
