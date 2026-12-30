extends Node
## All lands on one map (lands/realm.gd), looked at.
##   godot res://tests/world.tscn -- OUT_DIR "hour 15; at snow 0 200 180 0; shot a; ..."
## at LAND X Z TURN [PITCH] [HIGH]: X and Z as that land counts them, TURN 0 looks north, 90 east.  road N FROM TURN: on road N, so many metres along it.
## film SECONDS N FROM TO: along a road.  fly SECONDS LAND X Z TURN PITCH HIGH.  walk N FROM TO SPEED: goes there as fast as the game would, and says how long the frames took.

var view := PixelView.new()
var world := Node3D.new()
var cam := Camera3D.new()
var realm := Realm.new("world")
var to := ""


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var a := OS.get_cmdline_user_args()
	to = a[0]
	add_child(view)
	view.view.add_child(world)
	realm.ink = view.ink.material_override
	world.add_child(cam)
	cam.near = 0.05
	cam.far = 5000.0
	cam.fov = 64.0
	cam.make_current()
	view.use_camera(cam)
	var t := Time.get_ticks_msec()
	world.add_child(realm)
	print("WORLD up after %d ms" % (Time.get_ticks_msec() - t))
	for c in " ".join(a.slice(1)).split(";"):
		var w := c.strip_edges().split(" ", false)
		if w.size():
			await act(w)
	get_tree().quit()


func _look(p: Vector3, turn: float, pitch: float) -> void:
	cam.global_transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(pitch), -deg_to_rad(turn), 0.0)), p)


func _on(road: Array, m: float) -> Array:
	var i := clampi(int(m / 8.0), 0, road.size() - 2)
	var f := clampf(m / 8.0 - i, 0.0, 1.0)
	var a := Vector3(road[i][0], 0, road[i][1])
	var b := Vector3(road[i + 1][0], 0, road[i + 1][1])
	return [a.lerp(b, f), rad_to_deg(atan2(b.x - a.x, -(b.z - a.z)))]


func act(w: PackedStringArray) -> void:
	match w[0]:
		"hour":
			realm.show_hour(float(w[1]))
		"at":
			var o: Vector3 = realm.each[w[1]].at
			var p := Vector3(o.x + float(w[2]), 0, o.z + float(w[3]))
			realm.arrive(p)
			p.y = realm.floor_at(p.x, p.z) + (float(w[6]) if w.size() > 6 else 1.65)
			_look(p, float(w[4]), float(w[5]) if w.size() > 5 else 0.0)
		"road":
			var r: Array = realm.told.roads[int(w[1])]
			var o := _on(r, float(w[2]))
			realm.arrive(o[0])
			_look(o[0] + Vector3.UP * (realm.floor_at(o[0].x, o[0].z) + 1.65), o[1] + float(w[3]), 0.0)
		"shot":
			for k in 4:
				await get_tree().process_frame
			RenderingServer.render_loop_enabled = true
			for k in 3:
				await RenderingServer.frame_post_draw
			RenderingServer.render_loop_enabled = false
			get_viewport().get_texture().get_image().save_png(to.path_join(w[1] + ".png"))
			var v := view.view.get_viewport_rid()
			print("SHOT %s at %s: %d draws, %d triangles, up: %s, light %s" % [w[1], cam.global_position.round(), RenderingServer.viewport_get_render_info(v, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
					RenderingServer.viewport_get_render_info(v, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME), realm.plots.values().map(func(p: Plot) -> String: return p.which if p is Stay else String(p.name)), realm._mix])
		"film":
			RenderingServer.render_loop_enabled = true
			var many := int(float(w[1]) * 30.0)
			var r: Array = realm.told.roads[int(w[2])]
			print("FILM ", Engine.get_frames_drawn(), " ", many)
			for i in many:
				var m := lerpf(float(w[3]), float(w[4]), float(i) / many)
				var back := float(w[4]) < float(w[3])
				var p: Vector3 = _on(r, m)[0]
				var q: Vector3 = _on(r, m + (-24.0 if back else 24.0))[0]
				p.y = 1.65
				for k in 5:
					var g: Vector3 = _on(r, m + k - 2.0)[0]
					p.y += realm.floor_at(g.x, g.z) / 5.0
				q.y = realm.floor_at(q.x, q.z) + 2.4
				cam.look_at_from_position(p, q)
				await get_tree().process_frame
			RenderingServer.render_loop_enabled = false
		"walk":
			var r: Array = realm.told.roads[int(w[1])]
			var m := float(w[2])
			var times := []
			while m < float(w[3]):
				var o := _on(r, m)
				_look(o[0] + Vector3.UP * (realm.floor_at(o[0].x, o[0].z) + 1.65), o[1], 0.0)
				var t := Time.get_ticks_usec()
				await get_tree().process_frame
				t = Time.get_ticks_usec() - t
				times.append([t / 1000.0, snappedf(m, 1.0)])
				m += float(w[4]) * maxf(t / 1e6, 1.0 / 60.0)
				if t < 16000:
					OS.delay_usec(16000 - t)
			times.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
			print("WALK %d frames, middle %.1f ms, 99 of 100 under %.1f ms, longest %s" % [times.size(), times[times.size() / 2][0], times[times.size() / 100][0], times.slice(0, 6)])
