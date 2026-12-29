# Trays

Hassan, 2026-12-27: "make it that the player can carry a tray or something like it and he can put the stuff on it that he cut or prepared and can go to
the center tripod to put the stuff and cook". A wooden tray, 0.50 x 0.38 m over its handles, that takes everything in one go and gives it away in one go.

## What the player does
- Fill it: with cut things on the knife, in an empty hand, on a cutting board or in the pantry basket, click on the tray. All of it lands there together. A push of the knife towards it does it too.
- Carry it: click on it. Both hands, one at each side. Running loses nothing.
- Empty it: click on a pot. Hold instead of clicking and it goes heap by heap; let go and the rest stays.
- Set it down: click where it should lie. A click on a pot with an empty tray lays it beside the pot, or on the stand by the tripod.
- Full bowls and glasses ride on it, and no click pours those into a pot. A knife that lies on it stays when the food is tipped.

## Where it is in the code
| | |
|---|---|
| `part.gd` | the card `carry_tray`. `takes`: things go onto it like into a pot (`Heap.takes`). `heaped`: so high above its floor something still belongs to it. `ends`: both hands go to opposite sides |
| `trays.gd` | lays them, numbers 39860 and 39861, at `tray_1` and `tray_2` of `core/places.gd`. Without those: one, on the stand |
| `tray_stand.gd` | the stand beside the tripod. At the table `tray_stand` of `core/places.gd`, or, without one, at `Trays.BESIDE` |
| `cutting/heap.gd`, `input/jobs/sweep.gd`, `tip.gd`, `gather_tip.gd` | filling and emptying |
| `input/flat_hands.gd` | `_at_side()` which hand goes where, `_touches()` room for both arms, `_not_under` no tray through a pot |
| `core/grips.gd` | `rail = true`: a bar along the side of a thing, the back of the hand stays outside. `beneath()`: palm up under an edge |
| `tools/art/tray.py` | makes both models and pictures. The sizes stand on the card and in `tray_stand.gd` as well |

## Checks
`godot --headless --fixed-fps 60 res://tests/tray.tscn [-- _name]`, pictures of the hands with `tests/tray_shots.tscn` (see its first lines), friends with `tests/tray_two.sh`.

**Past the ladle.** A ladle leans in the big pot just where the right arm goes. So a tray that was tipped gets level over the pot first (`busy()` in `input/jobs/tip.gd`), and `_over_what_sticks_out()` in `input/flat_hands.gd` looks along its way: with a ladle between, it goes up, across and down again. Only the button pours: aiming at a pot never lets anything slide. `tests/tray.tscn -- _tripod _tripod_end_on` measures the room between ladle, hands, wrists and tray in every frame.

**Through the pot's handle.** Behind the chain there is no room for a tray with an arm on each side of it: it can't get out again without an arm in a pole or the chain in the tray. So its narrow side goes through the handle the pot hangs from, low over the rim, and both hands lie under it on this side of the handle (`Grips.borne()`). Held at its ends it turns on the hands for that and turns back when you have walked away (`bear()`). `_by_the_gate()` in `input/flat_hands.gd` lines it up, takes it straight in and straight out, and lets it wait before the handle until you turn or walk away. `gate_free()` says whether that works from where you stand: up to about 40 degrees to either side, and with no ladle leaning in the middle. From beside or behind the pot it goes over the far side, as at any other pot, and there arms still brush poles and handle.
