extends Node3D
## Walks the place by numbers: is every seat, the fire and the road within reach, does one ever get into something solid, and how much is drawn.
##   godot res://tests/walk.tscn -- [plain]

var bad := 0


func _says(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok   " if ok else "BAD  ", what)


func _ready() -> void:
	var place := Clearing.new()
	add_child(place)
	var c := Clearing.camp()
	var kitchen := func(q: Vector2) -> bool: return absf(q.x) < 1.72 + 0.25 and absf(q.y) < 0.74 + 0.25
	for s: Dictionary in c.seats:
		var at := Vector2(s.stand[0], s.stand[2])
		var free := Clearing.room_for(at)
		_says(free.distance_to(at) < 0.06, "one can get up from the seat at %.1f %.1f, %.2f m from the fire" % [s.at[0], s.at[2], Vector2(s.at[0] - c.fire[0], s.at[2] - c.fire[2]).length()])
	var clear := true
	for p: Array in c.path_in:
		var at := Vector2(p[0], p[2])
		if Clearing.room_for(at).distance_to(at) > 0.06:
			clear = false
			print("     path_in blocked at ", at)
	_says(clear, "the way from the road to the fire is free")
	# flood: where feet can get to from behind the counter, 20 cm at a time
	var seen := {Vector2i(0, -7): true}
	var open: Array = [Vector2i(0, -7)]
	while not open.is_empty():
		var k: Vector2i = open.pop_back()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := k + d
			var q := Vector2(n) * 0.2
			if not seen.has(n) and not kitchen.call(q) and Clearing.room_for(q).distance_to(q) < 0.03:
				seen[n] = true
				open.append(n)
	var reach := func(q: Vector2) -> bool:
		for x in range(-2, 3):
			for y in range(-2, 3):
				if seen.has(Vector2i((q / 0.2).round()) + Vector2i(x, y)):
					return true
		return false
	for s: Dictionary in c.seats:
		_says(reach.call(Vector2(s.stand[0], s.stand[2])), "a cook reaches the seat at %.1f %.1f" % [s.at[0], s.at[2]])
	var walked := 0.0
	for i in c.road.size() - 1:
		if reach.call(Vector2(c.road[i][0], c.road[i][1])):
			walked += 0.8
	_says(walked > 30.0, "%.0f m of road can be walked, %.0f square metres in all" % [walked, seen.size() * 0.04])
	var dip := Vector2(c.water.dip[0], c.water.dip[2])
	_says(reach.call(dip) and Clearing.room_for(dip).distance_to(dip) < 0.02 and Clearing.water_at(dip) == -INF, "a cook reaches the stone at the pool, %.2f m behind the counter" % (-0.74 - dip.y))
	var under := true
	for z: float in [0.3, 0.5, 0.75]:
		for x: float in [-0.3, 0.0, 0.3]:
			under = under and Clearing.water_at(dip + Vector2(x, -z)) == float(c.water.level)
	_says(under, "and has the pool's water before the knees, %.2f m below the stone" % (c.water.dip[1] - c.water.level))
	var wet := 0
	# a drunk walk that pushes against everything
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var q := Vector2(0, -1.4)
	var way := 0.0
	var deep := -INF
	var jump := 0.0
	for i in 60000:
		way += r.randfn(0.0, 0.35)
		var n := Clearing.room_for(q + Vector2.from_angle(way) * 0.06)
		jump = maxf(jump, n.distance_to(q))
		q = n
		if Clearing.water_at(q) > -INF:
			wet += 1
			if wet < 6:
				print("     wet at ", q)
		for o: Array in c.circles:
			deep = maxf(deep, o[2] - q.distance_to(Vector2(o[0], o[1])))
		for b: Dictionary in c.bars:
			deep = maxf(deep, b.r - q.distance_to(Geometry2D.get_closest_point_to_segment(q, Vector2(b.a[0], b.a[2]), Vector2(b.b[0], b.b[2]))))
	_says(deep < 0.0, "3.6 km of pushing against everything: never inside something solid (nearest %.2f m)" % -deep)
	_says(wet == 0, "never in the water (%d times)" % wet)
	_says(jump < 0.35, "and never thrown about (largest step %.2f m)" % jump)
	print("     gaps: cart to ring %.2f, ring to logs %.2f and %.2f, between the logs' far ends %.2f, far ends to the road %.2f" % _gaps(c))
	# what a phone has to draw
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 60
	cam.make_current()
	for v: Array in [["cook", Vector3(0, 1.65, -1.25), Vector3(0, 1.1, 4)], ["picture", Vector3(-5.5, 1.65, 6.6), Vector3(1.6, 1, 4.4)], ["seat", Vector3(1.9, 1.25, 5.5), Vector3(-1, 1, 0.5)], ["road", Vector3(7.6, 1.9, 12.6), Vector3(2.5, 0.9, 7)]]:
		cam.look_at_from_position(v[1], v[2])
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var vp := get_viewport().get_viewport_rid()
		var tris := RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		for n: MultiMeshInstance3D in place.find_children("*", "MultiMeshInstance3D", true, false):      # the count above knows each crowd only as one
			var box := n.global_transform * n.get_aabb()
			var out := false
			for p in cam.get_frustum():
				out = out or p.is_point_over(box.get_support(-p.normal))
			if not out:
				tris += (n.multimesh.instance_count - 1) * _count(n.multimesh.mesh)
		var draws := RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		_says(tris < 150000 and draws < 150, "%s: %d triangles, %d draws" % [v[0], tris, draws])
	print("%d bad" % bad)
	get_tree().quit(1 if bad else 0)


func _count(m: Mesh) -> int:
	if not _counted.has(m):
		var t := 0
		for i in m.get_surface_count():
			var ix: Variant = m.surface_get_arrays(i)[Mesh.ARRAY_INDEX]
			t += (ix.size() if ix else m.surface_get_arrays(i)[Mesh.ARRAY_VERTEX].size()) / 3
		_counted[m] = t
	return _counted[m]


var _counted := {}


func _gaps(c: Dictionary) -> Array:
	var f := Vector2(c.fire[0], c.fire[2])
	var side := func(b: Dictionary) -> float: return f.distance_to(Geometry2D.get_closest_point_to_segment(f, Vector2(b.a[0], b.a[2]), Vector2(b.b[0], b.b[2]))) - b.r - c.ring
	var e0 := Vector2(c.bars[0].b[0], c.bars[0].b[2])
	var e1 := Vector2(c.bars[1].b[0], c.bars[1].b[2])
	var road := INF
	for p: Array in c.road:
		road = minf(road, minf(e0.distance_to(Vector2(p[0], p[1])), e1.distance_to(Vector2(p[0], p[1]))) - c.road_half)
	return [f.y - c.ring - 0.74, side.call(c.bars[0]), side.call(c.bars[1]), e0.distance_to(e1) - c.bars[0].r - c.bars[1].r, road]
