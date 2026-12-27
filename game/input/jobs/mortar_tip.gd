extends HandJob
## The whole mortar, mixing bowl or plate over another vessel, or over the ground: it leans, and all of it slides out, a lump at a time.
## A click tips all of it. Keep pressing and let go, and the rest stays in.

const LEANS := 1.75              # radians

var _on: Item                    # what it goes into, or null: the ground
var _spot := Vector3.ZERO
var _lean := 0.0
var _shown := Vector2.ZERO
var _t := 0.0
var _due := 0.0                  # millilitres that are about to go
var _done := true


func _part() -> Mortars:
	return f.cook.kitchen.get_node_or_null("Mortars") as Mortars


func title() -> String:
	return "tip" if _on else "empty"


func motion() -> String:
	return "down"


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or hit.is_empty() or _part() == null:
		return null
	var m := _part().bed(held)
	if m == null or m.empty():
		return null
	var it := hit.collider as Item
	var v := it if it and it.is_vessel() else f.cook.kitchen.vessel_at(hit.position, held)
	if v and v != held and v.round_part() > 0.05 and not _part().stocks.has(v.id):
		_on = v
		return v
	if it or (hit.normal as Vector3).y < 0.6 or not Item.near_ground(hit.position, 0.4):
		return null
	var feet := Vector2(f.cook.place.x, f.cook.place.y)
	var way := Vector2(hit.position.x, hit.position.z) - feet
	var p := feet + way.normalized() * clampf(way.length(), 0.62, 0.90)
	if f.cook.kitchen.table_gap(p) < 0.24:
		return null
	_on = null
	_spot = Vector3(p.x, Clearing.high(p) + 0.60, p.y)
	return held


func _middle() -> Vector3:
	return Vector3(_on.global_position.x, f.cook.kitchen.rim_of(_on) + 0.035, _on.global_position.z) if _on else _spot


## A plate is held over the far side and leans towards you, so that you see it slide
func _pose(lean: float) -> Transform3D:
	var it := f.hand().held
	var see := f.cook.facing()
	var to := see.z if _on else see * Vector3(-0.92, 0, -0.39)
	var level := f._turned(_middle(), true)
	if it.card.has("two"):                                   # with a hand on each side it goes over forwards and to the left, like a pot
		to = (see * (Vector3(-0.41, 0, -0.91) if _on else Vector3(-0.92, 0, -0.39))).normalized()
		level = Basis(Vector3.UP, 0.42 if _on else 0.74) * level
	var b := Basis(Vector3.UP.cross(to).normalized(), lean) * level
	var w: Array = it.card.solid[0].wall[-1]
	var lip := b * (level.inverse() * to * float(w[0]) + Vector3.UP * float(w[1]))
	return Transform3D(b, _middle() - to * (_on.round_part() * 0.35 if _on else 0.0) - lip)


func hover(_dt: float) -> Variant:
	return null


func begin(on: Item, _at: Vector3) -> void:
	_on = on if on != f.hand().held else null
	_lean = 0.0
	_shown = Vector2.ZERO
	_t = 0.0
	_due = 0.0
	_done = false


func work_at() -> Vector3:
	return _middle() + Vector3.UP * (0.02 if _on else -0.30)


func near() -> float:
	return 0.44


func low() -> float:
	return 0.12 if _on else 0.0


func frame(dt: float, drag: Vector2) -> Transform3D:
	var it := f.hand().held
	var m := _part().bed(it)
	if m == null:
		return f.hand().aim
	_t += dt
	var there := it.global_position.distance_to(_pose(0.0).origin) < 0.10 or _t > 0.5 or _lean > 0.0
	if _done or m.empty():
		_done = true
		_lean = move_toward(_lean, 0.0, dt * 4.5)
	elif there:
		_lean = minf(LEANS, _lean + dt * 2.6 + maxf(0.0, drag.y) * 3.0)
	_shown = Glide.ease_to(_shown.x, _shown.y, _lean, 0.12, dt)
	if _shown.x > 0.75 and not _done:
		var wet := m.wetness()
		_due += dt * smoothstep(0.75, 1.4, _shown.x) * (90.0 if wet > Loads.DRY else 60.0) * (1.0 + m.volume() / 150.0)
		if _due > (11.0 if wet > Loads.DRY else 2.0):
			_part().slide(it, _on, _due)
			_due = 0.0
	return _pose(_shown.x)


func end(_moved: float, seconds: float) -> void:
	if seconds > 0.45:
		_done = true


func busy() -> bool:
	return f.hand().held != null and (not _done or _shown.x > 0.25)
