extends Node3D
## Walks the place by numbers: is every seat, the fire and the road within reach, does one ever get into something solid, and how much is drawn.
##   godot res://tests/walk.tscn -- [plain]

var bad := 0


func _says(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok   " if ok else "BAD  ", what)


func _ready() -> void:
	if not OS.has_environment("PHONE"):
		print("     its limits for triangles are a phone's: start it with PHONE=1, a PC draws more and is allowed to")
	var place := Clearing.new()
	add_child(place)
	var c := Clearing.camp()
	var kitchen := func(q: Vector2) -> bool: return absf(q.x) < 1.72 + 0.25 and absf(q.y) < 0.74 + 0.25 or VillageLand.has(q)      # the village behind the gate has tests/village_walk.gd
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
	# flood: where feet can get to from behind the counter, 20 cm at a time, and how long the way is
	var seen := {Vector2i(0, -7): 0}
	var shut := {}
	var rows := [[Vector2i(0, -7)]]                          # by length: straight on is 5, across is 7
	var at_row := 0
	while at_row < rows.size():
		for k: Vector2i in rows[at_row]:
			if seen[k] < at_row:
				continue
			for x in range(-1, 2):
				for y in range(-1, 2):
					var n := k + Vector2i(x, y)
					var long: int = at_row + (7 if x and y else 5)
					if n == k or shut.has(n) or seen.get(n, 1 << 30) <= long:
						continue
					var q := Vector2(n) * 0.2
					if not seen.has(n) and (kitchen.call(q) or Clearing.room_for(q).distance_to(q) > 0.03):
						shut[n] = true
						continue
					seen[n] = long
					while rows.size() <= long:
						rows.append([])
					rows[long].append(n)
		at_row += 1
	var way_to := func(q: Vector2, near: float) -> float:       # metres to walk from the counter until one is so near, INF if never
		var best := INF
		var wide := ceili(near / 0.2)
		for x in range(-wide, wide + 1):
			for y in range(-wide, wide + 1):
				if Vector2(x, y).length() * 0.2 <= near + 0.1:
					best = minf(best, seen.get(Vector2i((q / 0.2).round()) + Vector2i(x, y), INF))
		return best * 0.04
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
	_says(reach.call(dip) and Clearing.room_for(dip).distance_to(dip) < 0.10 and Clearing.water_at(dip) == -INF, "a cook reaches the stone at the pool, %.2f m behind the counter" % (-0.74 - dip.y))
	var under := true
	for z: float in [0.3, 0.5, 0.75]:
		for x: float in [-0.3, 0.0, 0.3]:
			under = under and Clearing.water_at(dip + Vector2(x, -z)) == float(c.water.level)
	_says(under, "and has the pool's water before the knees, %.2f m below the stone" % (c.water.dip[1] - c.water.level))
	for g: Dictionary in c.gather:
		var d := INF
		var lie := 0
		for p: Array in g.spots:
			var to: float = way_to.call(Vector2(p[0], p[1]), 0.9)
			d = minf(d, to)
			lie += 1 if to < INF else 0
		_says(d < INF and lie == g.spots.size(), "%s: %.0f m to walk, %.0f s running, %d of %d spots within reach" % [g.kind, d, d / 3.9, lie, g.spots.size()])
	var tip := Vector2(c.jetty.to[0], c.jetty.to[1])
	_says(way_to.call(tip, 0.6) < INF, "the jetty's end: %.0f m to walk, %.0f s running" % [way_to.call(tip, 0.6), way_to.call(tip, 0.6) / 3.9])
	for p: Array in c.bank:
		_says(way_to.call(Vector2(p[0], p[1]), 0.2) < INF, "the bare bank at %.1f %.1f" % p)
	for g: Dictionary in c.gates:
		var d: float = way_to.call(Vector2(g.at[0], g.at[2]), 1.6)
		_says(d < INF, "gate %s: %.0f m to walk, %.0f s running" % [g.name, d, d / 3.9])
	var off := 0
	for k: Vector2i in seen:
		off += 1 if Clearing.room_at(Vector2(k) * 0.2) < -0.05 else 0
	_says(off == 0, "nobody gets off the edge of the land")
	var wet := 0
	var to_the_knee := 0.0
	# a drunk walk that pushes against everything
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var q := Vector2(0, -1.4)
	var starts := [Vector2(0, -1.4), Vector2(-16, 1), Vector2(24, -8), Vector2(-9.6, -17.6), Vector2(-40, 20), Vector2(14, -28)]
	var way := 0.0
	var deep := -INF
	var jump := 0.0
	for i in 60000:
		way += r.randfn(0.0, 0.35)
		if i % 10000 == 0:
			q = Clearing.room_for(starts[i / 10000])
		var n := Clearing.room_for(q + Vector2.from_angle(way) * 0.06)
		if n.distance_to(q) > maxf(jump, 0.35):
			print('     thrown from ', q, ' to ', n)
		jump = maxf(jump, n.distance_to(q))
		q = n
		to_the_knee = maxf(to_the_knee, Clearing.high(q) - Clearing.bed(q))
		if Vector2((q.x - c.water.pool[0]) / c.water.pool[2], (q.y - c.water.pool[1]) / c.water.pool[3]).length() < 0.8:      # its edge is not quite round
			wet += 1
			if wet < 6:
				print("     wet at ", q)
		for o: Array in c.circles:
			var into: float = o[2] - q.distance_to(Vector2(o[0], o[1]))
			if into > maxf(deep, 0.0):
				print('     in ', o, ' at ', q)
			deep = maxf(deep, into)
		for b: Dictionary in c.bars:
			var into: float = b.r - q.distance_to(Geometry2D.get_closest_point_to_segment(q, Vector2(b.a[0], b.a[2]), Vector2(b.b[0], b.b[2])))
			if into > maxf(deep, 0.0):
				print('     in ', b, ' at ', q)
			deep = maxf(deep, into)
	_says(deep < 0.0, "3.6 km of pushing against everything: never inside something solid (nearest %.2f m)" % -deep)
	_says(wet == 0, "never in the pool (%d times)" % wet)
	_says(to_the_knee < 0.45, "in stream and pond never deeper than %.2f m" % to_the_knee)
	_says(jump < 0.35, "and never thrown about (largest step %.2f m)" % jump)
	_cooks(c, kitchen, seen.size())
	print("     gaps: cart to ring %.2f, ring to logs %.2f and %.2f, between the logs' far ends %.2f, far ends to the road %.2f" % _gaps(c))
	# what a phone has to draw, on the clearest day. The whole picture may have 300 draws and 200000 triangles, food and guests need the rest
	Day.hour = 12.0
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 60
	cam.make_current()
	for v: Array in [["cook", Vector3(0, 1.65, -1.25), Vector3(0, 1.1, 4)], ["picture", Vector3(-5.5, 1.65, 6.6), Vector3(1.6, 1, 4.4)], ["seat", Vector3(1.9, 1.25, 5.5), Vector3(-1, 1, 0.5)], ["road", Vector3(7.6, 1.9, 12.6), Vector3(2.5, 0.9, 7)],
			["jetty", Vector3(-21, 1.4, -2.9), Vector3(-36, -0.5, -5)], ["jetty, back to the camp", Vector3(-20.8, 1.4, -2.9), Vector3(0, 0.8, 4)], ["windfall", Vector3(20, 2.8, -8), Vector3(28, 1.2, -5)], ["windfall, back", Vector3(27, 2.8, -6), Vector3(0, 1, 0)],
			["dip", Vector3(-9.6, 1.7, -20), Vector3(-9, 0.8, 0)], ["fall", Vector3(8, 2.6, -20), Vector3(10.7, 1, -31)], ["gate West", Vector3(-36, 2, 19), Vector3(-41, 1.5, 23)], ["in the pond", Vector3(-31, 0.3, -8), Vector3(-5, 0.8, 1)], ["far shore", Vector3(-52.4, 1.7, -4), Vector3(-20, 0.5, -3)], ["from gate West", Vector3(-40, 2, 22), Vector3(-10, 1, 8)], ["from gate East", Vector3(17, 2.8, 28.5), Vector3(3, 1, 5)]]:
		cam.look_at_from_position(v[1], v[2])
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var most := {}
		var all := _drawn(place, get_viewport(), cam, most)
		var mirror: Mirror = place.water.mirror
		var upside := _drawn(place, mirror, mirror.eye, {}) if mirror.taken else Vector2i.ZERO      # the pond's own picture of the forest
		var tris := all.x + upside.x
		var draws := all.y + upside.y
		_says(tris < 130000 and draws < (95 if Vector2(v[1].x, v[1].z).length() < 40.0 else 110), "%s: %d triangles, %d draws%s" % [v[0], tris, draws, ", %d and %d of them in the pond's mirror" % [upside.x, upside.y] if upside.x else ""])
		if "most" in OS.get_cmdline_user_args():
			for n: MeshInstance3D in place.find_children("*", "MeshInstance3D", true, false):
				var box := n.global_transform * n.get_aabb()
				var out := n.visibility_range_end > 0.0 and cam.global_position.distance_to(box.get_center()) >= n.visibility_range_end or not n.is_visible_in_tree()
				for p in cam.get_frustum():
					out = out or p.is_point_over(box.get_support(-p.normal))
				if not out:
					var what := String(n.name).get_slice("_", 0)
					most[what] = most.get(what, Vector2i()) + Vector2i(_count(n.mesh), 1)
			print("       ", most)
	print("%d bad" % bad)
	get_tree().quit(1 if bad else 0)


## A cook goes further than everybody else: through any water, over logs, stones and stumps. Is there anywhere that lets one in and not out again?
func _cooks(c: Dictionary, kitchen: Callable, dry: int) -> void:
	var home := Vector2i(0, -7)
	var feet := {}                                             # how high one stands in every square of 20 cm
	var may := func(from: Vector2i, to: Vector2i) -> bool:
		var q := Vector2(to) * 0.2
		if not feet.has(from):
			feet[from] = Clearing.ground_for(Vector2(from) * 0.2, INF)
		return not kitchen.call(q) and Clearing.room_for(q, feet[from], true).distance_to(q) < 0.03
	var flood := func(back: bool, within: Dictionary) -> Dictionary:
		var seen := {home: true}
		var next: Array[Vector2i] = [home]
		while next:
			var k: Vector2i = next.pop_back()
			for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN, Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
				var n := k + way
				if not seen.has(n) and (not back or within.has(n)) and (may.call(n, k) if back else may.call(k, n)):
					seen[n] = true
					next.append(n)
		return seen
	var there: Dictionary = flood.call(false, {})
	var home_again: Dictionary = flood.call(true, there)
	_says(there.size() == home_again.size(), "a cook gets to %.0f square metres, %.0f more than on dry land, and home again from everywhere (%d squares without a way back)" % [there.size() * 0.04, (there.size() - dry) * 0.04, there.size() - home_again.size()])
	var pool := Vector2(c.water.pool[0], c.water.pool[1])
	_says(there.has(Vector2i((pool / 0.2).round())), "through the pool behind the cart")
	_says(there.has(Vector2i((Vector2(c.pond.middle[0], c.pond.middle[1]) / 0.2).round())), "and the middle of the pond")
	# whatever is missing in the middle of all that: only trunks, the fire, the cart and what is too high to climb may be
	var shut := 0
	for k: Vector2i in there:
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var q := Vector2(k + way) * 0.2
			if there.has(k + way) or kitchen.call(q) or Clearing.room_at(q, Clearing._wade) < 0.12:
				continue
			var why: bool = q.distance_to(Vector2(c.fire[0], c.fire[2])) < c.ring + 0.2 or q.distance_to(Vector2(c.camp_fire[0], c.camp_fire[2])) < c.ring + 0.2 or q.distance_to(Vector2(c.embers[0], c.embers[2])) < 0.4
			for o: Array in c.circles:
				why = why or o.size() < 4 and q.distance_to(Vector2(o[0], o[1])) < o[2] + 0.34
			if not why:
				shut += 1
				print("     nothing to see, but no way through at ", q)
	_says(shut == 0, "no wall that one can't see")
	# another drunk, who never lifts a foot and comes along everywhere
	var r := RandomNumberGenerator.new()
	r.seed = 8
	var q := Vector2(0, -1.4)
	var at := Clearing.ground_for(q, 0.0)
	var way := 0.0
	var deep := INF
	var step := 0.0
	var steep := 0.0
	var starts := [Vector2(0, -1.4), Vector2(-20, -3), Vector2(24, -8), Vector2(-9.6, -17.6), Vector2(-44, -2), Vector2(-12, 8)]
	for i in 60000:
		way += r.randfn(0.0, 0.35)
		if i % 10000 == 0:
			q = starts[i / 10000]
			at = Clearing.ground_for(q, 0.0)
		var n := Clearing.room_for(q + Vector2.from_angle(way) * 0.06, at, true)
		if n.distance_to(q) > maxf(step, 0.35):
			print('     thrown from ', q, ' to ', n)
		step = maxf(step, n.distance_to(q))
		q = n
		var y := Clearing.ground_for(q, at)
		steep = maxf(steep, absf(y - at))
		at = y
		for o: Array in c.circles:
			if o.size() < 4:
				deep = minf(deep, q.distance_to(Vector2(o[0], o[1])) - o[2])
	_says(deep > 0.0 and step < 0.35, "3.6 km through everything: never inside a trunk (nearest %.2f m), never thrown about (%.2f m), at the most %.2f m up or down in 6 cm" % [deep, step, steep])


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


## triangles and draws of one picture
func _drawn(place: Node, vp: Viewport, cam: Camera3D, most: Dictionary) -> Vector2i:
	var tris := RenderingServer.viewport_get_render_info(vp.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	for n: MultiMeshInstance3D in place.find_children("*", "MultiMeshInstance3D", true, false):      # the engine counts a crowd in full, but only if its mesh has no plainer shapes of the engine's own (generate_lods in the .import file)
		var box := n.global_transform * n.get_aabb()
		var d := cam.global_position.distance_to(box.get_center())
		var out := n.visibility_range_end > 0.0 and (d < n.visibility_range_begin or d >= n.visibility_range_end) or not (n.layers & cam.cull_mask)
		for p in cam.get_frustum():
			out = out or p.is_point_over(box.get_support(-p.normal))
		if not out and n.is_visible_in_tree():
			var many := n.multimesh.visible_instance_count if n.multimesh.visible_instance_count >= 0 else n.multimesh.instance_count
			if RenderingServer.mesh_get_surface(n.multimesh.mesh.get_rid(), 0).get("lods", []).size():
				tris += (many - 1) * _count(n.multimesh.mesh)
			var what := String(n.name).trim_suffix("_0").trim_suffix("_1").trim_suffix("_2")
			most[what] = most.get(what, Vector2i()) + Vector2i(many * _count(n.multimesh.mesh), 1)
	return Vector2i(tris, RenderingServer.viewport_get_render_info(vp.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
