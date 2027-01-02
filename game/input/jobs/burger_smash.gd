extends HandJob
## The smashing iron. Hold it over meat in a pan or on the plate, press and pull down: the iron goes down on it, the meat gives way and spreads.
## The faster you pull, the harder it lands, and the more its edge tears into lace. Thin meat gives way less and less.
## Once it has a crust it hardly gives any more, but its juice runs out.

const MOUSE := 0.42              # metres the iron goes for a movement as high as the picture
const REACH := 0.070             # so high over the meat it waits
const GIVES := 1.9               # metres a second that raw meat gives way under full strength
const TURN := 0.62                # both arms come from the sides, so the meat between them can be seen
const HARD := 1.25               # metres a second: with this speed it lands with all its might
const FLAT := 0.45               # meat that is no higher than this share of its ball has been pressed: the iron doesn't wait over it any more

enum { WAITS, DOWN, UP }

var _p: Patty
var _pan: Item
var _state := WAITS
var _t := 0.0
var _y := 0.0                    # where the face of the iron is, over the underside of the meat
var _goal := 0.0
var _v := 0.0
var _met := false                # it has touched the meat
var _start := 0.0                # how high the meat was
var _rag := 0.0
var _lace := 0.0
var _hiss := 0.0
var _roll := 0.0
var _turn := TURN
var _force := 0.0
var _told := 0.0
var _over := true
var _seen: Patty                 # it has just been pressed: the iron stays away from it, so that the cook sees what became of it
var _comes := false              # the iron is still on its way to the meat
var _joins := 0.0                # so long the left hand has been coming: without haste, then it stays on the right one


func _burgers() -> Burgers:
	return f.cook.kitchen.get_node_or_null("Burger") as Burgers


func title() -> String:
	return "press flat"


func says() -> String:
	return "Press flat" if _p == null or not is_instance_valid(_p) or not _p.flat() else "Press again"


func motion() -> String:
	return "down"


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or held.kind != "smasher" or _burgers() == null or _burgers().frying() == null:
		return null
	if f.working():
		return _p
	var p := _aimed(hit)
	if p != _seen:
		_seen = null
	if p == null:
		return null
	_p = p
	return p


## the patty the look goes to: straight, or the nearest one in the pan it falls on
func _aimed(hit: Dictionary) -> Patty:
	var from := f.cook.camera.project_ray_origin(f.at)
	var n := f.cook.camera.project_ray_normal(f.at)
	var best: Patty = null
	var least := 1.25
	for it in f.cook.kitchen.items:
		if it is Patty and it.holders.is_empty() and it.carrier == null and (it.inside == null or _burgers().lies(it)):
			var mid: Vector3 = it.global_transform * it.shapes_middle()
			var far := (mid - from).dot(n)
			if far < 0.1 or far > 2.2 or absf(it.global_basis.y.y) < 0.9:
				continue
			var off := (from + n * far).distance_to(mid) / maxf(it.broad, 0.03)
			if off < least and (hit.is_empty() or hit.collider == it or hit.position.distance_to(mid) < 0.16):
				least = off
				best = it
	return best


func pace() -> float:
	return 0.10 if _state == WAITS else 0.0


func near() -> float:
	return 0.40


func elbows() -> float:
	return 1.0


func work_at() -> Vector3:
	return _p.global_position - f.cook.facing().z * -0.03 + Vector3.UP * 0.03 if is_instance_valid(_p) else f.hand().aim.origin


## the underside of the meat, whichever side is up
func _foot() -> Vector3:
	var o := _p.global_position
	return o if _p.global_basis.y.y > 0.0 else o - Vector3.UP * _p.high


func _pose() -> Transform3D:
	var b := f.cook.facing() * Basis(Vector3.UP, _turn) * Basis(Vector3.BACK, _roll)
	return Transform3D(b, _foot() + Vector3.UP * _y)


func hover(_dt: float) -> Variant:
	if not is_instance_valid(_p) or _p == _seen or _p.high < FLAT * Patty.ball_of(_p.grams()):
		return null
	_y = _p.high + REACH
	_roll = 0.0
	_face()
	return _pose()


func _face() -> void:
	# its handle is the same both ways round: the way it was taken stays, or the whole arm would turn over
	var wrist := Basis(Vector3.UP, TURN) * f.hand().use.basis.z
	_turn = TURN if wrist.z > 0.0 else TURN - PI


func begin(_on: Item, _at: Vector3) -> void:
	_state = WAITS
	_t = 0.0
	_y = _p.high + REACH
	_goal = _y
	_v = 0.0
	_met = false
	_start = _p.high
	_rag = _p.rag
	_lace = _p.lace
	_force = 0.0
	_over = false
	_told = 0.0
	_roll = 0.0
	_face()
	_comes = _away() > 0.05
	_joins = 0.0
	var at := _burgers().lies(_p)
	_pan = at[0] if at else null


