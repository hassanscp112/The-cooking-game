class_name Clump
extends Turnover
## A handful of some mix, shaped by hand: a meatball, a potato cake, a croquette, a dumpling without dough, or what nobody has a name for. No recipe is
## known: what it is made of stands in `made.mix`, and that decides how it looks, cooks, tastes and what a guest says. Clumps makes them.

const CLUMP := "clump"


static func plain_one() -> Dictionary:
	return {form = TurnoverForm.ball(34e-6, 0.0, 0.0).pack(), mix = {beef = 30.0, onion = 5.0}, puff = 0.0, kneaded = 1.0, specks = {},
		colours = PackedColorArray([Color(0.60, 0.24, 0.20, 0.85), Color(0.92, 0.86, 0.74, 0.15), Color(0.50, 0.38, 0.29, 0.85), Color(0.86, 0.74, 0.54, 0.15)]), coarse = 0.0035, grams = 35.0}


static func standard() -> Lump:
	return TurnoverForm.from(plain_one().form).lump()


func _plain() -> Dictionary:
	return plain_one()


func _another() -> Turnover:
	return Clump.new()
