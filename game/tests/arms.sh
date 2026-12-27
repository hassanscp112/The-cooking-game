#!/bin/bash
# How much of the picture do your own arms cover while you work? Plays a piece of many kinds of work without a screen and says so for each.
#   tests/arms.sh            (needs `godot` on the path; about a minute)       tests/arms.sh knife pot       only these
# 0.13 had 8.3 % of the picture in the middle of all of them, 6.3 % with the slimmer sleeves of your own arms (Hand._slim). Sheets of pictures of the same: put `strip NAME .3` where `sleeves NAME` is, and play it with a screen.
cd "$(dirname "$0")/.."
T=$(mktemp -d)
play() {
	local name=$1 scene=$2; shift 2
	[ -n "$ONLY" ] && [[ " $ONLY " != *" $name "* ]] && return
	echo "$name|$scene|start; wait .6; $*" >> "$T/all"
}
ONLY="$*"
PULLS="drag .10 .04 .3; drag -.12 -.05 .3; drag .14 .05 .35; drag -.15 -.05 .35; drag .15 .02 .35; wait .35; drag .42 0 .5; wait .12; drag -.30 0 .4; wait .22; pulls 5 1.25"
play knife tests/play "go -.45 -1.05; sleeves knife; on knife .3; click; wait .8; on carrot .3; down; wait .4; drag .1 0 .4; wait .3; drag .1 0 .4; wait .3; up; wait .3; click; wait 1; on pot .3; click; wait 1"
play pot tests/play "go .1 -1.05; sleeves pot; on pot .3 0 .1 .1; click; wait 1; to -.05 1.0 -.2 .4; wait .5; to .3 1.0 -.3 .4; wait .5; click; wait 1"
play smash tests/burger_play "fire; ball -.03 -.02 120; go .80 -1.15; sleeves smash; on smasher .3; click; wait .5; on patty#0 .3; wait .4; down; wait .12; drag 0 .34 .09; drag 0 .12 .35; wait .45; up; wait 1.6"
play mortar tests/mortar_play "stand 0.25; sleeves mortar; on deep_bowl#1 .3; click; wait .7; on stone_mortar .3 0 .06 0; down; wait 2.4; up; wait .3; at .02 .3; click; wait 1; on stone_pestle#0 .3; click; wait .7; on stone_mortar .3 .02 .06 0; down; wait 4; circle 6 4; up; wait 1"
play mince tests/play "coals settled; basin 900 .4 .5; pgo block; sleeves mince; on basin; wait .3; down; wait .35; drag 0 -.11 .5; drag 0 .12 .45; wait .3; drag 0 -.11 .5; drag 0 .12 .45; wait .3; up; wait .5"
play knead tests/play "go 4.14 .15; sleeves knead; on dough .3; down; wait .4; drag 0 -.2 .4; drag 0 .2 .4; drag 0 -.2 .4; drag 0 .2 .4; up; wait .5; on pin .4; click; wait .9; on dough .4; down; wait .3; drag 0 -.2 .2; drag 0 .44 .4; drag 0 -.44 .4; up; wait .5"
play noodles noodles/tests/play "go 4.14 .48; sleeves noodles; on dough .3; click; wait .5; to 4.72 1.0 .48 .3; wait .15; down; wait .15; $PULLS; up; wait .5"
play tea tests/play "brew quri 93 water 360; go -2.05 -.25; sleeves tea; on tea_tin .4 0 .03 0; click; wait .6; on quri .4 0 .08 0; down; wait 2.6; up; wait .6; to -1.62 1.0 -.475 .4; click; wait 1; on quri .4 0 .05 0; click; wait .6; on glass#1 .4 0 .05 0; down; wait .8; drag 0 -.3 .4; wait 1; up; wait .5"
play stir tests/play "ladle; go .1 -1.05; sleeves stir; on ladle .3 0 .2 .2; click; wait .7; on pot .3 0 .14 0; down; wait .4; circle .06 1.5 1.5; up; wait .4"
play fish tests/seafood_play "both 7002 carp_open 2.058 .68 3.926; go 1.56 3.52; sleeves fish; on herb_brush#1 .3 0 0 .06; click; wait 1; on tamarind_bowl .3 0 .03 0; click; wait 1; to 2.02 .66 3.86 .3; down; wait .3; drag .3 .1 .8; drag -.3 .1 .8; up; wait .5"
play shave tests/play "spit .5; go -5.13 5.16; sleeves shave; on 35500 .4 0 0 .05; click; wait .8; to -4.45 .75 4.65 .4; down; wait .2; drag .5 0 .8; drag -.5 0 .3; drag .5 .04 .8; up; wait .6"
play oven tests/oven_try "fire .8 .8 .9; raw 4.74 .60 420 .20 90 1 1; gets peel; go 4.14 .48; sleeves oven; to 4.74 .9 .6 .3; click; wait 1.4; go 3.8 4.01; ospot .16 .02 0 .3; wait .5; click; wait 2"
play mint tests/play "beside 39510 .7 .5 .5; click; wait .8; find mint 0; sleeves mint; wait .3; down; wait 1.6; up; wait .8"
play big tests/bigpot_play "go -4.27 2.04; sleeves big; to -3.42 .9 2.52 .3; down; wait .5; circle .1 3 5; up; wait .6"
while IFS='|' read -r name scene script; do
	echo "timeout 100 godot --headless --fixed-fps 60 res://$scene.tscn -- '$T' '$script; sleeves' 2>&1 | grep -E '^ARMS|SCRIPT ERROR' || echo 'ARMS $name: nothing'"
done < "$T/all" | xargs -P 3 -d '\n' -I{} bash -c "{}" | sort | tee "$T/out"
awk '/%/ {n++; s += $3; w += $8} END {printf "ALL %d: %.1f %% of the picture, %.1f %% in the worst tenth\n", n, s / n, w / n}' "$T/out"
rm -r "$T"
