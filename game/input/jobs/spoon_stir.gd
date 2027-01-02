extends "res://input/jobs/mortar_spoon.gd"
## The wooden spoon in every other vessel: a bowl of eggs and flour, a pot, a pan with onions in it. Press and it goes in and round, hold and it goes
## round by itself. What that does everybody sees from the spoon: the liquids are pushed (Liquids), what lies on the iron is moved (Frying), rice and the
## like I turn over myself.

var _tick := 0.0
var _last := Vector2.ZERO


func title() -> String:
	return "mix"


func alone(t: float) -> Vector2:
	return rounds(t, 0.42, 1.5)


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or held.kind != "mixing_spoon" or hit.is_empty() or _part() == null or _part().loads.has(held):
		return null
	var it := hit.collider as Item
	var v := it if it and it.is_vessel() else f.cook.kitchen.vessel_at(hit.position, held)
	if v == null or v == held or v.inside or v.global_basis.y.y < 0.9 or v.round_part() < 0.045 or _part().beds.has(v.id) or not _full(v):
		return null
	if v.holders and not v.holders.has(f.other()):           # one may hold it in the other hand
		return null
	_v = v
	if _state == OVER:
		var q := v.global_transform.affine_inverse() * (hit.position as Vector3)
		_want = _inside(Vector2(q.x, q.z))
	return v


func _full(v: Item) -> bool:
	var k := f.cook.kitchen
	var l := k.get_node_or_null("Liquids") as Liquids
	var g := Grains.at(k)
	var p := k.get_node_or_null("Frying") as Frying
	return l and l.brews.has(v.id) and l.brews[v.id].amount() > 4.0 or g and g.ml(v) > 3.0 or p and p.pans.has(v.id) and not p.pans[v.id].bits.is_empty()


func help() -> Item:
	return null


func _stir(dt: float, drag: Vector2) -> Transform3D:
	var it := f.hand().held
	if it == null or not is_instance_valid(_v):
		return f.hand().aim
	_t += dt
	var by := Vector2.ZERO if _let else drag * (FINGER if f.by_finger else MOUSE)
	_moved += by.length()
	var way := _v.global_basis.inverse() * (f.cook.facing() * Vector3(by.x, 0, by.y))
	_want = _inside(_want + Vector2(way.x, way.z))
	_at = _at.lerp(_want, 1.0 - exp(-20.0 * dt))
	_high = lerpf(_high, _ground() + 0.0055, 1.0 - exp(-14.0 * dt))
	_tick += dt
	if _tick > 0.05:
		var far := _at - _last
		if far.length() > 0.003 and not _in_a_pan() and _high < _ground() + 0.03:
			var g := Grains.at(f.cook.kitchen)
			if g and g.ml(_v) > 1.0:
				g.stir(_v, _at, 0.045, clampf(far.length() * 14.0, 0.05, 0.55), far)
		_last = _at
		_tick = 0.0
	return _pose()


func _in_a_pan() -> bool:
	return _v.card.has("pool")


## where its bottom is, there
func _ground() -> float:
	var p := f.cook.kitchen.get_node_or_null("Frying") as Frying
	if p and p.pans.has(_v.id):
		return p.pans[_v.id].ground(_at.length()).x
	var w := Grains.inside(_v)
	for n in w.size() - 1:
		if _at.length() < float(w[n + 1][0]):
			return lerpf(float(w[n][1]), float(w[n + 1][1]), clampf(inverse_lerp(float(w[n][0]), float(w[n + 1][0]), _at.length()), 0.0, 1.0))
	return float(w[-1][1])


func end(_m: float, _seconds: float) -> void:
	_let = false
	_go(OVER)


func busy() -> bool:
	return false
