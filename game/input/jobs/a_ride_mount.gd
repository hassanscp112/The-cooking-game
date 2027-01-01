extends HandJob
## An empty hand on the back of our horse, and you sit on it. Its neck and its head are for stroking and feeding. Asked before those (a_). See ride/ride.gd

const BACK := Vector2(-0.42, 1.10)      # from its shoulders to its tail, in its own space

var _t := 0.0


func title() -> String:
	return "ride"


func _ride() -> Ride:
	return f.cook.kitchen.get_node_or_null("Ride") as Ride if Journey.on else null


func glass() -> String:
	return "look"


func fits_place(held: Item, hit: Dictionary) -> bool:
	if held or hit.is_empty() or not hit.collider is HorseBody or f.cook.sits.is_valid() or f.cook._sits > 0.0:
		return false
	var r := _ride()
	if r == null or hit.collider.horse != r.horse or not r.is_free():
		return false
	var g := f.cook.kitchen.get_node_or_null("Gather") as Gather
	if g and g.trug_of(f.cook.peer) and r.hook_near(hit.position) >= 0:      # the basket on your arm wants to hang there: gather_lay.gd
		return false
	var at := r.horse.global_transform.affine_inverse() * (hit.position as Vector3)
	return at.z > BACK.x and at.z < BACK.y and Vector2(hit.position.x - f.cook.place.x, hit.position.z - f.cook.place.y).length() < Ride.REACH


func begin(_on: Item, _at: Vector3) -> void:
	_t = 0.0
	var r := _ride()
	r.act("up", [signf((r.horse.global_transform.affine_inverse() * f.cook.head).x)])
	f.done["ride"] = true


func _up() -> bool:
	var r := _ride()
	return r != null and r.rider == f.cook.peer


## a hand on the saddle while you go up, and the other one behind it
func _holds(side: float) -> Transform3D:
	var r := _ride()
	var h := f.cook
	if r == null or not _up():
		return h.rest_place(0 if side > 0.0 else 1)
	var at := r.horse.global_transform * r.horse.bones.carried("front", Vector3(side * 0.07, Ride.SADDLE.y + 0.10, -0.27))
	return Transform3D(Basis(Vector3.UP, r.horse.yaw + side * 0.35) * Basis(Vector3.RIGHT, -0.5), at)


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	return _holds(f.hand().side)


func left(_dt: float) -> Variant:
	return _holds(f.other().side) if f.other().held == null else null


func work_at() -> Vector3:
	var r := _ride()
	if r == null or not _up():
		return f.cook.head - f.cook.gaze().z * 0.5
	return r.seat_at() * Vector3(0, 0.5, -2.5)


func pace() -> float:
	return 0.16


func busy() -> bool:
	return _up() and _t < Ride.UP
