extends HandJob
## Frying by hand: press on the pan and move. The hand takes the handle, and the pan slides over its fire with you.
## Flick it away from you (mouse forward, finger up), and the pan jerks up: everything in it flies, turns over and lands in it again.
## Harder is higher. A short click takes the pan off the fire.
##
## The pan itself does what a cook's wrist does, forward, up and back. How the food flies is not decided here: it only feels the pan.

const SLIDE := Vector2(0.30, 0.26)   # metres for a movement as high as the picture: sideways, to and fro
const ROOM := Vector2(0.060, 0.045)  # as far as it goes
const FLICK := 1.35                  # heights of the picture a second: from here on it is a throw
const HARD := 5.5                    # and here it doesn't get any harder
const TAKES := 0.13                  # seconds until the hand is at the handle

enum { REACH, SHAKE, THROW, CATCH, DOWN }

var _pan: Item
var _state := REACH
var _t := 0.0
var _home := Transform3D()           # where the pan stands
var _ahead := Vector3.FORWARD        # away from the handle
var _off := Vector2.ZERO             # how far it has slid: x to the right, y away from you
var _soft := Vector2.ZERO
var _soft_v := Vector2.ZERO
var _fast := 0.0                     # how fast the movement goes away from you
var _most := 0.0
var _strong := 0.0
var _y := 0.0
var _vy := 0.0
var _way := 0.0                      # how far it is pushed ahead by the throw
var _dip := 0.0
var _over := false                   # let go
var _click := false
var _grab := Transform3D()
var _again := 0.0
var _still := 0.0
var _scraped := 0.0


func _frying() -> Frying:
	return f.cook.kitchen.get_node_or_null("Frying") as Frying


func title() -> String:
	return "toss"


func motion() -> String:
	return "up"


func pace() -> float:
	return 0.0 if f.hand().held else TAKES


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or _frying() == null:
		return null
	var it := hit.collider as Item
	return it if it and it.kind == Frying.PAN and _frying().open(it) and it.holders.is_empty() and it.global_basis.y.y > 0.95 else null


func begin(on: Item, _at: Vector3) -> void:
	_pan = on
	_state = REACH
	_t = 0.0
	_home = on.global_transform
	var y := Vector3(_home.basis.z.x, 0, _home.basis.z.z).normalized()
	_ahead = -y
	_off = Vector2.ZERO
	_soft = Vector2.ZERO
	_soft_v = Vector2.ZERO
	_fast = 0.0
	_y = 0.0
	_vy = 0.0
	_way = 0.0
	_dip = 0.0
	_over = false
	_click = false
	_again = 0.0
	_still = 0.0
	var inv := on.global_transform.affine_inverse()
	var spot := on.global_transform * Vector3(0, 0.072, 0.325)
	var side := f.hand().side                                 # the thumb towards the pan, as it is carried afterwards: then it hardly has to turn in the hand
	_grab = Grips.easy(on.card, side, inv * spot, inv.basis * f._arm(spot, side), inv.basis * Vector3.UP, Vector3.FORWARD)


func work_at() -> Vector3:
	return _home.origin + Vector3.UP * (0.05 + 0.35 * maxf(0.0, _y))


func near() -> float:
	return 0.56


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	if _state == REACH:
		if not is_instance_valid(_pan) or _pan.holders:
			_state = DOWN
			_over = true
			return h.aim
		h.reach_to = _pan
		h.mood = "reach"
		h.near = smoothstep(0.3, 1.0, _t / TAKES)
		h.squeeze = h.near
		_feel(dt, drag)
		if _t < TAKES:
			return _pan.global_transform * _grab
		h.aim = _pan.global_transform * _grab
		f.cook.kitchen.grab(h, _pan, _grab)
		if h.held != _pan:
			_over = true
			_state = DOWN
			return h.aim
		if _click:                                              # and off with it
			return _home
		_frying().toss(_pan, true)
		_state = SHAKE
		_t = 0.0
		return _pose()
	if h.held != _pan:                                        # a friend took it
		_over = true
		_state = DOWN
		return h.aim
	_feel(dt, drag)
	_again = maxf(0.0, _again - dt)
	var t: Tumble = _frying().pans[_pan.id]
	match _state:
		SHAKE:
			if _fast > FLICK and _again <= 0.0 and not _over:
				_state = THROW
				_t = 0.0
				_most = _fast
		THROW:
			_throw(dt)
		CATCH:
			_catch(t, dt)
		DOWN:
			pass
	if _over and _state == SHAKE:
		_still += dt
	t.home = _home.origin + _side() * _soft.x + _ahead * _soft.y * 0.5
	_scrape(dt)
	return _pose()


func _side() -> Vector3:
	return _ahead.cross(Vector3.UP)


## the movement, as the pan feels it
func _feel(dt: float, drag: Vector2) -> void:
	if dt <= 0.0:
		return
	var way := Vector2(drag.x, -drag.y) if not _over else Vector2.ZERO
	_off += way * SLIDE
	_off = Vector2(clampf(_off.x, -ROOM.x, ROOM.x), clampf(_off.y, -ROOM.y, ROOM.y))
	if _over:
		_off = _off.move_toward(Vector2.ZERO, dt * 0.35)
	_fast = lerpf(_fast, way.y / dt - absf(way.x) / dt * 0.5, 1.0 - exp(-dt / 0.030))
	var a := Glide.ease_to(_soft.x, _soft_v.x, _off.x, 0.11, dt)
	var b := Glide.ease_to(_soft.y, _soft_v.y, _off.y, 0.11, dt)
	_soft = Vector2(a.x, b.x)
	_soft_v = Vector2(a.y, b.y)


