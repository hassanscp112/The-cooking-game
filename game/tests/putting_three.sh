#!/bin/bash
# Three players on this machine. The friend who joined does all that the host can: puts a bowl on the ground, throws a board, a bowl and an onion,
# and picks up what the host put down. Afterwards everything lies at the same place for all, also for a third one who comes late.
#   tests/putting_three.sh        (about 40 seconds, nothing else running)
cd "$(dirname "$0")/.."
export OLD_CAMP=${OLD_CAMP:-1}      # the places in here are those of the camp until 0.16, see tests/on_table.gd
T=$(mktemp -d)
play() { timeout 75 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; until 2; wait 1; go 1.10 1.15; on bowl#1 .3; click; wait 1; go -0.4 -1.3; yaw 0; pitch -.9; wait .3; click; wait 1.2; how hosts bowl#1; go -1.4 -4.2; friend .3; wait 5.7; friend .3; how taken bowl#1; wait 5; go -1.6 2.2; friend .3; wait 7; how onion onion; wait 5; wait 3; how end bowl#2 bowl#1 board onion; wait 5" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; go 1.15 -1.05; wait 1; on bowl#2 .3; click; wait 1; go 0.9 -1.4; yaw 0; pitch -.9; wait .3; click; wait 1; how mine bowl#2; wait 3.5; how stays bowl#2 bowl#1; go -0.4 -1.3; on bowl#1 .3; click; wait 1; how took bowl#1; friend .4; hurl; wait 1.5; how threw bowl#1; go -.64 1.15; on onion .3; click; wait 1; go 1.6 2.2; wait 1.8; friend .4; hurl; wait 1.5; how onion onion; go .3 -1.05; on board .3 .17 .02 .0; click; wait 1.2; go .3 -1.6; yaw 0; pitch -.55; hurl .3; wait 2.5; how end bowl#2 bowl#1 board onion; wait 5" b &
play "wait 16; join 127.0.0.1; until 3; wait 9; how end bowl#2 bowl#1 board onion" c &
wait
grep -hE "SCRIPT ERROR|rpc" "$T/a" "$T/b" "$T/c"
echo A; grep -h ^HOW "$T/a"; echo B; grep -h ^HOW "$T/b"; echo C; grep -h ^HOW "$T/c"
python3 - "$T/a" "$T/b" "$T/c" <<'P'
import re, sys
def end(f):
    return {m[1]: (tuple(map(float, m[2].split(","))), int(m[3]), int(m[4])) for m in (re.match(r"HOW end \| (\S+) \(([^)]*)\) \| in hands of (\d+) \| inside (\d+)", l) for l in open(f)) if m}
def was(f, word, what):
    for l in open(f):
        m = re.match(r"HOW %s \| %s \(([^)]*)\) \| in hands of (\d+)" % (word, re.escape(what)), l)
        if m: return tuple(map(float, m[1].split(","))), int(m[2])
    return (0, -99, 0), -1
a, b, c = end(sys.argv[1]), end(sys.argv[2]), end(sys.argv[3])
bad = []
def ok(what, yes):
    print("ok   " if yes else "WRONG", what)
    if not yes: bad.append(what)
ok("the friend's bowl stands on the ground and stays there", was(sys.argv[2], "mine", "bowl#2")[0][1] < 0.3 and was(sys.argv[2], "stays", "bowl#2")[0][1] < 0.3)
ok("the host's bowl too, and the friend sees it", was(sys.argv[2], "stays", "bowl#1")[0][1] < 0.3)
ok("the friend picks up what the host put there", was(sys.argv[2], "took", "bowl#1")[1] == 1)
x, y = was(sys.argv[2], "took", "bowl#1"), was(sys.argv[2], "threw", "bowl#1")
ok("and throws it to the host, who catches it", y[1] == 1 and abs(x[0][2] - y[0][2]) > 0.25)
ok("the host catches the onion", was(sys.argv[1], "onion", "onion")[1] == 1)
ok("four things to compare", len(a) == len(b) == len(c) == 4)
for k in a:
    for who, o in (("friend", b), ("late friend", c)):
        if k in o: ok("%s is where the host sees it, for the %s" % (k, who), max(abs(p - q) for p, q in zip(a[k][0], o[k][0])) < (0.4 if a[k][1] else 0.04) and a[k][1:] == o[k][1:])
sys.exit(1 if bad else 0)
P
r=$?; rm -r "$T"; exit $r
