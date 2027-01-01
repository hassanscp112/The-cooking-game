extends HandJob
## Off the wall of the tannour with the bread: point at it with an empty hand or with the hook, press and pull. Its upper edge comes loose first, then
## all of it, and it is in the hand or hangs over the hook. A click does the pulling by itself. One that has fallen is fished out the same way.

const EDGE := Vector2(0, 1)      # its upper edge goes down over the rest
const OFF := 0.30                # so far over, and it lets go of the clay
const TELL := 0.08
const BESIDE := 0.45             # so far from the middle of that edge a bare hand takes it: there it doesn't hide the bread

enum { IN, PULL, OUT }

var _s: Tannour.Stuck
var _b: Flatbread
var _part := IN
var _t := 0.0
var _p := 0.0
var _want := 0.0
var _v := 0.0
var _tell := 0.0
var _busy := false
var _click := false
var _from := Vector3.ZERO        # where the hand was when the bread came loose


func _tannour() -> Tannour:
	return Tannour.at(f.cook.kitchen)


func title() -> String:
	return "peel"


func motion() -> String:
	return "down"


func alone(_t: float) -> Vector2:
	return Vector2(0, 0.34)


func spare(held: Item) -> bool:
	return held is TannourCushion


func fits(held: Item, hit: Dictionary) -> Item:
	if _busy:
		return _b if is_instance_valid(_b) else null
	var t := _tannour()
	if t == null or held and not held is TannourHook or held is TannourHook and held.breads.size() >= TannourHook.MOST or not t.meant(hit):
		return null
	var at := t.pointed(hit, f.cook.head)
	var s := t.bread_at(at) if at else null
	if s == null:
		return null
	_s = s
	return s.bread


func _fell() -> bool:
	return _s.falls >= 0.0


## the edge one takes it by, in the world, and how the clay lies there: +Y into the jar, -Z up
func _edge() -> Transform3D:
	if _fell():
		var to := _tannour().global_basis * Vector3(sin(_s.at), 0, -cos(_s.at))
		return Transform3D(Basis(Vector3.UP.cross(-to), Vector3.UP, -to), _b.global_position - to * 0.05 + Vector3.UP * 0.02)
	var aside := 0.0 if f.hand().held else BESIDE * f.hand().side
	return _b.global_transform * _b.over_it(Vector3(aside * _b.half.x, 0, -_b.half.y * 0.94 * sqrt(1.0 - aside * aside)))


func _mouth() -> Vector3:
	return _tannour().to_global(Vector3(sin(_s.at) * 0.10, Tannour.TOP + 0.10, 0.06 - cos(_s.at) * 0.10))


## how the hand or the hook lies at that edge
func _pose(at: Vector3) -> Transform3D:
	var t := _tannour()
	var h := f.hand()
	if h.held is TannourHook:                                # steep down into the jar, its bend behind the edge, the handle towards the cook's hand
		var back := f.cook.shoulder(h.side) - at
		back = Vector3(back.x, 0, back.z).normalized()
		var c := t.global_position - at                          # over the near side of its mouth and not through it
		var far := maxf(c.dot(back) + Tannour.IN.y - 0.03, 0.08)
		var z := (back + Vector3.UP * maxf(0.42, (Tannour.TOP + 0.05 - at.y) / far)).normalized()
		var x := f.cook.facing().x
		x = (x - z * x.dot(z)).normalized()
		var b := Basis(x, z.cross(x), z)
		return Transform3D(b, at - b * TannourHook.TIP)
	return _bare(at)


## the hand alone: it comes down along the arm, the palm to the clay
func _bare(at: Vector3) -> Transform3D:
	var clay := _tannour().global_basis * Tannour.on_wall(_s.at, _s.high).basis
	var arm := f._arm(at, f.hand().side)
	var up := (-clay.z * 0.15 + arm.normalized() + f.cook.facing().x * f.hand().side * 0.25).normalized()          # and from the side, so that one sees what it does
	var y := clay.y if not _fell() else (Vector3.UP + clay.y).normalized()
	y = (y - up * y.dot(up)).normalized()
	var b2 := Basis(y.cross(up), y, up)
	return Transform3D(b2, at + y * 0.012 - b2 * Vector3(0, -0.022, -0.056))


