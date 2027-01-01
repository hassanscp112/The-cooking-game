# What makes life easier

What each file is for is in `../README.md`, the line about `ease/`. Here is how the second round works (Hassan, 2027-01-01: "1 to 8 except 6").

- **The world waits** when one is alone and reads the slate or the notebook, or another window lies before the game: `main.gd`, `_rest()`, the scene tree is paused. Only `world` in `main.gd` stands still, everything beside it goes on: flames, wind, the slate, the way in for friends. As soon as a friend is there, nothing waits.
- **Taking an order**: `input/jobs/evening_claim.gd` asks, `evening/evening.gd` keeps who cooks what, `evening/paper.gd` draws the sign on the slip. It locks nothing: everybody can still serve it.
- **Showing**: `showing.gd` (part of the kitchen, `Showing.at(kitchen)`). `press()` takes what the dot is on: a thing, a cook, or a place. One sign for each cook, gone after `STAYS` seconds. `signs.gd` draws all signs over the picture, and at its edge with a solid arrow head when that place is out of view. Two signs never lie on each other. The hood in it has no lines in its face, so no cross can come of them.
- **Missing tools**: `missing.gd`, `Missing.look(hands)` for the place the dot is on. Every tool with a `home` in a `ToolRest` has it, and the ladle on the cart. A new rest needs nothing for it.
- **The shopping list**: `stock/shopping_list.gd`, under the orders while Tab is held, on a journey and away from the camp.
- **Old carts**: `evening/saved.gd` (`old()`, `rename()`, `throw_away()`), pages `carts` and `cart` of `ui/board.gd`.
- **Tipping the big pot**: `input/jobs/push_pot.gd` holds, `tripod/hung.gd` tips (`tipped()`, `tip`). Its handle is cut off its picture while it tips (`halves()`), so it hangs upright. Whoever moves the hand in the first second and a half pushes, and it can't tip until the next press. The travelers' pot can't be tipped (`may_tip()`).

A ring that fills up before something that can't be undone: give the job a `ring()`, see `input/hand_job.gd`.
