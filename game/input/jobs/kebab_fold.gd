extends HandJob
## Rolling up a bread: an empty hand on an open bread with food on it, hold and push away from you. The bread is turned across, one hand folds
## its lower end over the food, both take the near side and lay it over, then they roll it away from them until it is tight. Letting go
## early finishes it. A click takes the bread as it is, with all that lies on it.

const GOES := 0.24               # seconds until both hands are there and the bread lies across
const MOUSE := 1.9               # rolled up after so much of the picture's height
const ITSELF := 1.6              # how fast it goes on when one lets go
const FAST := 1.45               # nobody rolls faster, or one wouldn't see it
const PRESS := 0.16              # and at the end both press it together

enum { REACH, ROLL, PRESSED, OUT }

var _on: Flatbread
var _state := OUT
var _t := 0.0
var _now := 0.0                  # how far it is rolled up, 0 to 1
var _want := 0.0
var _held := true
var _click := false
var _from: Quaternion
var _to: Quaternion
var _at: Vector3                 # and there it stays meanwhile, level, even when it lay half on a spoon
var _was := 0.0                  # so far when the last sound was heard


func title() -> String:
	return "fold"


func motion() -> String:
	return "up"


func alone(_t: float) -> Vector2:
	return Vector2(0, -0.35)


func _wraps() -> Wraps:
	return (f.cook.kitchen.get_node("Manqal") as Manqal).wraps


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or not f.cook.kitchen.has_node("Manqal"):
		return null
	var o := hit.collider as Item
	if o and o.inside and Wraps.is_bread(o.inside):
		o = o.inside
	if not o is Flatbread or not o.holders.is_empty() or o.inside or _wraps().folded(o):
		return null
	return o if _wraps().has_food(o) or o == hit.collider and _wraps().riders(o) else null


func begin(on: Item, _p: Vector3) -> void:
	_on = on as Flatbread
	_t = 0.0
	_now = 0.0
	_want = 0.0
	_was = 0.0
	_state = REACH
	_click = false
	_held = true


## how it lies in the end: along it from left to right, a little askew as arms like it
func _across() -> Basis:
	var z := f.cook.facing() * Vector3(1, 0, 0.10).normalized()
	return Basis(Vector3.UP.cross(z), Vector3.UP, z)


## it lies across, its open end to the left, so that it rolls away from you and the right hand finds its closed end
func _start() -> void:
	_state = ROLL
	_t = 0.0
	f.cook.kitchen.claim(_on)
	_from = _on.global_basis.get_rotation_quaternion()
	var z := _across().z
	_to = _across().get_rotation_quaternion()
	var but: Array[RID] = [_on.get_rid()]
	for it in _wraps().riders(_on):
		but.append(it.get_rid())
	_at = _on.global_position
	var low := -INF                                            # what it lies on, all along the roll
	for i in 11:
		var p := _at + z * (i - 5) * 0.018
		var hit := _on.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.03, p + Vector3.DOWN * 0.08, 1 | Item.LAYER, but))
		if hit:
			low = maxf(low, hit.position.y)
	if low > -INF:
		_at.y = low + _on.thick
	_wraps().gather(_on, true)
	_wraps().shut_to(_on, minf(_wraps().shut_of(_on), 0.2), GOES)
	_wraps().busy(_on, true)
	Sfx.play("soft", _on.global_position, 0.5, 0.9)


func frame(dt: float, drag: Vector2) -> Transform3D:
	if not is_instance_valid(_on):
		_state = OUT
		return f.hand().aim
	_t += dt
	match _state:
		REACH:
			_want += absf(drag.y) + absf(drag.x) * 0.6
			if _want > 0.04 or _t > 0.45 and _held:
				_want = 0.0
				_start()
		ROLL:
			var k := smoothstep(0.0, 1.0, _t / GOES)
			_lie(k)
			_want = minf(_want + (absf(drag.y) + absf(drag.x) * 0.6) * MOUSE + (0.0 if _held else ITSELF * dt), 1.0)
			if _t > GOES:
				_now = move_toward(_now, _want, dt * FAST)
				_wraps().shut_to(_on, maxf(_now, 0.01) * 0.99, 0.05, Vector2.ZERO, _now * 0.995)
				if _now - _was > 0.17:
					_was = _now
					Sfx.play("soft", _on.global_position, 0.35, randf_range(0.85, 1.05))
				if _now >= 1.0:
					_wraps().shut_to(_on, 1.0, 0.05, Vector2.ZERO, 1.0)
					_wraps().busy(_on, false)
					Sfx.play("soft", _on.global_position, 0.6, 0.75)
					Sfx.buzz(16)
					_state = PRESSED
					_t = 0.0
		PRESSED:
			_lie(1.0)
			if _t > PRESS:
				_state = OUT
				f.hand().mood = "rest"
	f.hand().mood = _mood()
	return _hand(1.0)


