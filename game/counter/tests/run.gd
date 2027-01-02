extends "res://tests/moving.gd"
## The cart's own table: everything has its place, stays there and leaves room, and there are two of what two cooks need:
##   godot --headless --fixed-fps 60 --path . res://counter/tests/run.tscn -- [_order ...]

const FREE := {                                              # table -> what must have room there: middle and half, in the table's own space
	"bowls for travelers, and their coins": ["", Vector2(0.165, 0.240), Vector2(0.95, 0.120)],
	"a tray on the counter": ["", Vector2(-0.80, -0.48), Vector2(0.255, 0.195)],
	"a tray on the cutting table": ["cutting", Vector2(0.30, 0.16), Vector2(0.25, 0.19)],
	"a burger that is being built, and its lid": ["stoves", Vector2(0.905, -0.225), Vector2(0.130, 0.115)],      # in front of the mince, at the left hand of whoever stands at the iron
}
const REACH := 0.56                                          # so far an arm gets over a table with a light lean (the VR hands measured it)
const FARTHER := {cheese_block = 0.58}                       # the cut cheese behind the burgers' iron: any nearer, and the iron's rim hides the front of its board


func tests() -> Array[Callable]:
	return [_order, _reach, _stays, _two_pots, _ladle, _piles, _tray]


## the round or square room every solid thing takes on the table
func rooms() -> Array:
	var out := []
	for body: Node in k.find_children("*", "StaticBody3D", true, false) + (k.items as Array):
		if body is Item and (body.inside or body.holders or body.global_position.y < 0.98) or str(k.get_path_to(body)).begins_with("Counter/") \
				or str(k.get_path_to(body)).begins_with("Cat/"):      # the kitten goes where it likes and finds its own room
			continue
		for s: Node in body.get_children():
			if s is CollisionShape3D and s.shape and not s.disabled:
				var m: PackedVector3Array = s.shape.points if s.shape is ConvexPolygonShape3D else s.shape.get_debug_mesh().surface_get_arrays(0)[Mesh.ARRAY_VERTEX] if not s.shape is ConcavePolygonShape3D else PackedVector3Array()
				var pts := PackedVector2Array()
				var low := INF
				for v in m:
					var w: Vector3 = s.global_transform * v
					pts.append(Vector2(w.x, w.z))
					low = minf(low, w.y)
				if pts.size() > 2 and low > Kitchen.TOP - 0.02 and low < Kitchen.TOP + 0.10 and tall(pts[0]) != null:
					out.append({who = body, name = body.kind if body is Item else str(k.get_path_to(body)), hull = Geometry2D.convex_hull(pts), on = tall(pts[0])})
	return out


## which of the three high tables this place is on
func tall(p: Vector2) -> Table:
	var t := k.table_at(p)
	return t if (t.spot == "" or t.spot in Places.TALL) and t.gap(p) < 0.01 else null


func _order() -> void:
	await wait(2.0)
	var all := rooms()
	var tight := []
	for i in all.size():
		for j in range(i + 1, all.size()):
			if all[i].who != all[j].who and not _together(all[i], all[j]) and not Geometry2D.intersect_polygons(all[i].hull, all[j].hull).is_empty():
				if not [all[i].name, all[j].name] in tight:
					tight.append([all[i].name, all[j].name])
	check("nothing on the counter stands in something else", tight.is_empty(), tight)
	for what: String in FREE:
		var in_it := []
		var r: Array = FREE[what]
		var t: Table = k.tables.filter(func(q: Table) -> bool: return q.spot == r[0])[0]
		var box := PackedVector2Array()
		for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			box.append(t.out(r[1] + r[2] * e))
		for a: Dictionary in all:
			if not Geometry2D.intersect_polygons(a.hull, box).is_empty() and not a.name in ["mushroom", "carrot", "onion", "meat", "carry_tray"]:      # those lie only in tests
				in_it.append(a.name)
		check("there is room for " + what, in_it.is_empty(), in_it)


## whoever stands at a table gets a hand to everything on it, from the cook's side. Under the travelers' strip of the counter only the jar of coins
func _reach() -> void:
	var far := []
	var out := []
	var least := {}                                          # how near the nearest side of a thing is
	for a: Dictionary in rooms():
		var t: Table = a.on
		var near := INF
		for p: Vector2 in a.hull:
			near = minf(near, t.mine(p).y + t.half.y)
			if t.gap(p) > 0.03 and not a.name in ["ladle", "pan_turner", "frypan", "trug"]:
				out.append([a.name, t.spot, t.gap(p)])
		least[a.who] = minf(least.get(a.who, INF), near)
		if near > FARTHER.get(a.name, REACH) and near == least[a.who] and not str(a.name).begins_with("Evening") and not a.name in ["carrot", "meat", "carry_tray", "trug"]:      # a tray hangs over the edge by its handles, the baskets hang outside at the end
			far.append([a.name, t.spot, near, a.who])
	far = far.filter(func(l: Array) -> bool: return least[l[3]] > FARTHER.get(l[0], REACH))
	check("an arm gets to everything", far.is_empty(), far)
	check("nothing stands out over an edge", out.is_empty(), out)


## what belongs in, on or under each other
func _together(a: Dictionary, b: Dictionary) -> bool:
	var u: Node = a.who
	var v: Node = b.who
	if a.name == b.name and a.name in ["walnut", "knife", "onion"] or a.name in ["knife", "long_knife", "cleaver", "trug"] or b.name in ["knife", "long_knife", "cleaver", "trug"]:      # the knives lie on their rest
		return true
	if u is Item and v is Item:
		return v in k.riders(u) or u in k.riders(v) or "ladle" in [a.name, b.name] or "skewer" in a.name or "skewer" in b.name
	for one: Array in [[u, v, a, b], [v, u, b, a]]:
		if one[0] is Item and not one[1] is Item:
			var it: Item = one[0]
			return it.shelved or it.kind in ["pot", "frypan", "pan_turner", "ladle", "kettle", "quri", "iron_plate", "smasher", "skewer", "thin_skewer", "egg", "dihn"]
	return true


