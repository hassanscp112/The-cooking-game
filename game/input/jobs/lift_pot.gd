extends HandJob
## An empty hand on the handle or the chain of the hanging pot: up and down with it. It is heavy, and it stays in the link where you let go.
## Low over the fire it boils hard, in the middle it simmers, high up it only keeps warm.

const FAST := 0.52               # metres for once across the height of the picture

var _on: Hung
var _goal := 0.0
var _grip := Transform3D()       # where it holds the handle, in the pot's own space
var _went := 0.0
var _takes := false               # a click on a journey: both hands take it off its hook


func title() -> String:
	return "lift"


func motion() -> String:
	return "fro"


func fits(held: Item, hit: Dictionary) -> Item:
	if held:
		return null
	if hit and hit.collider is Hung:
		if hit.collider.where != "chain":                    # it is off its hook: one takes it like anything else
			return null
		return hit.collider if (hit.collider.global_transform.affine_inverse() * (hit.position as Vector3)).y > 0.40 else null
	# the chain and the handle are thin: beside them is near enough
	var a := f.cook.camera.project_ray_origin(f.at)
	var n := f.cook.camera.project_ray_normal(f.at)
	for it: Hung in f.cook.kitchen.every(Hung):
		if it.global_position.distance_squared_to(a) < 9.0 and it.where == "chain":
			var t: Transform3D = it.global_transform
			for bar: Array in [[Vector3(0, 0.60, 0), Vector3(0, 0.95, 0), 0.05], [Vector3(0, 0.60, 0), Vector3(0.24, 0.47, 0), 0.04], [Vector3(0, 0.60, 0), Vector3(-0.24, 0.47, 0), 0.04]]:
				var p := Geometry3D.get_closest_points_between_segments(a, a + n * 3.0, t * (bar[0] as Vector3), t * (bar[1] as Vector3))
				if p[0].distance_to(p[1]) < float(bar[2]) and (hit.is_empty() or a.distance_to(p[0]) < a.distance_to(hit.position) + 0.05):
					return it
	return null


func help() -> Item:
	return _on


func begin(on: Item, _at: Vector3) -> void:
	_on = on
	_goal = _on.lift
	_went = 0.0
	_takes = false
	var inv := on.global_transform.affine_inverse()
	var side := 1.0 if (inv.basis * f.cook.facing().x).x > 0.0 else -1.0       # the half of the handle on this hand's side
	var bar := {bar = Vector3(side * 0.045, 0.583, 0), to = Vector3(side * 0.185, 0.512, 0), r = 0.012, back = Vector3.UP, diag = 0.0}
	var near := Vector3(side * 0.11, 0.55, 0)
	_grip = Grips.easy({grips = [bar]}, 1.0, near, inv.basis * f._arm(on.global_transform * near, 1.0), Vector3.UP)


func frame(_dt: float, drag: Vector2) -> Transform3D:
	var h := f.hand()
	var there := _on.global_transform * _grip
	var close := smoothstep(0.10, 0.02, h.aim.origin.distance_to(there.origin))
	h.reach_to = _on
	h.mood = "steady"
	h.near = close
	_goal = clampf(_goal - drag.y * FAST, Hung.LOW, Hung.HIGH)
	_went += drag.length()
	if close > 0.3:
		_on.hoisted(_goal)
	return there


func work_at() -> Vector3:
	return _on.top + Vector3(0, 0.36 - Hung.LONG, 0)


func near() -> float:
	return 0.80


func end(moved: float, _seconds: float) -> void:
	_takes = moved < 0.03 and _seconds < 0.3 and Travel.comes_off(f, _on)
	if _went < 0.02 and not _takes:                          # only touched: it rattles
		_on.nudge(Vector2(0.03, 0.02))
	_on.hook_in()
	f.hand().reach_to = null
	f.hand().mood = "rest"


func grabs() -> Item:
	return _on if _takes and is_instance_valid(_on) and _on.where == "chain" else null
