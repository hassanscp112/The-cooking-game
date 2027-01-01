extends HandJob
## Meat on to the iron: aim at the bowl with a skewer in your hand and press. Your left hand takes a handful and presses it on.
## Keep holding and move along the skewer: the hand closes again and again, and the meat gets long, flat and full of ridges.
## Over a skewer that is full, or with a wet hand at the water bowl, it only shapes what is there.

const REACH_IN := 0.26           # seconds until the hand is in the bowl
const GRIPS := 0.12              # it closes in there
const BRINGS := 0.30             # and brings the handful up
const EVERY := 0.052             # the hand closes once for this many metres
const IDLE := 0.62               # or for this many seconds, when it stays where it is
const MOUSE := 0.62              # metres for a movement as high as the picture
const FINGER := 0.50             # under a finger the fist keeps up with it

enum { DOWN, TAKES, UP, SHAPES }

var _bowl: Basin
var _s := 0.0                    # where the hand is on the iron
var _want := 0.0
var _v := 0.0
var _state := SHAPES
var _t := 0.0
var _beat := 0.0                 # 0..1 closing and opening
var _marked := true
var _hard := 0.0
var _steps := PackedFloat32Array()
var _marks := PackedFloat32Array()
var _tick := 0.0
var _sent := 0.0
var _was := 0.0
var _ball: Meat
var _middle := Vector3.ZERO      # where the middle of the meat is held
var _done := false


func title() -> String:
	return "squash"


## up and down the iron, as long as there is meat on it to shape
func alone(t: float) -> Vector2:
	return side_to_side(t, 0.14, 5.0) if _state == SHAPES else Vector2.ZERO


func fits(held: Item, hit: Dictionary) -> Item:
	_show_ball(false)                                         # you walked away with it
	if not held is Skewer or hit.is_empty() or not hit.collider is Basin:
		return null
	_bowl = hit.collider
	return _bowl if _takes() or not (held as Skewer).meat.bare() else null


func _takes() -> bool:
	return _bowl.mix.grams() > 30.0 and f.hand().held.room() > 45.0


func _part() -> Manqal:
	return f.cook.kitchen.get_node("Manqal")


func begin(_on: Item, _at: Vector3) -> void:
	var sk: Skewer = f.hand().held
	_t = 0.0
	_done = false
	_beat = 0.0
	_marked = true
	_hard = 0.0
	_tick = 0.0
	_sent = 0.0
	_steps.clear()
	_marks.clear()
	_middle = _bowl.global_position + Vector3.UP * 0.25
	var span := sk.meat.span()
	_s = 0.225 if sk.meat.bare() else (span.x + span.y) * 0.5
	if not sk.meat.bare() and _takes():                       # the next handful goes where there is most room
		_s = clampf(span.y + 0.02 if span.y < 0.32 else span.x - 0.02, 0.10, 0.34)
	_want = _s
	_was = _s
	_v = 0.0
	_state = DOWN if _takes() else SHAPES


## the skewer lies across in front of you, its flat side towards you
func _pose() -> Transform3D:
	var to := f.cook.facing()
	var iron := (to * Vector3(-0.985, 0.10, -0.10)).normalized()                # from the grip to the tip
	var eye := (f.cook.head - _middle).normalized()
	var y := (eye * 0.95 + Vector3.UP * 0.25)                                     # the broad side of the iron towards you
	y = (y - iron * y.dot(iron)).normalized()
	var b := Basis(y.cross(-iron), y, -iron)
	return Transform3D(b, _middle - b * Vector3(0, 0, -0.225))


func frame(dt: float, drag: Vector2) -> Transform3D:
	var sk: Skewer = f.hand().held
	_t += dt
	var on := _pose()
	var cam := f.cook.camera.global_basis
	var iron := -on.basis.z
	var way := Vector2(iron.dot(cam.x), -iron.dot(cam.y)).normalized()           # how the iron runs in the picture
	_want = clampf(_want + drag.dot(way) * (FINGER if f.by_finger else MOUSE), Meat.START + 0.01, Meat.START + Meat.LONG - 0.01)
	var e := Glide.ease_to(_s, _v, _want, 0.16, dt)
	_s = e.x
	_v = e.y
	match _state:
		DOWN:
			_want = _s
			if _t > REACH_IN:
				_next(TAKES)
				Sfx.play("squish", _bowl.global_position, 0.7, 0.8)
		TAKES:
			_want = _s
			if _t > GRIPS:
				_next(UP)
				_show_ball(true)
		UP:
			_want = _s
			if _t > BRINGS:
				_next(SHAPES)
				_show_ball(false)
				_part().load_up(sk, _bowl, _s)
				_beat = 0.25
				_marked = false
		SHAPES:
			_shape(sk, dt)
	_carry_ball()
	return on


