extends "res://tests/hands_sheet.gd"
## The hands while a laffa is rolled up and taken, measured every frame like the tools:
##   godot --headless --fixed-fps 60 res://tests/kebab_hands.tscn -- check [trace]
##   godot res://tests/kebab_hands.tscn -- OUT_DIR          pictures out of the middle of each motion

const ROLL := {
	slowly = "down; wait 0.1; *; drag 0 -0.12 0.5; *; drag 0 -0.12 0.5; *; drag 0 -0.12 0.5; *; drag 0 -0.12 0.5; *; drag 0 -0.12 0.5; up; wait 0.8; *",
	quickly = "down; wait 0.05; drag 0 -0.5 0.2; *; wait 0.4; *; up; wait 0.9",
	and_lets_go = "down; wait 0.05; drag 0 -0.15 0.2; up; wait 0.3; *; wait 0.4; *; wait 0.9",
}


func _ready() -> void:
	process_priority = 100
	var a := OS.get_cmdline_user_args()
	out = a[0]
	check = out == "check"
	trace = "trace" in a
	bare = true
	if not check:
		DirAccess.make_dir_recursive_absolute(out)
	main = Main.new()
	main.name = "Main"
	get_tree().root.add_child.call_deferred(main)
	await get_tree().create_timer(0.3).timeout
	RenderingServer.render_loop_enabled = false
	main.mouse.set_process(false)
	await _say_all("start; hour 12; wait 1.0; gone bowl#1; go 0 -1.15")
	var turn := 0.3
	for how: String in ROLL:
		for x: float in [-0.05, 0.02]:
			await _say_all("stuffed %.2f 1.03 -0.58 %.1f 2; wait 0.5; to %.2f 1.04 -0.56 0.3; wait 0.3" % [x, turn, x])
			turn += 1.3                                            # however it lay before
			await _motion("%s rolled %s" % [how, "here" if x < 0.0 else "there"], ROLL[how])
			await _motion("then taken", "click; wait 0.9; *")
			var b := main.kitchen.flat.hand().held
			var w: Wraps = main.kitchen.get_node("Manqal").wraps
			if not b is Flatbread or not w.folded(b):
				print("FAULT %s: no rolled bread in the hand" % how)
				_faults += 1
			if b:
				main.kitchen.release(main.kitchen.flat.hand())
				main.kitchen.vanish(b)
			await _say_all("wait 0.5")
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
