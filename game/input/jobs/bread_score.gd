extends HandJob
## The knife opens the skin of a raw loaf before it goes into the oven. Draw the tip across it, and a slit follows the blade.
## The first slit says how all of them go: slanted ones side by side, short ones on both sides like the veins of a leaf, or a single one along it.
## The blade is led so that every line is clean and no two ever meet.

const MOUSE := 0.34
const FINGER := 0.60
const READY := 0.030             # the tip waits so high over the skin
const DEEP := 0.003
const STARTS := 0.011            # so far one draws before it is clear which way it goes
const LEAST := 0.018             # shorter than this it was only a touch
const ROOM := 0.75               # so much of the whole line lies before the blade when it begins
const LEAN := 1.30               # so much the handle rises, radians
const STEEP := Vector2(0.38, 1.05)           # a slanted one leans at least and at most so far from straight across, radians
const LONGISH := 1.45            # longer than this times its width it has a direction, a round one has not

var _s: ShapedDough
var _others := PackedVector4Array()          # what is there already
var _want := Vector2.ZERO        # where the player wants the tip, in the dough's own space, metres
var _tip := Vector2.ZERO
var _from := Vector2.ZERO
var _way := Vector2.ZERO         # the line it is led along, zero as long as that isn't clear
var _side := 0.0                 # a vein stays on this side of the middle, 0: goes across
var _far := Vector2.ZERO         # the slit on that line, from the point where it began: x its beginning, y its end
var _go := 0.0
var _high := READY
var _no := false                 # there is no room for one here
var _pressed := false
var _told := 0.0
var _drawn := Vector2(1, 0)      # which way the hand draws, eased


func _sticks() -> Sticks:
	var b := f.cook.kitchen.get_node_or_null("Bakery") as Bakery
	return b.sticks if b else null


func title() -> String:
	return "score"


func motion() -> String:
	return "side"


static func takes(s: ShapedDough) -> bool:
	return s.lies() and s.on == null and not s.worked and s.soft() and s.round_ > 0.5 and s.fat() > 0.0135


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or held.kind != "knife" or _sticks() == null:
		return null
	if _pressed and is_instance_valid(_s):
		return _s
	if hit.is_empty() or not hit.collider is ShapedDough or not takes(hit.collider):
		return null
	_want = _in(hit.collider, hit.position)
	return hit.collider


func _in(s: ShapedDough, p: Vector3) -> Vector2:
	var q := s.global_transform.affine_inverse() * p
	return _keep(s, Vector2(q.x, q.z))


## so far from its rim that the skin still looks up there
func _keep(s: ShapedDough, p: Vector2) -> Vector2:
	var x := clampf(p.x, -s.form.long * 0.42, s.form.long * 0.42)
	var w := s.form.half.x * s.form.at(x) * 0.78
	return Vector2(x, clampf(p.y, -w, w))


func _box() -> Vector2:
	return Vector2(_s.form.long * 0.5, _s.form.half.x)


# ---------------------------------------------------------------- which way

## the slits as they are, in metres
func _line(i: int) -> Array[Vector2]:
	var b := _box()
	return [Vector2(_others[i].x, _others[i].y) * b, Vector2(_others[i].z, _others[i].w) * b]


## "" none yet, or slant, leaf, long
func _kind() -> String:
	if _others.is_empty():
		return ""
	var l := _line(0)
	if _box().x < _box().y * LONGISH:
		return "slant"
	if absf((l[1] - l[0]).normalized().x) > 0.92:
		return "long"
	return "slant" if l[0].y * l[1].y < 0.0 else "leaf"


## metres from the middle of one slit to the next
func _gap() -> float:
	return maxf(0.013, _s.form.half.x * 0.36)


