extends HandJob
## An empty hand on a cat: press and stroke it. If it looks at you, you pat its head, or else its back down to the tail.
## Never into the dark. A click is one stroke.

const HAND := 0.030              # from its fur to the middle of the palm

var _cat: CatSoul
var _t := 0.0
var _at := 0.0                   # 0 behind the head, 1 at the tail
var _way := 0.0
var _side := 0.0
var _head := false


func title() -> String:
	return "pet"


func fits_place(held: Item, hit: Dictionary) -> bool:
	if held or hit.is_empty() or not hit.collider is KittenBody or not f._near(hit.position):
		return false
	_cat = hit.collider.soul
	return true


func begin(_nothing: Item, _where: Vector3) -> void:
	_t = 0.0
	_at = 0.05
	_side = 0.0
	_way = 0.0
	var to := f.cook.head - _cat.kit.position
	_head = Vector2(-sin(_cat.kit.way), -cos(_cat.kit.way)).dot(Vector2(to.x, to.z).normalized()) > 0.25 and _cat.kit.pose != "sleep"
	_cat.stroke()


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	h.mood = "press"
	h.reach_to = null
	h.squeeze = 0.0
	h.push = 0.5
	if _head:
		return _pat(dt, drag)
	# your movement along its back, whichever way it sits; left alone, the hand goes there and back slowly by itself
	var g := _cat.kit.back(_at)
	var right := f.cook.facing().x
	var tail := g.basis.z
	var along := Vector2(tail.dot(right), tail.dot(-f.cook.facing().z) * -1.0).normalized()
	var by := drag.dot(along) * 2.6
	_side = clampf(_side + drag.dot(along.orthogonal()) * 0.05, -0.012, 0.012)
	if drag.length() < 0.0005:
		by = dt * (1.5 if _t < 0.75 else 0.8 * cos((_t - 0.75) * 2.6))
	_at = clampf(_at + by, 0.0, 1.0)
	_way += absf(by)
	if _way > 1.1:
		_way = 0.0
		Sfx.play("rustle", h.shown.origin, 0.22, 1.2)
		_cat.stroke()
	g = _cat.kit.back(_at)
	var z := f.cook.facing().z                               # fingers away from you, palm on the fur
	var y := g.basis.y
	z = (z - y * z.dot(y)).normalized()
	var lift := HAND + 0.05 * smoothstep(0.25, 0.0, _t)
	return Transform3D(Basis(y.cross(z), y, z), g.origin + y * lift + g.basis.x * _side)


## A flat hand on the side of its head, so that its face stays free. It rubs there by your movement or by itself, and the head leans into it
func _pat(dt: float, drag: Vector2) -> Transform3D:
	var c := _cat.kit.head()
	if drag.length() < 0.0005:
		_at += dt * 7.0
	else:
		_at += drag.length() * 10.0
		_side = clampf(_side - drag.y * 0.10, -0.022, 0.022)
	_way += dt * 0.7 + drag.length()
	if _way > 1.1:
		_way = 0.0
		Sfx.play("rustle", f.hand().shown.origin, 0.2, 1.2)
		_cat.stroke()
	var right := f.cook.facing().x
	var y := (right * 0.85 + Vector3.UP * 0.62 + f.cook.facing().z * 0.10).normalized()
	var z := (f.cook.facing().z + Vector3.UP * 0.35 + right * 0.25)      # the arm comes from there
	z = (z - y * z.dot(y)).normalized()
	var x := y.cross(z)
	var lift := _cat.kit.round_ + HAND * 0.8 + 0.07 * smoothstep(0.3, 0.0, _t)
	_cat.kit.gaze.nod = 0.05 * sin(_at)
	return Transform3D(Basis(x, y, z), c.origin + y * lift + z * (0.010 + 0.010 * cos(_at)) + x * (_side + 0.008 * sin(_at)))


func work_at() -> Vector3:
	return _cat.kit.position + Vector3.UP * 0.10


func near() -> float:
	return 0.55


## to one on the ground you go down on your knees
func low() -> float:
	return 0.30 if _cat.kit.position.y < 0.7 else 0.0


func end(_moved: float, _seconds: float) -> void:
	f.hand().push = 0.0


func busy() -> bool:
	if _t < 0.85 + low() * 2.6:                              # down to the ground takes a moment longer
		return true
	f.hand().mood = "rest"
	return false
