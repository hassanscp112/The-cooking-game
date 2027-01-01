extends "res://input/jobs/seafood_dress.gd"
## The brush on any meat that lies or hangs somewhere. Press on the meat and move, and it is painted; held still, the brush goes round on it by itself.
## A dry brush fetches sauce first, out of the nearest crock. On a crock or a bowl a click dips it in. See grill/glaze.gd

const REACH := 1.75              # from the cook's head, metres: so far a dry brush goes for its sauce
var _meat: Food
var _from: Item                  # where a dry brush gets it
var _eye := Vector2.ZERO         # where the brush is on a plane through the meat that looks at the cook
var _hit := {}
var _was := []                   # the last place: [in the meat's own space]
var _since := 0.0


func title() -> String:
	return "dip" if _meat == null else "brush"


func motion() -> String:
	return "" if _meat == null else "side"


func alone(_t_: float) -> Vector2:
	if _meat == null or _bowl:
		return Vector2.ZERO
	return rounds(_since, 0.26, 1.9) + Vector2(0.10 * sin(_since * 0.9), 0.0)


func fits(held: Item, hit: Dictionary) -> Item:
	if f.working() and _meat and is_instance_valid(_meat) and held is SauceTool:
		return _meat
	_bowl = null
	_meat = null
	_from = null
	var k := f.cook.kitchen
	if not held is SauceTool or hit.is_empty() or Glaze.at(k) == null:
		return null
	var o := hit.collider as Food
	var r := Roast.at(k)
	if r and (r.meant(hit, f.cook.head) or hit.collider == r.pan):           # the roast on its cord knows that better
		return null
	if o and Glaze.takes(o) and o.holders.is_empty():
		_from = null if held.ml > 1.0 else _nearest(held)
		if held.ml > 1.0 or _from:
			_meat = o
			return o
		return null
	var v := hit.collider as Item
	if v and not v.is_vessel():
		v = k.vessel_at(hit.position, held)
	if not _has(v, held):
		return null
	_bowl = v
	return v


func _has(v: Item, held: Item) -> bool:
	var l := f.cook.kitchen.get_node_or_null("Liquids") as Liquids
	return v != null and l != null and v != held and v.holders.is_empty() and l.wet(v) and l.tops.has(v.id)


func _nearest(held: Item) -> Item:
	var best: Item = null
	var near := REACH
	for v: Item in f.cook.kitchen.having("sauces"):
		var d := v.global_position.distance_to(f.cook.head)
		if d < near and _has(v, held):
			near = d
			best = v
	return best


func begin(_on: Item, at: Vector3) -> void:
	_t = 0.0
	_since = 0.0
	_down = 0.0
	_wet = false
	_over = false
	_lean = Vector3.ZERO
	_went = 0.0
	_hiss = 0.0
	_was = []
	_hit = {}
	if _meat:
		_eye = _on_plane(at)
		_bowl = _from


func _middle() -> Vector3:
	return _meat.global_transform * _meat.heart()


func _axes() -> Basis:
	return f.cook.camera.global_basis


func _on_plane(at: Vector3) -> Vector2:
	var c := _middle()
	var b := _axes()
	var see := f.cook.head
	var p: Variant = Plane(b.z, c).intersects_ray(see, at - see)
	var q: Vector3 = (p if p else at) - c
	return Vector2(q.dot(b.x), q.dot(b.y))


func work_at() -> Vector3:
	if _meat and is_instance_valid(_meat):
		return _middle()
	return _bowl.global_position + Vector3.UP * 0.03 if is_instance_valid(_bowl) else f.hand().aim.origin


func near() -> float:
	return 0.50


func low() -> float:
	return 0.0


func left(_dt: float) -> Variant:
	return null


func help() -> Item:
	return _bowl if _meat == null else null


func _dips() -> Dips:
	return Glaze.at(f.cook.kitchen).dips


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var it := f.hand().held as SauceTool
	if it == null:
		return f.hand().aim
	if _bowl:
		if not is_instance_valid(_bowl):
			_bowl = null
			return f.hand().aim
		if _meat and _t >= DIP:                              # and now with it to the meat
			_bowl = null
			_t = 0.0
		else:
			return _dip(it)
	if not is_instance_valid(_meat) or _meat.holders or f.cook.kitchen.thing(_meat.id) == null:
		return f.hand().aim
	if it.ml < 0.3 and _down >= 1.0 and not _over:           # all of it is on the meat
		_from = _nearest(it)
		if _from:
			_bowl = _from
			_t = 0.0
			_wet = false
			_down = 0.0
			_was = []
			return _dip(it)
	_since += dt
	_went += drag.length()
	_eye += Vector2(drag.x, -drag.y) * MOUSE
	var b := _axes()
	var under: Variant = under_finger(Plane(b.z, _middle())) if _went > 0.02 else null
	if under:
		_eye = Vector2(((under as Vector3) - _middle()).dot(b.x), ((under as Vector3) - _middle()).dot(b.y))
	_eye = _eye.limit_length(_meat.wide() + 0.02)
	_look()
	if _hit.is_empty():
		return f.hand().aim
	_down = smoothstep(0.08, 0.22, _t)
	var on: Vector3 = _hit.position
	var mine := _meat.global_transform.affine_inverse()
	if _down >= 1.0:
		var l := mine * on
		if _was:
			var go: float = (_was[0] as Vector3).distance_to(l)
			if go > 0.007:
				Glaze.at(f.cook.kitchen).stroke(it, _meat, _was[0], l, (mine.basis * (_hit.normal as Vector3)).normalized())
				f.done[title()] = true
				_was = [l]
				_hiss -= go
				if _hiss <= 0.0:
					_hiss = 0.085
					Sfx.play("fish_brush", on, 0.35 if it.ml > 0.2 else 0.18, randf_range(0.92, 1.12))
		else:
			_was = [l]
	var v := b.x * drag.x - b.y * drag.y
	_lean = _lean.lerp(v * MOUSE / maxf(dt, 0.001), 1.0 - exp(-12.0 * dt)).limit_length(0.6)
	return _pose(it, on, _hit.normal, 0.040 * (1.0 - _down) - 0.002)


## Where the eye meets the meat there. Beside it, the brush goes along its edge
func _look() -> void:
	var c := _middle()
	var b := _axes()
	var e := _eye
	var out: Array[RID] = [f.hand().held.get_rid()]
	for k in 8:
		var p := c + b.x * e.x + b.y * e.y
		var q := PhysicsRayQueryParameters3D.create(f.cook.head, f.cook.head + (p - f.cook.head) * 1.5, Item.LAYER | Item.CARRIED)
		q.exclude = out
		var hit := f.cook.get_world_3d().direct_space_state.intersect_ray(q)
		for n in 3:
			if hit.is_empty() or hit.collider == _meat:
				break
			q.exclude = q.exclude + [hit.rid]
			hit = f.cook.get_world_3d().direct_space_state.intersect_ray(q)
		if hit and hit.collider == _meat:
			var n_ := hit.normal as Vector3
			hit.normal = (_hit.normal as Vector3).lerp(n_, 0.30).normalized() if _hit else n_
			_hit = hit
			_eye = e
			return
		e *= 0.86


func end(_moved: float, _seconds: float) -> void:
	_over = true


func busy() -> bool:
	return _bowl != null and _over and _t < DIP and _meat == null
