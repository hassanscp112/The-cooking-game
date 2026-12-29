extends Node
## The lands without the kitchen, in the game's own small picture with its ink lines.
##   godot res://tests/lands.tscn -- LAND OUT_DIR "hour 17; cam X Y Z TX TY TZ FOV; shot name; ..."
## cam: Y and TY count from the ground when written as +1.6. set SHADER_NAME VALUE changes a number of all paints. plain: without the small picture.
## cart X Z DEGREES, horse X Z DEGREES, who KIND X Z DEGREES: to see how big it all is.  load: what this view costs.

var view := PixelView.new()
var world := Node3D.new()
var cam := Camera3D.new()
var land: Land
var to := ""


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var a := OS.get_cmdline_user_args()
	to = a[1]
	add_child(view)
	view.view.add_child(world)
	land = Land.new(a[0])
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


func up(s: String, x: float, z: float) -> float:
	return land.ground(x, z) + float(s) if s.begins_with("+") else float(s)


func act(w: PackedStringArray) -> void:
	match w[0]:
		"hour":
			land.show_hour(float(w[1]))
		"cam":
			var x := float(w[1])
			var z := float(w[3])
			var tx := float(w[4])
			var tz := float(w[6])
			cam.fov = float(w[7]) if w.size() > 7 else 62.0
			cam.look_at_from_position(Vector3(x, up(w[2], x, z), z), Vector3(tx, up(w[5], tx, tz), tz))
		"set":
			for m in land._all:
				m.set_shader_parameter(w[1], float(w[2]))
		"cart":
			var n := Node3D.new()
			for p: Node3D in load("res://world/thin_cart.gd").look():
				n.add_child(p)
			world.add_child(n)
			_put(n, w, 1, 1.4)
		"horse":
			var h: Node3D = load("res://horse/horse.gd").new(3)
			h.ground = func(p: Vector3) -> float: return land.ground(p.x, p.z)
			world.add_child(h)
			h.dress("brown")
			h.stand_at(Vector3(float(w[1]), 0, float(w[2])), deg_to_rad(float(w[3])))
		"who":
			var f: Node3D = load("res://travelers/figure.gd").build(w[1])
			world.add_child(f)
			_put(f, w, 2, 0.0)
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


func _load() -> String:
	var v := view.view.get_viewport_rid()
	var out := "draws %d triangles %d" % [RenderingServer.viewport_get_render_info(v, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(v, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)]
	if land.glass:
		v = land.glass.get_viewport_rid()
		out += ", in the water: draws %d triangles %d" % [RenderingServer.viewport_get_render_info(v, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(v, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)]
	return out


## on the ground, leaning as it does
func _put(n: Node3D, w: PackedStringArray, from: int, long: float) -> void:
	var x := float(w[from])
	var z := float(w[from + 1])
	var b := Basis(Vector3.UP, deg_to_rad(float(w[from + 2])))
	var y := land.ground(x, z)
	if long > 0.0:
		var f := -b.z * long
		var r := b.x * long * 0.6
		var ahead := Vector3(f.x * 2, land.ground(x + f.x, z + f.z) - land.ground(x - f.x, z - f.z), f.z * 2).normalized()
		var side := Vector3(r.x * 2, land.ground(x + r.x, z + r.z) - land.ground(x - r.x, z - r.z), r.z * 2).normalized()
		b = Basis(side, side.cross(-ahead).normalized() * -1.0 if side.cross(-ahead).y < 0 else side.cross(-ahead).normalized(), -ahead).orthonormalized()
	n.global_transform = Transform3D(b, Vector3(x, y, z))
