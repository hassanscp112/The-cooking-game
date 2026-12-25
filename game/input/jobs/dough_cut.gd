extends HandJob
## The knife on dough. A line shows where it will go; press, and it goes straight down through it. Keep pressing and move, and it cuts again further on.
## The wheel or a second finger turns it, as with every other food.

enum { OVER, FALL, LIFT }

const MOUSE := 0.40
const HOP := 0.016               # so far over the dough between two cuts
const WAIT := 0.030
const DOWN := 0.42               # metres a second: dough is soft but it holds on to the blade
const RISE := 0.60
const STEP := 0.016              # so far from the last cut the next one may be
const TURN := 2.0

var _d: Dough
var _at := Vector3.ZERO          # the place of the cut on the table
var _want := Vector3.ZERO
var _blade := Vector3.FORWARD    # flat, from the heel to the tip
var _state := OVER
var _high := 1.0
var _top := 0.03                 # of the dough under the edge, over the table
var _pressed := false
var _owes := false
var _last := Vector3.INF         # where the last cut was
var _lift_to := 0.0


func title() -> String:
	return "cut"


func _bakery() -> Bakery:
	return f.cook.kitchen.get_node_or_null("Bakery") as Bakery


func _cuts() -> Node:
	return f.cook.kitchen.get_node_or_null("Cuts")


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or held.kind != "knife" or _cuts() == null or _bakery() == null:
		return null
	if _state != OVER and is_instance_valid(_d) and _d.lies():
		return _d
	if hit.is_empty() or not hit.collider is Dough or not hit.collider.lies() or hit.collider.taken():
		return null
	_want = hit.position
	return hit.collider


func _look(d: Dough) -> void:
	if d != _d:
		_d = d
		_blade = (f.cook.facing() * Vector3(-0.25, 0, -1.0)).normalized()
	_turn()


func _turn() -> void:
	if _state != FALL and absf(f.turn) > 0.0001:
		_blade = _blade.rotated(Vector3.UP, f.turn * TURN)


func _side() -> Vector3:
	return _blade.cross(Vector3.UP)


## the cut in the dough's own space: [a point of it, square to it]
func _line() -> Array:
	var q := _d.global_transform.affine_inverse() * _at
	var n := _d.global_basis.inverse() * _side()
	return [Vector2(q.x, q.z), Vector2(n.x, n.z).normalized()]


func _feel() -> void:
	_top = 0.0
	for k in 7:
		var q := _d.global_transform.affine_inverse() * (_at + _blade * (k - 3) * 0.02)
		_top = maxf(_top, _d.height(q.x, q.z))


func hover(dt: float) -> Variant:
	var d := f.over as Dough
	if _state != OVER:
		_run(dt)
		return _pose()
	if d == null or f.hand().held == null:
		return null
	_look(d)
	_at = Vector3(_want.x, d.global_position.y, _want.z)
	_feel()
	_high = _top + WAIT
	var l := _line()
	d.show_line(l[0], l[1])
	return _pose()


func begin(on: Item, at: Vector3) -> void:
	_look(on as Dough)
	_want = at
	_at = Vector3(at.x, _d.global_position.y, at.z)
	_feel()
	_high = _top + WAIT
	_pressed = true
	_owes = true
	_last = Vector3.INF
	f.cook.kitchen.claim(_d)


func work_at() -> Vector3:
	return _at


func frame(dt: float, drag: Vector2) -> Transform3D:
	_turn()
	_want += f.cook.facing() * Vector3(drag.x, 0, drag.y) * MOUSE
	_want = _at + Vector3(_want.x - _at.x, 0, _want.z - _at.z).limit_length(0.08)
	_run(dt)
	return _pose()


func _run(dt: float) -> void:
	if not is_instance_valid(_d) or not _d.lies():
		_state = OVER
		_owes = false
		return
	match _state:
		OVER:
			var by := _want - _at
			_at += Vector3(by.x, 0, by.z) * (1.0 - exp(-22.0 * dt))
			_next_dough()
			_feel()
			_high = lerpf(_high, _top + HOP, 1.0 - exp(-18.0 * dt))
			var l := _line()
			var can := _d.can_cut(l[0], l[1]) and _top > 0.002
			if can:
				_d.show_line(l[0], l[1])
			if can and (_owes or _pressed and (_last == Vector3.INF or absf((_at - _last).dot(_side())) > STEP)):
				_owes = false
				_state = FALL
		FALL:
			_high -= DOWN * dt * (1.0 if _high > _top else 0.75)
			if _high < _top:                                  # it gives way under the edge before it parts
				var l := _line()
				_d.show_line(l[0], l[1], 1.0 - _high / maxf(_top, 0.004))
			if _high <= 0.0006:
				_high = 0.0006
				_part()
				_state = LIFT
				_lift_to = _top + HOP
		LIFT:
			_high += RISE * dt
			if _high >= _lift_to:
				_state = OVER


func _part() -> void:
	var l := _line()
	_last = _at
	Sfx.play("knife_soft", _at, 0.6)
	Sfx.buzz(14)
	_bakery().cut(_d, l[0], l[1])


## slid over to its neighbour: that one is cut next
func _next_dough() -> void:
	var here := _d.global_transform.affine_inverse() * _at
	if _d.height(here.x, here.z) > 0.0:
		return
	for it in f.cook.kitchen.items:
		if it is Dough and it != _d and it.lies():
			var q: Vector3 = it.global_transform.affine_inverse() * _at
			if it.height(q.x, q.z) > 0.0:
				_d = it
				f.cook.kitchen.claim(_d)
				return


## the knife with its edge this high over the place. The higher, the more the tip hangs
func _pose() -> Transform3D:
	var e: Array = _cuts().edge_of(f.hand().held)
	var nod := clampf(_high / 0.06, 0.0, 1.4) * 0.15
	var z := -(_blade * cos(nod) + Vector3.DOWN * sin(nod))
	var x := Vector3.UP.cross(z).normalized()
	var own := Basis(Quaternion(((e[1] as Vector3) - (e[0] as Vector3)).normalized(), Vector3.FORWARD))
	var b := Basis(x, z.cross(x), z) * own
	return Transform3D(b, _at + Vector3.UP * _high - b * (e[0] as Vector3).lerp(e[1], 0.55))


func end(_moved: float, _seconds: float) -> void:
	_pressed = false


func busy() -> bool:
	return _state != OVER or _owes
