extends "res://tests/kebab_hands.gd"
## The hands while rice is made, from the sack to the plate, measured in every frame like the tools:
##   godot --headless --fixed-fps 60 res://tests/rice_hands.tscn -- check [trace] [wash drain ...]
##   godot res://tests/rice_hands.tscn -- OUT_DIR [wash ...]          pictures out of the middle of each motion

const POT := "; rice wide_pot 547 810 1 0.19 0.35 0.3; hearth; wait 0.3"
## what is there before, where one stands before the rice table, what the look goes to, and the moves
const MAKE := {
	scoop = ["own scoop; wait 0.5", "-0.60 -0.88", "rice_sack .3 0 0.2 0", "click; wait 0.15; *; wait 0.2; *; wait 0.9"],
	into_the_bowl = ["own scoop; wait 0.5; rice scoop 260", "-0.10 -0.90", "wash_bowl .3 0 0.05 0", "click; wait 0.35; *; wait 0.3; *; wait 1.0"],
	wash = ["rice wash_bowl 547; pour wash_bowl water 620 15", "0.20 -0.90", "wash_bowl .3 0 0.05 0", "down; wait 0.5; *; wait 0.6; *; wait 0.9; *; up; wait 0.8"],
	wash_by_hand = ["rice wash_bowl 547; pour wash_bowl water 620 15", "0.20 -0.90", "wash_bowl .3 0 0.05 0", "down; circle 0.12 1.0 1.2; *; circle 0.12 1.0 1.0; *; up; wait 0.8"],
	drain = ["rice wash_bowl 547; pour wash_bowl water 620 15; own wash_bowl; wait 0.9; tto -0.1 0 -1.5; wait 0.3", "-0.10 -0.90", "", "click; wait 0.5; *; wait 0.4; *; wait 1.5"],
	bowl_to_pot = ["rice wash_bowl 547 60; own wash_bowl; wait 0.9", "-0.35 -0.90", "wide_pot .3 0 0.06 0", "down; wait 0.7; *; wait 0.5; *; wait 0.6; *; up; wait 1.2"],
	bowl_by_a_click = ["rice wash_bowl 547 60; own wash_bowl; wait 0.9", "-0.35 -0.90", "wide_pot .3 0 0.06 0", "click; wait 0.55; *; wait 0.25; *; wait 0.4; *; wait 1.8"],
	water = ["rice wide_pot 547 60; own water_jar; wait 0.6", "-0.15 -0.90", "wide_pot .3 0 0.06 0", "down; wait 1.0; *; wait 1.6; *; up; wait 1.0"],
	lid = ["rice wide_pot 547 60; pour wide_pot water 700 20; hearth; own cloth_lid; wait 0.6", "-1.30 -0.80", "wide_pot .3 0 0.08 0", "click; wait 0.3; *; wait 0.8; *"],
	lid_off = ["hearth; rice wide_pot 547 810 1 0.19 0.35 0.3; own cloth_lid; wait 0.6; on wide_pot .3 0 .08 0; click; wait 1", "-1.30 -0.80", "cloth_lid .3 0 0.05 0", "click; wait 0.3; *; wait 0.8; *"],
	loosen = ["own turner; wait 0.5" + POT, "-1.20 -0.85", "wide_pot .3 0 0.06 0", "click; wait 0.4; *; wait 0.4; *; wait 1.2"],
	loosen_by_hand = ["own turner; wait 0.5" + POT, "-1.20 -0.85", "wide_pot .3 0 0.06 0", "down; circle 0.12 0.9 1.0; *; circle 0.12 0.9 1.0; *; up; wait 0.8"],
	loosen_at_the_table = ["own turner; wait 0.5; rice wide_pot 547 810 1 0.19 0.35 0.3", "-0.35 -0.90", "wide_pot .3 0 0.06 0", "click; wait 0.4; *; wait 0.4; *; wait 1.2"],
	lift = ["own turner; wait 0.5; rice wide_pot 547 810 1 0.19 0.95 0.3; hearth; wait 0.3", "-1.20 -0.85", "wide_pot .3 0 0.06 0", "click; wait 0.2; *; wait 0.25; *; wait 1.0"],
	onto_the_plate = ["own turner; wait 0.5; rice turner 75 112 1 0.19 0.9; rice wide_pot 400 600 1 0.19 0.95 0.3; hearth; own plate#3 other; wait 0.5", "-1.20 -0.85", "wide_pot .3 0 0.06 0", "click; wait 0.35; *; wait 0.4; *; wait 1.4; *"],
	onto_a_standing_plate = ["own turner; wait 0.5; rice turner 75 112 1 0.19 0.9", "0.80 -0.92", "plate#3 .3 0 0.02 0", "click; wait 0.35; *; wait 0.4; *; wait 1.2"],
}


## nothing in the hands, everything of the rice table in its place and empty
func _anew() -> void:
	var k := main.kitchen
	for h in k.my_cook().hands:
		if h.held:
			k.release(h)
	k.tidy()
	DolmaStation.at(k).tidy()
	Grains.at(k).tidy()
	for it: Item in k.items:
		if it.id >= DolmaStation.FIRST and it.id < DolmaStation.FIRST + 100:
			it.global_transform = it.home
			it.linear_velocity = Vector3.ZERO
			it.sleeping = true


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
	await _say_all("newcart full; hour 15; wait 1.0")
	for what: String in MAKE:
		if MAKE.keys().any(func(o: String) -> bool: return o in a) and not what in a:
			continue
		_anew()
		await _say_all("wait 0.9; tgo %s; %s" % [MAKE[what][1], MAKE[what][0]])
		await _say_all("tgo %s; wait 0.3%s" % [MAKE[what][1], "; on %s; wait 0.4" % MAKE[what][2] if MAKE[what][2] else "; tto -0.1 0 -1.5; wait 0.3"])
		var f := main.kitchen.flat
		print("DOES %s: %s with %s and %s" % [what, f.job, f.hand().held, f.other().held])
		await _motion(what, MAKE[what][3])
		print("MADE %s: %s" % [what, ", ".join(Grains.at(main.kitchen).lots.keys().map(func(id: int) -> String: return "%s %.0f ml" % [main.kitchen.thing(id).kind, Grains.at(main.kitchen).ml(main.kitchen.thing(id))]))])
	if check:
		print("HANDS CHECKED: %d faults" % _faults)
	get_tree().quit(mini(_faults, 100))
