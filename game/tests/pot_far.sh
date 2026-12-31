#!/bin/bash
# On a journey the host hangs the pot turned by 100 degrees. A friend, over Epic's real service, dips a bucket, pours it back, stirs, leaves the
# ladle in the pot, dips a bowl and pours it back; a third one comes afterwards. After every step all have to see the same. A minute and a half
cd "$(dirname "$0")/.."
[ -f online/keys.cfg ] || { echo "no keys here, see tools/online/README.md"; exit 1; }
T=$(mktemp -d)
play() { H="$T/home_$2"; mkdir -p "$H"; exec timeout 170 env HOME="$H" XDG_DATA_HOME="$H/d" XDG_CONFIG_HOME="$H/c" XDG_CACHE_HOME="$H/k" godot --headless --max-fps 60 res://tests/pot_far.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
same() { echo "meet $1 2; wait 1.5; pot $1; meet ${1}_ 2"; }
ALL="$(same hung)"; for s in dipped poured stirred left bowl bowlback; do ALL="$ALL; $(same $s)"; done
play "newcart journey; untilcode; net code; fire; until 2; wait 2; hang 100; $ALL; until 3; meet late 3; wait 2; pot late; net e; meet end 3; wait .5" a &
for i in $(seq 90); do c=$(grep -oE "code [0-9]{6}" "$T/a" 2>/dev/null | grep -oE "[0-9]{6}" | head -1); [ -n "$c" ] && break; sleep .5; done
[ -n "$c" ] || { echo "no code from Epic"; tail -5 "$T/a"; exit 1; }
play "join $c; until 2; $(same hung); own bucket; side 0; need dip out; hold .05; wait 3.5; $(same dipped); side 0; need pour; hold 7; wait .8; $(same poured);
	own ladle; side 20; need stir; stirs 3; $(same stirred); side 20; hold .05; wait 1.5; $(same left);
	own bowl; side 0; hold .05; wait 3; $(same bowl); side 0; hold 4; wait .6; $(same bowlback); until 3; meet late 3; wait 2; pot late; net e; meet end 3" b &
play "once bowlback_ 2; join $c; until 3; meet late 3; wait 2; pot late; net e; meet end 3" c &
wait
python3 - "$T" <<'P'; r=$?
import json, sys
see = {}
for n in "abc":
    for line in open(f"{sys.argv[1]}/{n}"):
        if line.startswith("POT "):
            _, step, rest = line.split(" ", 2); see[n, step] = json.loads(rest)
        if line.startswith("WRONG") or "SCRIPT ERROR" in line or "LINE CUT" in line: print(n, line.strip()[:200]); see["bad"] = 1
bad = "bad" in see
def turned(a, b): return abs((a - b + 180) % 360 - 180)
for step in "hung dipped poured stirred left bowl bowlback late".split():
    a = see.get(("a", step))
    if not a: print(step, "the host saw nothing"); bad = 1; continue
    print(f"{step:9} pot {a['ml']:.0f} ml, {a['turn']} deg, bucket {a['bucket']['ml']:.0f}, bowl {a['bowl']['ml']:.0f}, ladle {a['ladle']['ml']:.0f} {a['ladle']['inside']} leans {a['ladle']['lean']}")
    for n in "bc":
        b = see.get((n, step))
        if not b:
            if n == "b" or step == "late": print("  ", n, "saw nothing"); bad = 1
            continue
        odd = []
        for t in ("pot", "bucket", "bowl", "ladle"):
            x, y = (a, b) if t == "pot" else (a[t], b[t])
            if abs(max(x["ml"], 0) - max(y["ml"], 0)) > 30: odd.append((t, x["ml"], y["ml"]))
            if t != "pot" and (x["inside"], x["held"]) != (y["inside"], y["held"]): odd.append((t, x, y))
        if a["where"] != b["where"] or turned(a["turn"], b["turn"]) > 3 or abs(a["up"] - b["up"]) > .02: odd.append(("hangs", a["where"], a["turn"], a["up"], b["where"], b["turn"], b["up"]))
        if a["ladle"]["inside"]:
            if turned(a["ladle"]["lean"][0], b["ladle"]["lean"][0]) > 8 or abs(a["ladle"]["lean"][1] - b["ladle"]["lean"][1]) > 8 or max(abs(p - q) for p, q in zip(a["ladle"]["at"], b["ladle"]["at"])) > .04: odd.append(("ladle leans", a["ladle"], b["ladle"]))
        print("  ", n, "the same" if not odd else odd); bad |= bool(odd)
sys.exit(bool(bad))
P
[ $r = 0 ] && echo "pot_far: good" || { echo "pot_far: WRONG"; [ -n "$KEEP" ] && cp "$T"/[abc] "$KEEP"; }
rm -r "$T"; exit $r
