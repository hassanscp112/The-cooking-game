extends HandJob
## Shaping something out of a bowl by hand, whatever is in there, as long as it holds together: a meatball, a potato cake, a fish cake. Hold over it, and both
## hands take some of it out and roll it between them, the longer the more. Meanwhile to the side: it gets longer, a little roll. Towards you: flat, a patty.
## Away from you: round again. Let go, and it is in your hand. A short click takes the bowl, and so does a quick pull. See dough/clumps.gd

const WAIT := 0.20               # seconds without a movement, and the hands go there. Until then neither moves: a short click only takes what lies there, and a hand that is already rushing off would shoot through the bowl
const GETS_THERE := 0.24         # seconds until they are over it
const GOES := 0.018              # metres moved before that: then it is the bowl one wants to move
const DIGS := 0.34               # seconds in there
const FIRST := 28.0              # grams that come out first
const GROWS := 44.0              # and so many more a second
const MOUSE := 2.6               # how much a movement as high as the picture changes its shape

enum { BEGINS, DIGS_IN, ROLLS, WAITS, DONE }

var _v: Item
var _hit: Item
var _w := {}
var _state := DONE
var _t := 0.0
var _secs := 0.0
var _sum := Vector2.ZERO
var _grams := 0.0
var _flat := 0.0
var _long := 0.0
var _let := false
var _ball: MeshInstance3D
var _paint: ShaderMaterial
var _base: TurnoverForm
var _shown := Vector3.ONE
var _id := -1
var _left := Transform3D()
var _from := Transform3D()      # where the hand rested, seen from the cook
var _turn := 0.0


func _clumps() -> Clumps:
	return Clumps.at(f.cook.kitchen)


func title() -> String:
	return "shape"


func motion() -> String:
	return "hold"


func click_takes() -> bool:
	return true


func near() -> float:
	return 0.42


func pace() -> float:
	return 0.08


func elbows() -> float:
	return 0.4


func work_at() -> Vector3:
	return _v.global_position + Vector3.UP * 0.05 if is_instance_valid(_v) else f.hand().aim.origin


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or _clumps() == null or f.other().held:
		return null
	if f.working():
		return _v if is_instance_valid(_v) else null
	var it := hit.collider as Item
	if it == null or not it.is_vessel() and not it.card.get("food", false):
		return null
	var v: Item = it if it.is_vessel() else f.cook.kitchen.vessel_at(hit.position, null)
	if v == null or v.holders or v.inside or Plates.is_one(v):      # what is on a plate is served
		return null
	var w := _clumps().inside(v)
	if w.is_empty() or w.holds < Clumps.HOLDS:
		return null
	_hit = it
	return v


func begin(on: Item, _at: Vector3) -> void:
	_v = on
	_w = _clumps().inside(_v)
	_state = BEGINS
	_t = 0.0
	_secs = 0.0
	_sum = Vector2.ZERO
	_grams = 0.0
	_flat = 0.0
	_long = 0.0
	_let = false
	_id = -1
	_turn = 0.0
	f.cook.kitchen.claim(_v)


func _rim() -> Vector3:
	return Vector3(_v.global_position.x, f.cook.kitchen.rim_of(_v), _v.global_position.z)


func _place() -> Vector3:
	return _rim() + Vector3.UP * lerpf(-0.012, 0.030 + _form().high * 0.5, smoothstep(0.55, 1.0, _t / DIGS) if _state == DIGS_IN else 1.0)


func _form() -> TurnoverForm:
	return TurnoverForm.ball(maxf(_grams, 6.0) / 1.05 * 1e-6, _flat, _long)


func _show() -> void:
	if _ball == null:
		_base = TurnoverForm.ball(60.0 / 1.05 * 1e-6, 0.0, 0.0)
		_paint = ShaderMaterial.new()
		_paint.shader = Turnover.LOOKS
		_paint.set_shader_parameter("paint", preload("res://dough/dough.png"))
		_base.tell(_paint)
		_paint.set_shader_parameter("coarse", clampf(_w.coarse, 0.002, 0.02))
		Turnover.show_filling(_paint, _w.colours, 0.0)
		_ball = MeshInstance3D.new()
		_ball.mesh = _base.lump().to_mesh(Vector3(0, _base.high * 0.5, 0))
		_ball.material_override = _paint
		_ball.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		f.cook.kitchen.add_child(_ball)
	var g := _form()
	_ball.global_transform = _seat() * Transform3D(Basis.from_scale(Vector3(g.wide / _base.wide, g.high / _base.high, g.deep / _base.deep)), Vector3.ZERO)


## it lies across between the hands, and turns as long as they roll it
func _seat() -> Transform3D:
	var x := f.cook.facing().x
	x = Vector3(x.x, 0, x.z).normalized()
	var b := Basis(x, Vector3.UP, x.cross(Vector3.UP))
	return Transform3D(b * Basis(Vector3.RIGHT, _turn * (1.0 - _flat)), _place())


