extends HandJob
## From hand to hand: point at somebody who is hungry with something for them in your hand, and click. Your arm goes out, they close
## both hands round it, and yours is empty. Works with either hand; the other one keeps what it has.

const ARM := 2.05                # so far away they may stand: across the counter, you lean over and they reach out
const LONG := 2.6                # seconds until you give up holding it out

var _t := 0.0
var _to: Traveler
var _on := false


func title() -> String:
	return "give"


func _guests() -> Guests:
	return f.cook.kitchen.get_node_or_null("Guests") as Guests


## one under the pointer that wants it, or null
func _who(held: Item) -> Traveler:
	var g := _guests()
	if g == null or held == null:
		return null
	var a := f.cook.camera.project_ray_origin(f.at)
	var n := f.cook.camera.project_ray_normal(f.at)
	var near := ARM + 0.9 if f._hit.is_empty() else a.distance_to(f._hit.position) + 0.25
	var best: Traveler = null
	for t_: Variant in g.who.values():
		if not is_instance_valid(t_) or not t_.visible:
			continue
		var t: Traveler = t_
		var hands := g.wants_at(t, held)
		if Vector2(hands.x - f.cook.place.x, hands.z - f.cook.place.y).length() > ARM:
			continue
		var chest := t.global_transform * t.puppet.joint("chest") + Vector3.DOWN * 0.25       # who sits has it behind the feet
		var p := Geometry3D.get_closest_points_between_segments(a, a + n * near, chest, t.global_transform * t.puppet.joint("head") + Vector3.UP * 0.20)
		var d := p[0].distance_to(a)
		if d < near and (p[0].distance_to(p[1]) < 0.26 + d * 0.015 or Geometry3D.get_closest_point_to_segment(hands, a, a + n * near).distance_to(hands) < 0.12) and g.wants(t, held):
			near = d
			best = t
	return best


func fits_place(held: Item, _hit: Dictionary) -> bool:
	_on = false
	return _who(held) != null


func either() -> bool:
	return true


func begin(_it: Item, _at: Vector3) -> void:
	_to = _who(f.hand().held)
	_t = 0.0
	_on = _to != null


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var it := f.hand().held
	if it == null or not is_instance_valid(_to) or not _guests().wants(_to, it) and _t < 0.1:
		_on = false
	if it == null:
		return f.hand().aim
	var p := work_at()
	if not _on:
		return it.global_transform
	return Transform3D(f._turned(p, false, f.hand()), p)


func work_at() -> Vector3:
	return _guests().wants_at(_to, f.hand().held) if is_instance_valid(_to) else f._spot


func near() -> float:
	return 0.85


func pace() -> float:
	return 0.42


## a click is enough: it stays out there until they have it
func busy() -> bool:
	if _on and (f.hand().held == null or _t > LONG):
		_on = false
	return _on
