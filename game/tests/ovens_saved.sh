#!/bin/sh
# Stops in the middle of baking and roasting, and goes on in a new run of the game:   sh tests/ovens_saved.sh
cd "$(dirname "$0")/.."
for part in _leave _come_back; do
	timeout 200 godot --headless --fixed-fps 60 res://tests/ovens_saved.tscn -- $part 2>&1 | grep "fine\|WRONG\|SCRIPT ERROR\|^    \["
done
