#!/bin/bash
# Four cooks and the kitchen cart, no screen: a traveler leads it in, two undo the harness at once, all push and pull, one comes when it is still on the road,
# one when the old cart is half way and they wait for them (LATE=1: when the new one is). Every one of them must see the same.
#   journey/tests/four_kitchen.sh       (alone on the machine; about 70 seconds)
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
N=4; [ -n "$LATE" ] && N=3
play() { timeout 118 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
MOVED="kitchen stage 5; wait 1.5; kitchen moved; meet moved $N; kitchen do grab yes; wait 1; kitchen pulling; kitchen stage 6"
END="wait 1.5; kitchen in; meet in 4; %s; kitchen do heave 0.34; wait .6; kitchen do heave 0.34; wait .6; kitchen do heave 0.34; kitchen stage 7; wait 4; kitchen done; meet done 4"
FREE="kitchen stage 4; wait 2; kitchen free; meet free 3"
WAITS="kitchen stage 2; until 3; wait 2; kitchen waits; meet waits 3; kitchen home"
play "newcart journey; wait .5; kitchen ready; wait .5; meet ready 2; until 2; wait 1; kitchen lead; $WAITS; earn 200; kitchen pay 180; kitchen stage 3; wait 1; meet paid 3; kitchen do hitch no; kitchen stage 4; wait .5; kitchen wedge; $FREE; kitchen do grab yes; kitchen far 0.7; kitchen do grab no; meet rolls 1; until $N; wait .5; kitchen do grab yes; $MOVED; ${END/\%s/kitchen do stow 0 1.0}; wait .5" a &
sleep 0.5
play "meet ready 2; join 127.0.0.1; until 2; $WAITS; kitchen stage 3; wait 1; meet paid 3; kitchen do hitch no; $FREE; until $N; wait .5; kitchen do grab yes; $MOVED; ${END/\%s/kitchen do stow 1 1.0}" b &
sleep 13
play "wait .3; join 127.0.0.1; until 3; kitchen joins; $WAITS; kitchen stage 3; wait 1; meet paid 3; kitchen do hitch no; $FREE; until $N; wait 1; kitchen do grab yes; $MOVED; ${END/\%s/wait .1}" c &
for i in $(seq 160); do [ "$(ls "$T" | grep -c "^meet_waits_")" -ge 2 ] && break; sleep 0.5; done
if [ -n "$LATE" ]; then play "once moved 3; wait 3; join 127.0.0.1; until 4; kitchen joins; kitchen stage 6; ${END/\%s/wait .1}" d &
else play "once rolls 1; join 127.0.0.1; until 4; kitchen joins; $MOVED; ${END/\%s/wait .1}" d & fi
wait
grep -hE -A5 "SCRIPT ERROR|rpc" "$T"/[abcd] | cut -c1-200 | head -30
python3 - "$T" "$LATE" <<'P'
import json, sys
T, bad, late = sys.argv[1], 0, bool(sys.argv[2])
def look(n, when):
    for l in open(T + "/" + n):
        if l.startswith("KITCHEN " + when + " "): return json.loads(l.split(" ", 2)[2])
    print("nothing from", n, when); return None
def want(what, ok, more=""):
    global bad
    print("fine  " if ok else "WRONG ", what, "" if ok else more); bad += not ok
def differs(a, b, rolls):
    out = {}
    for k in a:
        if k == "items":
            odd = {i: (a[k].get(i), b[k].get(i)) for i in set(a[k]) | set(b[k]) if i not in a[k] or i not in b[k] or max(abs(x - y) for x, y in zip(a[k][i][1:], b[k][i][1:])) > 0.06}
            if odd: out[k] = odd
        elif k in ("new", "old", "horse") and not (rolls and k == "horse"):
            if len(a[k]) != len(b[k]) or any(abs(x - y) > (0.35 if k == "horse" else 0.05) for x, y in zip(a[k], b[k])): out[k] = (a[k], b[k])
        elif k in ("pulls", "held") or rolls and k in ("horse", "blocks"): pass      # it walks to its place then, on every device at its own moment
        elif k in ("s", "back"):
            if abs(a[k] - b[k]) > 0.05: out[k] = (a[k], b[k])
        elif k == "tables":
            if sorted(map(str, a[k])) != sorted(map(str, b[k])): out[k] = (a[k], b[k])
        elif a[k] != b[k]: out[k] = (a[k], b[k])
    return out
said = {}
for when, who in (("waits", "abc"), ("free", "abc"), ("moved", "abc" if late else "abcd"), ("in", "abcd"), ("done", "abcd")):
    a = said[when] = look("a", when)
    if a is None: bad += 1; continue
    for n in who[1:]:
        o = look(n, when)
        d = {"all": 0} if o is None else differs(a, o, when in ("free", "moved"))
        want(f"{when}: {n} sees what a sees", not d, json.dumps(d)[:900])
c, d = look("c", "joins"), look("d", "joins")
want("the third comes when it is on the road", c and c["stage"] == 1, c and c["stage"])
want("the fourth when the %s cart is half way" % ("new" if late else "old"), d and (d["stage"] == 5 if late else d["stage"] == 4 and 0.05 < d["back"] < 7.4), d and (d["stage"], d["back"], d["s"]))
p = [look(n, "pulling") for n in ("abc" if late else "abcd")]
want("all pull at once, each at a place of their own", all(q and sorted(q["pulls"].values()) == list(range(len(p))) for q in p), [q and q["pulls"] for q in p])
if all(said.values()):
    want("paid once", said["free"]["coins"] == 20 and said["free"]["owned"].count("kitchen") == 1, said["free"]["coins"])
    want("the stages", [said[w]["stage"] for w in ("waits", "free", "moved", "in", "done")] == [2, 4, 5, 6, 7])
sys.exit(bad)
P
r=$?; [ $r = 0 ] && ! grep -q "SCRIPT ERROR" "$T"/[abcd] && echo "all four see the same kitchen" || { echo "not the same kitchen"; r=1; }
[ -n "$KEEP" ] && cp "$T"/[abcd] "$KEEP"
rm -r "$T"; exit $r
