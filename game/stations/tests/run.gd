extends Node
## The bodies of the side stations:   godot --headless res://stations/tests/run.tscn
## Do things lie on them where they lay on the plain table, does what one sees fit what is solid, can feet get in, do the lanterns burn at the
## right time, and what does it all cost.

const MOST := 14500                                           # triangles for all of them: the dolma place and the bakers' bench got twice as big, the butcher's stall came, and the one with the far east's food
var bad := 0


func _says(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok   " if ok else "BAD  ", what)


func _ready() -> void:
	var main: Main = load("res://main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	var k := main.kitchen
	var spots := Places.TABLES.keys().filter(func(s: String) -> bool: return s not in ["block", "tray_stand"])      # the butcher and the trays bring their own
	for s: String in spots:
		_says(Stations.has(s) and k.bring_table(s).has_node("Body"), "%s has a body of its own" % s)
	_says(Stations.bring_post(k) == Stations.bring_post(k), "the bakers' lamp is brought once")
	for i in 4:
		await get_tree().physics_frame
	var all := 0
	for t: Table in k.tables.filter(func(x: Table) -> bool: return x.spot in spots):
		var skin: Mesh = (t.get_node("Body") as MeshInstance3D).mesh
		all += skin.get_faces().size() / 3
		_says(skin.get_surface_count() == 1, "%s is drawn in one go" % t.spot)
		_top(t, skin.generate_triangle_mesh())
		_walk(k, t, skin)
	all += (k.get_node("Bakers_Lamp/Body") as MeshInstance3D).mesh.get_faces().size() / 3
	_says(all <= MOST, "all bodies with their lanterns and the post: %d triangles" % all)
	_hollow(k.bring_table("end_left"))
	await _lamps(main)
	print("all good" if bad == 0 else "%d BAD" % bad)
	get_tree().quit(bad)


## how high the picture and the solid shape are, all over the working surface
func _top(t: Table, seen: TriangleMesh) -> void:
	var space := t.get_world_3d().direct_space_state
	var worst := Vector2.ZERO
	var where := Vector2.ZERO
	var full: Array[RID] = []                                # crates stand on the pantry's steps, they are not the steps
	for c in t.get_tree().root.find_children("Crate*", "CollisionObject3D", true, false):
		full.append((c as CollisionObject3D).get_rid())
	for ix in 25:
		for iz in 13:
			var q := (t.half - Vector2(0.01, 0.01)) * Vector2(ix / 12.0 - 1.0, iz / 6.0 - 1.0)
			var want := t.top
			if t.spot in ["meats", "far"]:                    # the stalls'
				var step := (q.y + t.half.y) / 0.2867
				if absf(step - roundf(step)) < 0.1:
					continue
				want += 0.130 * int(step)
			if t.spot == "end_right":                         # the pantry's steps
				var step := int((q.y + t.half.y) / 0.236)
				if absf(q.y + t.half.y - roundf((q.y + t.half.y) / 0.236) * 0.236) < 0.02 or absf(q.x) > 0.70:
					continue
				want += 0.125 * step
			if t.nearest(t.out(q)).distance_to(t.out(q)) > 0.001:
				continue
			var p := t.out(q)
			var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x, want + 0.06, p.y), Vector3(p.x, want - 0.2, p.y), 1)
			ray.exclude = full
			var hit := space.intersect_ray(ray)
			while hit and hit.collider != t and not t.is_ancestor_of(hit.collider):      # boards and coals stand on it, they are not the table
				full.append(hit.rid)
				ray.exclude = full
				hit = space.intersect_ray(ray)
			var look := seen.intersect_ray(Vector3(q.x, want + 0.06, q.y), Vector3.DOWN)
			var off := Vector2(absf(hit.position.y - want) if hit else 1.0, absf(look.position.y - want) if look else 1.0)
			if maxf(off.x, off.y) > maxf(worst.x, worst.y):
				worst = off
				where = q
	_says(worst.x < 0.003 and worst.y < 0.006, "%s: things lie at the old height everywhere; off by %.1f mm solid, %.1f mm seen, at %v" % [t.spot, worst.x * 1000.0, worst.y * 1000.0, where])


## nobody walks through a body: from all sides towards it, and never closer than a hand's breadth to what stands between knee and chest
func _walk(k: Kitchen, t: Table, skin: Mesh) -> void:
	var v := PackedVector2Array()
	for p in skin.get_faces():
		if p.y > 0.25 and p.y < 1.3:
			v.append(Vector2(p.x, p.z))
	var near := INF
	var at := Vector2.ZERO
	for i in 72:
		var way := Vector2.from_angle(i / 72.0 * TAU)
		var p := t.out(way * 2.4)
		for s in 60:
			p = k.room_for(p, p + (t.at - p).limit_length(0.05))
		var q := t.mine(p)
		for c in v:
			if q.distance_to(c) < near:
				near = q.distance_to(c)
				at = q
	_says(near > 0.10, "%s: feet stop %.2f m before it at the closest place, %v" % [t.spot, near, at])
	if t.corner > 0.0:
		var far := 0.0
		for i in 360:
			var q := t.mine(t.nearest(t.out(Vector2.from_angle(deg_to_rad(i)) * 3.0), 0.05))
			far = maxf(far, (q.abs() - t.half + Vector2(t.corner, t.corner)).max(Vector2.ZERO).length())
		_says(far < t.corner - 0.04, "%s: what is put down stays off its round corners" % t.spot)


## the open flour at the end of the trough, as agreed with the dough thread
func _hollow(t: Table) -> void:
	var space := t.get_world_3d().direct_space_state
	var ok := true
	for q: Vector2 in [Vector2(1.205, 0), Vector2(1.09, 0.15), Vector2(1.32, -0.15), Vector2(1.32, 0.15), Vector2(1.09, -0.15)]:
		var p := t.out(q)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, 1.2, p.y), Vector3(p.x, 0.2, p.y), 1))
		ok = ok and hit and absf(hit.position.y - 0.60) < 0.004
	_says(ok, "the flour hollow is open from above and its floor lies 0.60 m high")


func _lamps(main: Main) -> void:
	var lamps := main.kitchen.find_children("Lamp", "OmniLight3D", true, false)
	for h: Array in [[12.0, 0, 0], [18.2, 1, 7], [22.0, 9, 9], [3.0, 9, 9], [8.0, 0, 0]]:
		main.kitchen.get_node("Day").set_to(h[0])
		await get_tree().create_timer(0.3).timeout
		var on := lamps.filter(func(l: OmniLight3D) -> bool: return l.visible and l.light_energy > 0.05).size()
		_says(lamps.size() == 9 and on >= h[1] and on <= h[2], "at %.2f %d of %d lanterns burn" % [h[0], on, lamps.size()])
