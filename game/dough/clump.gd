class_name Clump
extends Turnover
## A handful of some mix, shaped by hand: a meatball, a potato cake, a croquette, a dumpling without dough, or what nobody has a name for. No recipe is
## known: what it is made of stands in `made.mix`, and that decides how it looks, cooks, tastes and what a guest says. Clumps makes them.

const CLUMP := "clump"
const SET := 150.0               # grams: nobody shapes that much in one hand


static func plain_one() -> Dictionary:
	return {form = TurnoverForm.ball(34e-6, 0.0, 0.0).pack(), mix = {beef = 30.0, onion = 5.0}, puff = 0.0, kneaded = 1.0, specks = {},
		colours = PackedColorArray([Color(0.60, 0.24, 0.20, 0.85), Color(0.92, 0.86, 0.74, 0.15), Color(0.50, 0.38, 0.29, 0.85), Color(0.86, 0.74, 0.54, 0.15)]), coarse = 0.0035, grams = 35.0}


static func standard() -> Lump:
	return TurnoverForm.from(plain_one().form).lump()


func _plain() -> Dictionary:
	return plain_one()


func idea() -> String:
	return "" if crumb() else idea_as(made)


## a bit of minced meat in a pan is only that: nobody shaped it
func crumb() -> bool:
	return float(made.kneaded) < 0.5


## set in a bowl or a dish it is a custard or a cake, in the hand it was a ball or something flat
static func idea_as(what: Dictionary) -> String:
	var all := 0.001
	var of := {meat = 0.0, egg = 0.0, flour = 0.0}
	for k: String in what.mix:
		var g := float(what.mix[k])
		all += g
		of.meat += g * float(Larder.SAME.get(k, k) in Judge.GROUPS.meat or k in Judge.GROUPS.fish)
		of.egg += g * float(k.begins_with("egg_") or k == "egg")
		of.flour += g * float(k in ["flour", "bread", "bulgur", "corn"])
	var f := TurnoverForm.from(what.form)
	if what.get("grams", 0.0) > SET and f.high < f.wide * 0.9:
		return "cake" if of.flour > all * 0.16 else "custard" if of.egg > all * 0.15 else "loaf"
	if f.wide > f.deep * 1.6:
		return "roll"
	if f.high < f.wide * 1.1:
		return "patty"
	return "meatball" if of.meat > all * 0.4 else "ball"


func _another() -> Turnover:
	return Clump.new()
