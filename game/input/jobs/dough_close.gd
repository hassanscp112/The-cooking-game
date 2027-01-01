extends HandJob
## Closing dough over what lies on it, whatever that is. Hold, and both hands gather its edge up over the filling and pinch it shut: a bun, a dumpling, a
## little bag. Push over it instead, in any direction, and the edge on the other side is laid over the filling and pressed down; or, when the filling lies all
## over the sheet or along that edge, it is rolled up with it. Once it has begun holding is enough. A short click still takes things.
## Let go before the half of it, and it falls open again. See dough/turnovers.gd

const MOUSE := 0.55
const WAIT := 0.24               # seconds without a movement, and it is gathered up
const GOES := 0.020              # metres of movement, and it is folded that way
const SECS := [0.75, 0.95, 1.0]  # how long folding, gathering and rolling take, held still
const PRESS := 0.30              # and then the edge is pressed together

enum { BEGINS, CLOSES, PINCHES, OPENS, DONE }

var _d: Dough
var _hit: Item                   # what was under the pointer: a click takes that
var _all := []
var _state := BEGINS
var _t := 0.0
var _as := TurnoverForm.BAG
var _way := Vector2.ZERO         # where the edge lies that is taken, in the dough's own space
var _sum := Vector3.ZERO
var _s := 0.0
var _most := 1.0
var _form: TurnoverForm
var _sheet: Turnovers.Sheet
var _under: Turnovers.Sheet        # ROLL: what still lies flat
var _seat := Transform3D()
var _hid: Array[Item] = []
var _seen: Array[bool] = []        # what of it was drawn by itself before: on a pizza nothing is
var _let := false
var _left := Transform3D()


func _turnovers() -> Turnovers:
	return f.cook.kitchen.get_node_or_null("Bakery/Turnovers") as Turnovers


func title() -> String:
	return "close"


func motion() -> String:
	return "hold"


func click_takes() -> bool:
	return true


func near() -> float:
	return 0.44


func pace() -> float:
	return 0.10


func work_at() -> Vector3:
	return _d.global_position if is_instance_valid(_d) else _seat.origin


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or _turnovers() == null or f.other().held:
		return null
	if f.working():
		return _d if is_instance_valid(_d) else null
	var d := _dough_of(hit)
	if d == null or not _turnovers().ready_for(d) or Turnovers.grams_of(_turnovers().filling(d)) < Turnovers.LEAST:
		return null
	_hit = hit.collider as Item
	return d


func _dough_of(hit: Dictionary) -> Dough:
	if hit.collider is Dough:
		return hit.collider
	var it := hit.collider as Item
	if it == null or not it.card.get("food", false):
		return null
	if it.inside is Dough:
		return it.inside
	for d: Dough in f.cook.kitchen.every(Dough):
		if _turnovers().ready_for(d) and d.global_position.distance_to(it.global_position) < d.radius + 0.03 and it in _turnovers().lies_on(d):
			return d
	return null


func begin(on: Item, _at: Vector3) -> void:
	_d = on
	_all = _turnovers().filling(_d)
	_state = BEGINS
	_t = 0.0
	_s = 0.0
	_sum = Vector3.ZERO
	_let = false
	f.cook.kitchen.claim(_d)


func _go(as_what: int, way: Vector2) -> void:
	_as = as_what
	_way = way
	_form = _turnovers().form(_d, _all, _as)
	_most = 1.0 if _turnovers().closes(_d, _all, _as) else 0.55      # too much in it: the edges don't meet
	_state = CLOSES
	_t = 0.0
	_seat = _turnovers().lies_then(_d, _form, way)
	var w := _turnovers().make_up(_d, _all, _form)
	var on := Color(0, 0, 0, 0)
	for e: Array in _all:
		if (e[2] as Vector2).length() > _d.radius * 0.5 and float(e[0].grams) > on.a:
			on = Color(e[1].r, e[1].g, e[1].b, 0.0)
			on.a = 0.7 if e[0].fine > 0.6 else 0.0
	if _as == TurnoverForm.ROLL:
		var flat_ := TurnoverForm.out_of(TurnoverForm.FLAT, _d.radius, _d.grams() / Dough.DENSE * 1e-6, 0.0)
		_under = Turnovers.Sheet.new(w, flat_, _d.radius, on)
		_sheet = Turnovers.Sheet.new(w, _form, _d.radius, on)
		_sheet.shut(1.0)
	else:
		_sheet = Turnovers.Sheet.new(w, _form, _d.radius, on)
	var at := _seat
	if _as == TurnoverForm.ROLL:
		_under.transform = Transform3D(_seat.basis, Vector3(_d.global_position.x, _seat.origin.y, _d.global_position.z))
		f.cook.kitchen.add_child(_under)
	_sheet.transform = at
	f.cook.kitchen.add_child(_sheet)
	_hide(true)
	_show()
	Sfx.play("dough_pull", _d.global_position, 0.35, 1.2)


