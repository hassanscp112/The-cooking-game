extends HandJob
## Shopping in the pantry, never one by one. A click on a crate takes one, as always. Keep pressing and a basket comes onto your arm from the post of
## the wagon, and one after the other hops in, as long as you press. Move over the other crates meanwhile and they come along too.
## What you had in your hands already goes in first. How it all comes out again over a table: gather_tip.gd

const STAY := 0.26               # seconds until it is clear that you don't just want one
const MOVED := 0.035             # moved this far before that: you take that one along
const EVERY := 0.19              # from one to the next
const FIRST := 0.30              # the basket has to be there before the first one flies
const ROUND := 0.24              # so far beside a crate the hand still means it, metres
const FAR := Vector2(1.25, 1.55) # how far the hand goes with the movement, in metres for the height of the picture: along the crates, and over the steps

enum { WAIT, FILL, DONE }

var _g: Gather
var _p: Pantry
var _on: Variant                 # the crate, and the one on top of it: both may be gone by now
var _it: Variant
var _aim := Vector3.ZERO
var _see := Vector3.ZERO
var _from := Vector3.ZERO        # where you pressed
var _state := DONE
var _t := 0.0
var _next := 0.0
var _moved := 0.0
var _got := 0
var _left := false
var _trug: Variant
var _full := 0.0


## The little moving picture shows that one can stay, until you have done it once
func title() -> String:
	return "take" if f.done.has("fill") else "fill"


func motion() -> String:
	return "hold"


func fits(held: Item, hit: Dictionary) -> Item:
	if hit.is_empty():
		return null
	var k := f.cook.kitchen
	_g = k.get_node_or_null("Gather")
	_p = k.get_node_or_null("Pantry")
	if _g == null or _p == null:
		return null
	var c := _p.crate_of(hit.collider)
	var it := c.gives(hit.position) if c else null
	if it == null or not Trug.likes(it, k) or it.card.has("two"):
		return null
	for h in f.cook.hands:                                   # with a knife or a pot in one hand it is as it always was
		if h.held and (not Trug.likes(h.held, k) or h.held.card.has("two") or hit.collider is Pantry.Crate and h.held == held and k.home_for(held, hit) != null):
			return null
	if _g.trug_for(k.me(), it.kind) == null:
		return null
	_on = c
	_it = it
	return it


func begin(_o: Item, at: Vector3) -> void:
	_aim = at
	_see = at
	_from = at
	_state = WAIT
	_t = 0.0
	_moved = 0.0
	_got = 0
	_full = 0.0
	_left = false


func work_at() -> Vector3:
	return _see


func near() -> float:
	return 0.95 if _state == WAIT else 0.72


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	match _state:
		WAIT:
			_moved += drag.length()
			if _moved > MOVED:
				_one()
			elif _t > STAY:
				_start()
			elif h.held == null and is_instance_valid(_it):    # it begins as if it took it
				h.mood = "reach"
				h.reach_to = _it
				h.near = 0.4 * _t / STAY
				var to: Transform3D = _it.global_transform * _it.easy_grip(h.side, _it.global_transform.affine_inverse() * _aim, _it.global_basis.inverse() * f._arm(_aim, h.side))
				return Transform3D(to.basis, to.origin + Vector3.UP * 0.05)
			return h.held.global_transform if h.held else h.aim
		FILL:
			return _fill(dt, drag)
	return h.held.global_transform if h.held else h.aim


## a basket, and what you have in your hands goes in
func _start() -> void:
	var k := f.cook.kitchen
	_trug = _g.trug_for(k.me(), _on.kind)
	if _trug == null:                                        # somebody was quicker
		_one()
		return
	_state = FILL
	_t = 0.0
	_next = 0.06
	if _trug.worn == 0:
		var mine := _g.trug_of(k.me())
		if mine:                                             # yours is full: they change places
			_g.act("lay", [mine.id, _trug._to, _trug.hooked])
		_g.act("wear", [_trug.id])
		_next = FIRST
	f.over = null
	f.done["fill"] = true
	Sfx.buzz(12)
	for h in f.cook.hands:
		if h.held and _trug.room(h.held.kind):
			_g.act("put_in", [_trug.id, h.held.id])
	f._bare = true                                           # from here on it is work for empty hands


