extends HandJob
## Eating from the masgouf, the way it is done: with the fingers from the big tray, or with a piece of bread. One click tears off some meat,
## sauce and all, and it goes to your mouth. At its tail you still take the whole fish, and by its rim the tray with the fish on it.

const DOWN := 0.28               # seconds until the hand is on the fish
const TEAR := 0.50               # it comes off
const MOUTH := 1.10
const BACK := 1.40
const SHOWN := 0.75               # so far the bread is turned to your eyes
const TAIL := 0.095              # from here on it is the tail, in the fish's own space

var _busy := false
var _t := 0.0
var _step := 0
var _fish: Carp
var _p := Vector2.ZERO           # metres in the open fish
var _it: Item                    # the bread, or null


func title() -> String:
	return "share"


func _sea() -> Seafood:
	return f.cook.kitchen.get_node_or_null("Seafood") as Seafood


static func is_bread(it: Item) -> bool:
	return it != null and (it.kind.begins_with("loaf") or it.kind.contains("bread")) and it.mass < 0.6


func fits(held: Item, hit: Dictionary) -> Item:
	if held and not is_bread(held) or _sea() == null:
		_busy = false
		return null
	if _busy:
		return held if held else _fish if is_instance_valid(_fish) else null
	if hit.is_empty():
		return null
	var c := hit.collider as Carp
	if c == null or not c.opened() or c.holders or c.shelved or c.how_done() < 0.7 or c.left() < 0.04:
		return null
	if held == null and (c.to_local(hit.position).z > TAIL or not _on_tray(c)):
		return null
	return c


func _on_tray(c: Carp) -> bool:
	for it in f.cook.kitchen.items:
		if it.kind == "fish_tray" and it.global_position.distance_squared_to(c.global_position) < 0.09 and f.cook.kitchen._lies_in(it, c):
			return true
	return false


func begin(on: Item, at: Vector3) -> void:
	if _busy:
		return
	_busy = true
	_t = 0.0
	_step = 0
	_fish = on as Carp
	_it = f.hand().held
	_p = _fish.next_bite(at)


func hover(dt: float) -> Variant:
	return frame(dt, Vector2.ZERO) if _busy else null


func busy() -> bool:
	return _busy and _it == null


func frame(dt: float, _drag: Vector2) -> Transform3D:
	var h := f.hand()
	_t += dt
	if not _busy or _it != h.held or _step == 0 and (not is_instance_valid(_fish) or _fish.holders or not f._near(_fish.global_position)):
		_stop()
		return h.aim
	var eye := Transform3D(f.cook.gaze(), f.cook.head)
	if _step == 0 and _t > (DOWN + TEAR) * 0.5:
		_step = 1
		var stuck := Vector3.ZERO
		if _it:                                              # on the side that comes to the mouth
			var mid := _it.shapes_middle()
			var way := Basis(Vector3.RIGHT, -SHOWN) * Vector3(-0.05, 0.16, 0.34).normalized()
			stuck = mid + way * ((_it.skin.transform * _it.skin.mesh.get_aabb()).size * 0.5)
		_sea().bite(_fish, _p, 0.034, _it, stuck, 0 if _it else f.cook.peer)
		Sfx.buzz(12)
	if _step == 1 and _t > MOUTH:
		_step = 2
		_sea().swallow(_it, 0 if _it else f.cook.peer)
		f.done["share"] = true
	if _t > BACK:
		_stop()
		return h.aim
	var press := smoothstep(0.08, DOWN, _t)
	var pull := smoothstep((DOWN + TEAR) * 0.5, TEAR, _t)
	var side := f.cook.facing()
	if _it == null:
		h.squeeze = 0.0
		h.mood = "squeeze"
		h.push = 0.25 + 0.75 * smoothstep(DOWN - 0.06, DOWN + 0.08, _t)
	if _t < TEAR and is_instance_valid(_fish):
		var on := _fish.global_transform * _fish.flat_spot(_p) + Vector3.UP * lerpf(0.10, 0.0, press) + side * Vector3(0, 0.03, 0.03) * pull
		if _it:
			return Transform3D(Basis(side.x, -0.45 * press + 0.5 * pull) * Basis(Vector3.UP, f.cook.yaw), on + Vector3.UP * 0.006)
		var arm := f._arm(on, 1.0)
		var z := (Vector3(arm.x, 0, arm.z).normalized() + Vector3.UP * 0.75).normalized()
		var y := (Vector3.UP - z * z.y).normalized()
		var b := Basis(y.cross(z), y, z)
		return Transform3D(b, on - b * Vector3(0, -0.055, -0.105) + side.x * 0.018 * sin(_t * 40.0) * smoothstep(DOWN, TEAR, _t))
	var to := smoothstep(MOUTH - 0.20, MOUTH, _t)
	if _it:
		var r := _it.deep() * 0.5
		return Transform3D(eye.basis * Basis(Vector3.RIGHT, SHOWN), eye * Vector3(0.03, lerpf(-0.12, -0.135, to) - r, lerpf(-0.34, -0.20, to)))
	var b := eye.basis * Basis(Vector3.UP, 0.75) * Basis(Vector3.BACK, 1.9) * Basis(Vector3.RIGHT, 0.35)
	return Transform3D(b, eye * Vector3(lerpf(0.05, 0.01, to), lerpf(-0.10, -0.155, to), lerpf(-0.36, -0.13, to)) - b * Vector3(0, -0.055, -0.105))


func _stop() -> void:
	if _busy and _it == null:
		f.hand().push = 0.0
		f.hand().mood = "rest"
	_busy = false


func work_at() -> Vector3:
	return _fish.global_transform * _fish.flat_spot(_p) if is_instance_valid(_fish) else f.cook.head