# ---------------------------------------------------------------- the throw

const AWAY := 0.060              # seconds it runs ahead
const RISES := 0.075             # then it gets faster and faster upwards
const STOPS := 0.040             # and stops short: that is when the food goes on alone


## how far something has come that gets up to speed 1 in `a` seconds and stops again within `b`
static func _go(t: float, a: float, b: float) -> float:
	if t <= 0.0:
		return 0.0
	if t < a:
		var x := t / a
		return a * (x * x * x - x * x * x * x * 0.5)
	var y := minf((t - a) / b, 1.0)
	return a * 0.5 + b * (y - y * y * y + y * y * y * y * 0.5)


func _throw(dt: float) -> void:
	if _t < AWAY + 0.02:
		_most = maxf(_most, _fast)
		_strong = clampf((_most - FLICK) / (HARD - FLICK), 0.0, 1.0)
	var up := lerpf(1.35, 2.75, _strong)                       # metres a second
	var t := _t - AWAY
	if t > RISES:
		_frying().pans[_pan.id].jerk = up * 1.4 / STOPS
	_y = up * _go(t, RISES, STOPS)
	_dip = -0.10 * smoothstep(0.0, AWAY, _t) * (1.0 - smoothstep(0.0, 0.03, t)) + lerpf(4.2, 5.6, _strong) * _go(t, RISES * 0.9, STOPS)
	_way = 0.030 * smoothstep(0.0, AWAY, _t) - 0.060 * smoothstep(0.0, RISES + STOPS, t)
	if t > RISES + STOPS:
		_state = CATCH
		_t = 0.0
		_vy = 0.0
		_still = 0.0
		Sfx.buzz(14)


## It waits up there for what comes down, gives a little when it lands, and is set down on the fire again
func _catch(t: Tumble, dt: float) -> void:
	var fly := t.flying()
	var high := 0.055 if fly else 0.0
	if fly:
		_still = 0.0
	else:
		_still += dt
	for b in t.landed:                                        # their weight pushes it down
		_vy -= minf(b.flat * 5.0, 0.16) * clampf(b.flew * 2.0, 0.0, 1.0)
	_vy += ((high - _y) * 190.0 - _vy * 21.0) * dt
	_vy = clampf(_vy, -1.1, 0.6)
	_y = maxf(0.0, _y + _vy * dt)
	_dip = lerpf(_dip, 0.0, 1.0 - exp(-dt * 13.0))
	_way = lerpf(_way, 0.0, 1.0 - exp(-dt * 10.0))
	if fly:
		var m := t.middle() - _home.origin
		var to := Vector2(m.dot(_side()), m.dot(_ahead)).limit_length(0.05)
		_off = _off.lerp(to * 0.6, 1.0 - exp(-dt * 6.0))
	if _y < 0.002 and not fly and _still > 0.05 or _t > 2.0:
		_frying().sounds.shot("set", _home.origin, 0.30, 1.0 + 0.1 * sin(_strong * 9.0))
		_y = 0.0
		_state = SHAKE
		_again = 0.05
		_t = 0.0


func _pose() -> Transform3D:
	var side := _side()
	var o := _home.origin + side * _soft.x + _ahead * (_soft.y + _way) + Vector3.UP * _y
	var lift := 0.0
	if _state == SHAKE and _soft_v.length() > 0.15:            # shaken hard it hops a little over its lugs
		lift = 0.0
	var b := Basis(side, _dip + _soft_v.y * 0.05) * Basis(_ahead, _soft_v.x * 0.06) * _home.basis
	return Transform3D(b, o + Vector3.UP * lift)


## iron on iron
func _scrape(dt: float) -> void:
	_scraped = maxf(0.0, _scraped - dt)
	var quick := _soft_v.length()
	if _y < 0.004 and quick > 0.10:
		_frying().sounds.keep("scrape", _pan.id, _pan.global_position, clampf((quick - 0.08) * 1.1, 0.0, 0.5), clampf(0.85 + quick * 0.3, 0.8, 1.2))


func end(moved: float, seconds: float) -> void:
	_over = true
	_click = moved < 0.03 and seconds < 0.24
	if _click and _state == SHAKE:                            # a slow click: it is in the hand already
		_frying().toss(_pan, false)


func busy() -> bool:
	var h := f.hand()
	if not is_instance_valid(_pan) or _state == DOWN:
		h.reach_to = null
		return false
	if _state == REACH:                                       # the hand is still on its way to the handle
		return h.held != _pan
	h.reach_to = null
	if _click or h.held != _pan:
		return false
	if _state == THROW or _state == CATCH or _soft.length() > 0.002 or _still < 0.06:
		return true
	f.cook.kitchen.release(h)                                 # it stands on its fire again
	_pan.global_transform = _home
	_pan.reset_physics_interpolation()
	h.squeeze = 0.0
	_frying().toss(_pan, false)
	return false
