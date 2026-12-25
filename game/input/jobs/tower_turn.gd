extends HandJob
## The slab under the shawarma tower, turned like a potter's wheel: hold its rim and push it to one side. Going back the hand lifts off, and the slab
## runs on. Simply to and fro is enough. A full tower starts slowly and runs on by itself for a good while.

const REACH := 0.75              # metres at the rim for a movement as high as the picture
const SWING := 0.62              # radians the hand goes to either side

var _on: SpitWheel
var _way := 0.0                  # +1: the front goes to your right
var _a := 0.0                    # where the hand is, 0 is right in front of you
var _want := 0.0
var _up := 0.0                   # 1: lifted off
var _still := 0.0


func title() -> String:
	return "turn"


func motion() -> String:
	return "side"


func fits(held: Item, hit: Dictionary) -> Item:
	return hit.collider if held == null and hit and hit.collider is SpitWheel and hit.collider.spit is ShawarmaTower else null


func begin(on: Item, _at: Vector3) -> void:
	_on = on
	_way = signf(_on.spit.speed)
	_a = 0.0
	_want = 0.0
	_up = 1.0


func frame(dt: float, drag: Vector2) -> Transform3D:
	var s := _on.spit
	var d := drag.x * REACH / s.rim
	if absf(d) > 0.0005:
		_still = 0.0
		if _way == 0.0 or absf(s.speed) < 0.25 and d * _way < -0.004:
			_way = signf(d)
	else:
		_still += dt
	_want = clampf(_want + d, -SWING, SWING)
	var was := _a
	_a = lerpf(_a, _want, 1.0 - exp(-dt * 16.0))
	var v := (_a - was) / maxf(dt, 0.001)
	var with := v * _way > 0.15
	_up = move_toward(_up, 0.0 if with or absf(v) < 0.15 and absf(s.speed) < 0.4 else 1.0, dt / 0.08)
	if with and _up < 0.6:
		s.shove(clampf(v * s.rim, -2.2, 2.2), dt)
	# the palm lies on the rim, the wrist towards you
	var t := s.global_transform * Transform3D(Basis(Vector3.UP, _a), Vector3(0, 0, ShawarmaTower.AXIS))
	var y := (Vector3.BACK * 0.80 + Vector3.UP * 0.60).normalized()
	var z := (Vector3.UP * 0.80 - Vector3.BACK * 0.60).normalized()
	z = (z * 0.25 + Vector3.RIGHT.cross(y) * 0.0 + (Vector3.BACK - y * y.z).normalized() * 0.75).normalized()
	z = (z - y * z.dot(y)).normalized()
	var g := Grips._at(Basis(y.cross(z), y, z), Vector3(0, ShawarmaTower.SLAB + 0.012, s.rim + 0.004), Vector3(0, -0.018, -0.040))
	var h := f.hand()
	h.reach_to = _on
	h.mood = "steady"
	h.near = 0.0
	return t * Transform3D(Basis(), Vector3(0, 0.018, 0.022) * _up) * g


func work_at() -> Vector3:
	return _on.spit.frame.global_position + Vector3.DOWN * 0.22


func near() -> float:
	return 0.95


func low() -> float:
	return 0.12


func end(_moved: float, _seconds: float) -> void:
	f.hand().reach_to = null
	f.hand().mood = "rest"