func _stays() -> void:
	var was := {}
	for it in k.items:
		if it.global_position.y > 0.98 and tall(Vector2(it.global_position.x, it.global_position.z)) != null and it.kind != "walnut":
			was[it.id] = it.home.origin
	await wait(8.0)
	var gone := []
	for id: int in was:
		var it := k.thing(id)
		if it == null or it.global_position.distance_to(was[id]) > 0.03:
			gone.append([it.kind if it else "?", it.global_position.distance_to(was[id]) if it else 9.0])
	check("everything stays where it was laid", gone.is_empty(), gone)


func _two_pots() -> void:
	var l: Liquids = k.get_node("Liquids")
	var a := thing("pot")
	var b := thing("pot", 1)
	check("there are two pots, the old one first", a.id == 1 and b.id == Counter.FIRST + 1)
	for p: Item in [a, b]:
		check("with plain hot water, over its own coals", l.brews[p.id].parts.keys() == ["water"] and l.brews[p.id].heat > 80.0 and l.fire_under(p) > 0.9, [l.brews[p.id].parts, l.brews[p.id].heat, l.fire_under(p)])
	check("cream and water in the jugs, and they never run out", l.brews[thing("jug").id].parts.has("cream") and l.brews[thing("jug", 1).id].parts.has("water") and l._own.has(thing("jug", 1).id))
	await stand(-0.76, -1.05, b.global_position + Vector3(0, 0.12, 0))
	var c0 := thing("onion")
	c0.global_transform = Transform3D(Basis(), b.global_position + Vector3(0.03, 0.30, -0.03))
	c0.linear_velocity = Vector3.ZERO
	await wait(1.5)
	check("an onion falls into the second pot", not is_instance_valid(c0) or c0.is_queued_for_deletion() or c0.afloat or c0 in k.riders(b), c0)


func _ladle() -> void:
	for i in 2:
		var p := thing("pot", i)
		var l := k.thing(Counter.FIRST + 2 + i)
		check("a ladle stands in the pot", l in k.riders(p) and l.global_basis.y.y > 0.3, [l.global_position - p.global_position])
		var grip: Vector3 = l.global_transform * Vector3(0, 0.38, 0.336)
		var from := Vector2(p.global_position.x, -1.05) if i == 0 else Vector2(p.global_position.x, p.global_position.z) + Vector2(0, -0.91).rotated(-Places.line("stoves")[1])
		await stand(from.x, from.y, grip)
		for n in 3:                                          # while the head leans over the table
			await wait(0.4)
			f.look_to(l.global_transform * Vector3(0, 0.38, 0.336))
		await wait(0.2)
		await click()
		await wait(0.7)
		check("the hand takes it", f.hand().held == l, f.hand().held)
		if f.hand().held != l:
			continue
		f.look_to(p.global_position + Vector3(0, 0.14, 0))
		await wait(0.4)
		f.grip = true                                        # it goes down into the soup
		await wait(0.8)
		check("it reaches the soup", f.job == "stir" and l.global_position.y < p.global_position.y + 0.14, [f.job, l.global_position - p.global_position])
		f.grip = false
		k.release(f.hand())
		await wait(2.5)
		check("let go over the pot it stays in it", l.global_position.y > 1.0 and Vector2(l.global_position.x - p.global_position.x, l.global_position.z - p.global_position.z).length() < 0.16, l.global_position - p.global_position)
		check("and the pot stands still", p.global_position.distance_to(p.home.origin) < 0.01, p.global_position.distance_to(p.home.origin))


## bowls stand in each other
func _piles() -> void:
	var low := thing("bowl", 4)                             # the one at the travelers' side
	var top := k.make("bowl", k.new_id(), Transform3D(Basis(Vector3.UP, 1.0), low.global_position + Vector3.UP * 0.040))
	await wait(1.5)
	var stood := low.global_position.y
	var d := top.global_position - low.global_position
	check("a bowl stands in a bowl", Vector2(d.x, d.z).length() < 0.012 and d.y > 0.01 and d.y < 0.05 and top.global_basis.y.y > 0.995, [d, top.global_basis.y.y])
	await stand(minf(low.global_position.x, 1.10), -1.10, top.global_position + Vector3(0, 0.05, 0))
	f.look_to(top.global_position + Vector3(0, 0.05, 0))
	await wait(0.4)
	await click()
	await wait(0.7)
	check("the hand takes the upper one", f.hand().held == top and low.global_position.y < stood + 0.003, [f.hand().held, low.global_position])
	k.release(f.hand())
	await wait(0.3)
	k.remove_item(top.id)


func _tray() -> void:
	for n: String in ["salt_cellar", "tasting_spoon"]:            # the sumac stands on the manqal's board
		var it := thing(n)
		check("on the tray: " + n, absf(it.global_position.y - Kitchen.TOP - Places.TRAY_FLOOR) < 0.006 and it.global_basis.y.y > 0.98, [it.global_position, it.global_basis.y.y])
	var s := thing("salt_cellar")
	await stand(0.1, -1.05, s.global_position + Vector3(0, 0.03, 0))
	check("one can reach into the salt", f.job != "" or f._hit.get("collider") == s, [f.job, f._hit.get("collider")])
