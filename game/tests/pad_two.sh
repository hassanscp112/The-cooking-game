#!/bin/bash
# A friend with a controller at somebody else's cart: walks, takes with both triggers, puts down, throws. The host must see the same.
#   tests/pad_two.sh      (about 40 seconds, nothing else may run)
cd "$(dirname "$0")/.."
T=$(mktemp -d)
timeout 80 godot --headless --max-fps 60 res://tests/pad_two.tscn -- host > "$T/a" 2>&1 &
timeout 80 godot --headless --max-fps 60 res://tests/pad_two.tscn -- friend > "$T/b" 2>&1 &
wait
grep -hE "SCRIPT ERROR|rpc" "$T/a" "$T/b"
grep -E "COOKS|SEES" "$T/a" | sed 's/^/host   /'
grep -E "COOKS|WALKED|TOOK|HOLDS|FREE|AT |WRONG|can.t aim" "$T/b" | sed 's/^/friend /'
python3 - "$T/a" "$T/b" <<'P'
import re, sys
a, b = open(sys.argv[1]).read(), open(sys.argv[2]).read()
h = re.search(r"HOLDS (\d+) (\d+)", b)
last = dict(re.findall(r"\|(\d+) (\([^)]*\))", (re.findall(r"LAST .*", a) or [""])[-1]))
num = lambda s: [float(x) for x in re.findall(r"-?[\d.]+", s)]
ends = re.findall(r"AT (\d+) \S+ (\([^)]*\))", b)
same = len(ends) == 2 and all(i in last and max(abs(p - q) for p, q in zip(num(w), num(last[i]))) < 0.05 for i, w in ends)
ok = h and "SEES %s %s" % h.groups() in a and "FREE true" in b and same and float(re.search(r"WALKED ([\d.]+)", b)[1]) > 0.5
for i, w in ends:
    print("host sees", i, "at", last.get(i))
print("fine" if ok else "WRONG: they don't see the same")
sys.exit(0 if ok else 1)
P
r=$?; rm -r "$T"; exit $r
