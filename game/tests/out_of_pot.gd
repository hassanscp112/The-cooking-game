extends "res://tests/pantry.gd"
## What lies in a pot comes out of it alone, and the pot stays where it is:
##   godot --headless --fixed-fps 60 res://tests/out_of_pot.tscn
## _nested lays every kind into every vessel and onto every tray it fits, upright, leaning and upside down, and asks who lies in whom
## SHAKE=1: everything falls in a little differently each time. ONLY=pot,basin: only those vessels


func tests() -> Array[Callable]:
	_no_cats()
	return [_nested, _on_the_grass, _on_the_counter, _other_vessels]


## a sleeve is cloth: it may brush along the rim. Thrown in anyhow, right against the wall, a little more
var ARM := 0.025 if OS.has_environment("SHAKE") else 0.020
var _pot: Item
var _deep := {}                  # what of me was in the wall of the pot: how deep at the most, and how many pictures long
var _told := ""


## last of all in a frame, when everything stands where it will be drawn
func _process(dt: float) -> void:
	super(dt)
	if not is_instance_valid(_pot):
		return
	var h := f.hand()
	var back := _pot.global_transform.affine_inverse()
	var arm := 0.0
	var wrist := h.shown * Hand.WRIST
	for i in 9:
		var at := wrist.lerp(h.elbow, i / 8.0)
		arm = maxf(arm, lerpf(h.sleeve[0], h.sleeve[1], i / 8.0) - ShapeMath.distance(_pot.card.solid, back * at))
	var thing_ := 0.0
	if h.held:
		for p in _points(h.held):
			thing_ = maxf(thing_, -ShapeMath.distance(_pot.card.solid, back * (h.held.global_transform * p)))
	for what: Array in [["arm", arm], ["thing", thing_]]:
		if what[1] > (ARM if what[0] == "arm" else 0.0125):
			var was: Array = _deep.get(what[0], [0.0, 0])
			_deep[what[0]] = [maxf(was[0], what[1]), was[1] + 1]
	_told += " %d:%d/%d" % [f.state, roundi(arm * 1000), roundi(thing_ * 1000)]


## a cat that sits down before the pot is petted instead
func _no_cats() -> void:
	for n in ["Cats", "Cat"]:
		if k.has_node(n):
			k.get_node(n).process_mode = Node.PROCESS_MODE_DISABLED
			for o: CollisionObject3D in k.get_node(n).find_children("*", "CollisionObject3D", true, false):
				o.collision_layer = 0


## `kind` lies in the pot, a click takes it
func _out_of(pot: Item, kind: String, lean := 0.0, side := Vector3.ZERO) -> void:
	var up := 0.05
	var lot: Variant = Grains.at(k).lot(pot)
	if lot and lot.heap.ml > 0.0 or lean > 1.0:              # it falls onto what is in there, as if thrown, it doesn't come up inside of it. Lying on its side it would begin in the middle of the pot's floor
		up = k.rim_of(pot) - pot.global_position.y + 0.06
	var off := Vector3.ZERO
	if OS.has_environment("SHAKE"):
		off = Vector3(randf_range(-0.03, 0.03), 0.04, randf_range(-0.03, 0.03))
	var it := k.make(kind, k.new_id(), Transform3D(Basis(Vector3.RIGHT, lean), pot.global_position + side + off + Vector3(0, up, 0)))
	it.reset_physics_interpolation()
	await wait(1.0)
	var was := pot.global_position
	f.look_to(it.global_transform * it.shapes_middle())
	await wait(0.15)
	f._see()
	var job := f.job
	_deep = {}
	_told = ""
	_pot = pot
	await click()
	await wait(1.0)
	_pot = null
	var name_ := "%s out of the %s" % [kind, pot.kind]
	check(name_ + ": I have it", f.hand().held == it, [f.hand().held, job, f.over])
	check(name_ + ": and nothing else", it.cargo.is_empty() and pot.inside == null and pot.global_position.distance_to(was) < 0.01, [it.cargo, pot.global_position - was])
	check(name_ + ": nothing went through its wall", _deep.is_empty(), _deep)
	if OS.has_environment("TELL"):
		print(_told)
	if f.hand().held:
		k.release(f.hand())
	k.remove_item(it.id)
	await wait(0.2)


const IN := ["bowl", "glass", "spoon", "onion", "plate", "salt_cellar", "pestle"]


func _on_the_grass() -> void:
	var pot := k.make("pot", k.new_id(), Transform3D(Basis(), Vector3(1.6, 0.02, 2.35)))
	await stand(1.6, 1.6, pot.global_position)
	await wait(0.6)
	for kind: String in IN:
		if Cards.all.has(kind):
			await _out_of(pot, kind)
	await _out_of(pot, "bowl", 1.5)
	await _out_of(pot, "bowl", PI)
	k.remove_item(pot.id)


