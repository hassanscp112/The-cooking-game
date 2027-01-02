extends HandJob
## In a shop: press on a heap, on its small slate or on the station on its ropes. The hand scoops a kilo of it into the basket on your arm; one flask, one bag
## or one piece of meat it takes and lays in there. Press again and it is two; keep pressing and it goes on. You step to it by yourself.
## Without a basket, what is a single thing stays in the hand. How something goes back: a_market_back.gd

enum { REACH, IN, SCOOP, HAND, FULL, OVER }

const FAR := 2.6                 # metres: from so far away you go there
const CLOSE := 1.12              # and from here your arm is long enough
const EVERY := 0.50              # seconds from one kilo to the next, as long as you press
const DIPS := 0.16               # until the hand is in the heap

var _m: Market
var _s: Stall
var _g: Gather
var _shelf: Shelf
var _id := ""                    # what it is
var _at := ""                    # and at which of its places, see Stall.wares
var _on: Item                    # the one the hand has
var _n := 0                      # the hand that does it
var _what := OVER
var _first := OVER
var _t := 0.0
var _p := 0.0                    # seconds in this part of it
var _near_it := false
var _taken := false              # this kilo is on its way
var _let := false                # let go: no more after this one
var _got := 0


func title() -> String:
	return "take"


func either() -> bool:
	return true


func glass() -> String:
	return "look"


func walks() -> bool:
	return true


func in_passing() -> bool:
	return true


func says() -> String:
	return says_of(_id)


static func says_of(id: String) -> String:
	var w := Worth.ware(id)
	return w.get("says", w.get("called", Names.said(id)))


## so many the cart still has
func more() -> String:
	return left_at_home(_m, _id)


static func left_at_home(m: Market, id: String) -> String:
	if not Stock.counts or Worth.ware(id).has("gift") or Worth.ware(id).has("cut"):
		return ""
	var st := Stock.at(m.kitchen)
	if Stock.is_set(id) and m.has(id):                       # many bowls: the emptiest of them counts
		return "All are full at the cart" if st.has(id) > 0.88 else "Some are half full at the cart" if st.has(id) > 0.35 else "Some are nearly empty at the cart"
	if not m.has(id) or st.has(id) < 1.0:
		return "None at the cart"
	return "%d at the cart" % int(st.has(id)) if st.place(id) is Pantry.Crate or st.piles_of(id) else "The cart's is full" if st.room(id) < st.most(id) * 0.12 else "The cart's is half full" if st.has(id) > st.most(id) * 0.35 else "The cart's is nearly empty"


## the hands are full, and so is the basket, or there is none
func is_full(held: Item, hit: Dictionary) -> bool:
	return not fits_place(held, hit) and _first == FULL


func has_basket() -> bool:
	return _g != null and _g.trug_of(f.cook.peer) != null


## the heap this look means, in the shop you are in. a_market_back.gd asks the same
func finds(hit: Dictionary) -> bool:
	var c := f.cook
	_m = c.kitchen.get_node_or_null("Market") as Market
	_s = _m.shop_of(c) if _m and not c.sits.is_valid() else null
	if _s == null:
		return false
	_g = _m.gather()
	if hit and hit.collider is Trug and hit.collider.worn == c.peer:      # your own basket only hangs in front of it
		hit = {}
	if hit and hit.collider is Item:
		return false
	var from := c.camera.project_ray_origin(f.at)
	_at = _s.aimed(from, c.camera.project_ray_normal(f.at), from.distance_to(hit.position) if hit else 3.0)
	if _at == "" or c.place.distance_to(_there()) > FAR:
		return false
	_shelf = _s.shelves[_at]
	_id = _shelf.id
	return true


func fits_place(_held: Item, hit: Dictionary) -> bool:
	_first = OVER
	if not finds(hit):
		return false
	_first = _means()
	return _first not in [OVER, FULL]                        # a_market_take_full.gd says that


func _there() -> Vector2:
	var p: Vector3 = _s.wares[_at].origin
	return Vector2(p.x, p.z)


## what a press would do
func _means() -> int:
	var c := f.cook
	if _shelf.left < 1:
		return OVER
	var free := -1
	for n: int in [1 - f.lead, f.lead]:                      # the leading one first
		if c.hands[n].held == null:
			free = n
	if free < 0:
		return FULL
	_n = free
	var t := _g.trug_of(c.peer) if _g else null
	var n := _lot()
	if t and _m.could_have_room(t, _kind(), n):
		return SCOOP if n > 1 else REACH
	return HAND if t == null and _shelf.lot == 1 else FULL


## a whole kilo, or what is left of it
func _lot() -> int:
	return mini(_shelf.lot, _shelf.left)


func _kind() -> String:
	return _shelf.kind


func begin(_o: Item, _at_: Vector3) -> void:
	_what = _first
	_t = 0.0
	_p = 0.0
	_near_it = false
	_taken = false
	_let = false
	_got = 0
	_on = null
	f._lead_with(_n)
	f._bare = true


