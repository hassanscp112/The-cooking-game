# Frying

One iron pan on its own bowl of coals, and everything that happens in it. Four players may work in the same pan.

## What a cook does
- Press on the pan and move: it slides over the fire. Flick away from you: everything in it flies, turns over and lands again (`input/jobs/pan_toss.gd`). A short click takes it off the fire. Over a plate, a board or a bread it pours (`pan_serve.gd`), `pan_back.gd` puts it back on its coals.
- The turner (`pan_turn.gd`): move it along the iron and it pushes; click on something and it turns over; hold, and it is lifted and carried away on the blade.
- Eggs (`egg_crack.gd`): click over the pan, harder and the yolk breaks. Falafel (`falafel_shape.gd`): the maker takes heaps out of the mortar's mix and lets them go one by one.

## Who does what in here
| File | What |
|---|---|
| `part.gd` | cards, foods, shapes, liquids: how it plugs in |
| `frying.gd` | the node "Frying": every pan there is, who takes care of it, what friends are told, steam and sound |
| `tumble.gd` | food that lies loose in a pan: a light physics of its own, with fixed steps, the same at 30 and at 180 pictures a second |
| `skillet.gd` | one pan's iron and fat: heat, what browns, sticks, burns |
| `iron.gdshaderinc`, `pan.gdshader` | the iron: dark and calm, so that one looks at the food. The dents of the hammer are the same under the oil |
| `pool.gd`, `pool.gdshader` | the oil you see: it runs to the lower side, shimmers, bubbles round the food. `uneven()` stands in `iron.gdshaderinc` too: both must say the same |
| `blaze.gd`, `smoke.gdshader` | oil that is too hot smokes and then burns. The lid puts it out, water makes it worse |
| `egg.gd`, `curd.gd`, `holds.gd`, `shell.gd`, `shards.gd` | an egg that runs, sets and browns; scrambled; what is caught in it; its shell |
| `falafel.gd`, `falafels.gd`, `crumb.gd`, `mould.gd` | falafel, and what is left of one that didn't hold |
| `chips.gd`, `soft_chips.gd` | what is chopped small lies in the pan as many loose pieces, drawn in one go. At most 110 a heap, for the phone. In the heat they lose their corners; what melts is rounder still |
| `butter.gd` | clarified butter: a lump glides, foams, melts |
| `store.gd` | the basket of eggs and the pot of butter; on a journey both get used up (`stock/README.md`) |
| `coals.gd`, `pan_sounds.gd` | the fire under it, and what one hears (sources: `sound/SOURCES.md`) |

## For other parts
- A card with `fries = true` and a `solid` wall is a pan too, a flat one as well. `lid = "kind"` says what covers it.
- `Frying.open(it)`: food may go in. `iron_at(place)`: how hot the iron is there. `eats(pan)`: what somebody would eat out of it. `lies_in(food)`: the pan it lies in. `flat_of(it)`: what one can tip food onto.
- Whoever holds the pan, or worked in it last, decides how the food lies; everybody else is told place, side and browning of each piece.
- Doneness and browning are the shared ones in `cooking/`, nothing here has rules of its own.
- The coals lie right under the pan and would shine through its iron on to the food: what lies in there is on the layers `Item.IN_A_POT | 4` (`Frying._shaded`), and no lamp of the coals reaches those.

## Checks
- `godot --headless --fixed-fps 60 res://tests/pan.tscn`, also at 30 and 180; `-- _flick` runs one of them.
- `tests/pan_two.sh`, `tests/pan_four.sh`: three and four players, one after the other, never both at once. `pan_comes.tscn`: the pan as a gift. `pan_eaten.tscn`: travelers eat it.
- `tests/pan_play.tscn` plays by itself for pictures and films; its words stand at its top.
- The model comes out of `../tools/art/pan.py`, the sounds out of `../tools/sound/pan.py`.
