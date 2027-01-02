extends HandJob
## Bread, a stick of carrot, any food in your hand over a paste or a sauce: a click dips it in, and it comes up with some of it on.

const LONG := 0.55               # seconds

var _v: Item
var _at := Vector2.ZERO
var _t := 0.0
var _did := false


func _part() -> Mortars:
	return f.cook.kitchen.get_node_or_null("Mortars") as Mortars


func title() -> String:
	return "dip"


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or hit.is_empty() or _part() == null or not held.card.get("food", false) or held.mass > 0.6 or not held.cargo.is_empty():
		return null
	var it := hit.collider as Item
	var v := it if it and it.is_vessel() else f.cook.kitchen.vessel_at(hit.position, held)
	var m := _part().bed(v)
	if m == null or v.holders or _part().tears(held, v) or m.runs() < Loads.DRY or m.volume() + Mash._sum(m.over) < 4.0:
		return null
	var q := v.global_transform.affine_inverse() * (hit.position as Vector3)
	_v = v
	_at = Vector2(q.x, q.z).limit_length(m.reach * 0.62)
	return v


func begin(on: Item, _p: Vector3) -> void:
	_v = on
	_t = 0.0
	_did = false


## Long things go in with their thin end, the rest with an edge
func _pose(deep: float) -> Transform3D:
	var it := f.hand().held
	var m := _part().bed(_v)
	var top := maxf(m.top_at(_at.x, _at.y), 0.012)
	var p := _v.global_transform * Vector3(_at.x, top, _at.y) + Vector3.UP * lerpf(0.055, -0.006, deep)
	var level := f._turned(p, false)
	if it is Food:
		var half: Vector3 = it.box()[0]
		var i := half.max_axis_index()
		var next := maxf(half[(i + 1) % 3], half[(i + 2) % 3])
		if half[i] > next * 1.4:
			var end: Vector3 = (it.box()[1] as Basis)[i].normalized()
			var by := end.dot(it.heart())
			if by > 0.0 or by > -0.001 and (level * end).y > 0.0:      # away from the thick end; no thick end: the lower one
				end = -end
			var see := f.cook.facing()
			var goal := (see.x * -0.35 - see.z * 0.45 + Vector3.DOWN * 0.82).normalized()
			var b := Basis(Quaternion(level * end, goal)) * level
			return Transform3D(b, p - b * (end * half[i]))
		return Transform3D(Basis(f.cook.facing().x, 0.55) * level, p + Vector3.UP * (minf(half.x, minf(half.y, half.z)) + 0.35 * half[i]))
	return Transform3D(Basis(f.cook.facing().x, 0.55) * level, p + Vector3.UP * 0.03)


func hover(_dt: float) -> Variant:
	return null


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	if f.hand().held == null or not is_instance_valid(_v):
		return f.hand().aim
	if _t > LONG * 0.55 and not _did:
		_did = true
		_part().dip(f.hand().held, _v, _at)
	return _pose(sin(PI * clampf(_t / LONG, 0.0, 1.0)))


func work_at() -> Vector3:
	return _v.global_position + Vector3.UP * 0.05 if is_instance_valid(_v) else f._spot


func near() -> float:
	return 0.36


func low() -> float:
	return 0.18


func busy() -> bool:
	return _t < LONG and f.hand().held != null