func begin(on: Item, _at: Vector3) -> void:
	if _busy:
		return
	_busy = true
	_b = on as Flatbread
	_part = IN
	_t = 0.0
	_p = 0.0
	_v = 0.0
	_want = 0.0
	_tell = 0.0
	_click = false


func work_at() -> Vector3:
	if not is_instance_valid(_b) or _s == null:
		return f._spot
	return _tannour().global_transform * (Tannour.on_wall(_s.at, _s.high).origin * Vector3(0.6, 1.05, 0.6)) if not _fell() else _tannour().to_global(Vector3(0, 0.45, 0))


func near() -> float:
	return 0.80


func pace() -> float:
	return 0.0 if _part == OUT and _t == 0.0 and f.hand().held == _b else 0.07 if _part == PULL else 0.11 if _part == IN else 0.16


func sure() -> bool:
	return true


func frame(dt: float, drag: Vector2) -> Transform3D:
	var h := f.hand()
	var t := _tannour()
	var hook := h.held as TannourHook
	if t == null or not is_instance_valid(_b) or _part < OUT and not _s in t.on:       # it fell, or somebody else has it
		_busy = false
		h.mood = "rest"
		return h.aim
	_t += dt
	if hook == null and h.held == null:
		h.reach_to = null
		h.mood = "steady" if _part == PULL else "reach"
	match _part:
		IN:
			var e := _edge()
			if _t > 0.20:
				_part = PULL
				_t = 0.0
				if hook == null:
					Sfx.play("dough_pull", e.origin, 0.25, 1.3)
				else:
					Sfx.play("iron", e.origin, 0.12, 1.2)
			return _pose(_mouth().lerp(e.origin, smoothstep(0.02, 0.20, _t)))
		PULL:
			if _fell():
				_want = 1.0
				_p = 1.0 if _t > 0.08 else 0.0
			else:
				_want = clampf(_want + drag.length() * 3.0 + (dt * 2.4 if _click else 0.0), 0.0, OFF + 0.04)
				var g := Glide.ease_to(_p, _v, _want, 0.06, dt)
				_p = g.x
				_v = g.y
				_b.blows = 0.0
				_b.turn_by(EDGE, maxf(_p, 0.001))
				_tell += dt
				if _tell > TELL:
					_tell = 0.0
					t._breads().tell_turn(_b, EDGE, _p, 0)
			var at := _edge()
			var to := _pose(at.origin)
			if _p >= OFF:
				_loose(to)
				if hook == null:
					return _b.global_transform
			elif not f.grip and not _click:
				t._breads().tell_turn(_b, EDGE, _p, -1)          # let go too early: it falls back on to the clay
				_stop()
			return to
		OUT:
			var k := smoothstep(0.0, 0.26, _t)
			if _t > 0.30:
				_stop()
			var to := _mouth() + Vector3.UP * (0.10 if hook == null else 0.02) + f.cook.facing().z * 0.10
			if hook:
				return _pose(_from.lerp(to, k))
			return _bare(_from.lerp(to, k)) * h.grip.affine_inverse()
	return h.aim


## it is off
func _loose(to: Transform3D) -> void:
	var h := f.hand()
	var t := _tannour()
	var hook := h.held as TannourHook
	_part = OUT
	_t = 0.0
	Sfx.play("dough_pull", _b.global_position, 0.45, 1.05)
	Sfx.buzz(22)
	f.cook.kitchen.claim(_b)
	t.peel(_b)
	if hook:
		_from = to * TannourHook.TIP
		t.hook_up(_b, hook)
		return
	_from = _edge().origin
	f._spot = _b.global_transform * Vector3(BESIDE * h.side * _b.half.x, 0, -_b.half.y * 0.86)
	f._choose_grip(h, _b)
	_b.global_transform = (to * h.grip.affine_inverse()).orthonormalized()      # the hand stays where it is, the bread comes to it
	_b.reset_physics_interpolation()
	f.cook.kitchen.grab(h, _b, h.grip)


func _stop() -> void:
	_busy = false
	f.hand().mood = "rest"


func end(moved: float, seconds: float) -> void:
	if seconds < 0.30 and moved < 0.05:
		_click = true


func busy() -> bool:
	return _busy
