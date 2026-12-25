#!/bin/bash
# Two cooks, no screen, each at their own cart: one is asked over to the other, says yes on the slate and arrives there;
# the cart they left is saved.   tests/called_two.sh
cd "$(dirname "$0")/.."
T=$(mktemp -d)
play() { timeout 90 godot --headless --max-fps 60 res://tests/menu_play.tscn -- "$T" "$1" > "$T/$2" 2>&1; }
play "wait 1; start; until 2; wait 2; net a; wait 3" a &
sleep 1
play "wait 1; start; wait 3; net own; called Ali 127.0.0.1:47800; wait .5; key cancel; wait .6; key up; key accept; until 2; wait 2; net b; cart; wait 1" b &
wait
bad() { echo "$1"; grep -hE "^NET|^CART|SCRIPT ERROR|WRONG" "$T"/?; rm -r "$T"; exit 1; }
grep -q "SCRIPT ERROR" "$T"/? && bad "an error"
grep -q "^NET a hosting true online false .*cooks 2" "$T/a" || bad "nobody came"
grep -q "^NET own hosting true online false .*cooks 1" "$T/b" || bad "no own cart first"
grep -q "^NET b hosting false online true .*cooks 2" "$T/b" || bad "didn't arrive"
grep -q "^CART true" "$T/b" || bad "the own cart isn't saved"
echo "asked over, arrived, and the own cart is saved"
rm -r "$T"