## first the fingers hold the bread, then the hands lie flat on it
func _mood() -> String:
	return "press" if _state == PRESSED or _state == ROLL and _now > 0.44 else "steady"


func _lie(k: float) -> void:
	if _on.holders.is_empty():
		_on.global_transform = Transform3D(Basis(_from.slerp(_to, k)), _at)
		_on.linear_velocity = Vector3.ZERO
		_on.angular_velocity = Vector3.ZERO


## A hand at the bread: 1 the right one, -1 the left. First it holds what it is going to lift, then it lies on the roll and strokes over it
func _hand(side: float) -> Transform3D:
	var t := Transform3D(_across(), _at if _state != REACH else _on.global_position)      # the bread turns under them until it lies like that
	var ahead := t.basis.x                                    # that way it rolls
	var along := side * 0.052 + 0.5 * (_on.tube_shown.z - _on.tube_shown.y)
	# the right one folds the lower end in, the left one holds the near side meanwhile
	var fold := smoothstep(0.17, 0.25, _now) if side > 0.0 else 1.0
	var roll := smoothstep(0.44, 0.52, _now)
	var flap := _on.over_it(Vector3(0.0, 0.0, _on.half.y * 0.93)).origin
	var edge := _on.over_it(Vector3(-_on.half.x * 0.80, 0, side * 0.055)).origin
	var low := flap.lerp(edge, fold)
	var on := clampf((_now - 0.46) / 0.54, 0.0, 1.0)
	var beat := fposmod(on * 2.0, 1.0) if on < 1.0 else 0.35             # two strokes, and back through the air in between
	var there := smoothstep(0.0, 0.74, beat) - smoothstep(0.76, 1.0, beat)
	var lift := sin(PI * smoothstep(0.74, 1.0, beat)) * 0.028
	var high := _on.shown.z + 0.011 * on
	var x := lerpf(-0.030, 0.034, there)
	var top := Vector3(x, high - 0.5 * x * x / 0.034 + lift, along)
	var p := low.lerp(top, roll)
	if _state == PRESSED:
		p.y -= 0.004 * sin(PI * minf(_t / PRESS, 1.0))
	# a flat hand, its fingers ahead, tilted as the bread is under it
	var up := t.basis.y
	var tip := lerpf(0.75, 0.0, roll) * (1.0 - 0.6 * smoothstep(0.22, 0.44, _now))
	var fingers := (ahead - up * lerpf(0.25, x * 3.0, roll) + t.basis.z * side * -0.22).normalized()
	var back := (up + ahead * tip * 0.3).normalized()
	back = (back - fingers * back.dot(fingers)).normalized()
	var arm := -fingers
	var b := Basis(back.cross(arm), back, arm)
	return Transform3D(b, t * p + b * Vector3(0, 0.013, 0.070))


func left(_dt: float) -> Variant:
	if _state == OUT or not is_instance_valid(_on):
		return null
	var o := f.other()
	o.mood = _mood()
	o.reach_to = null
	return [_hand(-1.0), maxf(GOES - _t, 0.05) if _state in [REACH, ROLL] else 0.05]


func pace() -> float:
	return 0.10 if _state == REACH else 0.05


func work_at() -> Vector3:
	return _on.global_position if is_instance_valid(_on) else f.hand().aim.origin


func near() -> float:
	return 0.50


func end(moved: float, seconds: float) -> void:
	_held = false
	if _state == REACH:
		_click = moved < 0.05 and seconds < 0.4
		_state = OUT


func busy() -> bool:
	return _state != OUT


func grabs() -> Item:
	return _on if _click and is_instance_valid(_on) else null
