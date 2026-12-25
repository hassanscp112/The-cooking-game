extends HandJob
## An empty hand on the kitten: press and stroke it, from behind its jug to its tail. A click is one stroke.

const HAND := 0.030              # from its fur to the middle of the palm

var _cat: Cat
var _t := 0.0
var _at := 0.0                   # 0 behind the jug, 1 at the tail
var _way := 0.0
var _side := 0.0


func title() -> String:
	return "pet"


func fits_place(held: Item, hit: Dictionary) -> bool:
	if held or hit.is_empty() or not hit.collider is KittenBody or not f._near(hit.position):
		return false
	_cat = f.cook.kitchen.get_node("Cat")
	return true


func begin(_nothing: Item, _where: Vector3) -> void:
	_t = 0.0
	_at = 0.05
	_side = 0.0
	_way = 0.0
	_cat.stroke()


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	h.mood = "press"
	h.reach_to = null
	h.squeeze = 0.0
	h.push = 0.5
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


func work_at() -> Vector3:
	return _cat.kit.position + Vector3.UP * 0.10


func near() -> float:
	return 0.55


func end(_moved: float, _seconds: float) -> void:
	f.hand().push = 0.0


func busy() -> bool:
	if _t < 0.85:
		return true
	f.hand().mood = "rest"
	return false
