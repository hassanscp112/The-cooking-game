extends Control
## Pictures and films of the forest floor in the game's own look.
##   godot --resolution 1280x720 res://great/floor/look.tscn -- OUT_DIR "hour 9.5; cam X Z TOX TOY TOZ HIGH FOV; shot NAME; ..."
## HIGH is the eye's height over the ground. down X Z HIGH looks straight down. film NAME SECONDS walks (see _do).
var pix := PixelView.new()
var wood := ForestFloor.new()
var cam := Camera3D.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(pix)
	pix.view.add_child(wood)
	pix.view.add_child(cam)
	cam.near = 0.05
	cam.far = 320.0
	cam.current = true
	pix.use_camera(cam)
	pix.view.msaa_3d = Viewport.MSAA_2X                       # blades of grass thinner than a dot sparkled while one walked
	(pix.ink.material_override as ShaderMaterial).shader = preload("res://great/floor/ink.gdshader")
	wood.tell(pix.ink.material_override)
	RenderingServer.render_loop_enabled = false                # until the first place is loaded
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	var a := OS.get_cmdline_user_args()
	for w: String in a[1].split(";"):
		await _do(w.strip_edges().split(" ", false), a[0])
	get_tree().quit()


func _do(w: PackedStringArray, out: String) -> void:
	if w.is_empty():
		return
	match w[0]:
		"hour":
			wood.hour = float(w[1])
			wood.air.settle()
			wood.show_hour()
		"day":
			wood.air.day = int(w[1])
			wood.air.settle()
			wood.show_hour()
		"hold":                                                # the weather by hand: hold rain 1
			wood.air.hold[w[1]] = float(w[2])
			wood.show_hour()
		"let":                                                 # and back to the year
			wood.air.hold.clear()
		"air":                                                 # something of the air itself: air wet 1
			wood.air.set(w[1], float(w[2]))
			wood.show_hour()
		"bare":                                                # nothing but the sky
			wood.see(cam, true)
			for n: Node in wood.get_children():
				if n is Node3D and n != wood.air:
					n.visible = false
			wood.air.wall = 0.0
			wood.show_hour()
		"set":
			wood.set(w[1], float(w[2]))
			wood.show_hour()
		"cam":
			var at := Vector3(float(w[1]), 0, float(w[2]))
			at.y = wood.high(Vector2(at.x, at.z)) + float(w[6])
			var to := Vector3(float(w[3]), 0, float(w[5]))
			to.y = wood.high(Vector2(to.x, to.z)) + float(w[4])
			cam.fov = float(w[7])
			cam.look_at_from_position(at, to)
		"down":
			var p := Vector3(float(w[1]), 0, float(w[2]))
			p.y = wood.high(Vector2(p.x, p.z))
			cam.fov = 60.0
			cam.look_at_from_position(p + Vector3(0, float(w[3]), 0), p, Vector3.FORWARD)
		"atlas":                                                 # how fine the shade is drawn, in dots along a side
			RenderingServer.directional_shadow_atlas_set_size(int(w[1]), true)
		"path":                                                  # somebody went from there to there, so many seconds ago, so wide
			cam.global_position = Vector3(float(w[1]), 0, float(w[2]))
			wood.see(cam, true)
			var a := Vector2(float(w[1]), float(w[2]))
			var b := Vector2(float(w[3]), float(w[4]))
			for i in int(a.distance_to(b) / 0.2):
				wood.tread(a.move_toward(b, i * 0.2) + Vector2(sin(i * 0.11), cos(i * 0.09)) * 0.25, (b - a).normalized(), float(w[5]))
		"fine":                                                  # every dot asks so many times: 0, 1 (2x), 2 (4x)
			pix.view.msaa_3d = int(w[1]) as Viewport.MSAA
		"foot":
			wood.feet = [Vector4(float(w[1]), wood.high(Vector2(float(w[1]), float(w[2]))), float(w[2]), 0.38)]
		"only":                                                  # of everything just what has this paint
			wood.see(cam, true)
			for n: GeometryInstance3D in wood.find_children("*", "GeometryInstance3D", true, false):
				var k := str(wood.paints.find_key(n.material_override))
				n.layers = 1 if k.begins_with(w[1]) and n.cast_shadow != 3 else 2
			cam.cull_mask = 1
		"cost":
			wood.see(cam, true)
			var sum := {}
			for n: GeometryInstance3D in wood.find_children("*", "GeometryInstance3D", true, false):
				if n.layers == 2 or not n.visible or n.extra_cull_margin > 100.0:
					continue
				var mesh: Mesh = n.multimesh.mesh if n is MultiMeshInstance3D else n.mesh
				var many: int = (n.multimesh.visible_instance_count if n.multimesh.visible_instance_count >= 0 else n.multimesh.instance_count) if n is MultiMeshInstance3D else 1
				var box: AABB = n.global_transform * (n.custom_aabb if n.custom_aabb.size != Vector3.ZERO else n.get_aabb())
				var d := cam.global_position.distance_to(box.get_center())
				var hid := n.visibility_range_end > 0.0 and d > n.visibility_range_end or d < n.visibility_range_begin
				for p: Plane in cam.get_frustum():
					hid = hid or p.distance_to(box.get_support(-p.normal)) > 0.0
				if hid:
					continue
				var k: String = ("shade " if n.cast_shadow == 3 else "") + str(wood.paints.find_key(n.material_override))
				if k.ends_with("null>"):
					k = (n.material_override as ShaderMaterial).shader.resource_path.get_file() + ("~1" if n.visibility_range_begin > 0.0 else "")
				var tris: int = mesh.surface_get_array_index_len(0) / 3 if mesh is ArrayMesh else 2
				sum[k] = sum.get(k, Vector2i.ZERO) + Vector2i(tris * many, 1)
			var names := sum.keys()
			names.sort_custom(func(a: String, b: String) -> bool: return sum[a].x > sum[b].x)
			var all := Vector2i.ZERO
			for k: String in names.slice(0, int(w[1])):
				all += sum[k]
				print("   ", k, "  ", sum[k].x, " in ", sum[k].y)
			print("    together ", all)
		"weigh":                                                 # what each paint costs here: how much sooner a picture is there without it. Drawn without a graphics card, so only a hint
			wood.see(cam, true)
			RenderingServer.render_loop_enabled = true
			for i in 3:
				await get_tree().process_frame
			RenderingServer.render_loop_enabled = false
			var kinds := wood.by_paint()
			var took := func() -> float:
				var best := INF
				for i in int(w[1]):
					var t := Time.get_ticks_usec()
					RenderingServer.force_draw(false)
					pix.view.get_texture().get_image()
					best = minf(best, (Time.get_ticks_usec() - t) / 1000.0)
				return best
			var full: float = took.call()
			print("  weigh: all of it ", int(full), " ms at ", pix.view.size)
			var got := []
			for k: String in kinds:
				if w.size() > 2 and not k.begins_with(w[2]):
					continue
				for n: GeometryInstance3D in kinds[k]:
					n.visible = false
				got.append([full - took.call(), k])
				for n: GeometryInstance3D in kinds[k]:
					n.visible = true
			wood.sun.shadow_enabled = false
			got.append([full - took.call(), "sun's shade"])
			wood.sun.shadow_enabled = true
			got.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
			for g: Array in got.slice(0, 16):
				print("  weigh: %6.0f ms  %4.1f %%  %s" % [g[0], g[0] / full * 100.0, g[1]])
		"film":                                                  # film NAME PICTURES METRES_A_PICTURE: goes ahead and keeps every picture at 360 lines. Start it with --fixed-fps 60
			wood.see(cam, true)
			RenderingServer.render_loop_enabled = true
			var ahead := -cam.global_basis.z
			ahead = Vector3(ahead.x, 0, ahead.z).normalized() * float(w[3])
			var over := cam.position.y - wood.high(Vector2(cam.position.x, cam.position.z))
			for i in int(w[2]) + 3:
				cam.position += ahead
				cam.position.y = lerpf(cam.position.y, wood.high(Vector2(cam.position.x, cam.position.z)) + over, 0.2)
				wood.see(cam, true)
				await RenderingServer.frame_post_draw
				if i > 2:
					var img := get_viewport().get_texture().get_image()
					img.resize(640, 360, Image.INTERPOLATE_BILINEAR)
					img.save_png(out.path_join("%s_%02d.png" % [w[1], i - 3]))
		"shot":
			var from := Time.get_ticks_msec()
			wood.see(cam, true)
			print("loaded in ", Time.get_ticks_msec() - from, " ms, nodes ", wood.get_child_count())
			RenderingServer.render_loop_enabled = true
			from = Time.get_ticks_msec()
			for i in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out.path_join(w[1] + ".png"))
			var v := pix.view.get_viewport_rid()
			var of := func(kind: int, what: int) -> int: return RenderingServer.viewport_get_render_info(v, kind, what)
			print("drawn in ", Time.get_ticks_msec() - from)
			print(w[1], "  triangles ", of.call(0, 1), " in ", of.call(0, 2), " draws, for the shade ", of.call(1, 1), " in ", of.call(1, 2), "  trees ", wood.trees.counted)