## one hand is enough for it, also for a bag: it only goes from the shelf into the basket
func _grip(h: Hand, it: Item) -> void:
	var g := f._comes_to(h, it)
	h.grip = it.global_transform.affine_inverse() * g[0]
	h.use = g[1]


func _next(to: int) -> void:
	_what = to
	_p = 0.0
	_taken = false


func work_at() -> Vector3:
	return _shelf.top() if is_instance_valid(_shelf) else f.cook.head + f.cook.gaze() * Vector3.FORWARD


func near() -> float:
	return 0.75


func stands() -> Variant:
	if _near_it or _what == OVER or not is_instance_valid(_shelf):
		return null
	var to := _there()
	var q := to + (f.cook.place - to).limit_length(CLOSE - 0.15)
	return Clearing.room_for(q, Clearing.high(f.cook.place), true)


## asked before every frame(): the plain taking of a thing FlatHands does by itself, as everywhere else
func lost() -> bool:
	if _what == OVER:
		return _p > 0.06
	if not is_instance_valid(_shelf):
		return true
	_near_it = _near_it or f.cook.place.distance_to(_there()) < CLOSE or _t > 1.6
	if _what == HAND and _near_it:
		_what = OVER
		if _shelf.left > 0 and _makes():
			f.grip = false                                   # and keeps it, however long the button is held
			f._start_take(_on)
	return false


## the topmost one is a thing now
func _makes() -> bool:
	var id := f.cook.kitchen.new_id()
	_m.act("hands", [_s.shop, _at, id])
	_on = f.cook.kitchen.thing(id)
	return _on != null


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	_p += dt
	var h := f.hand()
	var t := _g.trug_of(f.cook.peer) if _g else null
	if t and _what in [REACH, IN, SCOOP]:
		t.fill_t = 0.45                                      # the arm holds it out in front, where one sees it
	if not _near_it:
		_p = 0.0
		return _rest(h) if h.held == null else f._in_hand(dt, h)
	match _what:
		SCOOP:
			return _scoop(h, t)
		REACH:
			if _on == null:
				if _shelf.left < 1 or not _makes():
					_next(OVER)
					return _rest(h)
				_grip(h, _on)
			if not is_instance_valid(_on) or not _on.shelved:
				_next(OVER)
				return _rest(h)
			h.mood = "reach"
			h.reach_to = _on
			h.near = smoothstep(0.05, 0.20, _p)
			var there := _on.global_transform * h.grip
			if h.aim.origin.distance_to(there.origin) < 0.035 or _p > 0.32:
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
	return f._in_hand(dt, h) if h.held else _rest(h)


func _drop(t: Trug, it: Item) -> void:
	if _m.makes_room(t, it.kind):
		_g.act("put_in", [t.id, it.id])
		Sfx.buzz(12)
		_got += 1
	_on = null
	_next(REACH if _goes_on(t) else OVER)


## the button is still down, and there is more of it and room for it
func _goes_on(t: Trug) -> bool:
	return not _let and not Worth.tagged(_id) and _shelf.left > 0 and t != null and _m.could_have_room(t, _kind(), _lot())


## with an open hand into the heap, and over to the basket with it: the pieces roll in before it, one after the other
func _scoop(h: Hand, t: Trug) -> Transform3D:
	if t == null:
		_next(OVER)
		return _rest(h)
	var heap := _shelf.top()
	var rim := t.global_position + t.global_basis.y * 0.24
	if _p >= DIPS and not _taken:
		_taken = true
		var n := _lot()
		if n < 1 or not _m.makes_room(t, _kind(), n):
			_next(OVER)
			return _rest(h)
		_m.act("takes", [_s.shop, _at, t.id, n])
		Sfx.play("grab", heap, 0.5, randf_range(0.9, 1.1))
		Sfx.buzz(12)
		_got += 1
	if _p >= EVERY:
		_next(SCOOP if _goes_on(t) else OVER)
	h.reach_to = null
	h.mood = "steady"
	var s := smoothstep(DIPS, DIPS + 0.20, _p) * (1.0 - smoothstep(EVERY - 0.10, EVERY, _p) * 0.6)
	var p := heap.lerp(rim, s * 0.72) + Vector3.UP * (0.030 + 0.10 * sin(s * PI) - 0.045 * sin(minf(_p / DIPS, 1.0) * PI))
	var b := Basis(Vector3.UP, f.cook.yaw + 0.45 * h.side) * Basis(Vector3.RIGHT, -0.55) * Basis(Vector3.BACK, 0.9 * s * h.side)      # the palm turns towards the basket
	return Transform3D(b, p - b * Vector3(0, -0.020, -0.085))


func _rest(h: Hand) -> Transform3D:
	h.mood = "rest"
	h.push = 0.0
	return f.cook.rest_place(h.number)


func pace() -> float:
	return 0.10 if _what == SCOOP and _near_it else 0.16 if _what in [REACH, IN] and _near_it else 0.25


func end(_moved: float, _seconds: float) -> void:
	_let = true


func busy() -> bool:
	return _what != OVER and _t < 20.0


func forget() -> void:
	_what = OVER
	_let = true
