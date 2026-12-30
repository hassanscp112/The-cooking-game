extends Node
## The lands without the kitchen, in the game's own small picture with its ink lines.
##   godot res://tests/lands.tscn -- LAND OUT_DIR "hour 17; cam X Y Z TX TY TZ FOV; shot name; ..."
## cam: Y and TY count from the ground when written as +1.6. set SHADER_NAME VALUE changes a number of all paints. plain: without the small picture.
## walk SECONDS FROM TO HIGH: along the land's way, from one metre of it to another.  cross LAND FROM_Z TO_Z: the light turns into the other land's on the way there.
## cost STEP: what one sees along the way costs, ahead and to both sides, every STEP metres of it: the least, the middle and the most, and where that was.
## missing STEP: the same places, each once as the game draws it (sorted a moment ago, from as far beside it as it may be, and 7 degrees) and once with nothing left out: how many dots differ.
## cart X Z DEGREES, horse X Z DEGREES, who KIND X Z DEGREES: to see how big it all is.  load: what this view costs.

var view := PixelView.new()
var world := Node3D.new()
var cam := Camera3D.new()
var land: Land
var to := ""
var hour := 12.0
var _to := Vector3.ZERO
var _fire: Hearth
var _cross := []


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var a := OS.get_cmdline_user_args()
	to = a[1]
	add_child(view)
	view.view.add_child(world)
	land = Land.of(a[0])
	land.ink = view.ink.material_override
	world.add_child(land)
	world.add_child(cam)
	cam.near = 0.05
	cam.far = 5000.0
	cam.make_current()
	view.use_camera(cam)
	await get_tree().process_frame
	for c in " ".join(a.slice(2)).split(";"):
		var w := c.strip_edges().split(" ", false)
		if w.size():
			await act(w)
	get_tree().quit()


func _walk(w: PackedStringArray) -> void:
	var c := Curve3D.new()
	c.bake_interval = 1.0
	for p in land.line:
		c.add_point(Vector3(p.x, 0.0, p.z))
	var many := int(float(w[1]) * 30.0)
	RenderingServer.render_loop_enabled = true
	print("FILM ", Engine.get_frames_drawn(), " ", many)
	for i in many:
		var on := lerpf(float(w[2]), float(w[3]), float(i) / maxf(many - 1, 1.0))
		var p := c.sample_baked(on) * 0.5 + (c.sample_baked(on - 3.0) + c.sample_baked(on + 3.0)) * 0.25
		_to = c.sample_baked(on + 26.0) * 0.6 + c.sample_baked(on + 40.0) * 0.4
		for k in 9:
			var q := c.sample_baked(on + k * 0.5 - 2.0)
			p.y += (land.floor_at(q.x, q.z) + float(w[4])) / 9.0
			q = c.sample_baked(on + 18.0 + k * 4.0)
			_to.y += (land.floor_at(q.x, q.z) + float(w[4]) + 0.6) / 9.0
		cam.look_at_from_position(p, _to)
		if _cross:
			land.lean(_cross[1], inverse_lerp(float(_cross[2]), float(_cross[3]), p.z))
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = false


func _fly(w: PackedStringArray) -> void:
	RenderingServer.render_loop_enabled = true
	var a := cam.global_position
	var b := Vector3(float(w[2]), up(w[3], float(w[2]), float(w[4])), float(w[4]))
	var ta := _to
	var tb := Vector3(float(w[5]), up(w[6], float(w[5]), float(w[7])), float(w[7]))
	var fa := cam.fov
	var ha := hour
	var hb := float(w[9]) if w.size() > 9 else hour
	var walks: bool = w[3].begins_with("+")
	var high := float(w[3]) if walks else 0.0
	var from_high := a.y - land.floor_at(a.x, a.z)
	var many := int(float(w[1]) * 30.0)
	print("FILM ", Engine.get_frames_drawn(), " ", many)
	for i in many:
		var f := float(i) / maxf(many - 1, 1.0)
		var e := smoothstep(0.0, 1.0, f) * 0.6 + f * 0.4
		var p := a.lerp(b, e)
		if walks:
			var y := 0.0
			for k in 5:                                        # not every small bump of the snow
				y += land.floor_at(p.x + [0.0, 0.7, -0.7, 0.0, 0.0][k], p.z + [0.0, 0.0, 0.0, 0.7, -0.7][k]) * 0.2
			p.y = y + lerpf(from_high, high, e)
		_to = ta.lerp(tb, e)
		cam.fov = lerpf(fa, float(w[8]), e)
		cam.look_at_from_position(p, _to)
		if hb != ha:
			hour = lerpf(ha, hb, f)
			land.show_hour(hour)
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = false


