extends HandJob
## An empty hand on powder in the mortar: two fingers take a pinch of it, ready to sprinkle. At its rim one takes the whole mortar as ever.

func _part() -> Mortars:
	return f.cook.kitchen.get_node_or_null("Mortars") as Mortars


func title() -> String:
	return "pinch"


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or _part() == null:
		return null
	var v := hit.collider as Item
	var m := _part().bed(v)
	if m == null or v.holders or v.inside or m.soft() < 0.3 or m.wetness() > Loads.DRY:
		return null
	var p := v.global_transform.affine_inverse() * (hit.position as Vector3)
	if p.y > m._brim - 0.022 and m._brim > 0.05 or Vector2(p.x, p.z).length() > m.reach * 0.92:
		return null
	return v


func begin(on: Item, at: Vector3) -> void:
	var p := on.global_transform.affine_inverse() * at
	var m := _part().bed(on)
	var q := _best(m, Vector2(p.x, p.z).limit_length(m.reach * 0.75))
	var it := _part().loads.pinch(on, q)
	if it:
		_go.call_deferred(it)


## where there is most of it, near where you point
func _best(m: Mash, p: Vector2) -> Vector2:
	var best := p
	var most := -1.0
	for k in 13:
		var q := p + (Vector2.from_angle(k * 0.97) * 0.012 * (1 + k % 3) if k else Vector2.ZERO)
		var h := m.top_at(q.x, q.y) - m.floor_at(q.x, q.y) - q.distance_to(p) * 0.05
		if q.length() < m.reach * 0.8 and h > most:
			most = h
			best = q
	return best


## from here on it is a thing like any other, and the hand picks it up as always
func _go(it: Item) -> void:
	if is_instance_valid(it):
		f._spot = it.global_position
		f._start_take(it)


func frame(_dt: float, _drag: Vector2) -> Transform3D:
	return f.hand().aim


func work_at() -> Vector3:
	return f.over.global_position + Vector3.UP * 0.05 if f.over else f.cook.head