func frame(dt: float, drag: Vector2) -> Transform3D:
	var h := f.hand()
	if _state == DONE or not is_instance_valid(_v):
		return h.aim
	_t += dt
	_secs += dt
	h.reach_to = null
	h.squeeze = 0.0
	h.mood = "steady"
	match _state:
		BEGINS:
			_sum += drag
			if _sum.length() * 0.55 > GOES and not _let and _t <= WAIT:            # it was the bowl they wanted
				_state = DONE
				f._start_take.call_deferred(_hit if is_instance_valid(_hit) else _v)
				return h.aim
			if _t > WAIT + GETS_THERE:
				_state = DIGS_IN
				_t = 0.0
				Sfx.play("squish", _v.global_position, 0.5, 0.9)
				Sfx.buzz(10)
			var there := _pair(_rim() + Vector3.UP * 0.02, 0.055, 0.5)
			var here := f.cook.global_frame()
			if _t <= WAIT:
				_from = here.affine_inverse() * h.aim
				return h.aim
			return (here * _from).interpolate_with(there, smoothstep(0.0, 1.0, (_t - WAIT) / GETS_THERE))      # all the way, or the hand leaps as far as its goal does
		DIGS_IN:
			var in_ := sin(PI * clampf(_t / DIGS, 0.0, 1.0))
			if _t > DIGS * 0.6 and _grams == 0.0:
				_grams = minf(FIRST, _w.grams)
			if _grams > 0.0:
				_show()
			if _t > DIGS:
				_state = ROLLS
				_t = 0.0
			return _pair(_rim() + Vector3.UP * lerpf(0.045, -0.018, in_), lerpf(0.05, 0.028, _t / DIGS), 0.45)
		ROLLS:
			var most: float = minf(Clumps.MOST, _w.grams)
			if most - _grams < Clumps.LEAST:                         # nobody leaves a crumb in there
				most = _w.grams
			var was := _grams
			_grams = minf(most, _grams + GROWS * dt * (0.7 + _grams / 90.0))
			if floorf(was / 22.0) < floorf(_grams / 22.0):
				Sfx.play("squish", _v.global_position, 0.3, lerpf(1.25, 0.9, _grams / 170.0))
				Sfx.buzz(8)
			if absf(drag.x) > absf(drag.y):
				_long = clampf(_long + drag.x * signf(drag.x) * MOUSE, 0.0, 1.0)
			else:
				_flat = clampf(_flat + drag.y * MOUSE, 0.0, 1.0)
				if drag.y < 0.0:
					_long = maxf(0.0, _long + drag.y * MOUSE)
			if _let:
				_state = WAITS
				_t = 0.0
				Sfx.play("squish", _v.global_position, 0.4, 1.15)
				_id = _clumps().shape(_v, _grams, _flat, _long, _seat().translated_local(Vector3(0, -_form().high * 0.5, 0)))
		WAITS:
			if f.cook.kitchen.thing(_id):
				_away()
				_state = DONE
				return h.aim
			if _t > 1.5:                                             # the host said no: somebody was quicker
				_away()
				_state = DONE
				_id = -1
	_turn += dt * 7.0 * (1.0 - _flat)
	_show()
	var g := _form()
	var rub := sin(_secs * 15.0) * 0.012 * (1.0 - _flat * 0.8)
	h.squeeze = 0.35
	return _pair(_place(), g.deep * 0.3 + 0.010, 0.0, g, rub)


## Both hands round it: the left below, the right above, and they rub it between them. Without a `g` they only come together over `p`, `apart` from the middle
func _pair(p: Vector3, apart: float, lean: float, g: TurnoverForm = null, rub := 0.0) -> Transform3D:
	var across := f.cook.facing().x
	if g == null:
		_left = _palm(p - across * apart, -1.0, Vector3.UP * 1.0 - across * lean)
		return _palm(p + across * apart, 1.0, Vector3.UP * 1.0 + across * lean)
	var see := f.cook.facing().z
	var flat_ := Vector3(see.x, 0, see.z).normalized()
	var side := lerpf(1.5, 0.45, _flat)                              # a ball is seen between the hands, a patty lies on the left one and is patted
	var up := (Vector3.UP * 0.6 + across * side).normalized()
	var half := lerpf(g.wide, g.high * 0.5, 0.5)
	_left = _palm(p - up * (half + 0.004) + flat_ * rub - across * 0.006, -1.0, -up)
	return _palm(p + up * (half + 0.004) - flat_ * rub + across * 0.006, 1.0, up)


## a hand whose back looks along `back`, its palm at `p`
func _palm(p: Vector3, side: float, back: Vector3) -> Transform3D:
	var arm := f._arm(p, side)
	var y := back.normalized()
	var z := Vector3(arm.x, arm.y * 0.3, arm.z).normalized()
	z = (z - y * z.dot(y)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), p + z * 0.045 + y * 0.012)


func left(_dt: float) -> Variant:
	if _state == DONE or _state == BEGINS and _t <= WAIT:
		return null
	var o := f.other()
	o.mood = f.hand().mood
	o.squeeze = f.hand().squeeze
	o.reach_to = null
	return _left


func _away() -> void:
	if is_instance_valid(_ball):
		_ball.queue_free()
	_ball = null


func end(moved: float, seconds: float) -> void:
	_let = true
	if _state == BEGINS and _t <= WAIT:
		_state = DONE
		if seconds < 0.24 and moved < 0.03 and is_instance_valid(_v):
			f._start_take.call_deferred(_hit if is_instance_valid(_hit) else _v)


func busy() -> bool:
	return _state in [DIGS_IN, ROLLS, WAITS] or _state == BEGINS and _t > WAIT


func grabs() -> Item:
	var it := f.cook.kitchen.thing(_id) if _id >= 0 else null
	_id = -1
	return it


func lost() -> bool:
	var gone := not is_instance_valid(_v) and _state != DONE
	if gone:
		_away()
		_state = DONE
	return gone
