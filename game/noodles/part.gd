extends RefCounted
## Every noodle of the game: pulled by hand or cut from a sheet, in the water, on the sticks, in the bowl. See core/plugs.gd

var title := "Noodles"
var node := "res://noodles/noodles.gd"
var cards := {
	# a bundle: its zero is where a hand holds it, and it hangs down from there
	noodles = {own = "res://noodles/bundle.gd", mass = 0.15, sound = "soft", food = true, goes_in = true, drops = 0.20,
		solid = [{can = 0.0, to_y = 0.034, r = 0.062}], grips = [{bar = Vector3(0.03, 0.030, 0), to = Vector3(-0.03, 0.030, 0), r = 0.012, back = Vector3(0, 1, 0), diag = 0.0}]},
}
