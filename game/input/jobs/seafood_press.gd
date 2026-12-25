extends HandJob
## Pressing the open carp flat: lean on it with an empty hand. Its backbone cracks, and it lies flat for the fire. A short click takes it.

const SECS := 0.9

var _fish: Carp
var _at := Vector3.ZERO
var _t := 0.0
var _cracked := 0
var _firm := 0.0


func title() -> String:
	return "press"


func _sea() -> Seafood:
	return f.cook.kitchen.get_node_or_null("Seafood") as Seafood


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or _sea() == null:
		return null
	var c := hit.collider as Carp
	if c == null or not c.opened() or c.pressed > 0.98 or c.cuts > 0 or c.root != c.id or c.holders or c.inside or c.shelved or c.global_basis.y.y < 0.8:
		return null
	return c


func begin(on: Item, at: Vector3) -> void:
	_fish = on as Carp
	_at = _fish.global_transform.affine_inverse() * at
	_at = _fish.global_transform * Vector3(clampf(_at.x, -0.07, 0.07), 0, clampf(_at.z, -0.12, 0.05))
	_t = 0.0
	_cracked = int(_fish.pressed * 3.0)
	f.cook.kitchen.claim(_fish)


func work_at() -> Vector3:
	return _at


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	h.mood = "press"
	h.squeeze = 0.0
	_firm = smoothstep(0.16, 0.42, _t)
	h.push = _firm
	_at += f.cook.facing() * Vector3(drag.x, 0, drag.y) * 0.3
	if is_instance_valid(_fish) and _fish.pressed < 1.0 and _firm > 0.0:
		_fish.keep_still()
		_sea().press_to(_fish, _fish.pressed + dt * _firm / SECS)
		var n := int(_fish.pressed * 3.0)
		if n > _cracked:
			_cracked = n
			Sfx.play("knife_crack", _at, 0.5, 0.8)
			Sfx.buzz(18)
	var arm := f._arm(_at, 1.0)
	var z := Vector3(arm.x, 0, arm.z).normalized()
	var y := (Vector3.UP + z * 0.12).normalized()
	z = (z - y * z.dot(y)).normalized()
	var high := lerpf(0.075, 0.034, _firm) + lerpf(0.030, 0.012, _firm)
	return Transform3D(Basis(y.cross(z), y, z), Vector3(_at.x, _fish.global_position.y + high, _at.z) + z * 0.03)


func end(moved: float, seconds: float) -> void:
	f.hand().push = 0.0
	f.hand().mood = "rest"
	if not is_instance_valid(_fish):
		return
	if seconds < 0.22 and moved < 0.03:                      # just a click: take it
		f._start_take.call_deferred(_fish)
		return
	_sea().press_to(_fish, _fish.pressed, true)
