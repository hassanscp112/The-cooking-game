#!/bin/bash
# For builds that friends can join from far away: Epic's online add-on goes into game/addons/, the keys and the
# Windows engine with Steam in it into game/online/. None of it belongs into the repository.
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
if [ ! -f "$KEYS" ]; then                                # of no use without keys, and it makes the Android build a long one
	echo "No keys ($KEYS), so Epic's add-on stays out: no joining by code from far away. Steam and Wi-Fi work."
	[ ! -d $HERE ] || echo "There is an old copy in game/$HERE. Take it away before a build."
elif [ "$(cat $HERE/VERSION 2>/dev/null)" != "$OURS" ]; then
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

# Godot 4.8 for Windows with GodotSteam 4.24 inside, from its makers. Only Windows gets it: a phone has no Steam
# (both kinds: the one with a safety net, see README.md, and the bare one)
S=v4.24
if [ "$(cat online/steam/VERSION 2>/dev/null)" != "$S both" ]; then
	T2=$(mktemp -d); trap 'rm -rf "$T2" "${T:-$T2}"' EXIT
	curl -sSfL --retry 3 -o "$T2/s.tar.xz" "https://github.com/GodotSteam/GodotSteam/releases/download/$S/godotsteam-g48-s165-gs424-templates.tar.xz"
	echo "0d656027549b32d66701813fcd017a2cb60efd4d99f3c46865c2b8afcdc18dd5  $T2/s.tar.xz" | sha256sum -c --quiet
	mkdir -p online/steam
	tar -xJf "$T2/s.tar.xz" -C "$T2" win64/godotsteam.48.template.win64.exe win64/godotsteam.48.debug.template.win64.exe win64/steam_api64.dll
	mv "$T2"/win64/godotsteam.48.template.win64.exe online/steam/godot.exe; mv "$T2"/win64/godotsteam.48.debug.template.win64.exe online/steam/godot_debug.exe
	mv "$T2"/win64/*.dll online/steam/
	printf 480 > online/steam/steam_appid.txt               # Valve's test game, as APP in core/pals.gd
	touch online/steam/.gdignore; echo "$S both" > online/steam/VERSION
fi
echo "Steam $S for Windows is in place."
if [ -f "$KEYS" ]; then mkdir -p online; cp "$KEYS" online/keys.cfg; echo "Online add-on $V and the keys are in place."; fi
echo "Now let Godot read it in, twice, because the first time may crash after its work is done (a Godot bug):"
echo "  godot --headless --path game --import; godot --headless --path game --import"
