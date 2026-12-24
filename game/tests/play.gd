extends Node
## Plays by itself from a small script and takes pictures, so every change can be looked at.
##   godot res://tests/play.tscn -- OUT_DIR "start; look 0.5 0.6; wait 0.5; shot a"
## Commands: start, title, wait S, at X Y [S] (move the pointer there, 0..1), on NAME [S] (point at a thing), down, up,
##           tilt X Y S, untilt, swap, lift M, lean, yaw A, pitch A, walk X Y S, go X Z (stand there), shot NAME, cam X Y Z TX TY TZ FOV, mycam, say

var main: Main
var out := ""


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	main = Main.new()
	main.name = "Main"
	get_tree().root.add_child.call_deferred(main)
	await get_tree().create_timer(0.3).timeout
	RenderingServer.render_loop_enabled = false            # only draw when a picture is taken
	for c in a[1].split(";"):
		await _do(c.strip_edges())
	get_tree().quit()


func thing(n: String) -> Item:
	var k := int(n.get_slice("#", 1)) if "#" in n else 0
	for it in main.kitchen.items:
		if it.kind == n.get_slice("#", 0):
			if k == 0:
				return it
			k -= 1
	return null


func _do(c: String) -> void:
	var w := c.split(" ", false)
	if w.is_empty():
		return
	var f := main.kitchen.flat
	var s := Vector2(main.view.view.size)
	match w[0]:
		"start":
			main.start()
		"wait":
			await get_tree().create_timer(float(w[1])).timeout
		"at":
			await _move(Vector2(float(w[1]), float(w[2])) * s, float(w[3]) if w.size() > 3 else 0.3)
		"on":
			var it := thing(w[1])
			var spot := Vector3(float(w[3]), float(w[4]), float(w[5])) if w.size() > 5 else Vector3(0, 0.02, 0)
			var from := f.at
			var secs := float(w[2]) if w.size() > 2 else 0.3
			var t := 0.0
			while t < secs + 0.05:
				await get_tree().process_frame
				t += get_process_delta_time()
				f.at = from.lerp(main.kitchen.my_cook().camera.unproject_position(it.global_transform * spot), smoothstep(0.0, 1.0, minf(1.0, t / secs)))
		"down":
			f.grip = true
		"up":
			f.grip = false
		"tilt":
			f.tilting = true
			var to := Vector2(float(w[1]), float(w[2]))
			var from := f.tilt
			var t := 0.0
			while t < float(w[3]):
				await get_tree().process_frame
				t += get_process_delta_time()
				f.tilt = from.lerp(to, minf(1.0, t / float(w[3])))
		"untilt":
			f.tilting = false
		"swap":
			f.swap()
		"lift":
			f.lift = float(w[1])
		"lean":
			main.kitchen.toggle_lean(main.kitchen.my_cook())
		"go":
			var me := main.kitchen.my_cook()
			me.place = Vector2(float(w[1]), float(w[2]))
			me.yaw = me.table_yaw()
		"yaw":
			main.kitchen.my_cook().yaw = float(w[1])
		"pitch":
			main.kitchen.my_cook().pitch = float(w[1])
		"walk":
			f.walk = Vector2(float(w[1]), float(w[2]))
			await get_tree().create_timer(float(w[3])).timeout
			f.walk = Vector2.ZERO
		"cam":
			main.title_cam.fov = float(w[7])
			main.set_process(false)
			main.title_cam.make_current()
			main.view.use_camera(main.title_cam)
			main.title_cam.look_at_from_position(Vector3(float(w[1]), float(w[2]), float(w[3])), Vector3(float(w[4]), float(w[5]), float(w[6])))
		"mycam":
			main.set_process(true)
			main.kitchen.my_cook().camera.make_current()
			main.view.use_camera(main.kitchen.my_cook().camera)
		"shot":
			RenderingServer.render_loop_enabled = true
			for i in 2:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out.path_join(w[1] + ".png"))
			RenderingServer.render_loop_enabled = false
		"hold":
			var h := f.hand()
			print("held up ", snappedf(h.held.global_basis.y.y, 0.01) if h.held else 9.0, " tilt ", f._tilt, f.tilt, " aim ", h.aim.origin.snappedf(0.001), " at ", h.held.global_position.snappedf(0.001) if h.held else "", " wanted up ", snappedf(h.held.wanted().basis.y.y, 0.01) if h.held else 0.0)
		"say":
			for it in main.kitchen.items:
				print(it.id, " ", it.kind, " ", it.global_position.snappedf(0.001), " up ", snappedf(it.global_basis.y.y, 0.01), " v ", snappedf(it.linear_velocity.length(), 0.01), " held ", it.holders.size(), " boss ", it.boss)
			print("cook ", main.kitchen.cooks.keys(), " state ", f.state if f else -1, " fps ", Engine.get_frames_per_second())


func _move(to: Vector2, secs: float) -> void:
	var f := main.kitchen.flat
	var from := f.at
	var t := 0.0
	while t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()
		var e := smoothstep(0.0, 1.0, minf(1.0, t / secs))
		f.at = from.lerp(to, e)
	f.at = to