## It is clear now which way the player draws. Finds the line for it, or says that there is none
func _choose(by: Vector2) -> void:
	var b := _box()
	var kind := _kind()
	var u := by.normalized()
	var ridge := b.y * 0.13
	_side = 0.0
	if kind == "long" or _others.size() >= ShapedDough.SLITS:
		_no = true
		return
	if b.x < b.y * LONGISH:                                  # a round one: any way, but all of them the same
		_way = u if kind == "" else (_line(0)[1] - _line(0)[0]).normalized()
	elif kind == "" and absf(u.x) > 0.90:
		_way = Vector2(1, 0)
		_from.y = clampf(_from.y, -b.y * 0.12, b.y * 0.12)
	else:
		if kind == "":                                       # begun beside the middle and drawn outwards: a vein
			kind = "leaf" if _from.y * u.y > 0.0 and absf(_from.y) > ridge * 0.5 and absf(_from.y) < b.y * 0.42 else "slant"
		var lean := clampf(atan2(absf(u.x), absf(u.y)), STEEP.x, STEEP.y)
		var v := u if u.x * u.y != 0.0 else Vector2(1, 1)
		if _others:                                          # as the first one
			v = _line(0)[1] - _line(0)[0]
			if absf(_line(0)[1].y) < absf(_line(0)[0].y):
				v = -v
			lean = atan2(absf(v.x), absf(v.y))
		if kind == "leaf":                                   # going outwards all of them lean to the same end
			_side = signf(_from.y) if absf(_from.y) > ridge * 0.5 else signf(u.y)
			_from.y = _side * maxf(absf(_from.y), ridge)
			_way = Vector2(sin(lean) * signf(v.x), cos(lean) * _side)
		else:
			_way = Vector2(sin(lean) * signf(v.x * v.y), cos(lean))
	if _way.dot(by) < 0.0:
		_way = -_way
	if not _find_room():
		_no = true
		_way = Vector2.ZERO
		return
	var ahead := _reach(1.0)                                 # begun at the rim and drawn off it: the blade is set down further back, or there would be no slit
	var short := (ahead - _reach(-1.0)) * ROOM - ahead
	if short > 0.0:
		_from -= _way * short
		_want -= _way * short


## moves the line aside until it is far enough from all others that it could ever meet
func _find_room() -> bool:
	var n := Vector2(-_way.y, _way.x)
	var taken := PackedFloat32Array()
	for i in _others.size():
		var l := _line(i)
		if _side == 0.0 or signf(l[0].y + l[1].y) == _side:
			taken.append(((l[0] + l[1]) * 0.5).dot(n))
	var here := _from.dot(n)
	for k in 24:
		for s: float in [1.0, -1.0]:
			var at := here + s * k * 0.002
			if Array(taken).all(func(t: float) -> bool: return absf(t - at) > _gap()):
				var p := _from + n * (at - here)
				var b := _box()
				if absf(p.x) < b.x * 0.86 and absf(p.y) < b.y * _s.form.at(p.x) * 0.95:
					_from = p
					return true
	return false


## how far one may go along the line, there and back, metres
func _reach(s: float) -> float:
	for k in 60:
		var t := _go + 0.002 * s * (k + 1)
		var p := _from + _way * t
		if not p.is_equal_approx(_keep(_s, p)) or _side != 0.0 and p.y * _side < _box().y * 0.12:
			return t - 0.002 * s
	return _go + 0.12 * s


# ---------------------------------------------------------------- the hand

func hover(dt: float) -> Variant:
	var s := f.over as ShapedDough
	if s == null or f.hand().held == null:
		return null
	_s = s
	_tip = _want
	_high = lerpf(_high, READY, 1.0 - exp(-14.0 * dt))
	_drawn = _drawn_first()
	return _pose()


## across it, as one will most likely draw
func _drawn_first() -> Vector2:
	if _s.slits and _s == f.over:
		_others = _s.slits
		var l := _line(0)
		return (l[1] - l[0]).normalized()
	return Vector2(0.45, 0.9).normalized()


func begin(on: Item, at: Vector3) -> void:
	_s = on
	_others = _s.slits.duplicate()
	_want = _in(_s, at)
	_tip = _want
	_from = _want
	_way = Vector2.ZERO
	_far = Vector2.ZERO
	_go = 0.0
	_no = false
	_pressed = true
	_told = 0.0
	f.cook.kitchen.claim(_s)


func work_at() -> Vector3:
	return _s.global_transform * _s.shapes_middle() if is_instance_valid(_s) else f._spot


func near() -> float:
	return 0.34


