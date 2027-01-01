extends HandJob
## In a shop: press on a thing, on the heap it lies on, on its small slate or on the station on its ropes. The hand takes it and lays it into the basket on
## your arm; without a basket it stays in the hand. Press on the same again, and it goes back where it was. You step to it by yourself.

enum { REACH, IN, BACK, OUT, HAND, FULL, OVER }

const FAR := 2.6                 # metres: from so far away you go there
const CLOSE := 1.12              # and from here your arm is long enough
const AGAIN := 0.9               # seconds: a second quick press on the same thing doesn't mean "put it back"

var _m: Market
var _s: Stall
var _g: Gather
var _id := ""                    # what it is
var _at := ""                    # and at which of its places, see Stall.wares
var _on: Item                    # on the shelf, or what goes back there
var _n := 0                      # the hand that does it
var _what := OVER
var _first := OVER
var _t := 0.0
var _p := 0.0                    # seconds in this part of it
var _near_it := false


func title() -> String:
	return "put" if _first in [BACK, OUT] else "take"


func either() -> bool:
	return true


func glass() -> String:
	return "look"


func walks() -> bool:
	return true


func in_passing() -> bool:
	return true


## the hands are full, and so is the basket, or there is none
func is_full(held: Item, hit: Dictionary) -> bool:
	return not fits_place(held, hit) and _first == FULL


func has_basket() -> bool:
	return _g != null and _g.trug_of(f.cook.peer) != null


func fits_place(_held: Item, hit: Dictionary) -> bool:
	var c := f.cook
	_first = OVER
	_m = c.kitchen.get_node_or_null("Market") as Market
	_s = _m.shop_of(c) if _m and not c.sits.is_valid() else null
	if _s == null:
		return false
	_id = ""
	_at = ""
	if hit and hit.collider is Trug and hit.collider.worn == c.peer:      # your own basket only hangs in front of it
		hit = {}
	if hit and hit.collider is Item:
		if not hit.collider.shelved or hit.collider is Trug:
			return false
		_at = _s.place_of(hit.collider)
	if _at == "":
		var from := c.camera.project_ray_origin(f.at)
		_at = _s.aimed(from, c.camera.project_ray_normal(f.at), from.distance_to(hit.position) if hit else 3.0)
	if _at == "" or c.place.distance_to(_there()) > FAR:
		return false
	_id = Stall.food(_at)
	_g = _m.gather()
	_first = _means()
	if _first == FULL:                                       # a_market_take_full.gd says that
		return false
	f.over = _on if _first in [REACH, HAND] else null
	return _first != OVER


func _there() -> Vector2:
	var p: Vector3 = _s.wares[_at].origin
	return Vector2(p.x, p.z)


## what a press would do
func _means() -> int:
	var c := f.cook
	var kind := Market.kind_of(_id)
	var free := -1
	for n: int in [1 - f.lead, f.lead]:                      # the leading one first
		if c.hands[n].held == null:
			free = n
	var t := _g.trug_of(c.peer) if _g else null
	if not _m.has(_id) and _s.now() - _s.took.get(_id, -9.0) > AGAIN:
		for h in c.hands:
			if h.held and h.held.kind == kind:
				_n = f.lead if h.held.card.has("two") else h.number
				_on = h.held
				return BACK
		if t and free >= 0 and t.things.any(func(e: Dictionary) -> bool: return e.kind == kind):
			_n = free
			return OUT
	_on = c.kitchen.thing(_s.stock.get(_at, -1))
	if _on == null or not _on.shelved:
		return OVER
	if free < 0:
		return FULL
	_n = free
	if t and Trug.likes(_on, c.kitchen) and (t.room(kind) or t.things.any(func(e: Dictionary) -> bool: return Worth.WARES.has(e.kind) and _m.has(e.kind))):
		return REACH
	return HAND if not _on.card.has("two") or c.hands[1 - free].held == null else FULL


func begin(_o: Item, _at: Vector3) -> void:
	_what = _first
	_t = 0.0
	_p = 0.0
	_near_it = false
	f._lead_with(_n)
	f._bare = true
	if _what == REACH:
		f._spot = _on.global_position
		_grip(f.hand(), _on)


## one hand is enough for it, also for a small sack: it only goes from the shelf into the basket
func _grip(h: Hand, it: Item) -> void:
	var g := f._comes_to(h, it)
	h.grip = it.global_transform.affine_inverse() * g[0]
	h.use = g[1]


func _next(to: int) -> void:
	_what = to
	_p = 0.0


func work_at() -> Vector3:
	return _s.wares[_at].origin if is_instance_valid(_s) and _s.wares.has(_at) else f.cook.head + f.cook.gaze() * Vector3.FORWARD


