#!/bin/bash
# One cooks while another one turns the sign on the cart and packs. Before that nobody sees anything of the packing; while one packs, the other one's cutting
# board is still a cutting board. Then the cook turns the sign back while the other one is at it, a third joins, and they set it up again.
# Everybody has to see the same sign and the same tripod.
#   tests/sign_two.sh            (needs `godot` on the path; about 50 seconds; nothing else may run)
cd "$(dirname "$0")/.."
T=$(mktemp -d)
play() { timeout 130 godot --headless --max-fps 60 res://tests/travel_play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "newcart journey; burning; until 2; wait 1; meet start 2; wait .5; travel camp; sees camp; meet seen 2; meet turned 2; wait 1.2; travel road; sees road; meet looked 2; wait 1.6; deed sign false; meet stopped 2; wait 1.5; travel stopped; sees stopped; mark come; until 3; wait 1; meet late 3; wait .5; travel late; meet again 3; wait 1.5; travel again; meet up 3; wait 1; travel up; sees up; meet end 3" a &
sleep 0.5
play "wait 3; join 127.0.0.1; until 2; wait 1; meet start 2; wait .5; travel camp; sees camp; meet seen 2; hold sign; meet turned 2; wait 1.2; travel road; meet looked 2; tries pack 4; meet stopped 2; wait 1.5; travel stopped; sees stopped; until 3; wait 1; meet late 3; wait .5; travel late; hold sign; hold pack; meet again 3; wait 1.5; travel again; hold sign; hold set_up; meet up 3; wait 1; travel up; sees up; meet end 3" b &
sleep 0.5
play "after come; join 127.0.0.1; until 3; wait 1; meet late 3; wait .5; travel late; sees late; wait 1; sees later; meet again 3; wait 1.5; travel again; meet up 3; wait 1; travel up; sees up; meet end 3" c &
while [ -n "$(jobs -r)" ]; do sleep 1; grep -q "SCRIPT ERROR" "$T"/? && { sleep 1; pkill -f -- "travel_play.tscn -- $T"; }; done
grep -hE -A3 "SCRIPT ERROR|rpc|STUCK" "$T"/? | sort | uniq -c | head
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import json, sys
read = lambda f, word: {(d := json.loads(l[len(word):]))["at"]: d for l in open(f) if l.startswith(word + "{")}
t = [read(f, "TRAVEL ") for f in sys.argv[1:]]
sees = [read(f, "SEES ") for f in sys.argv[1:]]
bad = 0
def want(what, ok, more=""):
    global bad
    bad += not ok; print("fine  " if ok else "WRONG ", what, "" if ok else more)
for at, many, road, poles, pot in (("camp", 2, 0, "stand", "chain"), ("road", 2, 1, "stand", "chain"), ("stopped", 2, 0, "stand", None), ("late", 3, 0, "stand", None), ("again", 3, 1, "cart", "cart"), ("up", 3, 0, "stand", "chain")):
    have = [x[at] for x in t if at in x]
    want("%s: everybody is there" % at, len(have) == many, len(have))
    if not have: continue
    want("  the sign says the same to all: %s" % ("ROAD" if road else "CAMP"), all(x["packing"] == bool(road) and abs(x["sign"] - road) < 0.02 for x in have), [(x["packing"], x["sign"]) for x in have])
    want("  the same tripod and pot", all(x["poles"] == poles and x["pot"] == (pot or have[0]["pot"]) and sum(x["held"]) == 0 for x in have), [(x["poles"], x["pot"], x["held"]) for x in have])
for n, who in enumerate(sees):
    for at, x in who.items():
        want("%s at %s: the cutting board is a cutting board" % ("abc"[n], at), x["board"] == "take", x)
        if at == "camp" or at == "up": want("  and a leg is only a leg, nothing is outlined", not x["leg"].startswith("a_") and x["lines"] == 0, x)
        if at == "road": want("  and a leg can be packed", x["leg"] == "a_travel_pack.gd", x)
print("%d wrong" % bad); sys.exit(bad > 0)
P
r=$?; [ $r -ne 0 ] && grep -hE "ERROR|gd:[0-9]" "$T"/? | sort | uniq -c | tail -n 12; [ -n "$KEEP" ] && cp -r "$T" "$KEEP"; rm -r "$T"
exit $r
