# Riding our own horse without the cart

Hassan, 2027-01-01: "And the ability to ride the horse without moving the entire camp just for getting groceries and restock."

Only in the journey. An empty hand on the horse's back and you sit on it. W trots, Shift with W gallops, A and D turn, S stops, a jump and you are down. Nothing rides by itself. Camp, fires, guests and friends stay where they are and go on.

- Without anything more one rides on the blanket, with the one basket on the arm.
- The fourth gift in the journey is a saddle with two baskets (12 coins, `saddle` in `evening/worth.gd` and `kits.gd`). A basket comes off its hook and goes back with a click, like at the cart, full or empty. So a ride brings home three times what one carries on foot, and less than the cart does.
- Home again: with the basket on the arm look at the crates and press R. What is in it goes where it belongs, see `stock/README.md`.
- Left no more than `NEAR_HOME` from its place, the horse takes the last steps itself. Left anywhere else it waits there, also over a save.
- Not possible: riding out of a camp that was set up on the road. Only from the clearing.

## Where things are
- `ride.gd`, the piece "Ride": every number of the ride stands at its top. Who rides moves the horse for everybody (`_heard` at the others). `is_free()`, `away()`, `seat_at()`, `basket(i)`, `hook_near(p)`, `rein_place(side)`, `stirrup(side)`.
- `input/jobs/a_ride_mount.gd` getting on, `a_ride_reins.gd` the hands while riding. Keys come from `Flat` as for walking, and a controller's left stick too: pressed in it gallops, A gets one down.
- It looks for its way with `travel/coachman.gd` like the cart, and goes round a tree when one only holds W. It never walks through anyone: `villagers/neighbour.gd` asks `lets_by_for` and `steps_off_for`, people step off the road and carts keep to their side.
- The two baskets are `Gather.SADDLE`, their hooks come after `Gather.FIXED` and move with the horse. They swing on their hooks, things in them stay in.
- `tools/horse/saddle.py` makes the saddle.

## Check it
Run from `game/`. One word per run, several at once are fine except for `two.sh`.

    godot --headless --fixed-fps 60 --path . res://ride/tests/run.tscn -- up all_keys journey          # also: to_road, village, home, map_, baskets, gift, folk, behind
    godot --headless --fixed-fps 60 --path . res://ride/tests/errand.tscn -- _errand                   # the whole way: saddle up, shop, pay, ride home, unload
    godot --headless --fixed-fps 60 --path . res://ride/tests/saddled.tscn -- trip journey             # the cart goes on a journey and the saddle comes along: trip whole pairs back2
    godot --headless --fixed-fps 60 --path . res://ride/tests/pad.tscn -- rides_ journey                # with a controller alone
    ride/tests/two.sh [out|gone|food]                                                                  # three players. Nothing else may run on the machine
    OUT=dir xvfb-run godot --rendering-method gl_compatibility --resolution 1280x720 --fixed-fps 60 --path . res://ride/tests/film.tscn -- _leaves      # a film, picture by picture: _leaves _passes _arrives _shops _hangs _returns _unload_it

Not tried: a real graphics card, a real controller, VR, real internet. Nobody has listened to the hooves at a gallop.
