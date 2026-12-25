extends Node3D
## Takes the same pictures of the place again and again, and says how much is drawn in each. Run it before and after a change that nobody
## should see, into two folders, and compare them with tools/art/place/same.py.
##   godot --fixed-fps 30 --resolution 640x360 res://tests/same.tscn -- FOLDER [whose] [weak] [hour,hour] [view,view]

const VIEWS := {
	"counter": [Vector3(0, 1.65, -1.25), Vector3(0, 1.1, 4)], "front": [Vector3(0, 1.65, 1.2), Vector3(0, 1.45, 5)], "to_stream": [Vector3(0, 1.65, 1.2), Vector3(0, 1.45, -5)],
	"road_cart": [Vector3(-6, 1.65, 9), Vector3(0, 1.2, 0)], "back": [Vector3(0, 1.65, 9), Vector3(0, 1.2, 0)], "picture": [Vector3(-5.5, 1.65, 6.6), Vector3(1.6, 1, 4.4)], "seat": [Vector3(1.9, 1.25, 5.5), Vector3(-1, 1, 0.5)],
	"road": [Vector3(7.6, 1.9, 12.6), Vector3(2.5, 0.9, 7)], "west": [Vector3(-3, 1.65, 3), Vector3(-9, 1.3, 3)], "east": [Vector3(3, 1.65, 3), Vector3(9, 1.5, 2)], "south": [Vector3(0, 1.65, 7), Vector3(1, 1.5, 14)],
	"jetty": [Vector3(-21, 1.4, -2.9), Vector3(-36, -0.5, -5)], "from_jetty": [Vector3(-20.8, 1.4, -2.9), Vector3(0, 0.8, 4)], "windfall": [Vector3(20, 2.8, -8), Vector3(28, 1.2, -5)],
	"dip": [Vector3(-9.6, 1.7, -20), Vector3(-9, 0.8, 0)], "fall": [Vector3(8, 2.6, -20), Vector3(10.7, 1, -31)], "hollow": [Vector3(14, 2.8, 12), Vector3(20, 1.6, 6)],
	"gate_west": [Vector3(-36, 2, 19), Vector3(-41, 1.5, 23)], "from_west": [Vector3(-40, 2, 22), Vector3(-10, 1, 8)], "from_east": [Vector3(17, 2.8, 28.5), Vector3(3, 1, 5)]}


func _ready() -> void:
	seed(1)
	var args := OS.get_cmdline_user_args()
	var into := args[0]
	DirAccess.make_dir_recursive_absolute(into)
	var hours: Array = [12.0]
	var views: Array = VIEWS.keys()
	for a in args.slice(1):
		if a[0].is_valid_int():
			hours = Array(a.split(",")).map(func(h: String) -> float: return float(h))
		elif not a in ["whose", "weak", "plain"]:
			views = Array(a.split(","))
	Day.hour = hours[0]
	var place := Clearing.new()
	add_child(place)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 60
	cam.make_current()
	for h: float in hours:
		Day.hour = h
		for v: String in views:
			cam.look_at_from_position(VIEWS[v][0], VIEWS[v][1])
			for i in 6:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%02d.png" % [into, v, h])
			var of := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE
			var r := get_viewport().get_viewport_rid()
			print("%-10s %4.1f h: %3d draws, %6d triangles" % [v, h, RenderingServer.viewport_get_render_info(r, of, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
				RenderingServer.viewport_get_render_info(r, of, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
			if "whose" in args:
				_whose(place, cam)
	get_tree().quit()


func _whose(place: Node, cam: Camera3D) -> void:
	var all := {}
	var tris := {}
	var one := {}
	for n: GeometryInstance3D in place.find_children("*", "GeometryInstance3D", true, false):
		if not n.is_visible_in_tree() or not (n.layers & cam.cull_mask):
			continue
		var box := n.global_transform * n.get_aabb()
		var d := cam.global_position.distance_to(box.get_center())
		var out := n.visibility_range_end > 0.0 and (d < n.visibility_range_begin or d >= n.visibility_range_end)
		for p in cam.get_frustum():
			out = out or p.is_point_over(box.get_support(-p.normal))
		if not out:
			var m: Mesh = n.mesh if n is MeshInstance3D else (n as MultiMeshInstance3D).multimesh.mesh
			var what := String(n.name).get_slice("_", 0) if not String(n.name).begins_with("@") else "a crowd of " + m.resource_name if n is MultiMeshInstance3D else "without a name"
			all[what] = all.get(what, 0) + m.get_surface_count()
			for i in m.get_surface_count():
				var a := m as ArrayMesh
				var of := (a.surface_get_array_index_len(i) if a.surface_get_array_index_len(i) > 0 else a.surface_get_array_len(i)) / 3 if a else 0
				of *= n.multimesh.visible_instance_count if n is MultiMeshInstance3D and n.multimesh.visible_instance_count >= 0 else n.multimesh.instance_count if n is MultiMeshInstance3D else 1
				var kind := String(n.name).rstrip("0123456789_")
				tris[kind] = tris.get(kind, 0) + of
				one[String(n.name)] = one.get(String(n.name), 0) + of
	var names := all.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return all[a] > all[b])
	print("           ", ", ".join(names.map(func(k: String) -> String: return "%s %d" % [k, all[k]])))
	print("            triangles: ", _heavy(tris), "\n            one by one: ", _heavy(one, 30))


func _heavy(d: Dictionary, most := 99) -> String:
	var names := d.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return d[a] > d[b])
	return "%d = " % d.values().reduce(func(a: int, b: int) -> int: return a + b, 0) + ", ".join(names.slice(0, most).map(func(k: String) -> String: return "%s %d" % [k, d[k]]))
