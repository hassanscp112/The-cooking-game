extends "res://input/jobs/yum_eat.gd"
## Who sits on a log with dinner in the hand eats it. The same as yum_eat.gd, only asked before everything else (hence the name): down there
## the fire, the pot and the ground are right before you, and nobody means to tip a plate of food into them.
## What stays first: a hungry guest, a cat or a horse you point at, a slip, tea out of its glass, and pickles for the bread in your other hand.


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or f.cook.on_log.is_empty() or held.kind == "glass" or hit and (hit.collider is KittenBody or hit.collider is HorseBody):
		return null
	return super(held, hit)
