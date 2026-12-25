extends "res://tests/hands_sheet.gd"
## The hands while a shawarma is made, from the pan to the wrap, each motion at its own place and measured every frame like the tools:
##   godot --headless --fixed-fps 60 res://tests/shawarma_hands.tscn -- check [trace]
##   godot res://tests/shawarma_hands.tscn -- OUT_DIR          pictures out of the middle of each motion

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