func _on_the_counter() -> void:
	var pot := thing("pot", 1)
	var t := k.table_at(Vector2(pot.global_position.x, pot.global_position.z))
	var p := t.out(t.mine(Vector2(pot.global_position.x, pot.global_position.z)) + Vector2(0, -0.62))
	for l in k.of("ladle"):
		k.remove_item(l.id)
	await stand(p.x, p.y, pot.global_position)
	var away := Vector3(pot.global_position.x - p.x, 0, pot.global_position.z - p.y).normalized() * 0.05      # on the far side, where one sees it over the rim
	for kind: String in IN:
		if Cards.all.has(kind):
			await _out_of(pot, kind, 0.0, away)


## everything else that stands open, with a bowl, a glass or an onion in it
func _other_vessels() -> void:
	var kinds := Cards.all.keys().filter(func(n: String) -> bool: return Cards.all[n].has("solid") and not Cards.all[n].solid.is_empty() and Cards.all[n].solid[0].has("wall") \
			and not n in ["frypan", "rice_sack", "bucket"] and not Cards.all[n].has("dips") and not Cards.all[n].has("hangs") and not Cards.all[n].has("fixed") and float(Cards.all[n].solid[0].wall[-1][0]) > 0.085)
	var part := int(OS.get_environment("PART")) if OS.has_environment("PART") else -1
	for i in kinds.size():
		if part >= 0 and i % 4 != part or OS.has_environment("ONLY") and not kinds[i] in OS.get_environment("ONLY").split(","):
			continue
		if OS.has_environment("ONLY") and not kinds[i] in OS.get_environment("ONLY").split(","):      # ONLY=plate,basin: just these
			continue
		var v := k.make(kinds[i], k.new_id(), Transform3D(Basis(), Vector3(1.6, 0.02, 2.35)))
		await stand(1.6, 1.6, v.global_position)
		await wait(0.6)
		if v.is_vessel():
			for kind: String in ["bowl", "glass", "onion"]:
				if Cards.all[kind].solid[0].get("wall", [[0.03]])[-1][0] < float(v.card.solid[0].wall[-1][0]) - 0.02:
					await _out_of(v, kind)
		k.remove_item(v.id)


func _nested() -> void:
	var at := Vector3(0, 60, 0)
	var made := {}
	for kind: String in Cards.all:
		if Cards.all[kind].has("solid") and not Cards.all[kind].solid.is_empty():
			var it := k.make(kind, k.new_id(), Transform3D(Basis(), at))
			it.freeze = true
			made[kind] = it
	var n := 0
	for a: Item in made.values():
		var wall: bool = a.card.solid[0].has("wall")
		if not wall and not a.card.has("tray") or a.card.has("dips"):
			continue
		for b: Item in made.values():
			if a == b or wall and b.round_part() > float(a.card.solid[0].wall[-1][0]) or not wall and b.round_part() > minf(a.card.tray.x, a.card.tray.z):
				continue
			for lean: float in [0.0, 0.5, 1.5, PI]:
				for side: float in [0.0, 0.03]:
					var turned := Basis(Vector3.RIGHT, lean)
					var low := _below(b, turned)
					a.global_transform = Transform3D(Basis(), at)
					b.global_transform = Transform3D(turned, at + Vector3(side, (float(a.card.solid[0].floor) if wall else float(a.card.tray.y)) + low + 0.001, 0))
					n += 1
					if k._lies_in(b, a):
						check("the %s lies in the %s, not the other way round (%.1f)" % [b.kind, a.kind, lean], false)
					if OS.has_environment("LOST") and Kitchen._within(a, b) and not k._lies_in(a, b):
						print("LOST %s in %s %.1f %.2f" % [b.kind, a.kind, lean, side])
	check("every thing in every vessel", n > 1000, n)
	for it: Item in made.values():
		k.remove_item(it.id)


## how far it reaches down when it is turned like this
func _below(it: Item, turned: Basis) -> float:
	var low := 0.0
	if it.skin.mesh == null:
		return ShapeMath.far(it.card.solid, turned.inverse() * Vector3.DOWN)
	for p in _points(it):
		low = maxf(low, -(turned * p).y)
	return low


var _of := {}


func _points(it: Item) -> PackedVector3Array:
	if not _of.has(it):
		var all := it.skin.mesh.get_faces()
		var few := PackedVector3Array()
		for i in range(0, all.size(), maxi(1, all.size() / 600)):
			few.append(it.skin.transform * all[i])
		_of[it] = few
	return _of[it]
