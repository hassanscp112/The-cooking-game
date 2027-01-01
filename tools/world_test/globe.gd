class_name Globe
## Where things are on a world that is 300 km round, and where the engine's own (0, 0, 0) lies on it.
## A place on the map is two numbers with double precision (GDScript's own float), x from 0 to ROUND and then from 0 again, z from north to south. The engine, the
## graphics card and physics only count with single precision, good to a hair near their zero and only to 1.5 cm at 150 km. So their zero comes along with whoever plays:
## once they are FAR from it, everything is put back by whole steps in one frame. What friends tell each other are places on the map, never the engine's.

const ROUND := 300000.0
const STEP := 256.0                                          # the zero only moves by this much, which single precision holds without a rest
static var far := 512.0
static var x := 0.0                                          # where the engine's zero lies on the map
static var z := 0.0
static var moves := 0
static var took := 0                                         # microseconds the last move took


static func short_way(dx: float) -> float:
	return fposmod(dx + ROUND * 0.5, ROUND) - ROUND * 0.5


## a place on the map, as the engine counts now
static func here(mx: float, mz: float, y := 0.0) -> Vector3:
	return Vector3(short_way(mx - x), y, mz - z)


static func map_x(p: Vector3) -> float:
	return fposmod(x + p.x, ROUND)


static func map_z(p: Vector3) -> float:
	return z + p.z


static func settle(mx: float, mz: float) -> void:
	if far > 1e9:                                            # for tests: it stays where it is, 0 on the map
		x = 0.0
		z = 0.0
		return
	x = fposmod(roundf(mx / STEP) * STEP, ROUND)
	z = roundf(mz / STEP) * STEP


## is the eye too far from zero? Then everything under `root` comes back to it. True: it did
static func follow(eye: Vector3, root: Node) -> bool:
	if maxf(absf(eye.x), absf(eye.z)) < far:
		return false
	shift(Vector3(roundf(eye.x / STEP) * STEP, 0.0, roundf(eye.z / STEP) * STEP), root)
	return true


static func shift(by: Vector3, root: Node) -> void:
	var t := Time.get_ticks_usec()
	x = fposmod(x + by.x, ROUND)
	z += by.z
	for n in root.get_children():
		if n.is_in_group("map"):                             # the lands count from their own zeros and only need to be told where those lie now
			n.position -= by
		elif n is Node3D:
			_back(n, by, false)
	took = Time.get_ticks_usec() - t
	moves += 1


## the node itself (its children come along, unless they said they wouldn't), and whatever its script remembers of places
static func _back(n: Node, by: Vector3, moved: bool) -> void:
	if n is Node3D and (not moved or n.top_level):
		n.position -= by
		moved = true
	if n.has_method("shifted"):                              # it knows itself what it remembers, which is the only sure way
		n.shifted(by)
	elif n is Node3D and n.get_script() and not n.is_in_group("counts_itself"):
		var eye: Vector3 = n.global_position + by
		for p: Dictionary in n.get_property_list():
			if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				var v: Variant = n.get(p.name)
				if v is Object:
					if v is RefCounted and v.has_method("shifted"):
						v.shifted(by)
					continue
				var w: Variant = _put(v, by, eye)
				if w != null:
					n.set(p.name, w)
	for c in n.get_children():
		_back(c, by, moved)


## A remembered place near this thing is as far from zero as the thing is, hundreds of metres; a direction or a distance is a few. So the number itself tells which it is
static func _is_place(v: Vector3, by: Vector3, near: Vector3) -> bool:
	return v.is_finite() and Vector2(v.x - near.x, v.z - near.z).length() < 60.0 and Vector2(v.x, v.z).length() > 200.0


static func _put(v: Variant, by: Vector3, near: Vector3) -> Variant:
	match typeof(v):
		TYPE_VECTOR3:
			return v - by if _is_place(v, by, near) else null
		TYPE_TRANSFORM3D:
			return Transform3D(v.basis, v.origin - by) if _is_place(v.origin, by, near) else null
		TYPE_ARRAY:
			for i in v.size():
				var w: Variant = _put(v[i], by, near)
				if w != null:
					v[i] = w
		TYPE_DICTIONARY:
			for k: Variant in v:
				var w: Variant = _put(v[k], by, near)
				if w != null:
					v[k] = w
		TYPE_PACKED_VECTOR3_ARRAY:
			var any := false
			for i in v.size():
				if _is_place(v[i], by, near):
					v[i] -= by
					any = true
			return v if any else null
	return null
