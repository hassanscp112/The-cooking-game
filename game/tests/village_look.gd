extends Node3D
## Looks at the village without the kitchen: quick, and as sharp as one likes.
##   godot res://tests/village_look.tscn -- OUT_DIR "hour 15; clear; cam X Y Z TX TY TZ FOV; shot a; top X Z WIDE [CUT]; shot b" [plain]

var place := Clearing.new()
var cam := Camera3D.new()


func _ready() -> void:
	RenderingServer.render_loop_enabled = false               # a picture is only drawn when it is kept
	var a := OS.get_cmdline_user_args()
	add_child(place)
	add_child(cam)
	cam.far = 360.0
	cam.make_current()
	for c in a[1].split(";"):
		var w := c.strip_edges().split(" ", false)
		if w.is_empty():
			continue
		match w[0]:
			"hour":
				Day.hour = float(w[1])
				place.night.show_hour()
				if not place.night.is_processing():
					_no_haze()
			"clear":
				place.night.clear_air()
				for n: GeometryInstance3D in place.find_children("*", "GeometryInstance3D", true, false):
					n.visibility_range_end = 0.0
				for v: Village in place.find_children("*", "Village", true, false):
					v.set_process(false)
					for n: String in v._plugs:
						v._plugs[n].visible = false
				for t: Trees in place.find_children("*", "Trees", true, false):
					t.far = 200.0
			"swap":                                             # swap FILE.glb: pieces just built, without importing the whole village anew
				_swap(w[1])
			"hide":
				for n: Node3D in place.find_children(w[1], "", true, false):
					n.visible = false
			"cam":
				cam.projection = Camera3D.PROJECTION_PERSPECTIVE
				cam.fov = float(w[7])
				cam.near = 0.05
				cam.look_at_from_position(Vector3(float(w[1]), float(w[2]), float(w[3])), Vector3(float(w[4]), float(w[5]), float(w[6])))
			"sheep", "duck":                                    # sheep 0 DX UP DZ FOV: from there, relative to where it is just now
				cam.projection = Camera3D.PROJECTION_PERSPECTIVE
				cam.near = 0.05
				cam.position = Vector3(90, 5, 5)
				for i in 40:
					await get_tree().process_frame
				var l: VillageLife = place.find_children("Life", "", true, false)[0]
				var of: MultiMeshInstance3D = l._sheep if w[0] == "sheep" else l._ducks
				var m := of.multimesh.get_instance_transform(int(w[1])).origin
				cam.fov = float(w[5])
				cam.look_at_from_position(m + Vector3(float(w[2]), float(w[3]), float(w[4])), m + Vector3.UP * (0.45 if w[0] == "sheep" else 0.05))
			"beasts":                                           # beasts sheep X Z STEP [life.glb]: all of a kind in a row along x, each in another pose and turned a sixth further. sheep, duck or hen
				await _row(w)
			"top":
				cam.projection = Camera3D.PROJECTION_ORTHOGONAL
				cam.keep_aspect = Camera3D.KEEP_WIDTH
				cam.size = float(w[3])
				cam.near = 60.0 - (float(w[4]) if w.size() > 4 else 40.0)
				cam.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(float(w[1]), 60.0, float(w[2])))
			"shot":
				for i in 3:
					await get_tree().process_frame
				RenderingServer.render_loop_enabled = true
				for i in 2:
					await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(a[0].path_join(w[1] + ".png"))
				RenderingServer.render_loop_enabled = false
	get_tree().quit()


func _row(w: PackedStringArray) -> void:
	cam.position = Vector3(90, 5, 5)
	for i in 5:
		await get_tree().process_frame
	var l: Node = place.find_children("Life", "", true, false)[0]
	var of: MultiMeshInstance3D = l._sheep if w[1] == "sheep" else l._ducks
	if w[1] == "hen":
		l = place.find_children("Hens", "", true, false)[0]
		of = l as Node as MultiMeshInstance3D if l is MultiMeshInstance3D else l.find_children("*", "MultiMeshInstance3D", true, false)[0]
	l.set_process(false)
	if w.size() > 5:
		var state := GLTFState.new()
		var doc := GLTFDocument.new()
		doc.append_from_file(w[5], state)
		var fresh := doc.generate_scene(state)
		var n: Node = fresh.find_child(w[1].capitalize(), true, false)
		of.multimesh.mesh = (n.mesh as ImporterMesh).get_mesh() if n is ImporterMeshInstance3D else n.mesh
		fresh.free()
	var poses: Array[Color] = [Color(0, 0.05, 0, 0), Color(0.8, 0.1, 0.4, 0), Color(0, 0.05, 0, 0), Color(0, 0.95, 0.3, 0), Color(0, 0.95, 0, 0), Color(0, 0.1, -0.5, 1)]
	if w[1] == "duck":
		poses = [Color(0, 0, 0, 0), Color(0, 0.5, 0, 0), Color(1, 0, 0, 0)]
	elif w[1] == "hen":
		poses = [Color(0, 0, 0, 0), Color(0.8, 0.1, 0.4, 0), Color(0, 0, 0, 0), Color(0, 1, 0, 0), Color(2.5, 0, 0, 0), Color(9, 0, 0, 0), Color(0, 0, 0, 1)]
	for i in of.multimesh.instance_count:
		var p := Vector2(float(w[2]) + i * float(w[4]), float(w[3]))
		of.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, i * TAU / 6.0 + 0.5), Vector3(p.x, VillageLand.high(p) + (0.06 if w[1] == "duck" else 0.0), p.y)))
		of.multimesh.set_instance_custom_data(i, poses[i % poses.size()])


func _swap(file: String) -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(file, state)
	var fresh := doc.generate_scene(state)
	for v: Village in place.find_children("*", "Village", true, false):
		for n in fresh.find_children("*", "", true, false):
			var mesh: Mesh = (n.mesh as ImporterMesh).get_mesh() if n is ImporterMeshInstance3D else n.mesh if n is MeshInstance3D else null
			if mesh == null or String(n.name).get_slice("_L", 1).is_valid_int():
				continue
			var old := v.get_node_or_null(String(n.name)) as MeshInstance3D
			if old == null:
				old = MeshInstance3D.new()
				old.material_override = v._green if String(n.name).begins_with("Plants") else v._paint
				old.layers = 2
				v.add_child(old)
			for f: Fineness in place.find_children("*", "Fineness", true, false):      # its plainer shapes are still the old ones
				f._all = f._all.filter(func(one: Array) -> bool: return one[0] != old)
			old.mesh = mesh
	fresh.free()


func _no_haze() -> void:
	for m: ShaderMaterial in place.night._lit:
		m.set_shader_parameter("haze", Vector4(900.0, 1000.0, 1.0, 0.0))
