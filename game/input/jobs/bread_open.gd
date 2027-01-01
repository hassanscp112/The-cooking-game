extends HandJob
## A bun or a samoon is cut open, for a filling. Aim the knife at its side: your other hand lies on top of it, the blade lies flat before it.
## Saw to and fro, and it goes in and through, the upper half stays lying on the lower one. Aimed at its back the knife cuts slices, as always.

const DoughRoll := preload("res://input/jobs/dough_roll.gd")
const MOUSE := 0.36
const FINGER := 0.60
const LONGEST := 0.24            # what is longer than this is a loaf, for slices
const SIDE := 0.62               # its skin looks up less than this where one means its side
const HIGH := 0.46               # so high up it is cut, a part of its height
const GOES := 0.42               # for each metre of sawing the edge comes on so far
const DRAW := 0.045              # the knife goes so far to each side
const TILT := 0.10               # its handle is a little higher, for the fist

enum { OVER, SAW, OUT }

var _b: Loaf
var _state := OVER
var _n := Vector3.UP             # square to the cut
var _at := Vector3.ZERO          # a place in it
var _along := Vector3.LEFT       # the blade, from the heel to the tip
var _to := Vector3.FORWARD       # where its edge goes
var _span := Vector2.ZERO        # where the bread begins and ends that way
var _s := 0.0                    # where the edge is, eased
var _want := 0.0
var _v := 0.0
var _draw := 0.0
var _draw_v := 0.0
var _draw_to := 0.0
var _pressed := false
var _cuts_were := 0
var _t := 0.0
var _hiss := 0.0
var _hand := Transform3D()


func _cuts() -> Node:
	return f.cook.kitchen.get_node_or_null("Cuts")


func title() -> String:
	return "open"


func motion() -> String:
	return "side"


func alone(t: float) -> Vector2:
	return side_to_side(t, 0.45, 0.8)


static func opens(l: Loaf) -> bool:
	return l.entire() and l.ops.is_empty() and l.holders.is_empty() and l.inside == null and l.carrier == null and not l.shelved and l.build.long < LONGEST and l.global_basis.y.y > 0.9


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or held.kind != "knife" or _cuts() == null:
		return null
	if _state != OVER:
		return _b if is_instance_valid(_b) else null
	if hit.is_empty() or not hit.collider is Loaf or not opens(hit.collider):
		return null
	var n: Vector3 = hit.normal
	return hit.collider if n.y < SIDE + (0.12 if f.over == hit.collider and f._job == self else 0.0) else null


func _look(l: Loaf) -> void:
	_b = l
	var v := f.cook.facing()
	var side := f.hand().side
	_along = (-v.x * side - v.z * 0.22).normalized()
	_along = (_along * cos(TILT) - Vector3.UP * sin(TILT)).normalized()
	_to = _along.cross(Vector3.UP).normalized() * side
	_n = _to.cross(_along).normalized()
	if _n.y < 0.0:
		_n = -_n
	_at = l.global_transform * Vector3(0, l.build.half.y * 2.0 * HIGH, 0)
	_span = l.span(_to)
	_cuts_were = l.cuts


func hover(dt: float) -> Variant:
	if _state != OVER:
		return _run(dt)
	var l := f.over as Loaf
	if l == null or f.hand().held == null:
		return null
	_look(l)
	_s = _span.x - 0.022
	_want = _s
	_draw = 0.0
	_cuts().mark(l, _n, _at)
	return _pose()


func begin(on: Item, _p: Vector3) -> void:
	_pressed = true
	if _state != OVER:
		return
	_look(on as Loaf)
	_state = SAW
	_t = 0.0
	_s = _span.x - 0.022
	_want = _span.x - 0.001
	_v = 0.0
	_draw = 0.0
	_draw_v = 0.0
	_draw_to = 0.0
	_hiss = 0.0
	f.cook.kitchen.claim(_b)
	_cuts().new_stroke()
	_cuts().prepare(_b, _n, _at)


