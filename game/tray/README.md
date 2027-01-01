# Trays

Hassan, 2026-12-27: "make it that the player can carry a tray or something like it and he can put the stuff on it that he cut or prepared and can go to
the center tripod to put the stuff and cook". And 2026-12-29: "i want the tray to be held in the left hand and i can use my right hand to put the
ingredients / i dont want to put everything at once / i just want to put stuff one by one / its like a chef add stuff then tasting then adding whats needed".
A wooden tray, 0.50 x 0.38 m over its handles. It lies on the left palm, whichever hand reached for it, and the right hand is free.

## What the player does
- Fill it: with cut things on the knife, in an empty hand, on a cutting board or in the pantry basket, click on the tray. A push of the knife towards it does it too. All of that also works while the tray is in the left hand.
- Carry it: click on it. It hangs low at your left. Turn your head to it and it waits there; look at a pot, walk or turn past it and it is at your left again.
- Add: click on a pot with nothing in the right hand. The right hand takes one piece off the tray and drops it in. Hold the button and one after the other goes in, quicker and quicker, until you let go. The next one is always of the kind you took last; the wheel changes the kind.
- Take one thing off it: click on that thing. Keep pressing and more of its kind come into the hand, a handful.
- Put something onto it: click on the tray with something in the right hand. Tools ride on it too: the tasting spoon, a knife, bowls with what is in them.
- Taste, salt, stir with the right hand while the tray stays in the left.
- Set it down: click where it should lie. With an empty tray a click on a pot lays it beside the pot, or on the stand by the tripod.

There is no way to tip the whole tray into a pot.

## Where it is in the code
| | |
|---|---|
| `part.gd` | the card `carry_tray`. `left`: it lies on the left palm. `takes`: things go onto it like into a pot (`Heap.takes`). `heaped`: so high above its floor something still belongs to it |
| `trays.gd` | lays them, numbers 39860 and 39861, at `tray_1` and `tray_2` of `core/places.gd`. Without those: one, on the stand |
| `tray_stand.gd` | the stand beside the tripod. At the table `tray_stand` of `core/places.gd`, or, without one, at `Trays.BESIDE` |
| `input/side_tray.gd` | everything about a tray in the left hand: where it hangs and when it comes along (`turn`), the hand under it (`hold`) and round its edge (`round_edge`), what you point at on it (`hit`, `see`), what goes into the pot next (`_next`) and where it falls in (`place_in`), where something is laid (`seat_for`) |
| `input/jobs/tray_more.gd` | keep pressing after you took a piece off it: a handful |
| `cutting/heap.gd` | `lay(tray, thing, seat, what lies in it)` puts something onto a tray, held or not, for everybody who plays. `seat_on(tray, thing, turned, place)` finds where it lies |
| `input/jobs/sweep.gd`, `tip.gd`, `gather_tip.gd` | filling it from a knife, a hand, a board, a basket |
| `tools/art/tray.py` | makes both models and pictures. The sizes stand on the card and in `tray_stand.gd` as well |

A job of the right hand that means something on a held tray too (a pinch of salt, soup from a ladle) says so with `on_tray()`, see `input/hand_job.gd`.

## Checks
`tests/tray.tscn` has one check for each thing above. Each needs a process of its own, about half a minute, and four run at a time:
`godot --headless --fixed-fps 60 res://tests/tray.tscn -- _one_by_one`. Pictures of the hands: `tests/tray_shots.tscn` (see its first lines). Friends: `tests/tray_two.sh`.
`_tripod`, `_tripod_left` and `_tripod_right` measure in every frame how far arms, hands and tray stay from the poles, the pot's handle, its chain and its rim.
When the last piece is in, the hand comes back before your chest, the way it went, and only then hangs down (`up_and_out`), or the arm would go through a pole.
