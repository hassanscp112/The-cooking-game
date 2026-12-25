cd "$(dirname "$0")/.."
T=$(mktemp -d); timeout 60 ${GODOT:-godot} --headless --max-fps 60 res://tests/pond.tscn -- $T "start; bait cooked; rod 0; jetty 0.5; wait .3; cast; near 3; fish 25; lift 3; wait 0.6; pond; wait 1; pond" | grep -E "DBG|POND|STEP|SCRIPT" | sed 's/ f[0-9]:.*//'
