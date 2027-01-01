# The trader and the farmer

Hassan, 2027-01-01: "add an actual stocking, like a trader comes and stocks the shops, but it is every morning in the village, but it's rare for the camp." And with a picture of a low handcart with two rows of open boxes: "the trader should carry the veggies like real traders does / like this / and make 2 of them / one that has this small version / and another that is bigger that RESTOCKS VILLAGES basically a farmer". Both figures approved by Hassan ("Yes, keep both", 2027-01-01 15:03 UTC). Who they are, names and where they come from is Hassan's to write.

| File | What it is |
|---|---|
| `rounds.gd` | says what this day brings and when goods are on their shelves (only the host does), keeps it in the save, tells friends who come later. Its first lines explain `today` |
| `cart_line.gd` | a way and a timetable along it. The clock alone says where a cart is, so every device knows it by itself |
| `farmer_way.gd`, `trader_way.gd` | the two ways, their stops and their hours |
| `carter.gd` | what both have in common while they roll: wait for cooks and carts, catch up, creak |
| `farmer.gd`, `tack.gd` | leads a horse before the big cart, carries box after box into a shop and fills its shelves |
| `trader.gd`, `cart_stand.gd`, `keeper_trader.gd` | pulls the small cart by hand, lets it down and stands behind its scale. The cart is a shop then, `Market.stalls.trader` |
| `goods_cart.gd`, `art/` | both carts, `tools/art/trader.py` makes them |

## The farmer, every morning
Sets off twelve seconds after the day begins, a stop at the butcher's and one at the grocer's, and every shelf is full by noon. Box after box is carried in, and a shelf fills when that box is there, never by itself. In the night the village has eaten a part of everything (`_village_buys`), so there is something to do each morning. What the cooks have bought comes back the next morning.

Who isn't in the village misses nothing: the shelves fill at the same hours (`_minds_farmer`), and a clock that makes a jump finishes the day before (`_ends_day`).

One or two boxes hold something from far away for which the camp has a place already (`free_1`, `free_2`, `free_3` in the shop's room).

## The trader, now and then
On the third day for the first time, then every fourth. Sets off at 7:36, stands beside the camp until 15:30, or until nobody is buying any more, 17:00 at the latest. Comes only to a warm camp (`Journey.warm`). Ten boxes: what the camp has least of, four at most from far away, three bags at most. One buys as in a shop, one basket to borrow hangs on its peg. Where nothing runs out (endless game) it only has what is new there.

## Something new for them to sell
Only a line in `WARES` (`evening/worth.gd`) with `shop = "trader"`, and `meat = true` if it belongs to the butcher's free hook. See `market/README.md`.

## Traps
- Item number 0 is the cutting board. "None" is -1.
- A node called `..._Wheel` in a .glb is gone after the import.
- Goods on a cart move: their `custom_aabb` has to be as large as the way a box is carried, else they vanish at the edge of the picture.
- A whole day is one test: between two tests `tidy()` sets the day back.

## Tests
    godot --headless --fixed-fps 60 res://trader/tests/rounds.tscn          # whole days of both (ONLY="buys_from jumps": only these)
    trader/tests/friends.sh                                                 # four cooks, two of them late, see both carts at the same places. Alone on the machine
    SHOTS=... godot res://trader/tests/trader.tscn, farmer.tscn, look.tscn  # pictures, see their first lines