func _away() -> float:
	return f.hand().held.global_position.distance_to(_pose().origin) if f.hand().held else 0.0


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	if not is_instance_valid(_p) or not _p.holders.is_empty():
		_over = true
		return f.hand().aim
	if _state == UP:
		_v = lerpf(_v, 0.55, 1.0 - exp(-dt * 14.0))
		_y += _v * dt
		_over = _y > _p.high + REACH * 0.8
		return _pose()
	_goal = clampf(_goal - drag.y * MOUSE - dt * (0.20 if helped() else 0.10), -0.12, _start + REACH + 0.05)
	if _comes:                                               # what you pull in the meantime isn't lost: it comes down all the harder
		_comes = _t < 0.35 and _away() > 0.03
		return _pose()
	_state = DOWN if _t > 0.10 else WAITS
	var was := _y
	if not _met:                                             # through the air it goes as fast as you do
		_y = lerpf(_y, _goal, 1.0 - exp(-dt * 30.0))
		_v = lerpf(_v, (_y - was) / maxf(dt, 0.001), 0.5)
		if _y <= _p.high:
			_land(clampf(-_v / HARD, 0.05, 1.0))
	if _met:
		_press(dt)
	return _pose()


## it hits the meat
func _land(hard: float) -> void:
	_met = true
	var raw := 1.0 - smoothstep(0.30, 0.75, _p.done)
	var to := lerpf(_p.high, maxf(Patty.THIN, 0.010), hard * raw)
	_give(minf(_p.high, to), hard * raw)
	_y = _p.high
	_burgers().smack(_p, hard, 0.18 * hard * (1.0 - raw))
	_tell(true)
	Sfx.buzz(int(12 + 30 * hard))
	_roll = 0.05 * hard * (1.0 if randf() < 0.5 else -1.0)


## and goes on pressing, as hard as you pull
func _press(dt: float) -> void:
	_goal = maxf(_goal, _p.high - 0.14)
	_force = clampf((_p.high - _goal) / 0.075, 0.0, 1.0)
	var ball := Patty.ball_of(_p.grams())
	var raw := 1.0 - smoothstep(0.30, 0.75, _p.done)
	var least := Patty.THIN if raw > 0.5 else maxf(Patty.THIN, _p.high * 0.985)
	var rate := GIVES * _force * raw * pow(clampf((_p.high - least) / ball, 0.0, 1.0), 1.35)
	var high := maxf(least, _p.high - rate * dt)
	if high < _p.high - 0.00002:
		_give(high, _force * 0.6)
	elif raw < 0.5 and _force > 0.35 and _p.lost < 0.9:
		_hiss -= dt
		_p.lost = minf(1.0, _p.lost + dt * 0.16 * _force)
		_p.show_it()
		if _hiss <= 0.0:
			_hiss = 0.35
			_burgers().smack(_p, 0.25 * _force, 0.02)
	_y = _p.high - 0.0004
	_roll = lerpf(_roll, 0.012 * sin(_t * 31.0) * _force, 1.0 - exp(-dt * 12.0))
	_tell(false, dt)


func _give(high: float, hard: float) -> void:
	var thin := smoothstep(0.024, 0.008, high)
	_rag = maxf(_rag, thin * (0.35 + 0.65 * hard))
	_lace = maxf(_lace, 0.017 * thin * (0.45 + 0.55 * hard) * (1.0 if _pan else 0.0))
	_burgers().shape(_p, high, _rag, _lace)


## the friends hear it about fifteen times a second
func _tell(now: bool, dt := 0.0) -> void:
	_told += dt
	if now or _told > 0.066:
		_told = 0.0
		_burgers().tell(_p, false)


## both hands on it: the left lies on the right
func left(dt: float) -> Variant:
	if _state == UP or _comes or not _met and _t < 0.02:
		return null
	_joins += dt
	var o := f.other()
	o.mood = "press"
	o.push = 0.4 + 0.5 * _force
	o.reach_to = null
	var h := f.hand()
	var on := f.hand().held
	if on == null:
		return null
	var t := h.aim if h.aim else _pose() * h.grip
	# it comes from the cook's left, whichever way round the right fist holds the handle
	var b := f.cook.facing() * Basis(Vector3.UP, -TURN)
	return [Transform3D(b, t * Vector3(0, 0, -0.030) + Vector3.UP * 0.030) * Transform3D(Basis(), Vector3(0, 0, 0.030)), lerpf(0.20, 0.08, smoothstep(0.05, 0.30, _joins))]


func end(_m: float, _s: float) -> void:
	_state = UP
	_v = 0.0
	if _met and is_instance_valid(_p):
		_burgers().tell(_p, true)
		_seen = _p


func busy() -> bool:
	return not _over
