extends HandJob
## The basket from your arm: onto its hook, or down on the ground where you point.

var _g: Gather
var _on: Trug
var _to := Transform3D()
var _hook := false
var _t := 0.0
var _done := false


func title() -> String:
	return "put"


func glass() -> String:
	return "look"


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or hit.collider is Item:
		return null
	_g = f.cook.kitchen.get_node_or_null("Gather")
	var t := _g.trug_of(f.cook.kitchen.me()) if _g else null
	if t == null:
		return null
	var p: Vector3 = hit.position
	var i := _g.hooks.find(hit.collider)
	if hit.collider is HorseBody and Journey.on:              # anywhere at its loins: it has a hook there, if it wears the saddle
		var r := f.cook.kitchen.get_node_or_null("Ride") as Ride
		i = r.hook_near(p) if r and r.horse == hit.collider.horse else -1
	if i >= 0 and _g.free_hook(i):
		_to = _g.hung(i)
		_hook = true
	elif hit.collider is StaticBody3D and hit.normal.y > 0.75 and p.y - Clearing.high(Vector2(p.x, p.z)) < 0.3 and f._near(p) and Clearing.water_at(Vector2(p.x, p.z)) < p.y - 0.02 and _g.plant_near(p, 0.5, f.cook.place)[0] < 0 and not _g.on_floor(p, 0.30, f.cook.place):
		var yaw := f.cook.yaw + 0.5
		_to = Transform3D(Basis(Vector3.UP, yaw), p)
		for k in 6:                                          # on the highest ground under its edge
			var e := _to * Vector3(cos(k * TAU / 6.0) * 0.11, 0, sin(k * TAU / 6.0) * 0.15)
			_to.origin.y = maxf(_to.origin.y, Clearing.high(Vector2(e.x, e.z)))
		_hook = false
	else:
		return null
	_on = t
	return t


func begin(_o: Item, _at: Vector3) -> void:
	_t = 0.0
	_done = false


func work_at() -> Vector3:
	return _to.origin + Vector3.UP * 0.15


func near() -> float:
	return 0.62


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	h.mood = "fist"
	if not _done:
		_done = true
		_g.act("lay", [_on.id, _to, _hook])
	var g := _on.global_transform * _on.easy_grip(1.0, Vector3(0, Trug.HANDLE, 0), _on.global_basis.inverse() * f._arm(_on.global_position, 1.0))
	return g


func busy() -> bool:
	return _t < 0.36
