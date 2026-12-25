#!/bin/bash
# Two cooks, no screen: somebody asks for a dish out of the notebook before the friend comes, and for another one afterwards.
# The book must hang open at the same dish for both, and shut when nobody asks any more.   tests/book_two.sh
cd "$(dirname "$0")/.."
T=$(mktemp -d)
play() { mkdir -p "$T/$1"; timeout 90 godot --headless --max-fps 60 res://tests/book_two.tscn -- "$T/$1" "$2" > "$T/$1.log" 2>&1; }
play a "fast 3; start; pages 5; comes lantern; comes wanderer; asks 0 1; shows 1; flag open; until 2; wait 12; asks 1 3; got 0; shows 3; wait 6; got 1; shows -1; wait 9" &
play b "fast 3; after open; join 127.0.0.1; until 2; shows 1; shows 3; shows -1" &
wait
grep -hE "SCRIPT ERROR|WRONG" "$T"/*.log | sort | uniq -c
diff <(grep "^BOOK" "$T/a.log") <(grep "^BOOK" "$T/b.log") && [ "$(grep -c "^BOOK" "$T/b.log")" = 3 ] && ! grep -qE "WRONG|SCRIPT ERROR" "$T"/*.log
r=$?; grep "^BOOK" "$T/b.log"; [ $r = 0 ] && echo "both see the same book" || echo "not the same book"
rm -r "$T"; exit $r
