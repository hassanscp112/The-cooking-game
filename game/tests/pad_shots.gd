extends "res://tests/pad.gd"
## Pictures of everything a controller changes on the screen, into the folder OUT:
##   OUT=/tmp/pad xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-method gl_compatibility --resolution 1280x720 --fixed-fps 30 res://tests/pad_shots.tscn [-- _pages _cooks _kinds]

var out := OS.get_environment("OUT") if OS.has_environment("OUT") else "user://pad"


func tests() -> Array[Callable]:
	return [_pages, _cooks, _kinds, _writes]


func snap(title: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out)
	get_viewport().get_texture().get_image().save_png(out.path_join(title + ".png"))
	print("       ", title)


func _pages() -> void:
	await tap(JOY_BUTTON_Y)
	var b := main.hud.board
	await tap(JOY_BUTTON_START)
	await wait(0.6)
	await snap("slate")
	for p: String in ["controls", "settings", "comfort"]:
		b.show_page(p, c.camera)
		await wait(0.6)
		await snap(p)
	await _writes()


func _writes() -> void:
	await tap(JOY_BUTTON_Y)
	var b := main.hud.board
	b.show_page("join", c.camera)
	await wait(0.6)
	b.point_first()
	await wait(0.1)
	await tap(JOY_BUTTON_A)
	await wait(0.4)
	await snap("number")
	await tap(JOY_BUTTON_B)
	b.show_page("settings", c.camera)
	await wait(0.4)
	for l in b._lines:
		if l is LineEdit:
			l.grab_focus()
	await tap(JOY_BUTTON_A)
	await wait(0.4)
	await snap("letters")
	await tap(JOY_BUTTON_START)
	await wait(0.2)
	b.put_away()
	await wait(0.3)


## a carrot that is meant, in a hand, and what the hands are told at their work
func _cooks() -> void:
	Settings.put("names", true)
	f.done = {}
	var jug := nearest("jug")
	await before(jug)
	await human(func() -> Vector3: return jug.global_transform * jug.shapes_middle(), at_it.bind(jug))
	await wait(0.4)
	await snap("sees")
	await squeeze(0)
	await wait(1.0)
	await snap("holds")
	var pot := the_pot()
	await human(func() -> Vector3: return Vector3(pot.global_position.x, k.rim_of(pot), pot.global_position.z), func() -> bool: return f._job != null or f.job == "pour")
	await wait(0.6)
	await snap("pour")
	await tap(JOY_BUTTON_B)
	await wait(0.8)
	var ladle := nearest("ladle")
	k.grab(c.hands[0], ladle, Grips.best(ladle.card, 1.0, Vector3(0.12, 0.1, 0), Vector3(0, 0, 1)))
	await human(func() -> Vector3: return pot.global_position + Vector3.UP * 0.10, at_job.bind("stir"))
	await wait(0.5)
	await snap("stir")
	await tap(JOY_BUTTON_B)
	await wait(0.8)
	var knife := nearest("knife")
	await before(knife)
	await takes(0, knife)
	var board := thing("board")
	await stand(board.global_position.x, Kitchen.TABLE.y * -0.5 - 0.55, board.global_position)
	await wait(0.6)
	await snap("cut")


## the same page with the buttons of every maker
func _kinds() -> void:
	await tap(JOY_BUTTON_Y)
	var b := main.hud.board
	for kind: String in ["box", "play", "nin"]:
		PadInput.kind = kind
		b.show_page("controls", c.camera)
		await wait(0.6)
		await snap("controls_" + kind)
	b.put_away()
