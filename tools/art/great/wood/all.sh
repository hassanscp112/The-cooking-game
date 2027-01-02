#!/bin/sh
# everything of a land's wood, from its ground to the one file the game reads: all.sh GROUND_FOLDER PLACES.json WORK_FOLDER [RIVER_ROAD.json WORLD_FOLDER]       (two minutes and a half)
set -e; here=$(cd "$(dirname "$0")" && pwd); w=$3; mkdir -p "$w"
[ -f "$w/ground.npz" ] || python3 "$here/ground.py" "$1" "$w/ground.npz"
[ -f "$w/shared.pkl" ] || (cd "$here/../floor" && python3 "$here/from_floor.py" "$w")
[ -f "$w/brooks.npz" ] || python3 "$here/brooks.py" "$w/ground.npz" "$w/brooks.npz"
[ -f "$w/road.npz" ] || python3 "$here/road.py" "$w/ground.npz" "$w/brooks.npz" "$2" "$w/road.npz" $4
[ -f "$w/plan.npz" ] || python3 "$here/plant.py" "$w/ground.npz" "$w/brooks.npz" "$w/road.npz" "$2" "$w/shared.pkl" "$w/plan.npz" "$w/map.png"
python3 "$here/land.py" "$w/ground.npz" "$w/brooks.npz" "$w/road.npz" "$w/plan.npz" "$2" "$w/shared.pkl" "$w/first.land" "$1" $5