## the sheet that one sees now is mine
func _hide(yes: bool) -> void:
	if is_instance_valid(_d):
		var p := _turnovers()._pizza(_d)
		if p:                                                     # with things on it a sheet is drawn by pizza/pizza.gd
			p.visible = not yes
		else:
			_d.skin.visible = not yes
	if yes:
		_hid = _turnovers().lies_on(_d)
		_seen.clear()
		for it in _hid:
			_seen.append(it.skin.visible)
	else:
		for i in _hid.size():
			if is_instance_valid(_hid[i]):
				_hid[i].skin.visible = _seen[i]
		_hid.clear()


func _show() -> void:
	match _as:
		TurnoverForm.ROLL:
			var r := _d.radius
			var big := sqrt(clampf(0.06 + 0.94 * _s, 0.0, 1.0))
			var z := lerpf(-r, r * 0.45, _s)                       # seen from the middle, from the edge that was taken to where it ends
			_sheet.transform = Transform3D(_seat.basis * Basis(Vector3.RIGHT, TAU * _form.turns * (_s - 1.0)) * Basis.from_scale(Vector3(1, big, big)), Vector3.ZERO)
			var mid := Vector3(0, _form.high * 0.5 * big, 0)
			_sheet.transform.origin = _under.transform.origin + _seat.basis.z * z + mid - _sheet.transform.basis * Vector3(0, _form.high * 0.5, 0)
			_under.look.set_shader_parameter("rolled_to", z)
			for it in _hid:
				if is_instance_valid(it):
					it.skin.visible = (_under.transform.affine_inverse() * it.global_position).z > z
		_:
			_sheet.shut(_s)
			for it in _hid:
				if is_instance_valid(it):
					it.skin.visible = _s < 0.93 and not (_as == TurnoverForm.MOON and _s > 0.35 and (_seat.affine_inverse() * it.global_position).z < -0.5 * _form.deep)


func frame(dt: float, drag: Vector2) -> Transform3D:
	var h := f.hand()
	if not is_instance_valid(_d) or _state == DONE:
		return h.aim
	_t += dt
	h.reach_to = null
	h.squeeze = 0.0
	h.push = 0.0
	var by := f.cook.facing() * Vector3(drag.x, 0, drag.y) * MOUSE
	match _state:
		BEGINS:
			_sum += by
			h.mood = "steady"
			var p := _d.global_position
			if not _let and _sum.length() > GOES:
				var q := _d.global_basis.inverse() * _sum
				var way := -Vector2(q.x, q.z).normalized()
				_go(_turnovers().shape_for(_d, _all, way), way)
				_s = 0.05
			elif not _let and _t > WAIT:
				_go(TurnoverForm.BAG, Vector2.ZERO)
			else:
				return _pair(p, f.cook.facing().x, _d.radius * 0.8, _d.tall + 0.03, 0.0)
		CLOSES:
			var more := 0.0
			if _as != TurnoverForm.BAG and by.length() > 0.0:
				var q := _d.global_basis.inverse() * by
				more = -Vector2(q.x, q.z).dot(_way) / (_d.radius * 2.6)
			elif _as == TurnoverForm.BAG:
				more = by.length() / (_d.radius * 6.0)
			_s = clampf(_s + more + dt / float(SECS[_as]) * (1.0 - 0.85 * smoothstep(_most - 0.12, _most, _s) * float(_most < 1.0)), 0.0, _most)
			if _s >= 1.0:
				_state = PINCHES
				_t = 0.0
				Sfx.play("squish" if _d.radius < 0.08 else "dough_pull", _d.global_position, 0.35, 1.25)
				Sfx.buzz(14)
			_show()
		PINCHES:
			_s = 1.0
			if _t > PRESS:
				_finish()
				return h.aim
		OPENS:
			_s = move_toward(_s, 0.0, dt / 0.35)
			_show()
			if _s <= 0.0:
				_away()
				_hide(false)
				_state = DONE
	return _hands()


