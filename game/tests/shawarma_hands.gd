extends "res://tests/hands_sheet.gd"
## The hands while a shawarma is made, from the pan to the wrap, each motion at its own place and measured every frame like the tools:
##   godot --headless --fixed-fps 60 res://tests/shawarma_hands.tscn -- check [trace]
##   godot res://tests/shawarma_hands.tscn -- OUT_DIR          pictures out of the middle of each motion
## With OLD_CAMP=1 it is the wrap, without it slices on to both rolls and the long knife.

const BREAD := "go -1.10 -1.15; on flatbread 0.4; wait 0.2; click; wait 0.8"
const AT := {
	tower = "go 4.10 5.20; to 4.62 0.38 5.33 0.4; wait 0.4",
	tower_left = "go 4.35 4.75; to 4.62 0.38 5.33 0.4; wait 0.4",
	spit = "go -5.13 5.16; to -4.70 0.36 4.88 0.4; wait 0.4",
}
const LOW := "go 1.52 3.40; wait 0.2"


func _ready() -> void:
	process_priority = 100
	var a := OS.get_cmdline_user_args()
	out = a[0]
	check = out == "check"
	trace = "trace" in a
	if not check:
		DirAccess.make_dir_recursive_absolute(out)
	main = Main.new()
	main.name = "Main"
	get_tree().root.add_child.call_deferred(main)
	await get_tree().create_timer(0.3).timeout
	RenderingServer.render_loop_enabled = false
	main.mouse.set_process(false)
	await _say_all("start; hour 12; wait 1.5; off carrot; off carrot")
	if OS.get_environment("OLD_CAMP") == "":
		await _roll_and_knife()
		if check:
			print("HANDS CHECKED: %d faults" % _faults)
		get_tree().quit(mini(_faults, 100))
		return
	for spot: String in AT:
		await _say_all("panful %d 420" % int(spot != "spit") + "; " + BREAD + "; " + AT[spot])
		await _motion("bread filled at the " + spot, "down; wait 0.4; *; wait 0.5; *; wait 0.8; up; wait 0.8")
		var b := main.kitchen.flat.hand().held
		if not b is Flatbread:
			print("FAULT %s: no bread in the hand" % spot)
			_faults += 1
			continue
		if spot == "tower":
			await _say_all(LOW + "; on pickle_bowl 0.4; wait 0.2; click; wait 0.8; to 2.3 0.62 3.9 0.3")
			await _motion("pickles over the bread", "down; wait 0.6; *; drag 0.08 0 0.4; drag -0.16 0 0.5; up; wait 0.8")
			await _say_all("to 2.32 0.62 3.44 0.4; wait 0.2; click; wait 0.9; on sauce_spoon 0.4; wait 0.2; click; wait 0.8")
			await _say_all("on amba_bowl 0.4; wait 0.2; click; wait 1.0; to 2.3 0.62 3.9 0.3")
			await _motion("sauce on the bread", "down; wait 0.6; *; drag 0.12 0.1 0.4; drag -0.2 -0.16 0.5; *; drag -0.2 0.16 0.5; drag 0.3 0 0.5; up; wait 0.8")
			await _say_all("to 2.25 0.62 3.29 0.4; wait 0.2; click; wait 0.9")
		main.kitchen.release(main.kitchen.flat.hand())
		for h in main.kitchen.my_cook().hands:
			if h.held:
				main.kitchen.release(h)
		main.kitchen.vanish(b)
		await _say_all("wait 0.4; " + AT[spot])
		await _motion("a handful at the " + spot, "down; wait 0.3; *; wait 0.4; up; wait 0.8")
		var got := main.kitchen.flat.hand().held
		if got:
			main.kitchen.release(main.kitchen.flat.hand())
			main.kitchen.vanish(got)
		await _say_all("wait 0.4")
	await _say_all("aside 1; go -5.62 4.46; wait 1.2; to -6.15 0.95 4.85 0.4; wait 0.4")
	await _motion("the roll goes back on its bar", "down; wait 0.12; up; wait 0.1; *; wait 1.0")
	if check:
		print("HANDS CHECKED: %d faults" % _faults)
	get_tree().quit(mini(_faults, 100))


