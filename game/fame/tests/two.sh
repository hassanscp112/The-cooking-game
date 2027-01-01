#!/bin/bash
# Somebody from far away comes to a cart with two cooks: do both see the gift, the same things on it, the fame? One takes a truffle off the cloth.
# A third cook comes when it lies open already.      fame/tests/two.sh      (about 75 seconds, needs the port for itself. KEEP=DIR keeps the logs)
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { timeout 110 godot --headless --max-fps 60 res://tests/soup_play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; fame 60; until 2; wait 1; far dune rice_truffles; bundle open; wait 2; farsay open; until 3; wait 5; farsay late; wait 7; farsay took; wait 3" a &
play "wait 2; join 127.0.0.1; until 2; bundle open; wait 2; farsay open; until 3; wait 5; farsay late; go .57 -.35; on desert_truffle .3; click; wait 5; farsay took; wait 2" b &
play "wait 46; join 127.0.0.1; until 3; wait 5; farsay late; wait 7; farsay took; wait 1" c &
wait
grep -hE -A1 "SCRIPT ERROR|rpc" "$T"/? | sort | uniq -c | sort -rn | head -12
python3 - "$T" <<'P'
import json, sys
said = {}
for n in "abc":
    said[n] = {l.split(" ")[1]: json.loads(l.split(" ", 2)[2]) for l in open(f"{sys.argv[1]}/{n}", errors="replace") if l.startswith("FAR ")}
bad = []
for when, who in (("open", "ab"), ("late", "abc"), ("took", "abc")):
    a = said["a"].get(when)
    if not a or len(a["gifts"]) != 1 or a["gifts"][0][2:] != [True, True] or len(a["lie"]) != 2 or a["fame"] != 60:
        bad.append((when, "a", a))
        continue
    for n in who[1:]:
        o = said[n].get(when)
        if not o or any(o[k] != a[k] for k in ("fame", "shown", "met", "gifts", "star")) or [x[:2] + x[3:] for x in o["lie"]] != [x[:2] + x[3:] for x in a["lie"]]:
            bad.append((when, n, o, a))
if said["a"].get("open", {}).get("toast") != said["b"].get("open", {}).get("toast"):
    bad.append("the line at the top")
if not any(x[3] for x in said["a"].get("took", {"lie": []})["lie"]):
    bad.append("nobody has a truffle in the hand")
print("all three see the same" if not bad else "DIFFERENT\n" + "\n".join(map(str, bad)))
sys.exit(bool(bad))
P
r=$?; [ -n "$KEEP" ] && mkdir -p "$KEEP" && cp "$T"/? "$KEEP"; rm -r "$T"; exit $r
