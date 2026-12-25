#!/bin/bash
# Two cooks sit side by side on a log and eat: one bites into bread, they eat from one plate, knock two bowls together, and one feeds the
# other. A third comes late. Everybody has to see the same: who sits where, how much is left of everything, and what was heard.
#   tests/yum_two.sh            (needs `godot` on the path; about 45 seconds)
cd "$(dirname "$0")/.."
T=$(mktemp -d)
play() { timeout 90 godot --headless --max-fps 60 res://tests/yum_play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; lay loaf_1 1; lay bowl 2; lay flat_plate 1; mine flat_plate 0; until 2; wait 1; bench 1 1.2; meet sat 2; wait .5; yum sat; meet shared 2; wait .5; yum shared; drop; wait .5; mine loaf_1 0; see fire; press 1.3; wait .6; meet bit 2; yum bit; see mate; press .5; wait .8; meet fed 2; yum fed; wait .5; drop; wait .5; mine bowl 0; meet cups 2; wait .5; see mate .1; press .06; wait 1.8; meet clinked 2; yum clinked; see fire; press 1.0; wait 1.2; meet sipped 2; yum sipped; mark come; until 3; meet late 3; wait 1; yum late; meet told 3; stand; wait 1.2; meet up 3; yum up; meet end 3" a &
sleep 0.5
play "wait 3; join 127.0.0.1; until 2; wait 1.5; bench 1 1.9; meet sat 2; wait .5; yum sat; see plate; press .9; wait 1; meet shared 2; wait .5; yum shared; meet bit 2; yum bit; meet fed 2; yum fed; mine bowl 1; see fire; meet cups 2; meet clinked 2; yum clinked; meet sipped 2; yum sipped; until 3; meet late 3; wait 1; yum late; meet told 3; meet up 3; yum up; meet end 3" b &
sleep 0.5
play "after come; join 127.0.0.1; until 3; meet late 3; wait 1; yum late; meet told 3; meet up 3; yum up; meet end 3" c &
while [ -n "$(jobs -r)" ]; do sleep 1; grep -q "SCRIPT ERROR" "$T"/? && { sleep 1; pkill -f -- "yum_play.tscn -- $T"; }; done       # one that is stuck lets the others wait for nothing
grep -hE "SCRIPT ERROR|rpc" "$T"/? | sort | uniq -c
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import json, sys
t = [{(d := json.loads(l[4:]))["at"]: d for l in open(f) if l.startswith("YUM ")} for f in sys.argv[1:]]
bad = 0
def wrong(*w):
    global bad
    bad += 1; print("WRONG", *w)
for at in ("sat", "shared", "bit", "fed", "clinked", "sipped", "late", "up"):
    have = [x[at] for x in t if at in x]
    if len(have) < (3 if at in ("late", "up") else 2): wrong("missing", at, len(have)); continue
    p = have[0]
    for n, q in zip("bc", have[1:]):
        if p["falafel"] != q["falafel"]: wrong(at, n, "falafel", p["falafel"], q["falafel"])
        if [x[:2] + x[3:4] for x in p["things"]] != [x[:2] + x[3:4] for x in q["things"]]: wrong(at, n, p["things"], q["things"])
        elif any(abs(x[2] - z[2]) > 0.02 or abs(x[4] - z[4]) > 6 for x, z in zip(p["things"], q["things"])): wrong(at, n, "eaten", p["things"], q["things"])
        if {k: v[0] for k, v in p["cooks"].items()} != {k: v[0] for k, v in q["cooks"].items()}: wrong(at, n, "seats", p["cooks"], q["cooks"])
        far = max(sum((x - z) ** 2 for x, z in zip(v[1:], q["cooks"][k][1:])) ** .5 for k, v in p["cooks"].items() if k in q["cooks"])
        if far > 0.12: wrong(at, n, "heads apart", far, p["cooks"], q["cooks"])
        if n == "b" and p["heard"] != q["heard"]: wrong(at, n, "heard", p["heard"], q["heard"])
a = t[0]
thing = lambda at, kind, i=0: [x for x in a.get(at, {}).get("things", []) if x[0] == kind][i]
if sum(bool(v[0]) for v in a["sat"]["cooks"].values()) != 2: wrong("two should sit", a["sat"]["cooks"])
if not 0.1 < thing("bit", "loaf_1")[2] < thing("fed", "loaf_1")[2]: wrong("bread", thing("bit", "loaf_1"), thing("fed", "loaf_1"))
if a["shared"]["falafel"] != 5: wrong("one falafel should be gone", a["shared"]["falafel"])
if a["clinked"]["heard"].get("clink") != 1: wrong("no clink", a["clinked"]["heard"])
if thing("sipped", "bowl")[4] > thing("clinked", "bowl")[4] - 20: wrong("no sip", thing("sipped", "bowl"))
if sum(bool(v[0]) for v in a["up"]["cooks"].values()) != 1: wrong("one should stand", a["up"]["cooks"])
print("%d wrong. Bread %.2f then %.2f eaten, %d falafel left, bowl %d then %d ml, heard %s" % (bad, thing("bit", "loaf_1")[2], thing("fed", "loaf_1")[2], a["shared"]["falafel"], thing("clinked", "bowl")[4], thing("sipped", "bowl")[4], a["up"]["heard"]))
sys.exit(bad > 0)
P
r=$?; [ $r -ne 0 ] && grep -hE "JOB|gd:[0-9]" "$T"/? | tail -n 30; [ -n "$KEEP" ] && cp -r "$T" "$KEEP"; rm -r "$T"; exit $r
