extends "res://tests/hands_sheet.gd"
## The hands while a laffa is rolled up and taken, measured every frame like the tools:
##   godot --headless --fixed-fps 60 res://tests/kebab_hands.tscn -- check [trace]
##   godot res://tests/kebab_hands.tscn -- OUT_DIR          pictures out of the middle of each motion
## and the hands at the manqal, from everywhere you may stand at it: `manqal` or `laffa` behind it does only these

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
	await _say_all("start; hour 12; wait 1.0")
	if not "manqal" in a:
		await _laffa()
	if not "laffa" in a:
		await _manqal()
	if check:
		print("HANDS CHECKED: %d faults" % _faults)
	get_tree().quit(mini(_faults, 100))


func _laffa() -> void:
	var board := (main.kitchen.get_node("Manqal") as Manqal).board
	await _say_all("pgo manqal -0.90 -0.66")
	var turn := 0.3
	for how: String in ROLL:
		for x: float in [-0.05, 0.02]:
			var p := board.global_transform * Vector3(0.02 + x, 0.03, -0.03)
			await _say_all("stuffed %.3f %.3f %.3f %.1f 2; wait 0.5; to %.3f %.3f %.3f 0.3; wait 0.3" % [p.x, p.y, p.z, turn, p.x, p.y + 0.01, p.z])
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


## where you stand at it, in its own measures, and how the manqal is turned meanwhile
const STANDS := {
	hot = [Vector2(0.45, -0.65), 0.0], gentle = [Vector2(-0.45, -0.65), 0.0], behind = [Vector2(0.30, 0.66), 0.0], end = [Vector2(1.12, 0.0), 0.0],
	turned = [Vector2(0.2, -0.65), 1.3],
}
const DONE := {
	turn = ["", Vector3(0.1, 0.20, -0.25), "down; wait 0.1; drag 0.25 0 0.5; *; drag -0.5 0 0.8; *; up; wait 0.6"],
	take = ["", Vector3(0.0, 0.20, -0.24), "click; wait 0.35; *; wait 0.6; *"],
	lay = ["skewer", Vector3(0.1, 0.2, -0.1), "down; wait 0.3; drag 0.2 0 0.4; *; up; wait 0.8; *"],
	fan = ["fan", Vector3(0.0, 0.17, 0.0), "down; wait 0.5; *; drag 0 0.12 0.12; drag 0 -0.12 0.12; drag 0 0.12 0.12; *; drag 0 -0.12 0.12; drag 0.3 0 0.5; *; up; wait 0.6"],
	coal = ["charcoal", Vector3(0.1, 0.17, 0.0), "down; wait 0.7; *; drag 0.3 0 0.5; drag -0.6 0 0.8; *; up; wait 0.8"],
	light = ["brand", Vector3(0.0, 0.14, 0.0), "down; wait 0.7; *; drag 0.2 0.1 0.5; *; up; wait 0.6"],
	grab = ["flatbread", Vector3(0.0, 0.20, -0.1), "down; wait 0.4; *; drag 0 0.25 0.5; *; drag 0 0.25 0.5; *; up; wait 0.8"],
}


func _manqal() -> void:
	var m: Manqal = main.kitchen.get_node("Manqal")
	var c := main.kitchen.my_cook()
	var home := m.global_transform
	var lower := Transform3D(Basis(), Vector3(-Manqal.OFF, -Manqal.LEGS, 0))
	var only := OS.get_cmdline_user_args()
	for s: String in STANDS:
		if STANDS.keys().any(func(o: String) -> bool: return o in only) and not s in only:
			continue
		m.stand_at(Transform3D(home.basis * Basis(Vector3.UP, STANDS[s][1]), home.origin) * lower)
		var feet := m.global_transform * Vector3(STANDS[s][0].x, 0, STANDS[s][0].y)
		var mid := m.global_transform * Vector3(clampf(STANDS[s][0].x, -0.6, 0.6), 0.2, 0)
		for how: String in DONE:
			if DONE.keys().any(func(o: String) -> bool: return o in only) and not how in only:
				continue
			await _say_all("coals settled; kebab 7 50")
			await _stand(Vector2(feet.x, feet.z), atan2(feet.x - mid.x, feet.z - mid.z), -0.7)
			var on: Vector3 = DONE[how][1] + Vector3(clampf(STANDS[s][0].x, -0.55, 0.55), 0, 0)
			var full := range(Manqal.PLACES).filter(func(i: int) -> bool: return m.slots[i].id >= 0 and not main.kitchen.thing(m.slots[i].id).bare())
			full.sort_custom(func(i: int, o: int) -> bool: return absf(Manqal.slot_x(i) - on.x) < absf(Manqal.slot_x(o) - on.x))
			if how in ["turn", "take", "grab"]:
				on.x = Manqal.slot_x(full[0])
			if DONE[how][0] == "skewer":
				var sk: Skewer = main.kitchen.thing(m.slots[full[0]].id)
				main.kitchen.flat._start_take(sk)
				await _say_all("wait 1.4")
			elif DONE[how][0] != "" and not await _hold(DONE[how][0]):
				print("FAULT %s at %s: could not be taken" % [how, s])
				_faults += 1
				continue
			main.kitchen.flat.look_to(m.global_transform * on)
			await _say_all("wait 0.3")
			var job := main.kitchen.flat.job
			if job != ("turn" if how == "take" else how):
				print("FAULT %s at %s: it says %s %s, in the hands %s %s" % [how, s, job, main.kitchen.flat.over, main.kitchen.flat.hand().held, main.kitchen.flat.other().held])
				_faults += 1
			await _motion("%s-%s" % [how, s], DONE[how][2])
			var it := main.kitchen.flat.hand().held
			if it is Skewer:
				main.kitchen._unhold(main.kitchen.me(), 0)
				m._lay(it.id, m.free_slot(0.0), 0.0)
			await _away()
			await _say_all("wait 0.2")
	m.stand_at(home * lower)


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
