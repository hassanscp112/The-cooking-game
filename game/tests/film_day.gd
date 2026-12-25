extends Node
## Films a whole day passing:   godot --rendering-method gl_compatibility --write-movie OUT.avi --fixed-fps 30 --resolution 1280x720 res://tests/film_day.tscn -- camp 16 5 24
## camp or cook (from the road, or through the cook's eyes), how many seconds, from which hour, how many hours. The first second is black.
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	RenderingServer.render_loop_enabled = false
	var main := Main.new()
	get_tree().root.add_child.call_deferred(main)
	for i in 6: await get_tree().process_frame
	main.start()
	main.hud.visible = false
	var day: Day = main.kitchen.get_node("Day")
	var g: Guests = main.kitchen.get_node("Guests")
	day.set_to(float(a[2]))
	if a[0] == "camp":
		for i in 3:
			var k := g.call_one()
			await get_tree().process_frame
			var t: Traveler = g.who[k]
			t.new_run()
			t.skip_to(t.spot, t.yaw, true, "")
			t.wait_here()
	main.set_process(false)
	main.kitchen.my_cook().place = Vector2(0, -1.25)
	var cam := main.title_cam
	cam.make_current()
	main.view.use_camera(cam)
	for i in 30: await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	var secs := float(a[1])
	var t := 0.0
	while t < secs:
		var f := t / secs
		day.set_to(float(a[2]) + float(a[3]) * f)
		Sfx.hold("fire", "fire", Clearing.FIRE + Vector3(0, 0.3, 0), 1.0, 2.6)
		Sfx.hold("wind", "wind", cam.global_position + Vector3(0, 1.5, 0), 0.8)
		if a[0] == "camp":
			cam.fov = 66
			cam.look_at_from_position(Vector3(-4.9 + 1.2 * f, 1.75, 8.2 - 0.5 * f), Vector3(1.6, 1.55, 2.6 - 0.8 * f))
		else:
			cam.fov = 74
			cam.look_at_from_position(Vector3(-0.12 + 0.24 * f, 1.64, -1.02), Vector3(0.2, 1.17, 3))
		await get_tree().process_frame
		t += 1.0 / 30.0
	get_tree().quit()