func _cost(step: float) -> void:
	var c := Curve3D.new()
	for p in land.line:
		c.add_point(p)
	var got := []
	cam.fov = 64.0
	var on := 4.0
	while on < c.get_baked_length() - 12.0:
		var p := c.sample_baked(on)
		var way := (c.sample_baked(on + 10.0) - p) * Vector3(1, 0, 1)
		if maxf(absf(p.x), absf(p.z)) < Land.NEAR * 0.5 - 4.0 or land is Country:
			for turn: float in [0.0, 90.0, -90.0]:
				p.y = land.floor_at(p.x, p.z) + 1.65
				_to = p + way.normalized().rotated(Vector3.UP, deg_to_rad(turn)) * 20.0 + Vector3(0, 1.5, 0)
				if land is Country:
					(land as Country).arrive(p)
				cam.look_at_from_position(p, _to)
				for i in 3:
					await get_tree().process_frame
				RenderingServer.render_loop_enabled = true
				for i in 2:
					await RenderingServer.frame_post_draw
				RenderingServer.render_loop_enabled = false
				var n := _load().replace(",", "").split(" ", false)
				var draws := int(n[1]) + (int(n[8]) if n.size() > 8 else 0)
				var tris := int(n[3]) + (int(n[10]) if n.size() > 10 else 0)
				got.append([tris, draws, "%d %d, turned %d" % [p.x, p.z, turn]])
		on += step
	got.sort()
	var d := got.map(func(a: Array) -> int: return a[1])
	d.sort()
	print("COST ", got.size(), " views, with the water: triangles ", got[0][0], " / ", got[got.size() / 2][0], " / ", got[-1][0], " (at ", got[-1][2], "), draws ", d[0], " / ", d[d.size() / 2], " / ", d[-1])


func _missing(step: float) -> void:
	var c := Curve3D.new()
	for p in land.line:
		c.add_point(p)
	Engine.time_scale = 0.0                                  # no wind
	cam.fov = 64.0
	seed(7)
	var views := 0
	var bad := []
	var on := 4.0
	while on < c.get_baked_length() - 12.0:
		var p := c.sample_baked(on)
		var way := (c.sample_baked(on + 10.0) - p) * Vector3(1, 0, 1)
		on += step
		if maxf(absf(p.x), absf(p.z)) >= Land.NEAR * 0.5 - 4.0 and not land is Country:
			continue
		for turn: float in [0.0, 90.0, 180.0, -90.0]:
			p.y = land.floor_at(p.x, p.z) + [1.65, 1.65, 6.0][randi() % 3]
			var up_down: float = [0.0, 0.0, 0.45, -0.3, -0.6][randi() % 5]
			if land is Country:
				(land as Country).arrive(p)
			var b := Basis.from_euler(Vector3(up_down, atan2(-way.x, -way.z) + deg_to_rad(turn), 0.0))
			var aside := Vector3(randf() - 0.5, 0.0, randf() - 0.5).normalized() * Throng.SLACK * 0.96      # the same for both, or some trees are of another fineness
			var turned := Basis(Vector3.UP, 0.12 * signf(randf() - 0.5)) * b
			var shots: Array[Image] = []
			for whole: bool in [false, true]:
				Throng.whole = whole
				cam.global_transform = Transform3D(turned, p + aside)
				for i in 3:
					await get_tree().process_frame
				for t: Throng in world.find_children("*", "Throng", true, false):
					t._at = Vector3.INF
					t.see(land.eye())
				cam.global_transform = Transform3D(b, p)
				for i in 2:
					await get_tree().process_frame
				RenderingServer.render_loop_enabled = true
				for i in 5:                                  # a picture in the water comes a frame later
					await RenderingServer.frame_post_draw
				RenderingServer.render_loop_enabled = false
				shots.append(get_viewport().get_texture().get_image())
			var n := 0
			for y in range(0, shots[0].get_height()):
				for x in range(0, shots[0].get_width()):
					var d := shots[0].get_pixel(x, y) - shots[1].get_pixel(x, y)
					n += int(absf(d.r) + absf(d.g) + absf(d.b) > 0.35)      # less than that is only how the computer rounds: single dots on trees that are in both
			views += 1
			if n:
				bad.append([n, "%d %d, turned %d, up %.2f, high %.1f" % [p.x, p.z, turn, up_down, p.y - land.floor_at(p.x, p.z)]])
				shots[0].save_png(to.path_join("missing%d_a.png" % bad.size()))
				shots[1].save_png(to.path_join("missing%d_b.png" % bad.size()))
	bad.sort()
	bad.reverse()
	Throng.whole = false
	Engine.time_scale = 1.0
	print("MISSING in ", bad.size(), " of ", views, " views ", bad.slice(0, 6))


func up(s: String, x: float, z: float) -> float:
	return land.floor_at(x, z) + float(s) if s.begins_with("+") else float(s)