func _next(state: int) -> void:
	_state = state
	_t = 0.0
	f._l.turn_to()                                            # the left hand is wanted somewhere else from now on


func _shape(sk: Skewer, dt: float) -> void:
	var before := _beat
	_beat += absf(_v) * dt / EVERY + dt / IDLE
	if _beat >= 1.0:
		_beat = fmod(_beat, 1.0)
		_marked = false
	_hard = smoothstep(0.05, 0.32, _beat) * (1.0 - smoothstep(0.62, 0.92, _beat))
	if not _marked and _beat > 0.40:
		_marked = true
		_marks.append_array([_s, 1.0])
		Sfx.buzz(14)
	_tick += dt
	while _tick >= Meat.STEP:
		_tick -= Meat.STEP
		_steps.append_array([_s, _hard, _s - _was])
		_was = _s
	_sent += dt
	if _sent > 0.066 and _steps.size():
		_flush(sk)


func _flush(sk: Skewer) -> void:
	_sent = 0.0
	if _steps.size() or _marks.size():
		_part().squeeze(sk, _steps, _marks)
	_steps = PackedFloat32Array()
	_marks = PackedFloat32Array()


# ------------------------------------------------------------ the left hand

## The meat lies in the open hand: palm up under the iron, the fingers close over it from behind, so you see what they do.
## `s`: where on the iron, `thick`: half the meat's height
func _round(s: float, thick: float) -> Transform3D:
	var cook := f.cook.facing()
	var z := (cook * Vector3(-0.42, -0.42, 0.80)).normalized()                  # the arm comes from below, on your left
	var y := cook * Vector3(-0.10, -0.86, -0.42)
	y = (y - z * y.dot(z)).normalized()
	var b := Basis(y.cross(z), y, z)
	return Transform3D(b, _pose() * Vector3(0, 0, -s) - b * Vector3(0.0, -0.0165 - thick, -0.040))


func left(_dt: float) -> Variant:
	var sk := f.hand().held as Skewer
	if sk == null:
		return null
	var o := f.other()
	o.mood = "squeeze"
	o.reach_to = null
	match _state:
		DOWN, TAKES:
			var p := _bowl.global_position + Vector3(0, 0.060, 0)
			var b := f.cook.facing() * Basis(Vector3.UP, -0.5) * Basis(Vector3.RIGHT, -0.95)
			o.push = 0.0 if _state == DOWN else 0.6
			return [Transform3D(b, p + b * Vector3(0, 0.02, 0.05)), REACH_IN - _t if _state == DOWN else 0.0]
		UP:
			o.push = 0.1
			return [_round(_s, 0.030), BRINGS - _t]
	var t := sk.meat.thick(_s)
	var open := (1.0 - _hard) * 0.010
	o.push = _hard * 0.9
	return [_round(_s, t.y + open - _hard * 0.003), 0.10 - _t]


func _show_ball(on: bool) -> void:
	if on:
		_ball = Meat.new()
		var part := _bowl.mix.copy()
		_ball.put(part.take(minf(Manqal.HANDFUL, f.hand().held.room())), 0.225)
		f.other().add_child(_ball)
	elif _ball:
		_ball.queue_free()
		_ball = null


func _carry_ball() -> void:
	if _ball:
		_ball.transform = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, -0.046, -0.040)) * Transform3D(Basis(), Vector3(0, 0, 0.225))


func work_at() -> Vector3:
	return _middle


func near() -> float:
	return 0.40


func end(_moved: float, _seconds: float) -> void:
	_done = true


## a handful on its way still gets there, and the hand opens
func busy() -> bool:
	if _state == SHAPES and _hard < 0.15 and (_marked or _beat < 0.05):
		if f.hand().held is Skewer:
			_flush(f.hand().held)
		_show_ball(false)
		return false
	return true
