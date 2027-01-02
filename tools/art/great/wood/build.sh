#!/bin/sh
# Builds the maker. ./build.sh check : only the plain library for python, quick. ./build.sh : the game's two libraries, Linux and Windows.
set -e; cd "$(dirname "$0")/maker"; O=../build; mkdir -p $O
F="-std=c++17 -ffp-contract=off -fno-math-errno -mcpu=x86_64_v2 -shared -Wall"     # no fast sums: every machine must come to the same number
Z="python3 -m ziglang c++"
case "$1" in
check) $Z -target x86_64-linux-gnu.2.28 $F -O2 -fPIC -fvisibility=hidden maker.cpp distance.cpp plain.cpp -o $O/plain.so ;;
*) [ -f $O/gdextension_interface.h ] || (cd $O && godot --headless --dump-gdextension-interface >/dev/null)
   $Z -target x86_64-linux-gnu.2.28 $F -O3 -s -fPIC -fvisibility=hidden -I$O maker.cpp distance.cpp plain.cpp gd.cpp -o $O/wood_maker.so &
   $Z -target x86_64-windows-gnu $F -O3 -s -I$O maker.cpp distance.cpp plain.cpp gd.cpp -o $O/wood_maker.dll & wait ;;
esac
