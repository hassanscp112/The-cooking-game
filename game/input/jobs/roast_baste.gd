extends "res://input/jobs/seafood_dress.gd"
## The brush, on what hangs on its cord beside the camp fire. A click on the pan under it or on any other vessel dips it in; keep pressing on the meat and
## your movement is the stroke. The meat goes on turning under it, so a brush held still paints all round it.

const LIFT := 0.045
var _r: Roast
var _eye := Vector2.ZERO         # where the brush is, in an upright plane through the cord that looks at the cook
var _hit := {}
var _was := []


func motion() -> String:
	return "" if _bowl else "up"


## the meat turns under it, that is enough
func alone(_t: float) -> Vector2:
	return Vector2.ZERO


func fits(held: Item, hit: Dictionary) -> Item:
	_bowl = null
	if not held is SauceTool or hit.is_empty():
		return null
	_r = Roast.at(f.cook.kitchen)
	if _r == null:
		return null
	if _r.meant(hit, f.cook.head):
		return _r.hung
	if held != _r.brush and hit.collider != _r.pan and _sea():             # the bowls of the masgouf are its own business
		return null
	var v := hit.collider as Item
	if v and not v.is_vessel():
		v = f.cook.kitchen.vessel_at(hit.position, held)
	var l := f.cook.kitchen.get_node_or_null("Liquids") as Liquids
	if v == null or l == null or v == held or v.holders or not (l.pours(v) if v == _r.pan else l.wet(v) and l.tops.has(v.id)):      # a few drops of fat are enough
		return null
	_bowl = v
	return v


func begin(_on: Item, at: Vector3) -> void:
	_t = 0.0
	_down = 0.0
	_wet = false
	_over = false
	_lean = Vector3.ZERO
	_went = 0.0
	_hiss = 0.0
	_was = []
	_hit = {}
	if _bowl == null:
		var c := _r.hook.global_position
		_eye = _on_plane(at, c)


func _side() -> Vector3:
	var see := f.cook.head - _r.hook.global_position
	return Vector3.UP.cross(Vector3(see.x, 0, see.z).normalized())


## the place in that plane that lies behind this one, seen from the eye
func _on_plane(at: Vector3, c: Vector3) -> Vector2:
	var see := f.cook.head - c
	var p: Variant = Plane(Vector3(see.x, 0, see.z).normalized(), c).intersects_ray(f.cook.head, at - f.cook.head)
	var q: Vector3 = (p if p else at) - c
	return Vector2(q.dot(_side()), q.y)


func work_at() -> Vector3:
	return _bowl.global_position + Vector3.UP * 0.03 if _bowl else _r.hook.global_position + Vector3(0, clampf(_eye.y, -0.42, -0.16), 0)


func near() -> float:
	return 0.62


func low() -> float:
	return 0.25 if _bowl == null else 0.0


func left(_dt: float) -> Variant:
	return null


func _level() -> float:
	return _bowl.global_position.y + 0.030 if _bowl == _r.pan else super._level()


func _dips() -> Dips:
	return _r.dips


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var it := f.hand().held as SauceTool
	if it == null or _bowl == null and _r.hung == null:
		return f.hand().aim
	if _bowl:
		return _dip(it) if is_instance_valid(_bowl) else f.hand().aim
	var c := _r.hook.global_position
	_went += drag.length()
	_eye += Vector2(drag.x, -drag.y) * MOUSE
	var see := f.cook.head - c
	var under: Variant = under_finger(Plane(Vector3(see.x, 0, see.z).normalized(), c)) if _went > 0.02 else null
	if under:
		_eye = Vector2((under - c).dot(_side()), under.y - c.y)
	_eye = Vector2(clampf(_eye.x, -0.22, 0.22), clampf(_eye.y, -0.75, -0.10))
	_look()
	if _hit.is_empty():
		return f.hand().aim
	_r.slows(dt)
	_down = smoothstep(0.10, 0.26, _t)
	var on: Vector3 = _hit.position
	if _down >= 1.0:
		var s := _r.skin_at(on, 0.06)
		if s:
			if _was and _was[0] == s[0] and is_instance_valid(_was[0]):
				var go: float = (_was[1] as Vector3).distance_to(s[1])
				if go > 0.008:
					_r.baste(it, s[0], _was[1], s[1])
					_was = s
					_hiss -= go
					if _hiss <= 0.0:
						_hiss = 0.09
						Sfx.play("fish_brush", on, 0.35 if it.ml > 0.2 else 0.18, randf_range(0.92, 1.12))
			else:
				_was = s
	_lean = _lean.lerp(Vector3(0, -drag.y, 0) * MOUSE / maxf(dt, 0.001) + _side() * drag.x * MOUSE / maxf(dt, 0.001), 1.0 - exp(-12.0 * dt)).limit_length(0.6)
	return _pose(it, on, _hit.normal, LIFT * (1.0 - _down) - 0.002)


## where the eye sees the meat there. Beside it the brush goes along its edge
func _look() -> void:
	var c := _r.hook.global_position
	var x := _eye.x
	for k in 8:
		var p := c + _side() * x + Vector3.UP * _eye.y
		var q := PhysicsRayQueryParameters3D.create(f.cook.head, f.cook.head + (p - f.cook.head) * 1.4, Item.LAYER)
		var out: Array[RID] = [f.hand().held.get_rid()]
		for n in 4:
			q.exclude = out
			var hit := f.cook.get_world_3d().direct_space_state.intersect_ray(q)
			if hit.is_empty():
				break
			if hit.collider is Food and (hit.collider == _r.hung or hit.collider.on_body == _r.hung) or hit.collider == _r.hung:
				var n_ := hit.normal as Vector3
				hit.normal = (_hit.normal as Vector3).lerp(n_, 0.25).normalized() if _hit else n_
				_hit = hit
				_eye.x = x
				return
			out.append(hit.rid)
		x = move_toward(x, 0.0, 0.03)


func end(_moved: float, _seconds: float) -> void:
	_over = true
