extends HandJob
## The way it is done at every manqal: a flatbread in your hand over a skewer, press. The bread comes down over the hot meat and closes round
## it, your left hand takes the iron by its end, and one long pull towards you draws it out. The meat stays in the bread, the iron slides
## back into its notch. Let go early, and the hands finish it by themselves.

const COMES := 0.46              # seconds until the bread is over it
const CLOSES := 0.20
const MOUSE := 0.75
const STICKS := 0.012
const ITSELF := 0.85
const BACK := 0.22               # the bare iron slides back

enum { COME, CLOSE, PULL, OUT, DONE }

var _m: Manqal
var _sk: Skewer
var _state := DONE
var _t := 0.0
var _far := 0.0
var _want := 0.0
var _long := 0.3
var _mid := 0.2
var _wide := 0.022
var _high := 0.011
var _off := false
var _held := true
var _slip := 0.0


func title() -> String:
	return "grab"


func motion() -> String:
	return "down"


func alone(_t: float) -> Vector2:
	return Vector2(0, 0.45)


func fits(held: Item, hit: Dictionary) -> Item:
	if not Wraps.is_bread(held) or hit.is_empty() or not f.cook.kitchen.has_node("Manqal"):
		return null
	_m = f.cook.kitchen.get_node("Manqal")
	if _m.wraps.folded(held):
		return null
	var p := _m.spot(hit)
	if p == Vector3.INF:
		return null
	var best := -1
	for i in Manqal.PLACES:
		var it := f.cook.kitchen.thing(_m.slots[i].id) as Skewer if _m.slots[i].id >= 0 else null
		if it and not it.bare() and absf(Manqal.slot_x(i) - p.x) < (0.075 if best < 0 else absf(Manqal.slot_x(best) - p.x)):
			best = i
	return f.cook.kitchen.thing(_m.slots[best].id) if best >= 0 else null


func begin(on: Item, _p: Vector3) -> void:
	_sk = on as Skewer
	_state = COME
	_t = 0.0
	_far = 0.0
	_want = 0.0
	_off = false
	_held = true
	_slip = 0.0
	var from := Meat.START
	_high = 0.010
	_wide = 0.018
	if not _sk.meat.bare():
		var s := _sk.meat.span()
		from = s.x
		_high = _sk.meat.thick((s.x + s.y) * 0.5).y
		_wide = _sk.meat.thick((s.x + s.y) * 0.5).x
	for e in _sk.pieces.all:
		if is_instance_valid(e.it):
			for q in (e.it as Food)._pts:
				var w: Vector3 = (e.seat as Transform3D) * q
				_high = maxf(_high, absf(w.y))
				_wide = maxf(_wide, absf(w.x))
	_mid = (from + _sk.end()) * 0.5
	_long = Skewer.LONG + 0.02 - from
	# your hand goes on top of the bread, at the end that is nearest to you
	var h := f.hand()
	var t := _over(0.0)
	var mid := Vector3(0, _high, 0)
	var near := {grips = [{bar = mid + Vector3(0, 0, 0.115), to = mid + Vector3(0, 0, 0.065), r = clampf(maxf(_wide, _high) + 0.006, 0.02, 0.036)}]}
	var arm := (f.cook.shoulder(h.side) - t * Vector3(0, 0, 0.09)).normalized()
	f.cook.kitchen.shift(h, Grips.easy(near, h.side, mid + Vector3(0, 0, 0.09), t.basis.inverse() * arm, t.basis.inverse() * Vector3.UP), COMES * 0.7)


## the bread upside down over the meat, its floor on top of it, along the iron
func _over(lift: float) -> Transform3D:
	var t := _m.place_of(maxi(_m.slot_of(_sk.id), 0))
	var z := t.basis.z
	var b := Basis(Vector3.UP.cross(z) * -1.0, Vector3.DOWN, z)
	return Transform3D(b.orthonormalized(), t * Vector3(0, 0, -_mid) + Vector3.UP * (_high + 0.003 + lift))


func frame(dt: float, drag: Vector2) -> Transform3D:
	var bread := f.hand().held
	if bread == null or not is_instance_valid(_sk) or _m.slot_of(_sk.id) < 0:
		_state = DONE
		return f.hand().aim
	_t += dt
	var w := _m.wraps
	match _state:
		COME:
			if _t > COMES * 0.35:                              # it spreads out over the meat instead of hanging from your hand
				w.shut_to(bread, 0.20, 0.10, Vector2(_wide * 2.0, _high * 2.0))
			if _t > COMES:
				_next(CLOSE)
				w.busy(bread, true)
				w.shut_to(bread, 0.86, CLOSES, Vector2(_wide * 2.0, _high * 2.0))
				w.busy(bread, true)
				Sfx.play("soft", bread.global_position, 0.6, 0.9)
		CLOSE:
			if _t > CLOSES:
				_next(PULL)
		PULL:
			var cam := f.cook.camera.global_basis
			var z := _over(0.0).basis.z
			var way := Vector2(z.dot(cam.x), -z.dot(cam.y)).normalized()
			_want += maxf(0.0, drag.dot(way)) * MOUSE + maxf(0.0, absf(drag.y) + absf(drag.x) - absf(drag.dot(way))) * 0.25
			if not _held:
				_want += ITSELF * dt
			var give := _want if _want > STICKS * 3.0 else _want / 3.0
			var was := _far
			_far = minf(lerpf(_far, give, 1.0 - exp(-dt * 22.0)), _long)
			if not _off and _far > STICKS * 0.8:
				_off = true
				w.take_off(_sk, bread)
				Sfx.play("squish", bread.global_position, 0.7, 1.05)
				Sfx.buzz(18)
			_m.pull_out(_sk.id, _far)
			_slip += _far - was
			if _slip > 0.06:
				_slip = 0.0
				Sfx.play("slide", bread.global_position, 0.22, 1.5)
			if _far > _long - 0.004:
				_next(OUT)
				w.busy(bread, false)
		OUT:
			_far = _long * (1.0 - smoothstep(0.0, 1.0, _t / BACK))
			_m.pull_out(_sk.id, _far)
			if _t > BACK:
				_m.pull_out(_sk.id, 0.0)
				Sfx.play("iron", _sk.global_position, 0.2, 1.2)
				_state = DONE
	if _state == COME:                                       # high over the others, then down on this one
		return _over(0.010 + 0.23 * (1.0 - smoothstep(0.40, 0.90, _t / COMES)))
	return _over(0.0 if _state != OUT else 0.10 * smoothstep(0.0, 1.0, _t / BACK))


func _next(state: int) -> void:
	_state = state
	_t = 0.0


func pace() -> float:
	return 0.14


## the left hand has the iron by its end
func left(_dt: float) -> Variant:
	if _state == DONE or not is_instance_valid(_sk) or _m.slot_of(_sk.id) < 0:
		return null
	var o := f.other()
	o.mood = "hold" if _state != COME else "reach"
	var t := _m.place_of(_m.slot_of(_sk.id)).translated_local(Vector3(0, 0, _far))
	o.grip = _sk.easy_grip(-1.0, Vector3(0, 0, 0.09), t.basis.inverse() * (f.cook.facing() * Vector3(-0.35, 0.35, 0.87)), t)
	o.reach_to = _sk if _state == COME else null
	return [t * o.grip, COMES - _t if _state == COME else 0.0]


func work_at() -> Vector3:
	return _over(0.0).origin - _over(0.0).basis.z * -0.06


func near() -> float:
	return 0.60


func end(_moved: float, _seconds: float) -> void:
	_held = false


func busy() -> bool:
	return _state != DONE