func act(w: PackedStringArray) -> void:
	match w[0]:
		"hour":
			hour = float(w[1])
			land.show_hour(hour)
		"cam":
			var x := float(w[1])
			var z := float(w[3])
			var tx := float(w[4])
			var tz := float(w[6])
			cam.fov = float(w[7]) if w.size() > 7 else 62.0
			_to = Vector3(tx, up(w[5], tx, tz), tz)
			if land is Country:
				(land as Country).arrive(Vector3(x, 0, z))
				_to.y = up(w[5], tx, tz)
			cam.look_at_from_position(Vector3(x, up(w[2], x, z), z), _to)
		"set":
			for m in land._all:
				m.set_shader_parameter(w[1], float(w[2]))
		"cart":
			var n := Node3D.new()
			for p: Node3D in load("res://world/thin_cart.gd").look():
				n.add_child(p)
			world.add_child(n)
			_put(n, w, 1, 1.4)
			_seen_in_ice(n)
		"horse":
			var h: Node3D = load("res://horse/horse.gd").new(3)
			h.ground = func(p: Vector3) -> float: return land.floor_at(p.x, p.z)
			world.add_child(h)
			h.dress("brown")
			h.stand_at(Vector3(float(w[1]), 0, float(w[2])), deg_to_rad(float(w[3])))
			_seen_in_ice(h)
		"who":
			var f: Node3D = load("res://travelers/figure.gd").build(w[1])
			world.add_child(f)
			_put(f, w, 2, 0.0)
			_seen_in_ice(f)
		"fire":
			_fire = Hearth.new()
			_fire.small = w.size() < 4
			_fire.wide = 1.5
			world.add_child(_fire)
			_fire.position = Vector3(float(w[1]), land.floor_at(float(w[1]), float(w[2])), float(w[2]))
			if _fire._smoke:
				_fire._smoke.visible = false
			land.fire(_fire.position + Vector3(0, 0.55, 0), Vector3(2.6, 1.25, 0.42))
			var lamp := OmniLight3D.new()
			lamp.light_color = Color(1.0, 0.62, 0.30)
			lamp.light_energy = 2.2
			lamp.omni_range = 9.0
			lamp.position.y = 0.7
			_fire.add_child(lamp)
			_seen_in_ice(_fire)
		"weather":                                             # weather SNOWING BLOWS
			land.own.snowing = float(w[1])
			land.own.blows = float(w[2])
			land.show_hour(hour)
		"own":                                                 # own NAME VALUE: a number of the land's own script (wind, storm, rain)
			land.own.set(w[1], float(w[2]))
			land.show_hour(hour)
		"reach":                                               # reach FROM TO: what ends at FROM metres ends at TO, to compare two finenesses of the same trees
			for c: Throng in land.crowds:
				for i in c._until.size():
					if is_equal_approx(c._until[i], float(w[1])):
						c._until[i] = float(w[2])
				c._at = Vector3.INF
		"lean":                                                # lean LAND MUCH: the light on the way to another land
			land.lean(w[1], float(w[2]))
		"come":                                                # come METRES: from how far away squares are fetched. Those that are there go
			for p: Plot in land.plots.values():
				if p.there:
					land.hides(p)
				p.free()
			land.plots.clear()
			land.come = float(w[1])
			land._seen = Vector3.INF
		"cross":
			_cross = Array(w)
		"walk":
			await _walk(w)
		"fly":                                                 # fly SECONDS X Y Z TX TY TZ FOV [HOUR]: from where the eye is now
			await _fly(w)
		"missing":
			await _missing(float(w[1]))
		"cost":
			await _cost(float(w[1]))
		"shot", "load":
			for i in 3:
				await get_tree().process_frame
			RenderingServer.render_loop_enabled = true
			for i in 3:
				await RenderingServer.frame_post_draw
			if w[0] == "shot":
				get_viewport().get_texture().get_image().save_png(to.path_join(w[1] + ".png"))
				print(w[1], " ", _load())
			RenderingServer.render_loop_enabled = false


func _seen_in_ice(n: Node) -> void:
	for m: Node in n.find_children("*", "VisualInstance3D", true, false):
		m.layers |= Mirror.LAYER


func _load() -> String:
	var v := view.view.get_viewport_rid()
	var out := "draws %d triangles %d" % [RenderingServer.viewport_get_render_info(v, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(v, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)]
	if land.glass and land.glass.render_target_update_mode != SubViewport.UPDATE_DISABLED:      # (a mirror that is off keeps its last numbers)
		v = land.glass.get_viewport_rid()
		out += ", in the water: draws %d triangles %d" % [RenderingServer.viewport_get_render_info(v, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(v, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)]
	return out


## on the ground, leaning as it does
func _put(n: Node3D, w: PackedStringArray, from: int, long: float) -> void:
	var x := float(w[from])
	var z := float(w[from + 1])
	var b := Basis(Vector3.UP, deg_to_rad(float(w[from + 2])))
	var y := land.floor_at(x, z)
	if long > 0.0:
		var f := -b.z * long
		var r := b.x * long * 0.6
		var ahead := Vector3(f.x * 2, land.ground(x + f.x, z + f.z) - land.ground(x - f.x, z - f.z), f.z * 2).normalized()
		var side := Vector3(r.x * 2, land.ground(x + r.x, z + r.z) - land.ground(x - r.x, z - r.z), r.z * 2).normalized()
		b = Basis(side, side.cross(-ahead).normalized() * -1.0 if side.cross(-ahead).y < 0 else side.cross(-ahead).normalized(), -ahead).orthonormalized()
	n.global_transform = Transform3D(b, Vector3(x, y, z))
