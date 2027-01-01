extends HandJob
## On our horse the keys ride it (ride/ride.gd), and both hands have the reins. The button pats its neck when you look there, and else it only draws the
## reins in a little. Asked before all others (a_): from up there nobody takes things off a table.

var _way := 0.0


func title() -> String:
	return "reins"


func motion() -> String:
	return "drive"


func _ride() -> Ride:
	return f.cook.rides as Ride


func glass() -> String:
	return "pull"


func fits_place(held: Item, hit: Dictionary) -> bool:
	var r := _ride()
	if r == null or held:
		return false
	return hit.is_empty() or not hit.collider is HorseBody or (r.horse.global_transform.affine_inverse() * (hit.position as Vector3)).z > -0.50


func begin(_on: Item, _at: Vector3) -> void:
	_way = 0.0


func _pulled(side: float) -> Transform3D:
	var r := _ride()
	var p := r.rein_place(side)
	p.origin += Vector3(sin(r.horse.yaw), 0, cos(r.horse.yaw)) * clampf(_way, 0.0, 0.12) + Vector3.UP * clampf(-_way, 0.0, 0.1) * 0.5
	return p


func frame(_dt: float, drag: Vector2) -> Transform3D:
	_way = clampf(_way + drag.y, -0.2, 0.2)
	return _pulled(f.hand().side)


func left(_dt: float) -> Variant:
	return _pulled(f.other().side) if f.other().held == null else null


func work_at() -> Vector3:
	return f.cook.head - f.cook.gaze().z * 3.0


func near() -> float:
	return 3.0


func lost() -> bool:
	return _ride() == null
