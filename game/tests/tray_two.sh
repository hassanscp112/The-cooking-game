#!/bin/bash
# One cook chops a carrot, puts all of it on the tray and carries that to the big pot. A friend watches, another one comes while it is being carried.
# Then two slices go into the pot one by one, a third one is taken off the tray and laid back onto it, the tray is set down and the friend takes it.
# All three have to see the same each time:
#   tests/tray_two.sh   (alone on the machine, about 40 seconds)
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=$(mktemp -d)
play() { timeout 130 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
look() { echo "meet $1 $2; wait 1.2; print $1; foods; say; print end; meet saw_$1 $2"; }
play "start; until 2; wait 1.5; on knife#0 .3; click; wait .8; on carrot#0 .3 0 .02 -.09; wait .4; down; wait .3; drag -.62 0 2.4; up; wait .8; to -.30 1.034 -.46 .3; wait .5; click; wait 1.6; see; pgo tray_stand; on 39860 .4; wait .3; see; click; wait 2.4; see; to .45 0 -4.0 .4; see; click; wait 1.2; see; $(look laid 2); on 39860 .3 .236 .05 0; wait .2; see; click; wait 1; see; go -.15 3.36; until 3; wait 2; $(look carried 3); on cauldron .4 0 .30 0; wait .3; see; click; wait 1.3; click; wait 1.3; see; $(look added 3); on 39860 .5 0 .03 0; wait .2; see; click; wait 1; see; $(look fetched 3); on 39860 .5 .1 .02 .1; wait .2; click; wait 1; see; $(look back 3); go -.15 2.2; wait .5; to .1 0 1.4 .4; wait .2; click; wait 1.2; see; $(look down 3); meet taken 3; wait 1.5; $(look friend 3)" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; go -.8 1.2; $(look laid 2); until 3; $(look carried 3); $(look added 3); $(look fetched 3); $(look back 3); $(look down 3); go .1 2.2; wait .3; on 39860 .4 .236 .05 0; wait .3; see; click; wait 1; see; meet taken 3; wait 1.5; $(look friend 3)" b &
sleep 21
play "wait .5; join 127.0.0.1; until 3; go .9 1.2; $(look carried 3); $(look added 3); $(look fetched 3); $(look back 3); $(look down 3); meet taken 3; wait 1.5; $(look friend 3)" c &
wait
grep -H SEE "$T"/? | sed "s|$T/||"
python3 - "$T" <<'P'
import sys
def table(n, when):
    out, tray, on = {}, None, False
    for l in open(f"{sys.argv[1]}/{n}"):
        w = l.split()
        if len(w) > 1 and w[0][0] == "T" and w[1] == when: on = True
        elif len(w) > 1 and w[0][0] == "T" and w[1] == "end": on = False
        elif on and l.startswith("FOOD"): out[int(w[1])] = (w[2], int(w[14]), int(w[16]), [float(x) for x in w[10:13]])
        elif on and l.startswith("39860 "): tray = l.strip()
    return out, tray
bad = 0
for when in ("laid", "carried", "added", "fetched", "back", "down", "friend"):
    a, tray = table("a", when)
    on = [i for i, v in a.items() if v[1] == 39860]
    print(when, len(a), "foods, on the tray", len(on), "|", tray)
    if not a: bad += 1; print("nothing from a"); continue
    if when == "carried" and len(on) < 7: bad += 1; print("too few ride on it")
    want = {"added": 2, "fetched": 3, "back": 2, "friend": 2}.get(when)
    if when == "carried": n0 = len(on)
    if want and len(on) != n0 - want: bad += 1; print("not one by one: there were", n0)
    for n in "bc" if when != "laid" else "b":
        o, their = table(n, when)
        far = max([max(abs(p - q) for p, q in zip(o[i][3], a[i][3])) for i in set(o) & set(a) if a[i][2] < 0] or [0])
        print("   ", n, "at most %.3f m apart |" % far, their)
        if set(o) != set(a): bad += 1; print("    other pieces", sorted(set(o) ^ set(a)))
        if when != "laid" and any(o[i][1] != a[i][1] for i in set(o) & set(a)): bad += 1; print("    lies in something else", [(i, a[i], o[i]) for i in set(o) & set(a) if o[i][1] != a[i][1]][:4])
        if far > 0.04: bad += 1; print("    too far apart", [(i, a[i], o[i]) for i in set(o) & set(a) if max(abs(p - q) for p, q in zip(o[i][3], a[i][3])) > 0.04][:3])
print(bad, "wrong"); sys.exit(bad > 0)
P
r=$?; e=$(cat "$T"/? | grep -c "SCRIPT ERROR"); [ "$e" -ne 0 ] && grep -h -A5 "SCRIPT ERROR" "$T"/? | head -30 && r=1
[ $r -ne 0 ] && tail -n 4 "$T"/?; rm -r "$T"; exit $r
