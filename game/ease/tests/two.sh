#!/bin/bash
# A friend watches: one puts the knife and an onion away from beside the fire, the other sees them arrive, reads every order from anywhere
# and smells what burns.      ease/tests/two.sh      (about 30 seconds, nothing else may run)
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
play() { timeout 60 godot --headless --max-fps 60 res://tests/play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "start; until 2; wait 3.5; slips 3; go 1.2 3.6; to 0 1.1 0; own knife; wait .5; home; wait 2.5; own salt_cellar; wait .5; home; wait 2; go 0 -1.1; to 3 1.5 -6; wait 3; scorch meat 0.98; wait .4; ease; wait 4" a &
sleep 0.5
play "wait 1; join 127.0.0.1; until 2; wait 1; go 0 -1.1; to 3 1.5 -6; seen knife 7; wait 5.6; ease; wait 1" b &
wait
grep -hE "SCRIPT ERROR|rpc" "$T/a" "$T/b"
grep -h "EASE\|SEEN" "$T/a" | sed 's/^/a /'
grep -h "EASE\|SEEN" "$T/b" | sed 's/^/b /'
python3 - "$T/a" "$T/b" <<'P'
import re, sys
a, b = open(sys.argv[1]).read(), open(sys.argv[2]).read()
A, B = [re.search(r"EASE knife ([\d.]+) salt ([\d.]+) smells (\d)", x) for x in (a, b)]
S = re.search(r"SEEN ([\d.]+)", b)
ok = A and B and S and all(float(m[i]) < 0.05 for m in (A, B) for i in (1, 2)) and A[3] == B[3] == "1" and float(S[1]) > 1.5
print("fine" if ok else "WRONG: they don't see the same")
sys.exit(0 if ok else 1)
P
r=$?; rm -r "$T"; exit $r
