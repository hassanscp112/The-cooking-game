extends HandJob
## A bare stick in its fork: the left hand holds it, and you go round it with the right one. Three times round, and it is a rod.

const AT := -0.80                # metres up the stick, where the cord goes round
const ROUND := 0.085

var _part: Fishing
var _rod: FishingRod
var _p := Vector2.ZERO           # where in its circle the hand is
var _a := 0.0
var _got := 0.0                  # not told yet


func title() -> String:
	return "wind"


func motion() -> String:
	return "round"


func alone(t: float) -> Vector2:
	return rounds(t, 0.45, 1.8)


func fits(held: Item, _hit: Dictionary) -> Item:
	if held:
		return null
	_part = f.cook.kitchen.get_node_or_null("Fishing") as Fishing
	if _part:
		_rod = _part.fork_at(f.cook.camera.project_ray_origin(f.at), f.cook.camera.project_ray_normal(f.at), func(r: FishingRod) -> bool: return r.wound >= 0.0 and r.wound < 1.0)
		return _rod
	return null


func begin(_on: Item, _at: Vector3) -> void:
	_p = Vector2(1, 0)
	_a = 0.0
	_got = 0.0


func frame(_dt: float, drag: Vector2) -> Transform3D:
	_p = (_p + drag * 9.0).limit_length(1.0)
	if _p.length() > 0.35:
		var d := angle_difference(_a, _p.angle())
		_a = _p.angle()
		_got += absf(d) / TAU / 3.0
	if _rod.wound >= 1.0:
		_got = 0.0
	elif _got > 0.05 or _got > 0.0 and _rod.wound + _got >= 1.0:
		_part.tell("wind", [_rod.id, _got])
		_got = 0.0
	f.hand().mood = "fist"
	var t := _rod.home
	var c := t * Vector3(0, 0, AT - 0.05 * _rod.wound)
	var see := f.cook.facing()
	var up := -t.basis.z.normalized()
	var x := see.x
	var off := (x * cos(_a) + up.cross(x) * sin(_a)) * ROUND
	var b := see * Basis(Vector3.RIGHT, 0.35) * Basis(Vector3.BACK, 0.5)
	return Transform3D(b, c + off - b * Hand.PALM)


## the left one lower down, round the stick
func left(_dt: float) -> Variant:
	f.other().mood = "steady"
	f.other().reach_to = null
	var low := {bar = Vector3(0, 0, AT + 0.20), to = Vector3(0, 0, AT + 0.28), r = 0.013, back = Vector3(1.0, 0.2, 0), diag = 24.0}
	return _rod.home * Grips._place(low, -1.0, Vector3(0, 0, AT + 0.24), _rod.home.basis.inverse() * (f.cook.head - _rod.home.origin))


func work_at() -> Vector3:
	return _rod.home * Vector3(0, 0, AT)


func near() -> float:
	return 0.62


func end(_moved: float, _seconds: float) -> void:
	f.hand().mood = "rest"
	if _got > 0.0:
		_part.tell("wind", [_rod.id, _got])
