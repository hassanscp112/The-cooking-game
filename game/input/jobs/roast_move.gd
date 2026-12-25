extends HandJob
## An empty hand on the springy pole beside the camp fire: it swings the roast closer to the flames, or away from them. The pan comes along.

const FAR := 1.15                # metres at the pole's middle for a movement as long as the picture is high
var _r: Roast
var _s := 0.5                    # where on the pole the hand is, 0 at its foot to 1 at its tip
var _creaks := 0.0


func title() -> String:
	return "move"


func motion() -> String:
	return "side"


## nothing lights up: the hook isn't what you take hold of
func lights() -> bool:
	return false


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty():
		return null
	_r = Roast.at(f.cook.kitchen)
	return _r.hook if _r and hit.collider == _r.grip else null


func near() -> float:
	return 0.80


func low() -> float:
	return 0.12


func begin(_on: Item, at: Vector3) -> void:
	var best := INF
	for k in 21:
		var s := lerpf(0.22, 0.74, k / 20.0)
		var d := _r.along(s).distance_to(at)
		if d < best:
			best = d
			_s = s
	_creaks = 0.0


func frame(_dt: float, drag: Vector2) -> Transform3D:
	var h := f.hand()
	var at := _r.along(_s)
	var out := at - _r.global_position
	out.y = 0.0
	var way := Vector3.UP.cross(out)                             # the way it goes when it swings away from the fire
	var eye := f.cook.facing()
	var go := (Vector3(eye.x.x, 0, eye.x.z).normalized() * drag.x + Vector3(eye.z.x, 0, eye.z.z).normalized() * drag.y) * FAR
	var by := go.dot(way) / maxf(0.09, out.length_squared())
	if h.near > 0.4:
		var was := _r.swing
		_r.push(clampf(by, -0.12, 0.12))
		_creaks += absf(_r.swing - was)
		if _creaks > 0.09:
			_creaks = 0.0
			Sfx.play("creak", _r.global_position + Vector3.UP * 0.5, 0.45, 0.7)
	h.near = smoothstep(0.14, 0.04, h.aim.origin.distance_to(at))
	return h.clasp(at, _r.along(_s + 0.04) - _r.along(_s - 0.04), 0.030)


func work_at() -> Vector3:
	return _r.along(_s).lerp(_r.hook.global_position + Vector3.DOWN * 0.25, 0.55)


func end(_moved: float, _seconds: float) -> void:
	_r.pushed()
	f.hand().push = 0.0
	f.hand().mood = "rest"
