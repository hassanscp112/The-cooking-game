extends HandJob
## A bare stick over a rope of dough: hold and move along the rope. The stick rolls over it and takes it up, turn beside turn, like rolling up
## a carpet. Go back and it unrolls. Let go past the middle, and it rolls on to the end by itself; before that it rolls back.

const MOUSE := 0.75
const HIGH := 0.055              # over the rope while one aims
const FROM := 0.40               # past this share it goes on by itself
const RUNS := 0.55               # metres a second, by itself

var _s: ShapedDough
var _b: BreadStick
var _begins := 1.0               # at which of its ends: 1 that at its +X
var _coil := Vector4.ZERO
var _k := 0.016                  # metres of rope for one radian
var _way := 1.0                  # which way round the stick turns while it goes on
var _z := Vector3.BACK           # its handle's way, in the rope's space
var _start := Vector2.ZERO       # (angle where it begins, at which end), for the shader
var _spin0 := 0.0
var _q := 0.0                    # metres of rope on it
var _want := 0.0
var _v := 0.0
var _down := 0.0
var _told := 0.0
var _creak := 0.0
var _over := false
var _done := false
var _t := 0.0


func _sticks() -> Sticks:
	var b := f.cook.kitchen.get_node_or_null("Bakery") as Bakery
	return b.sticks if b else null


func title() -> String:
	return "wind"


## along the rope, from the end where the stick lies
func motion() -> String:
	if not is_instance_valid(_s):
		return "side"
	var go := f.cook.facing().inverse() * (_s.global_basis * Vector3(-_begins, 0, 0))
	if absf(go.z) > absf(go.x) * 1.2:
		return "up" if go.z < 0.0 else "down"
	return "side" if go.x > 0.0 else "left"


func alone(_t: float) -> Vector2:
	return toward(_s.global_basis * Vector3(-_begins, 0, 0)) * 0.24 if is_instance_valid(_s) else Vector2.ZERO


func fits(held: Item, hit: Dictionary) -> Item:
	if not held is BreadStick or _sticks() == null:
		return null
	var s := _sticks().under(hit)
	return s if s and _sticks().winds(held, s) else null


## everything that stays the same while it is wound, from the end where the stick is laid on
func _lay_on(b: BreadStick, s: ShapedDough, at: Vector3) -> void:
	_b = b
	var near := (s.global_transform.affine_inverse() * at).x
	if absf(near) > s.long * 0.2:
		_begins = signf(near)
	elif s != _s:                                            # aimed at its middle: from the left, and it doesn't change its mind there
		_begins = -1.0 if s.global_basis.x.dot(f.cook.facing() * Vector3.RIGHT) > 0.0 else 1.0
	_s = s
	var r := s.fat()
	var go := Vector3(-_begins, 0, 0)                        # that way it rolls
	var w := BreadStick.way_round(s.long, r, 1.0)
	_k = w[1]
	var lean := asin(clampf(w[0].y / TAU / _k, 0.0, 0.5))    # the rope climbs along the stick, so the stick lies a little askew
	var across := Vector3(0, 0, 1)
	var cook := s.global_basis.inverse() * (f.cook.facing() * Vector3(0.45, 0, 1.0))
	if across.dot(cook) < 0.0:                               # its handle on your side
		across = -across
	_z = (across * cos(lean) + go * sin(lean)).normalized()
	_way = signf(Vector3.UP.cross(go).dot(_z))
	_coil = Vector4(w[0].x, w[0].y, w[0].z, -_way)


func _axes() -> Basis:
	var y := Vector3.UP
	return Basis(y.cross(_z), y, _z)


## the stick when so many metres of the rope are on it, in the world
func _stick_at(q: float, up := 0.0) -> Transform3D:
	var z := _coil.x + _coil.y * q / (_k * TAU)
	var p := Vector3(_begins * (_s.long * 0.5 - q), BreadStick.THICK + 2.0 * _s.fat() * clampf(_s.form.at(_s.long * 0.5 - q), 0.35, 1.0) + up, 0)
	return _s.global_transform * Transform3D(_axes(), p - _z * z)


func hover(_dt: float) -> Variant:
	var s := f.over as ShapedDough
	if s == null or not f.hand().held is BreadStick:
		return null
	_lay_on(f.hand().held, s, f._spot)
	return _stick_at(0.0, HIGH)


func begin(on: Item, at: Vector3) -> void:
	_lay_on(f.hand().held, on as ShapedDough, at)
	_spin0 = _b.spin
	_start = Vector2(-PI / 2 - _spin0, _begins)              # the rope's end sits under it
	_q = 0.0
	_want = 0.0
	_v = 0.0
	_down = 0.0
	_told = 0.0
	_creak = 0.0
	_t = 0.0
	_over = false
	_done = false
	f.cook.kitchen.claim(_s)
	_s.work(true)


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	if _done or not is_instance_valid(_s) or not is_instance_valid(_b) or f.hand().held != _b:
		_done = true
		return f.hand().held.global_transform if f.hand().held else f.hand().aim
	_down = minf(1.0, _down + dt / 0.22)
	if _down < 1.0:
		return _stick_at(0.0, HIGH * (1.0 - smoothstep(0.0, 1.0, _down)))
	var go := _s.global_basis * Vector3(-_begins, 0, 0)
	var by := f.cook.facing() * Vector3(drag.x, 0, drag.y) * MOUSE
	if _over:
		_want = move_toward(_want, _s.long + 0.004 if _q > _s.long * FROM else 0.0, RUNS * dt)
	else:
		_want = clampf(_want + by.dot(go), 0.0, _s.long + 0.004)
	var was := _q
	var e := Glide.ease_to(_q, _v, _want, 0.06, dt)
	_q = clampf(e.x, 0.0, _s.long + 0.004)
	_v = e.y
	_b.spin_to(_spin0 + _way * _q / _k)
	_sticks()._wind(_b, _s, maxf(_q, 0.0005), _coil, _start)
	_told += dt
	if _told > 0.1:
		_told = 0.0
		_sticks().wind(_b, _s, maxf(_q, 0.0005), _coil, _start)
	_creak += absf(_q - was)
	if _creak > 0.05:
		_creak = 0.0
		Sfx.play("dough_pull", _s.global_position, 0.25, 1.2)
		Sfx.buzz(5)
	if _q >= _s.long - 0.001:
		_done = true
		_sticks().on_it(_b, _s, _coil, _start)
		Sfx.play("flop", _b.global_position, 0.3, 1.3)
		Sfx.buzz(18)
		return _b.global_transform
	return _stick_at(minf(_q, _s.long))


func work_at() -> Vector3:
	if not is_instance_valid(_s) or _done:
		return f._spot
	return _s.global_transform * (Vector3(_begins * (_s.long * 0.5 - _q) * 0.6, 0.02, 0) + _z * 0.13)


func near() -> float:
	return 0.58


func pace() -> float:
	return 0.14 if _down < 1.0 else 0.0


func end(_moved: float, _seconds: float) -> void:
	_over = true


func busy() -> bool:
	if _done or not is_instance_valid(_s) or not is_instance_valid(_b):
		return false
	if _q <= 0.0006 and _want <= 0.0:                        # rolled back, or never begun
		_done = true
		_sticks().wind(_b, _s, 0.0, _coil, _start)
		_s.work(false)
		return false
	return _t < 6.0