func _fill(dt: float, drag: Vector2) -> Transform3D:
	var h := f.hand()
	if h.held or not is_instance_valid(_trug) or _trug.worn != f.cook.kitchen.me():
		_state = DONE
		return h.held.global_transform if h.held else h.aim
	var way := f.cook.facing()
	if f.by_finger:                                          # the hand is where the finger is
		var a := f.cook.camera.project_ray_origin(f.at)
		var hit := f._space().intersect_ray(PhysicsRayQueryParameters3D.create(a, a + f.cook.camera.project_ray_normal(f.at) * 3.0, FlatHands.SEE, [_trug.get_rid()]))
		if hit:
			_aim = hit.position
	else:
		_aim += way * Vector3(drag.x * FAR.x, 0, drag.y * FAR.y)
		_aim = _p.keep_near(_aim, ROUND, f.cook.place)
		_see = _see.lerp(_aim, 1.0 - exp(-5.0 * dt))
	var c := _p.crate_near(_aim, ROUND, f.cook.place)
	if _aim.distance_to(_from) < 0.05:                       # what you pressed on, also where it hangs over its neighbour
		c = _on
	if c and c != _on and _p.first_in(c) and Trug.likes(_p.first_in(c), f.cook.kitchen) and not _p.first_in(c).card.has("two"):
		_on = c
		_next = maxf(_next, 0.05)
	elif c != _on:
		c = null                                             # between two crates, or over a jar: it waits
	_trug.fill_t = maxf(_trug.fill_t, 0.3)
	_next -= dt
	if c and _p.first_in(c) == null:                         # on a journey it may be empty, or the next one is on its way
		c = null
		_got = maxi(_got, 1)
	if c and _next <= 0.0 and (not _left or _got == 0):
		if _trug.room(c.kind):
			_next = EVERY
			_got += 1
			var it := _p.first_in(c)
			_g.act("stock", [_trug.id, c.kind, _got, it.pack() if it.card.get("trug", false) else PackedByteArray()])
			Sfx.buzz(10)
		elif _full <= 0.0:                                   # full
			_full = 0.5
			_next = 0.5
			Sfx.play("wicker", _trug.global_position, 0.8, 0.8)
			_left = true
			_got = maxi(_got, 1)
	if _left and (_got > 0 or c == null):
		_state = DONE
	_full = maxf(0.0, _full - dt)
	# down into the crate and over to the basket, once for each
	var s := clampf(_next / EVERY, 0.0, 1.0) if _got > 0 else 0.5
	var up := sin(s * PI)
	h.mood = "fist" if s > 0.45 and _got > 0 else "steady"
	h.reach_to = null
	var on := _p.keep_near(_aim, 0.0, f.cook.place)            # never behind the last crate, or in the air beside one
	var top := c.top() if c else _see.y
	var steep := Basis(Vector3.UP, f.cook.yaw + 0.55) * Basis(Vector3.RIGHT, -0.45)      # from the right, so that the arm doesn't hide what it takes
	var at := Vector3(on.x, top + 0.020 + 0.050 * up, on.z) + way.x * (0.055 - 0.03 * up)
	return Transform3D(steep, at - steep * Vector3(0, -0.020, -0.085))


## only this one, into your hand
func _one() -> void:
	_state = DONE
	_take.call_deferred(_it)


func _take(it: Variant) -> void:
	if not is_instance_valid(it) or it.holders:
		return
	if f.hand().held == null:
		f._start_take(it)
	elif f._could_take(it):
		f._take_too(it)


func lost() -> bool:
	return not is_instance_valid(_on)


## the hand has something else to do now
func forget() -> void:
	_state = DONE


func pace() -> float:
	return 0.16 if _state == FILL else 0.28


func end(_m: float, _seconds: float) -> void:
	_left = true
	if _state == WAIT:
		_one()


func busy() -> bool:
	return _state == FILL and _t < 1.0
