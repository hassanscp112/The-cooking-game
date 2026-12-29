extends SceneTree
## Walks through a country and counts trees that are drawn neither as a shape nor as a picture, or as both: within one square and from its neighbour to the far land.
##   godot --headless -s res://tests/lands_trees.gd -- LAND
## Every tree of a square must be in its crowd "far_in" as a picture and in another one, with leaves, as a shape.
func _init() -> void:
	for i in 5:
		await process_frame
	var l := Land.of(OS.get_cmdline_user_args()[0]) as Country
	root.add_child(l)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	cam.fov = 62.0
	l.set_process(false)
	var all := {}                                             # every tree there is, by the far land's list
	for c in l.crowds:
		if c.name == "far_single":
			for cell: Array in c._cells:
				for k in cell[2].size() / Throng.ROW:
					all[_key(cell[2], k)] = Vector3(cell[2][k * 20 + 3], cell[2][k * 20 + 7], cell[2][k * 20 + 11])
	print("trees ", all.size())
	var none := 0
	var both := 0
	var seen := 0
	var worst := {}
	l.arrive(l.line[0])
	for s in range(0, l.line.size() - 40, 9):
		var eye := l.line[s] + Vector3.UP * 1.65
		cam.look_at_from_position(eye, l.line[s + 30] + Vector3.UP * 2.0)
		for i in 12:                                             # as in the game: squares come bit by bit and crowds are sorted one square after the other
			l._process(0.016)
		OS.delay_msec(4)
		var drawn := {}
		var groups: Array = [l.crowds]
		for p: Plot in l.plots.values():
			if p.there:
				groups.append(p.crowds)
		for g: Array in groups:
			for c: Throng in g:
				if not (c.name in ["far_single", "far_in"] or String(c.name).left(-1) in ["snowy", "thawed", "green"]):
					continue
				for lod: Array in c._many:
					if lod.is_empty() or lod[0][1].instance_count == 0:
						continue
					var b: PackedFloat32Array = lod[0][1].buffer
					for k in b.size() / Throng.ROW:
						var key := _key(b, k)
						drawn[key] = drawn.get(key, 0) + 1
		for key: Vector2i in all:
			var to: Vector3 = all[key] - eye
			if to.length() > 380.0 or (-cam.global_basis.z).angle_to(to) > 0.75:
				continue
			seen += 1
			var n: int = drawn.get(key, 0)
			if n == 0:
				none += 1
				worst[roundi(to.length() / 50.0) * 50] = worst.get(roundi(to.length() / 50.0) * 50, 0) + 1
			elif n > 1:
				both += 1
	print("trees in sight ", seen, ", missing ", none, " ", worst, ", twice ", both)
	quit()


func _key(b: PackedFloat32Array, k: int) -> Vector2i:
	return Vector2i(roundi(b[k * Throng.ROW + 3] * 100), roundi(b[k * Throng.ROW + 11] * 100))
