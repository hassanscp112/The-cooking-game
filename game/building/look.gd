extends Control
## Pictures of the house corner in the first forest's light.
##   godot --resolution 1280x720 res://building/look.tscn -- OUT_DIR "bare; hour 11; long 4.3 3.6; tall 2.2; cam X Y Z TOX TOY TOZ FOV; shot NAME; ..."
## cam: in the house's own measures. `bare`: without the forest round it, much quicker. `done T`: the work as far as that turn.
var pix := PixelView.new()
var wood := ForestFloor.new()
var cam := Camera3D.new()
var house := House.new()
var bare := false
var clearing: HouseClearing
const PLACE := Vector2(24.5, -51.0)
const YAW := 2.50


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(pix)
	pix.view.add_child(wood)
	pix.view.add_child(house)
	pix.view.add_child(cam)
	cam.near = 0.05
	cam.far = 320.0
	cam.current = true
	pix.use_camera(cam)
	(pix.ink.material_override as ShaderMaterial).shader = preload("res://great/floor/ink.gdshader")
	wood.tell(pix.ink.material_override)
	RenderingServer.render_loop_enabled = false
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	house.dress(wood.tell, ForestFloor.picture("ground_3"))
	house.stand(PLACE, YAW, wood.high)
	var a := OS.get_cmdline_user_args()
	for w: String in a[1].split(";"):
		await _do(w.strip_edges().split(" ", false), a[0])
	get_tree().quit()


func _do(w: PackedStringArray, out: String) -> void:
	if w.is_empty():
		return
	match w[0]:
		"bare":
			bare = true
			var g := MeshInstance3D.new()
			var m := PlaneMesh.new()
			m.size = Vector2(80, 80)
			m.subdivide_depth = 159
			m.subdivide_width = 159
			var a := m.get_mesh_arrays()
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for i in v.size():
				v[i].y = wood.high(Vector2(v[i].x + PLACE.x, v[i].z + PLACE.y))
			a[Mesh.ARRAY_VERTEX] = v
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			g.mesh = am
			g.position = Vector3(PLACE.x, 0, PLACE.y)
			var s := StandardMaterial3D.new()
			s.albedo_color = Color(0.25, 0.2, 0.13)
			s.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			g.material_override = s
			pix.view.add_child(g)
		"hour":
			wood.hour = float(w[1])
			wood.show_hour()
		"set":
			wood.set(w[1], float(w[2]))
			wood.show_hour()
		"long":
			house.plan.long = [float(w[1]), float(w[2])] as Array[float]
		"tall":
			house.plan.tall = float(w[1])
		"open":
			house.plan.open = [int(w[1]), int(w[2])]
		"seed":
			house.plan.seed = int(w[1])
		"done":
			house.done = float(w[1])
		"cam":
			cam.fov = float(w[7])
			cam.look_at_from_position(house.transform * Vector3(float(w[1]), float(w[2]), float(w[3])), house.transform * Vector3(float(w[4]), float(w[5]), float(w[6])))
		"shot":
			var t := Time.get_ticks_usec()
			house.build()
			print("built in ", (Time.get_ticks_usec() - t) / 1000, " ms ", house.took)
			house.took = {}
			if not bare:
				wood.see(cam, true)
				if clearing == null:
					clearing = HouseClearing.new(wood, house)
				clearing.tidy()
			RenderingServer.render_loop_enabled = true
			for i in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out.path_join(w[1] + ".png"))
			RenderingServer.render_loop_enabled = false