func _say_all(s: String) -> void:
	for c in s.split(";"):
		await _do(c.strip_edges())


## `*` in it: a picture of this moment
func _motion(what: String, s: String) -> void:
	_begin(what)
	var n := 0
	for c in s.split(";"):
		if c.strip_edges() != "*":
			await _do(c.strip_edges())
		elif not check:
			n += 1
			await HandShots.take(main, out.path_join("%s-%d.png" % [what.replace(" ", "-"), n]))
	_done()


func _xyz(p: Vector3) -> Array:
	return [p.x, p.y, p.z]


## slices on to a roll that was shaved thin, and the knife: both by holding only, and by a click
func _roll_and_knife() -> void:
	var w: Shawarma = main.kitchen.get_node("Shawarma")
	for i in 2:
		var s := w.seats[i]
		var name_: String = ["the lying roll", "the tower"][i]
		w.fresh_roll(i, i, 30.0)
		for k in 32:
			s.roll.cut(0.1, 0.55, TAU * k / 32.0, 0.05, 0.05)
		s.roll.squeeze()
		s.roll.squeeze()
		var at := s.point(0.4, PI, 0.74)
		var stack := main.kitchen.thing(w._lies[i * 3])
		var on := "go %.3f %.3f; wait 0.4; to %.3f %.3f %.3f 0.3; wait 0.5; click; wait 1.2" % [at.x, at.z, stack.global_position.x, stack.global_position.y + 0.12, stack.global_position.z]
		var p := s.point(s.roll.long() * 0.6, (s.from + s.to) * 0.5, 0.05)
		await _say_all(on + "; to %.3f %.3f %.3f 0.3; wait 0.8" % [p.x, p.y, p.z])
		if main.kitchen.flat.job != "press":
			print("FAULT %s: nothing to press, but %s" % [name_, main.kitchen.flat.job])
			_faults += 1
		await _motion("a click presses slices on " + name_, "click; wait 0.15; *; wait 0.9")
		await _motion("slices pressed on " + name_, "down; wait 0.3; *; wait 0.5; *; wait 0.9; *; wait 0.9; up; wait 0.8")
		w.fresh_roll(i, i, 61.0)
		await _say_all("own long_knife; wait 0.5; to %.3f %.3f %.3f 0.3; wait 0.8" % [p.x, p.y + 0.06, p.z])
		if main.kitchen.flat.job != "shave":
			print("FAULT %s: nothing to shave, but %s" % [name_, main.kitchen.flat.job])
			_faults += 1
		await _motion("one stroke along " + name_, "click; wait 0.5; *; wait 1.4")
		await _motion("the knife by itself along " + name_, "down; wait 0.6; *; wait 1.2; *; wait 1.2; *; wait 2.0; up; wait 0.8")
		await _say_all("home; wait 1.5")
		await _say_all("put; wait 1.2; go %.3f %.3f; wait 0.4; to %.3f %.3f %.3f 0.3; wait 0.8" % ([at.x, at.z] + _xyz(s.on.iron.middle())))
		if main.kitchen.flat.job != "fire":
			print("FAULT %s: no iron, but %s" % [name_, main.kitchen.flat.job])
			_faults += 1
		await _motion("a click at the iron of " + name_, "click; wait 0.12; *; wait 1.0")
		if main.kitchen.flat.job != "fire":
			print("FAULT %s: the iron is lost after a click, now %s" % [name_, main.kitchen.flat.job])
			_faults += 1
		await _motion("the iron of %s pushed in and pulled out" % name_, "down; wait 0.9; *; drag 0 -0.25 0.4; *; drag 0 0.4 0.6; *; up; wait 0.8")
