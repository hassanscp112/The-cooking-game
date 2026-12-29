extends "res://tests/kebab_hands.gd"
## The hands while dolma is made at the rice table, measured in every frame like the tools:
##   godot --headless --fixed-fps 60 res://tests/dolma_hands.tscn -- check [trace] [leaf cup ...]
##   godot res://tests/dolma_hands.tscn -- OUT_DIR [leaf ...]          pictures out of the middle of each motion

const PULL := "down; drag .20 0 .3; *; wait .9; drag 0 .20 .3; *; wait .9; drag 0 -.10 .5; *; drag 0 -.10 .5; *; drag 0 -.10 .5; *; drag 0 -.10 .5; *; wait .6; drag .20 0 .3; *; wait .5; *; up; wait 1.2"
const ONE := "; on roll_board .3; click; wait 0.95; click; wait 0.95; click; wait 1.4; click; wait 0.45; *; wait 1.1; "
const RING := "pack 2" + ONE + "pack 4" + ONE + "pack 6" + ONE + "pack 8" + ONE + "pack 11" + ONE + "pack 22" + ONE + "pack 34" + ONE       # all the way round the pot
## what the look goes to, where one stands before it on the table, and the moves
const MAKE := {
	leaf = ["roll_board .3", "0.055 -0.72", "click; wait 0.45; *; wait 0.5; click; wait 0.45; *; wait 0.5; click; wait 0.45; *; wait 0.4; *; wait 0.6; click; wait 0.45; *; wait 1.2"],
	held = ["roll_board .3", "0.055 -0.72", PULL],
	from_the_left = ["roll_board .3", "0.40 -0.70", "click; wait 0.95; click; wait 0.95; click; wait 1.4; click; wait 0.45; *; wait 1.2"],
	from_the_right = ["roll_board .3", "-0.35 -0.72", "click; wait 0.95; click; wait 0.95; click; wait 1.4; click; wait 0.45; *; wait 1.2"],
	cup = ["veg_basket .06 0.06 0.09 0", "0.055 -0.72", "click; wait 0.45; *; wait 0.5; click; wait 0.45; *; wait 0.6; click; wait 0.45; *; wait 0.6; click; wait 0.45; *; wait 0.6; click; wait 0.45; *; wait 1.2"],
	onion = ["veg_basket .06", "0.055 -0.72", "click; wait 0.45; *; wait 0.5; click; wait 0.45; *; wait 0.5; click; wait 0.45; *; wait 1.0; click; wait 0.45; *; wait 1.2"],
	chop = ["rib_dish .06 0 0.06 0", "-0.45 -0.72", "click; wait 0.45; *; wait 0.8; click; wait 0.45; *; wait 0.8; click; wait 1.2"],
	ring = ["roll_board .3", "0.055 -0.72", RING],
	palm = ["roll_board .3", "0.055 -0.72", "gone wide_pot; " + "click; wait 0.95; click; wait 0.95; click; wait 1.4; click; wait 0.45; *; wait 1.0; click; wait 0.95; click; wait 0.5; *; wait 0.45; click; wait 1.4; click; wait 0.45; *; wait 1.0"],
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
	await _say_all("start; hour 16; wait 1.0")
	for what: String in MAKE:
		if MAKE.keys().any(func(o: String) -> bool: return o in a) and not what in a:
			continue
		await _say_all("tgo %s; on %s; wait 0.4" % [MAKE[what][1], MAKE[what][0]])
		await _motion(what, MAKE[what][2])
		var pots := main.kitchen.items.filter(func(o: Item) -> bool: return o.kind == "wide_pot")
		var n: int = DolmaStation.at(main.kitchen).pack_of(pots[0]).what.size() if pots else -1
		print("MADE %s: in the pot %d, in the hands %s %s" % [what, n, main.kitchen.flat.hand().held, main.kitchen.flat.other().held])
	if check:
		print("HANDS CHECKED: %d faults" % _faults)
	get_tree().quit(mini(_faults, 100))
