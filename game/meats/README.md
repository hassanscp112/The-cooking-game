# The popular meats

Hassan, 2027-01-01: "Add almost all type of meats, the popular eating ones." The kitchen had beef, lamb, minced meat, sujuk, whole animals. Here are fifteen more, each as it comes from the butcher, and a turkey for the spit (`animals/`).

| Step of the stall | From the cook's left to the right |
|---|---|
| low, what everybody eats | `chicken_fillet` `liver` `beef_shank` `lamb_shank` `sausage` |
| middle, birds and what keeps | `hen_wing` `quail` `turkey_drum` `lamb_rack` `pastirma` |
| high, large ones and from far away | `tomahawk` `short_ribs` `brisket` `venison` `camel` |

Never here: pork, nor anything cut or called like it. The sausage is beef and lamb, pastirma is beef.

## How one is made
`tools/art/meats.py`, one class for each. It is a solid described by formulas in centimetres: where the meat is, where the bones, where the fat. From that come four things, so they always fit together:
- `art/meats.glb` the shape, closed, for the knife
- `art/NAME.png` its skin
- `art/NAME_deep.png` its inside, as layers: how far each place is from a bone, how far from fat, light or dark meat, how deep under the skin
- `art/meats.json` sizes, weight, colours. `part.gd` reads it, so nothing measured is written twice

`meat.gdshaderinc` looks the inside up wherever a knife goes through. So a cut anywhere shows the bone, the marrow and the seams of fat that are really there, and doneness comes from outside in: brown rim, pink middle, done. What was cut first and cooked then is brown on every side one sees.

    python3 tools/art/meats.py SCANS game/meats/art [NAMES]      # all of them: 12 seconds
    godot res://meats/tests/show.tscn -- OUT.png liver,quail 0.6 0.35      # whole, from three sides and cut. Doneness, browning

After a new picture: its `.import` needs `detect_3d/compress_to=0`, and `process/fix_alpha_border=false` for a `_deep` one (its fourth layer is a measure, not a mask). After a change in a shader: `bash tests/paints.sh`.

## A new one
1. a class in `tools/art/meats.py`
2. a line in `ALL` in `part.gd`: where its crate stands, where a hand takes it, what the larder takes it for
3. if it tastes like nothing that is there: a line in `cooking/larder.gd`, its name in `GROUPS.meat` of `evening/judge.gd`, its broth in `liquid/broths.gd`, its drawing in `notebook/sketch.gd`
4. somebody who brings it (`gifts` in `part.gd`) or a shop that sells it (`WARES` in `evening/worth.gd`)

5. has it a bone? Its name in `BONY` of `meat.gd`: then it hardly shrinks and never bends. Is it longer than the pan? `long` on its card: the bone rests on the rim
6. how it behaves in the heat follows from its line in the larder (`cooking/nature.gd`). `tests/behaves.tscn -- NAME` says whether it just sits there on one of the stations; `tests/cook_play.tscn` shows it

What to look at: no cut may show a cross (seams of fat never meet, bones are odd in number, one bone is one dot), and no two pale dots lie side by side. From every end it is meat, flat and streaky, never a round pale thing with a ring in it. Birds lie with the shanks tied. Then the same roasted.

## The stall
`meats.gd` brings the table `meats` (`core/places.gd`) when the first of its crates comes, and takes it away with the last one. Crates are ordinary ones of `pantry/`, so on a journey they ride along and run empty like all others. Body: `tools/stations/meat_stall.py`, painted by `tools/stations/make.py TILES stall`. Lantern, solid shapes, feet: `BODY` in `stations/stations.gd`. `APART`, `STEP`, `LOW`, `FRONT` in `part.gd` are the same numbers as in there. Players can move it.

Its place is in `tools/art/place/layout.json` too, but the land has not been built again since: a small puddle still lies at its foot until somebody does.
