extends "res://input/jobs/cut.gd"
## The long knife: thin sheets off a big piece of meat, for shawarma. Press, and one long stroke takes a sheet off the end you point at; it folds over
## and flips on to a stack. Keep pressing, and it goes on, sheet after sheet. Saw to and fro meanwhile and it goes faster; move along the meat
## and the sheets get thicker.
## What is too small for it is for the kitchen knife, see tools.gd. A roasted leg is carved with it in the same way.

const SHEET := 0.0083            # how thick they are: a whole piece makes two full stacks
const THICK := 0.0150            # at most, when the hand moves fast
const FRONT := 0.050             # the stroke: from this far before the middle
const BACK_TO := -0.095          # to this far behind it
const KNUCKLES := 0.075          # radians: so far the handle goes up when the blade is down
const LEAST := 200.0e-6          # cubic metres: smaller than this, and it isn't worth a long knife

var _end := 0.0                  # at which end: 1 or -1 along the side of the blade
var _fast := 0.0                 # how fast the hand moves along the meat, metres a second
var _hurry := 0.0                # and to and fro: 0..1
var _slow := 0.0                 # the arm is still on its way: so long
var _up := 0.0                   # so much higher its heel is than its point
var _whip := 0.0                 # the blade throws the sheet over


func _init() -> void:
	spot = 0.62
	heelward = 0.115
	tipward = 0.072
	beat = 0.40
	hop = 0.022
	ready = 0.030
	drop = 1.5
	push = 1.00
	rise = 1.5
	pull = 0.035


func title() -> String:
	return "slice"


func motion() -> String:
	return "fro"


func blade() -> String:
	return "long_knife"


func takes(food: Food) -> bool:
	return food.on_body == null and food.traits.sound == "meat" and food.ops.is_empty() and food.volume() > (60.0e-6 if food == _food else LEAST)


## square across the way it grew: a thick piece is longest from corner to corner, and that would be askew
func _choose(food: Food) -> void:
	var new := food != _food
	super._choose(food)
	if new and food.traits.axis == 2:
		var along := _flat(food.side_from_whole(Vector3.BACK))
		if along.length() > 0.7:
			var ahead := (f.cook.facing() * Vector3(-0.30, 0, -1.0)).normalized()
			_blade = ahead.rotated(Vector3.UP, clampf(wrapf(ahead.signed_angle_to(along.normalized().cross(Vector3.UP), Vector3.UP), -PI / 2, PI / 2), -0.75, 1.20))
	if new or not _pressed:
		var n := _blade.cross(Vector3.UP)
		var c := food.global_transform * food.heart()
		var off := (_aim - c).dot(n)
		if new or absf(off) > 0.02:
			_end = signf(off) if off != 0.0 else -1.0


## always one sheet from the end, wherever one points
func _meant(food: Food, p: Vector3) -> Vector3:
	var n := _blade.cross(Vector3.UP)
	var span := food.span(n)
	var thick := lerpf(SHEET, THICK, smoothstep(0.12, 0.45, _fast))
	thick = (span.y - span.x) / maxf(2.0, roundf((span.y - span.x) / thick))      # nothing is left over in the end
	return p + n * ((span.y - thick if _end > 0.0 else span.x + thick) - p.dot(n))


## it cuts this meat and nothing else, whatever lies around it
func _prey() -> Array[Food]:
	var out: Array[Food] = []
	_aside.clear()
	if takes(_food) and _food.holders.is_empty() and _food.inside == null and not _food.left_alone():
		var span := _food.span(_blade.cross(Vector3.UP))
		if span.y - span.x > SLICE * 2.0:
			out.append(_food)
	return out


## it goes on by itself as it is
func alone(_t: float) -> Vector2:
	return Vector2.ZERO


