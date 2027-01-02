extends HandJob
## Out of the pan onto something flat: a bread, a board, a tray. Press on it: the pan leans, and what is in it slides out
## over the rim, an egg in one piece. Let go, and the rest stays. Pull down and it goes faster; a click is all of it. Over a bowl or a plate it is the same pour as with everything else.

var _v: Item
var _spot := Vector3.ZERO
var _tip := 0.0
var _pulled := 0.0               # radians you pulled it over, and so far it leans by itself as long as you press
var _leaned := 0.0
var _shown := 0.0
var _fast := 0.0
var _t := 0.0
var _over := false
var _whole := false              # just a click: all of it slides out


func title() -> String:
	return "pour"


func motion() -> String:
	return easiest("down")


func fits(held: Item, hit: Dictionary) -> Item:
	var fry := f.cook.kitchen.get_node_or_null("Frying") as Frying
	if fry == null or held == null or hit.is_empty() or not fry.pans.has(held.id):
		return null
	if f.working() and _v:
		return _v if is_instance_valid(_v) else null
	if fry.pans[held.id].bits.is_empty():
		return null
	var it := hit.collider as Item
	if it == null or it == held or it.is_vessel() or it.holders:
		return null
	if Frying.flat_of(it).x < 0.045:                         # food that lies on a plate already: the plate is meant
		it = fry._under(hit.position + Vector3.UP * 0.03, held)
		if it == null or it.is_vessel() or it.holders:
			return null
	var top := Frying.flat_of(it)
	if top.x < 0.045:
		return null
	_v = it
	_spot = _aimed(hit.position, top)
	return it


## with a plate in your other hand: onto that
func into(held: Item, v: Item, _ever: bool) -> bool:
	var fry := f.cook.kitchen.get_node_or_null("Frying") as Frying
	return fry != null and fry.pans.has(held.id) and not fry.pans[held.id].bits.is_empty() and Plates.is_one(v)


## where on it: not over its edge
func _aimed(p: Vector3, top: Vector2) -> Vector3:
	var c := _v.global_position
	var off := Vector3(p.x - c.x, 0, p.z - c.z).limit_length(maxf(0.0, top.x - 0.06))
	return Vector3(c.x + off.x, c.y + top.y, c.z + off.z)


func begin(on: Item, at: Vector3) -> void:
	_v = on
	_spot = _aimed(at, Frying.flat_of(on))
	_tip = 0.0
	_pulled = 0.0
	_leaned = 0.0
	_shown = 0.0
	_fast = 0.0
	_t = 0.0
	_over = false
	_whole = false


func hover(_dt: float) -> Variant:
	return _pose(0.0)


func _pose(tip: float) -> Transform3D:
	var it := f.hand().held
	var to := (-f.cook.facing().x * 0.9 - f.cook.facing().z * 0.45).normalized()      # it runs out to the left and towards you, as with every pour
	var level := f._turned(_spot, true)
	var b := Basis(Vector3.UP.cross(to).normalized(), tip) * level
	var rim: Array = it.card.solid[0].wall[-1]
	var there := _spot - to * 0.035 + Vector3.UP * 0.045
	return Transform3D(b, there - b * (level.inverse() * to * float(rim[0]) + Vector3.UP * float(rim[1])))


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	if is_instance_valid(_v) and _v.holders and _v != f.hand().held:      # the other hand brings it under the rim first
		_spot = _aimed(_v.global_position, Frying.flat_of(_v))
		if not f.met():
			_t = minf(_t, 0.1)
			drag = Vector2.ZERO
			if not _over:
				return _pose(0.0)
	_pulled = clampf(_pulled + drag.y * 3.9, -1.5, 2.0)
	if _whole or _t > 0.35 and helped():
		_leaned = minf(_leaned + dt * (FOOD_SLIDES if _whole else 0.9), 1.5)
	if _whole and _t > 1.7:
		_whole = false
		_over = true
	_tip = move_toward(_tip, 0.0, dt * 5.0) if _over else move_toward(_tip, tipped(_leaned, _pulled, 2.0), dt * FOOD_SLIDES)
	var e := Glide.ease_to(_shown, _fast, maxf(_tip, 0.0 if _over else 0.22 * smoothstep(0.05, 0.25, _t)), 0.13, dt)
	_shown = e.x
	_fast = e.y
	return _pose(_shown)


func work_at() -> Vector3:
	return _spot


func near() -> float:
	return 0.52


func end(moved: float, seconds: float) -> void:
	_whole = moved < 0.03 and seconds < 0.22
	_over = not _whole


func busy() -> bool:
	return _whole or _shown > 0.10


func forget() -> void:
	_whole = false
