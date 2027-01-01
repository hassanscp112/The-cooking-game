#!/bin/bash
# Senseless players, one per seed, side by side. Every error they provoke is listed once:   tests/monkey.sh [SECS] [SEEDS..]
cd "$(dirname "$0")/.."
SECS=${1:-300}; shift; SEEDS=${*:-1 2 3}
T=$(mktemp -d)
for s in $SEEDS; do timeout $((SECS * 3 + 200)) godot --headless --fixed-fps 60 res://tests/monkey.tscn -- seed=$s secs=$SECS > "$T/$s" 2>&1; echo "seed $s: exit $?, $(grep '^monkey' "$T/$s")" & done; wait
grep -hE -A3 'SCRIPT ERROR|^ERROR' "$T"/* | grep -vE 'GDScript backtrace|^--' | paste - - - 2>/dev/null | sort | uniq -c | sort -rn | cut -c1-400
echo "logs in $T"
