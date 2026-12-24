extends HandJob
## An empty hand on the rim of the hanging pot: it swings where you push it, and on by itself when you let go.

var _on: Hung
var _off := Vector2.ZERO         # how far the hand has gone, metres
var _grip := Transform3D()       # where it holds the rim, in the pot's own space


func title() -> String:
	return "push"


func fits(held: Item, hit: Dictionary) -> Item:
	return hit.collider if held == null and hit and hit.collider is Hung else null


func begin(on: Item, at: Vector3) -> void:
	_on = on
	_off = _on.lean * Hung.LONG
	var inv := on.global_transform.affine_inverse()
	var see := f.cook.facing()
	var p := inv * at
	# on the side where the cook stands, wherever they pointed
	var way := inv.basis * (Vector3(0, 0, 0) + see.z + see.x * clampf(see.x.dot(on.global_basis * p) / 0.3, -0.7, 0.7))
	way = Vector3(way.x, 0, way.z).normalized()
	var r: float = on.card.grips[0].rim
	var c: Vector3 = way * (r - 0.006) + Vector3.UP * (on.card.solid[0].wall[-1][1] - 0.008)
	var u := Vector3.UP.cross(way).normalized()
	var arm := inv.basis * f._arm(on.global_transform * c, 1.0)
	_grip = Grips.best({grips = [{bar = c - u * 0.05, to = c + u * 0.05, r = 0.014, back = Vector3.UP * 0.8 + way * 0.6, diag = 0.0}]}, 1.0, c, arm)


func frame(_dt: float, drag: Vector2) -> Transform3D:
	var see := f.cook.facing()
	var way := see * Vector3(drag.x, 0, drag.y) * 0.42
	_off = (_off + Vector2(way.x, way.z)).limit_length(Hung.FAR * Hung.LONG)
	var h := f.hand()
	var there := _on.global_transform * _grip
	var close := smoothstep(0.10, 0.02, h.aim.origin.distance_to(there.origin))
	h.reach_to = _on
	h.mood = "steady"
	h.near = close
	if close > 0.3:
		_on.held_out(_off)
	return there


func work_at() -> Vector3:
	return _on.top + Vector3(0, 0.27 - Hung.LONG, 0)


func end(_moved: float, _seconds: float) -> void:
	_on.held_out(Vector2.INF)
	f.hand().reach_to = null
	f.hand().mood = "rest"