func frame(dt: float, drag: Vector2) -> Transform3D:
	var k := 1.0 - exp(-dt * 8.0)
	_fast = lerpf(_fast, absf(drag.x) * (FINGER if f.by_finger else MOUSE) / maxf(dt, 0.002), k)
	_hurry = lerpf(_hurry, smoothstep(0.15, 0.8, absf(drag.y) / maxf(dt, 0.002)), k * 0.5)
	beat = lerpf(0.42, 0.28, _hurry)
	rise = lerpf(1.5, 2.3, _hurry)
	drop = rise
	if is_instance_valid(_food):
		var c := _food.global_transform * _food.heart()
		_want = c - f.cook.facing() * Vector3(drag.x, 0, drag.y) * (FINGER if f.by_finger else MOUSE)      # it stays at the end of the meat, however the hand moves
	return super.frame(dt, drag)


func _run(dt: float) -> void:
	super._run(dt)
	if _state == OVER:                                           # out in front, ready for the next stroke, and first of all really there: a sheet is thin
		_stroke = lerpf(_stroke, FRONT, 1.0 - exp(-26.0 * dt))
		if is_instance_valid(_food) and (_whip > 0.0 or absf((_edge() - _at).dot(_blade.cross(Vector3.UP))) > 0.002) and _slow < 0.35:
			_beat = minf(_beat, beat * 0.95)
			_slow += dt
		if _dull != Vector3.INF and _beat > beat:                    # that stroke went beside it: nobody moves the hand here, so it tries again by itself
			_dull = Vector3.INF
			_slow = 0.0
	_whip = maxf(0.0, _whip - dt / 0.17)


func _start(prey: Array[Food]) -> void:
	var n := _blade.cross(Vector3.UP)
	_at += n * clampf((_meant(_food, _at) - _at).dot(n), -0.012, 0.012)      # one sheet is as thick as the other, at any speed
	super._start(prey)
	_slow = 0.0
	_way = -_end                                                 # the meat stays, the sheet goes


## one long pull: the deeper it is, the further it has come back
func _sink(dt: float) -> void:
	var tall := maxf(0.004, _bite_top - _floor)
	var deep := clampf((_bite_top - _high) / tall, 0.0, 1.0)
	var speed := clampf(tall / lerpf(0.20, 0.13, _hurry), 0.10, push) * (0.75 + 0.5 * sin(deep * PI))
	_v = maxf(-speed, _v - pull / maxf(dt, 0.002)) if -_v < speed else minf(-speed, _v + pull * 2.0 / maxf(dt, 0.002))
	_high = maxf(_floor, _high + _v * minf(dt, 0.034))
	var to := lerpf(FRONT, BACK_TO, smoothstep(0.0, 1.0, deep))
	_stroke += clampf(to - _stroke, -1.6 * dt, 1.6 * dt)


func _knock() -> void:
	super._knock()
	if _cuts().made != _made:
		_whip = 1.0


## the blade goes after the sheet and throws it over
func _pose() -> Transform3D:
	var t := super._pose()
	# Down on the wood it lies on its point and the handle is a little higher: there has to be room for the fingers.
	# The cut knows how much of that is meant, so it is through at the same moment as with a level blade
	var up := KNUCKLES * smoothstep(0.045, 0.010, _high - _floor)
	var e: Array = _cuts().edge_of(f.hand().held)
	var tip := t * (e[1] as Vector3)
	var turn := Basis(_blade.cross(Vector3.UP).normalized(), -up)
	t = Transform3D(turn * t.basis, tip + turn * (t.origin - tip))
	_up = maxf(0.0, (t * (e[0] as Vector3)).y - (t * (e[1] as Vector3)).y) if up > 0.0 else 0.0
	if _state == FALL:
		_cuts().leans(_up * 0.5)
	if _whip <= 0.0:
		return t
	var k := sin(PI * _whip) * _end
	var n := _blade.cross(Vector3.UP)
	var edge := Vector3(_at.x, _high, _at.z) + _blade * _stroke    # it leans over on its edge, and that goes away from the meat: never back into it
	var lean := Basis(_blade, -k * 0.55)
	return Transform3D(lean * t.basis, edge + lean * (t.origin - edge) + n * k * 0.022 + Vector3.UP * absf(k) * 0.015)


## where its middle would be if it lay level
func _edge() -> Vector3:
	return super._edge() - Vector3.UP * _up * 0.38


func near() -> float:
	return 0.60


func _over_slices(_go: Vector3) -> Food:
	return null
