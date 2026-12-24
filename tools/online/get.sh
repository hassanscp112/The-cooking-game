#!/bin/bash
# Fetches Epic's online add-on into game/addons/ and the keys into game/online/, for builds that friends can join from far away.
#   tools/online/get.sh [KEYS_FILE]
# The keys are taken from KEYS_FILE, or from the project's files (/mnt/project-files/build/epic-keys.cfg).
set -eu
cd "$(dirname "$0")/../../game"
V=3.1.0
OURS=$V+fit.py
FROM="https://github.com/3ddelano/epic-online-services-godot/releases/download/$V/epic-online-services-godot"
COMMIT=705827e9978e97994f90c3cf7cd3923047fa6a50
KEYS=${1:-/mnt/project-files/build/epic-keys.cfg}
HERE=addons/epic-online-services-godot
if [ "$(cat $HERE/VERSION 2>/dev/null)" != "$OURS" ]; then
	T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
	get() {
		curl -sSfL --retry 3 -o "$T/$1.zip" "$FROM-$1-$COMMIT.zip"
		echo "$2  $T/$1.zip" | sha256sum -c --quiet
		unzip -q -o "$T/$1.zip" -d "$T/out"
	}
	get windows 4059b3ae3f79ab3db425205dec127d8f0fbe09b568a6cb9fceb9e10a426db8b6 & A=$!
	get linux 34954f30b6eade4c021f19e702ceb1589a134becdb8f80bba68dd1857c5c526c & B=$!
	get android bf8ecfa2b79b1199a8ff31d60c1c2247df584906e1ebb77ebec29196bbe979a2 & C=$!
	wait $A; wait $B; wait $C
	NEW=$(find "$T/out" -type d -path '*addons/epic-online-services-godot' | head -1)
	[ -d "$NEW/heos" ] || { echo "The download looks different than expected."; exit 1; }
	rm -rf "$NEW/csharp" "$NEW"/bin/*/*.pdb "$NEW"/bin/linux/*[Aa]rm64* "$NEW"/bin/android/*x86_64*
	python3 ../tools/online/fit.py "$NEW/android_export_plugin.gd"
	mkdir -p addons; rm -rf "${HERE:?}"; mv "$NEW" "$HERE"; echo "$OURS" > "$HERE/VERSION"
fi
if [ -f "$KEYS" ]; then mkdir -p online; cp "$KEYS" online/keys.cfg; echo "Online add-on $V and the keys are in place."
else echo "Online add-on $V is in place, but there are no keys ($KEYS). Without them the game plays over Wi-Fi only."; fi
echo "Now let Godot read it in, twice, because the first time may crash after its work is done (a Godot bug):"
echo "  godot --headless --path game --import; godot --headless --path game --import"