func near() -> float:
	return 0.75


func stands() -> Variant:
	if _near_it or _what == OVER or not is_instance_valid(_s):
		return null
	var to := _there()
	var q := to + (f.cook.place - to).limit_length(CLOSE - 0.15)
	return Clearing.room_for(q, Clearing.high(f.cook.place), true)


## asked before every frame(): the plain taking of a thing FlatHands does by itself, as everywhere else
func lost() -> bool:
	if _what == OVER:
		return _p > 0.06
	if not is_instance_valid(_s) or not _s.wares.has(_at):
		return true
	_near_it = _near_it or f.cook.place.distance_to(_there()) < CLOSE or _t > 1.6
	if _what == HAND and _near_it:
		_what = OVER
		if is_instance_valid(_on) and _on.shelved:
			_took()
			f.grip = false                                   # and keeps it, however long the button is held
			f._start_take(_on)
	return false


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	_p += dt
	var h := f.hand()
	var t := _g.trug_of(f.cook.peer) if _g else null
	if t and _what in [REACH, IN, OUT]:
		t.fill_t = 0.45                                      # the arm holds it out in front, where one sees it
	if not _near_it:
		_p = 0.0
		return _rest(h) if h.held == null else f._in_hand(dt, h)
	match _what:
		REACH:
			if not is_instance_valid(_on) or not _on.shelved:
				_next(OVER)
				return _rest(h)
			h.mood = "reach"
			h.reach_to = _on
			h.near = smoothstep(0.05, 0.20, _p)
			var there := _on.global_transform * h.grip
			if h.aim.origin.distance_to(there.origin) < 0.035 or _p > 0.32:
				_took()
				f.cook.kitchen.grab(h, _on, h.grip)
				f.cook.kitchen.shift(h, h.use, 0.14, true)
				_next(IN)
			return there
		IN:
			if h.held == null or t == null:
				_next(OVER)
				return f._in_hand(dt, h) if h.held else _rest(h)
			var top := t.global_position + t.global_basis.y * 0.25
			var b := f._turned(top, true)
			var goal := Transform3D(b, top - b * h.held.shapes_middle())
			if (h.held.global_transform * h.held.shapes_middle()).distance_to(top) < 0.08 or _p > 0.42:
				_drop(t, h.held)
				return h.aim
			return goal
		OUT:
			if t == null:
				_next(OVER)
				return _rest(h)
			var top := t.global_position + t.global_basis.y * 0.16
			var b := f.cook.facing() * Basis(Vector3.RIGHT, -0.9)
			var there := Transform3D(b, top - b * Vector3(0, -0.035, -0.06))
			h.mood = "steady"
			if h.aim.origin.distance_to(there.origin) < 0.05 or _p > 0.40:
				_out_of(t, h)
			return there
		BACK:
			if h.held == null:
				_next(OVER)
				return _rest(h)
			var to: Transform3D = _s.wares[_at]
			if h.held.global_position.distance_to(to.origin) < 0.06 or _p > 0.6:
				var it := h.held
				f._let_go_left()
				Sfx.play("soft", to.origin, 0.5)
				f.cook.kitchen.vanish(it, true)
				_next(OVER)
				return h.aim
			return to.translated(Vector3.UP * 0.10 * (1.0 - smoothstep(0.1, 0.35, _p)))
	return f._in_hand(dt, h) if h.held else _rest(h)


func _took() -> void:
	_s.took[_id] = _s.now()


func _drop(t: Trug, it: Item) -> void:
	if _m.makes_room(t, it.kind):
		_g.act("put_in", [t.id, it.id])
		Sfx.buzz(12)
	_next(OVER)


## one of them out of the basket, into the hand
func _out_of(t: Trug, h: Hand) -> void:
	var kind := Market.kind_of(_id)
	var k := f.cook.kitchen
	for i in range(t.things.size() - 1, -1, -1):
		var e := t.things[i]
		if e.kind == kind:
			var id := k.new_id()
			_g.act("take_out", [t.id, kind, e.data, id, t.global_transform * t.place(e), Vector3.ZERO])
			_on = k.thing(id)
			if _on:
				_grip(h, _on)
				k.grab(h, _on, h.grip)
				_next(BACK)
				return
	_next(OVER)


func _rest(h: Hand) -> Transform3D:
	h.mood = "rest"
	h.push = 0.0
	return f.cook.rest_place(h.number)


func pace() -> float:
	return 0.16 if _what in [REACH, IN, OUT, BACK] and _near_it else 0.25


func busy() -> bool:
	return _what != OVER and _t < 3.0


func forget() -> void:
	_what = OVER