## the other hand lies beside the loaf and keeps it there
func left(_dt: float) -> Variant:
	if not is_instance_valid(_s) or f.other().held:
		return null
	var o := f.other()
	var v := f.cook.facing()
	var out := v.x * o.side
	var q := _s.global_basis.inverse() * out
	var p := _s.global_transform * _s.shapes_middle() + out * (_s.edge(Vector2(q.x, q.z).normalized()) + 0.004)
	var arm := f._arm(p, o.side)
	var z := (Vector3(arm.x, 0, arm.z).normalized() + out * 0.9).normalized()
	var y := (Vector3.UP + z * 0.30).normalized()
	z = (z - y * z.dot(y)).normalized()
	o.mood = "steady"
	o.reach_to = null
	o.push = 0.0
	return [Transform3D(Basis(y.cross(z), y, z), p + z * 0.056 + y * 0.022), 0.25]


func frame(dt: float, drag: Vector2) -> Transform3D:
	if not is_instance_valid(_s) or not _s.lies():
		return f.hand().aim
	var by := f.cook.facing() * Vector3(drag.x, 0, drag.y) * (FINGER if f.by_finger else MOUSE)
	by = _s.global_basis.inverse() * by
	_want += Vector2(by.x, by.z)
	if _way == Vector2.ZERO and not _no:
		_want = _from + (_want - _from).limit_length(0.05)
		if (_want - _from).length() > STARTS:
			_choose(_want - _from)
			if _no:
				Sfx.buzz(8)
	if _way != Vector2.ZERO:
		var to := (_want - _from).dot(_way)
		_want = _from + _way * to                            # only along the line
		var was := _go
		var goal := lerpf(_go, to, 1.0 - exp(-20.0 * dt))
		_go = minf(goal, maxf(_reach(1.0), _go)) if goal > _go else maxf(goal, minf(_reach(-1.0), _go))
		_far = Vector2(minf(_far.x, _go), maxf(_far.y, _go))
		_tip = _tip.lerp(_from + _way * _go, 1.0 - exp(-30.0 * dt))
		_high = lerpf(_high, -DEEP, 1.0 - exp(-24.0 * dt))
		if absf(_go - was) > 0.00005 and _far.y - _far.x > 0.004:
			_told += dt
			_show(_told > 0.12)
		_drawn = _drawn.lerp(_way, 1.0 - exp(-12.0 * dt)).normalized() if _drawn.dot(_way) > -0.5 else _way
	else:
		_tip = _tip.lerp(_keep(_s, _want), 1.0 - exp(-20.0 * dt))
		_high = lerpf(_high, 0.010 if _no else 0.001, 1.0 - exp(-20.0 * dt))
	return _pose()


func _all() -> PackedVector4Array:
	var out := _others.duplicate()
	var b := _box()
	var a := (_from + _way * _far.x) / b
	var c := (_from + _way * _far.y) / b
	out.append(Vector4(a.x, a.y, c.x, c.y))
	return out


func _show(tell: bool) -> void:
	if _s.slits.size() == _others.size():
		Sfx.play("knife_soft", _s.global_position, 0.35, 1.3)
		Sfx.buzz(8)
	if tell:
		_told = 0.0
		_sticks().score(_s, _all())
	else:
		_s.scored(_all())


## its tip on the skin, the blade upright and about as the line goes that it draws, its handle at your side
func _pose() -> Transform3D:
	var e: Array = f.cook.kitchen.get_node("Cuts").edge_of(f.hand().held)
	var at := _s.global_transform * Vector3(_tip.x, _s.height(_tip.x, _tip.y) + _high, _tip.y)
	var way := _s.global_basis * Vector3(_drawn.x, 0, _drawn.y)
	var v := f.cook.facing()
	var easy := (v.x * f.hand().side * 0.60 + v.z * 0.80).normalized()       # there the hand hides nothing of the loaf
	way = way.normalized()
	way = easy * 0.75 + way * 0.25 * clampf(way.dot(easy) * 3.0, -1.0, 1.0)              # without a jump where it changes to the other end of the line
	var z := (way.normalized() * cos(LEAN) + Vector3.UP * sin(LEAN)).normalized()
	var x := Vector3.UP.cross(z).normalized()
	var own := Basis(Quaternion(((e[1] as Vector3) - (e[0] as Vector3)).normalized(), Vector3.FORWARD))
	var b := Basis(x, z.cross(x), z) * own
	return Transform3D(b, at - b * (e[1] as Vector3))


func pace() -> float:
	return 0.12


func end(_moved: float, _seconds: float) -> void:
	_pressed = false
	if not is_instance_valid(_s) or _way == Vector2.ZERO:
		return
	_sticks().score(_s, _all() if _far.y - _far.x > LEAST else _others)      # only a touch leaves nothing
