#!/bin/bash
# Four cooks on a cart that begins with very little, no screen: one comes at once, one after the first kits, one when everything is there. Every one
# of them has a knife, and sees the same things lie in the same places each time.
#   evening/tests/small_four.sh [journey|elsewhere]      (needs `godot` on the path; alone on the machine, about a minute)
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { mkdir -p "$T/$1"; timeout 110 godot --headless --max-fps 60 res://evening/tests/friends_play.tscn -- "$T/$1" "$2" > "$T/$1.log" 2>&1; }
if [ "$1" = journey ]; then
	A="beef blades jug"; B="tray baskets rods saws barrow"; NEW=road
else
	A="beef bread tray blades coals"; B="baskets cream rods second_board second_pot saws barrow"; NEW=cart
fi
[ "$1" = elsewhere ] && ELSE="elsewhere; wait 1;"           # players have put other things where the later ones belong
kits() { for i in $1; do echo -n "kit $i; wait .3; "; done; }
LAST_A=${A##* }; LAST_B=${B##* }
say() { echo -n "lying $1; flag $2_$1; "; }                 # and nobody goes on before all have said it
all() { for w in $2; do echo -n "after ${w}_$1; "; done; }
play a "$NEW save; start; calm; lying alone; until 2; wait 1.5; $(say two a) $(all two b) $ELSE $(kits "$A") wait 1; $(say some a) $(all some b) until 3; wait 1.5; $(say three a) $(all three "b c") $(kits "$B") wait 1; $(say all a) $(all all "b c") until 4; wait 1.5; $(say four a) wait 3" &
play b "wait 4; join 127.0.0.1; until 2; wait 1.5; $(say two b) need owned $LAST_A; wait 1; $(say some b) until 3; wait 1.5; $(say three b) need owned $LAST_B; wait 1; $(say all b) until 4; wait 1.5; $(say four b) wait 1" &
play c "$(all some "a b") join 127.0.0.1; until 3; wait 1.5; $(say three c) need owned $LAST_B; wait 1; $(say all c) until 4; wait 1.5; $(say four c) wait 1" &
play d "$(all all "a b c") join 127.0.0.1; until 4; wait 1.5; $(say four d) wait 1" &
wait
grep -hE "SCRIPT ERROR|NEVER SEEN|rpc" -A2 "$T"/*.log | sort | uniq -c | head -20
python3 -I - "$T" "$1" <<'P'
import json, sys
def said(n):
    out = {}
    for l in open("%s/%s.log" % (sys.argv[1], n), errors="replace"):
        if l.startswith("LYING "):
            _, word, rest = l.split(" ", 2); out[word] = json.loads(rest)
    return out
all_ = {n: said(n) for n in "abcd"}
bad = 0
host = all_["a"]
for word, who in dict(two="b", some="b", three="bc", all="bc", four="bcd").items():
    for n in who:
        e = all_[n].get(word)
        if e is None or word not in host: bad += 1; print(n, "said nothing at", word); continue
        for k in host[word]:
            a, b = host[word][k], e[k]
            if k in ("laid", "tables"): a, b = sorted(set(a)) if k == "laid" else sorted(a), sorted(set(b)) if k == "laid" else sorted(b)
            if k == "full": a, b = sorted(a), sorted(b)
            if k == "where":                                 # where it really is
                a = {x: v for x, v in a.items() if x not in b or max(abs(p - q) for p, q in zip(v, b[x])) > 0.05}
                b = {x: b.get(x) for x in a}
            if a != b:
                bad += 1
                print(n, word, k, {x: (a.get(x), b.get(x)) for x in set(a) | set(b) if a.get(x) != b.get(x)} if isinstance(a, dict) else (a, b))
for word, many in dict(alone=1, two=2, three=3, four=4).items():
    knives = [i for i, t in host.get(word, {}).get("things", {}).items() if t[0] == "knife"]
    print("%s: %d things, %d knives" % (word, len(host.get(word, {}).get("things", {})), len(knives)))
    if len(knives) < many: bad += 1; print("too few knives for", many)
if host.get("all") and sys.argv[2] == "elsewhere":
    w = host["all"]["where"]
    print("the pot at", w["1"], "on its coals at", w["pot"], "the salt at", w["tray"], "the second pot at", w["6012"], "the second board at", w["6011"])
    if max(abs(w["1"][i] - w["pot"][i]) for i in (0, 2)) > 0.05 or max(abs(w["pot"][i] - w["tray"][i]) for i in (0, 2)) < 0.15 or w["6012"][2] > -11 or w["6011"][2] > -11: bad += 1
print("all alike" if not bad else "%d differences" % bad)
sys.exit(bad > 0)
P
r=$?; [ -n "$KEEP" ] && mkdir -p "$KEEP" && cp "$T"/*.log "$KEEP"; rm -r "$T"; exit $r