func _finish() -> void:
	_state = DONE
	_hid.clear()                                               # all of that is in it now and isn't seen again
	_away()
	var d := _d
	_d = null
	_turnovers().close(d, _all, _form, _way)
	Sfx.buzz(20)


func _away() -> void:
	for m in [_sheet, _under]:
		if is_instance_valid(m):
			m.queue_free()
	_sheet = null
	_under = null


## both hands beside each other over `p`, `apart` metres from it along `across`. Gives the right one back
func _pair(p: Vector3, across: Vector3, apart: float, up: float, lean: float) -> Transform3D:
	_left = _palm(p - across * apart + Vector3.UP * up, -1.0, lean)
	return _palm(p + across * apart + Vector3.UP * up, 1.0, lean)


func _palm(p: Vector3, side: float, lean: float) -> Transform3D:
	var arm := f._arm(p, side)
	var z := (Vector3(arm.x, 0, arm.z).normalized() + f.cook.facing().x * side * 0.35).normalized()
	var y := (Vector3.UP + z * lean).normalized()
	z = (z - y * z.dot(y)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), p + z * 0.050 + y * 0.012)


func _hands() -> Transform3D:
	var h := f.hand()
	h.mood = "press" if _state == PINCHES and _as != TurnoverForm.BAG else "steady"
	h.push = 0.6 if _state == PINCHES else 0.0
	var across := f.cook.facing().x
	match _as:
		TurnoverForm.MOON:                                       # fingers under the edge that comes over, later side by side on the closed edge
			var a := PI * smoothstep(0.0, 1.0, _s)
			var v := _form.deep * (1.0 - 0.16 * _s)
			var q := Vector3(0, v * sin(a), -0.45 * _form.deep - v * cos(a))
			var p := _seat * q
			var along := _seat.basis.x if _seat.basis.x.dot(across) > 0.0 else -_seat.basis.x
			var wide := clampf(_form.wide * (0.42 if _state != PINCHES else lerpf(0.25, 0.75, _t / PRESS)), 0.024, 0.09)
			return _pair(p, (along + across * 0.4).normalized(), wide, 0.006 + 0.012 * sin(a), 0.35 * sin(a))
		TurnoverForm.ROLL:
			var p := _sheet.transform * Vector3(0, _form.high * 0.5, 0) if is_instance_valid(_sheet) else _seat.origin
			var along := _seat.basis.x if _seat.basis.x.dot(across) > 0.0 else -_seat.basis.x
			return _pair(p, (along + across * 0.4).normalized(), clampf(_form.wide * 0.5, 0.03, 0.12), _form.high * 0.5 * sqrt(0.06 + 0.94 * _s) + 0.008, 0.1)
	var to := lerpf(_d.radius, 0.022, smoothstep(0.0, 1.0, _s))
	var up := lerpf(0.012, _form.high * 0.98 + 0.006, smoothstep(0.15, 1.0, _s)) + 0.02 * sin(_s * PI)
	var twist := 0.9 * smoothstep(0.0, 1.0, _t / PRESS) if _state == PINCHES else 0.0
	h.squeeze = 0.5 * smoothstep(0.7, 1.0, _s)
	return _pair(_seat.origin, across.rotated(Vector3.UP, twist), to, up, 0.55 * smoothstep(0.1, 0.9, _s))


func left(_dt: float) -> Variant:
	if _state in [DONE] or _state == BEGINS and _t < 0.12:
		return null
	var o := f.other()
	o.mood = f.hand().mood
	o.push = f.hand().push
	o.squeeze = f.hand().squeeze
	o.reach_to = null
	return _left


func end(moved: float, seconds: float) -> void:
	_let = true
	if not is_instance_valid(_d):
		return
	if _state == BEGINS:
		_state = DONE
		if seconds < 0.24 and moved < 0.03:
			f._start_take.call_deferred(_hit if is_instance_valid(_hit) else _d)
	elif _state == CLOSES:
		if _s > 0.5 and _most >= 1.0:                          # it goes on by itself
			return
		_state = OPENS


func busy() -> bool:
	return _state in [CLOSES, PINCHES, OPENS]


func lost() -> bool:
	var gone := not is_instance_valid(_d) and _state != DONE
	if gone:
		_away()
		_hid.clear()
	return gone
