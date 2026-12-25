extends Node
## Films the pond through a day:   godot --rendering-method gl_compatibility --write-movie OUT.avi --fixed-fps 30 --resolution 1280x720 res://tests/film_pond.tscn -- mist day sunset night
## one slow shot for each word, in that order. The first second is black.
const SHOTS := {                                             # hour, seconds, the eye from and to, what it looks at from and to, how wide
	"mist": [6.75, 6.0, Vector3(-14.4, 1.9, 1.6), Vector3(-15.6, 1.7, 1.0), Vector3(-30, 0.1, -4.6), Vector3(-31, 0.3, -4.6), 62],
	"day": [11.0, 7.0, Vector3(-15.4, 1.3, 1.9), Vector3(-18.6, 0.75, 1.7), Vector3(-19.5, -0.6, 0.6), Vector3(-26.5, -0.5, 2.6), 60],
	"lilies": [14.0, 6.0, Vector3(-24.6, 0.35, 1.2), Vector3(-25.0, 0.15, 2.0), Vector3(-26.4, -0.5, 3.6), Vector3(-27.2, -0.3, 4.6), 55],
	"sunset": [18.45, 8.0, Vector3(-20.9, 1.35, -2.95), Vector3(-21.3, 0.95, -3.0), Vector3(-40, 0.6, 4.2), Vector3(-40, 0.5, 5.0), 64],
	"night": [21.6, 7.0, Vector3(-39.6, 1.3, 4.6), Vector3(-39.0, 1.0, 4.0), Vector3(-26, 0.6, -10.5), Vector3(-26, 0.9, -10.5), 64],
}


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var main := Main.new()
	get_tree().root.add_child.call_deferred(main)
	for i in 6: await get_tree().process_frame
	main.start()
	main.hud.visible = false
	var day: Day = main.kitchen.get_node("Day")
	main.set_process(false)
	main.kitchen.my_cook().place = Vector2(0, -1.25)
	var cam := main.title_cam
	cam.make_current()
	main.view.use_camera(cam)
	var water: Water = get_tree().get_first_node_in_group("water")
	for i in 30: await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	for what: String in OS.get_cmdline_user_args():
		var s: Array = SHOTS[what]
		var n := int(s[1] * 30)
		for i in n:
			var f := float(i) / n
			f = f * 0.6 + smoothstep(0.0, 1.0, f) * 0.4
			day.set_to(s[0])
			cam.fov = s[6]
			cam.look_at_from_position((s[2] as Vector3).lerp(s[3], f), (s[4] as Vector3).lerp(s[5], f))
			if i % 80 == 40:                                 # a fish touches the surface
				var to: Vector3 = (s[4] as Vector3).lerp(s[5], f)
				var on := cam.global_position.lerp(to, 0.42)
				water.touched(Vector3(on.x + 0.8 * sin(i), -0.5, on.z), 0.55)
			await get_tree().process_frame
	get_tree().quit()
