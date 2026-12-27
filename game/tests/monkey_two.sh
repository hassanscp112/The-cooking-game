#!/bin/bash
# Three senseless players in one game:   tests/monkey_two.sh [SECS] [SEED]
cd "$(dirname "$0")/.."
SECS=${1:-300}; SEED=${2:-1}
T=$(mktemp -d)
go() { timeout $((SECS + 200)) godot --headless --max-fps 60 res://tests/monkey.tscn -- seed=$1 secs=$SECS $2 > "$T/$1" 2>&1; echo "seed $1: exit $?, $(grep '^monkey' "$T/$1")"; }
go $SEED host=3 & sleep 3; go $((SEED + 100)) join=127.0.0.1 & sleep 3; go $((SEED + 200)) join=127.0.0.1 & wait
grep -hE -A3 'SCRIPT ERROR|^ERROR' "$T"/* | grep -vE 'GDScript backtrace|^--' | paste - - - | sort | uniq -c | sort -rn | cut -c1-400
echo "logs in $T"