func work_at() -> Vector3:
	return _at


func near() -> float:
	return 0.40


func low() -> float:
	return 0.10


func frame(dt: float, drag: Vector2) -> Transform3D:
	if _state == SAW:
		var by := drag * (FINGER if f.by_finger else MOUSE)
		var was := _draw_to
		_draw_to = clampf(_draw_to + by.x, -DRAW, DRAW)
		if _t > 0.12:                                        # only the teeth cut: to and fro, and a little by leaning on it
			_want += absf(_draw_to - was) * GOES + minf(maxf(-by.y, 0.0), absf(_draw_to - was) * 0.6 + 0.0004)
	return _run(dt)


func _run(dt: float) -> Transform3D:
	_t += dt
	if not is_instance_valid(_b) or not _b.holders.is_empty():
		_state = OVER
		return f.hand().aim
	var end := _span.y + 0.006
	match _state:
		SAW:
			_b.keep_still()
			if not _pressed:                                 # more than half of it: the hand finishes it by itself
				if _s > lerpf(_span.x, _span.y, 0.5):
					_want += dt * 0.16
					_draw_to = DRAW * sin(_t * 17.0)
				else:
					_want = _span.x - 0.03
					if _s < _span.x - 0.012:
						_state = OUT
						_t = 0.0
			_want = minf(_want, end)
			var a := Glide.ease_to(_s, _v, _want, 0.07, dt)
			_s = a.x
			_v = a.y
			var d := Glide.ease_to(_draw, _draw_v, _draw_to, 0.05, dt)
			var way := absf(d.x - _draw)
			_draw = d.x
			_draw_v = d.y
			_cuts().mean_it([_b] as Array[Food], Vector3.ZERO, _n, _at, -_to)
			if _s > _span.x + 0.001 and _b.cuts == _cuts_were:
				_cuts().go_in(_b, f.hand().held)
				_hiss += way
				if _hiss > 0.035:
					_hiss = 0.0
					Sfx.play("knife_saw", _at, 0.45)
					Sfx.buzz(6)
			if _b.cuts != _cuts_were:
				_state = OUT
				_t = 0.0
		OUT:
			_s = move_toward(_s, _span.x - 0.05, dt * 0.55)
			if _t > 0.32:
				_state = OVER
	return _pose()


## the blade lies flat, its edge before it
func _pose() -> Transform3D:
	var knife := f.hand().held
	if knife == null:
		return f.hand().aim
	var e: Array = _cuts().edge_of(knife)
	var own := Basis(Quaternion(((e[1] as Vector3) - (e[0] as Vector3)).normalized(), Vector3.FORWARD))
	var z := -_along
	var y := -_to
	var b := Basis(y.cross(z).normalized(), y, z).orthonormalized() * own
	var c := (e[0] as Vector3).lerp(e[1], 0.55)
	var p := _at + _to * (_s - _at.dot(_to)) + _along * _draw
	return Transform3D(b, p - b * c)


## it lies flat on the bread and holds it
func left(_dt: float) -> Variant:
	if not is_instance_valid(_b) or _state == OVER or f.other().held:
		return null
	var o := f.other()
	o.mood = "press"
	o.reach_to = null
	o.push = smoothstep(0.0, 0.25, _t) if _state == SAW else 0.4
	var q := _at
	q.y = _b.top()
	var arm := f._arm(q, o.side)
	var z := (Vector3(arm.x, 0, arm.z).normalized() + f.cook.facing().x * o.side * 0.3).normalized()
	var y := (Vector3.UP + z * 0.05).normalized()
	z = (z - y * z.dot(y)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), q + z * 0.034 + Vector3.UP * lerpf(0.03, DoughRoll.FLESH, o.push))


func pace() -> float:
	return 0.10


func end(_moved: float, _seconds: float) -> void:
	_pressed = false


func busy() -> bool:
	return _state != OVER
