extends HandJob
## What travels goes to its place, out of your own hands: the pot under the hook of its chain or of the cart, the poles over the fire or onto their
## two hooks, the wedge under the wheel or onto its peg. An outline shows where. The poles are opened in the same go: a hand on a leg each, and
## apart they go. See travel/travel.gd

enum { OVER, DOWN, OPEN, DONE }

const LONG := 0.22               # how far you move to open the poles, 1 = the height of the picture
const ON_LEG := 1.15             # where a hand has a leg, metres from its foot
const PLACES := {travel_poles = ["stand", "cart"], cauldron = ["chain", "cart"], travel_wedge = ["wheel", "peg"]}

var _t := 0.0
var _what := DONE
var _where := ""
var _it: Item
var _kind := ""
var _to := Transform3D()         # where it comes to
var _turn := 0.0
var _far := 0.0                  # how far the poles are open
var _told := 0.0
var _self := false
var _look := Vector3.ZERO


func title() -> String:
	return "hang" if _where in ["cart", "chain", "peg"] else "set up"


func motion() -> String:
	return "out" if _where == "stand" else ""


func _travel() -> Travel:
	var t := f.cook.kitchen.get_node_or_null("Travel") as Travel
	return t if t and t.cart else null


func walks() -> bool:
	return true


func before(_i: Item) -> bool:
	return true


## where one looks to mean this place
func _line(t: Travel, it: Item, where: String) -> Array:
	match it.kind:
		"travel_poles":
			if where == "stand":
				return [t.spot() + Vector3.UP * 0.2, t.spot() + Vector3.UP * 1.8, 0.55]
			var at := t.poles_at("cart")
			return [at * Vector3(0, 0.2, 0), at * Vector3(0, 2.1, 0), 0.34]
		"cauldron":
			var p := t.pot_at(where)
			return [p * Vector3(0, 0.15, 0), p * Vector3(0, 0.85 if where == "chain" else 0.6, 0), 0.42]
	return [t.wedge_at(where).origin + Vector3.UP * 0.05, t.wedge_at(where).origin + Vector3.UP * 0.30, 0.28]


func fits(held: Item, _hit: Dictionary) -> Item:
	_where = ""
	var t := _travel()
	if held == null or t == null or held not in [t.poles, t.pot, t.wedge]:
		return null
	var least := INF
	for where: String in PLACES[held.kind]:
		if not t.fits_there(held, where):
			continue
		var l := _line(t, held, where)
		var gap := Travel.off(f, l[0], l[1]) / float(l[2])
		var near := Geometry3D.get_closest_point_to_segment(f.cook.head, l[0], l[1])
		if gap < 1.0 and gap < least and Vector2(near.x - f.cook.place.x, near.z - f.cook.place.y).length() < 2.0:
			least = gap
			_where = where
	return held if _where or held == t.poles else null


## a thing as long as that goes over the shoulder, its feet low before you
func hover(_dt: float) -> Variant:
	var t := _travel()
	if t == null or f.hand().held != t.poles:
		return null
	return carried(f.cook, t.poles)


static func carried(c: Cook, it: FoldTripod) -> Transform3D:
	var s := 1.0 if c.hands[0].use.origin.y >= c.hands[1].use.origin.y else -1.0      # over the shoulder of the hand that is nearer to its top
	var see := c.facing()
	var y := Vector3(0.42 * s, 0.55, 0.72).normalized()
	var x := Vector3(s, 0, 0)
	x = (x - y * x.dot(y)).normalized()
	var b := see * Basis(x, y, x.cross(y))
	return Transform3D(b, c.head + see * Vector3(0.05 * s, -0.50, -0.46) - b * Vector3(0, (FoldTripod.HANDS[0] + FoldTripod.HANDS[1]) * 0.5, 0))


func only_carries() -> bool:
	return true


func begin(on: Item, _at: Vector3) -> void:
	var t := _travel()
	_it = on
	_kind = on.kind
	_t = 0.0
	_self = false
	_told = 0.0
	_far = 0.0
	_what = OVER
	if _where == "":                                         # nowhere near a place: it lies down on the ground before you
		_ground(t)
		return
	var c := f.cook
	_turn = 0.0
	match _kind:
		"travel_poles":
			if _where == "cart":
				_turn = 0.0 if (on.global_basis.y).dot(t.cart.global_basis.x) <= 0.0 else PI
				t.poles.turn = _turn
			_to = t.poles_at(_where)
		"cauldron":
			var to := t.pot_at(_where).origin
			var way := Vector3(to.x - c.place.x, 0, to.z - c.place.y)
			if _where == "cart":
				way = t.cart.global_basis.x
			var yaw := atan2(-way.x, -way.z) + (0.0 if on.global_basis.x.dot(c.facing().x) >= 0.0 else PI)
			_turn = yaw if _where == "chain" else wrapf(yaw - t.pot_hook().basis.get_euler().y, -PI, PI)
			_to = t.pot_at(_where, _turn)
		_:
			_to = t.wedge_at(_where)
	_look = _to * _it.shapes_middle()


func _ground(t: Travel) -> void:
	var c := f.cook
	var see := c.facing()
	var mid := c.place + Vector2(-see.z.x, -see.z.z) * 0.85
	var s := 1.0 if _it.global_basis.y.dot(see.x) >= 0.0 else -1.0
	var y := see.x * s
	var a := Vector2(y.x, y.z)
	var feet := mid - a * 1.2
	var head := mid + a * 1.2
	var p := Vector3(feet.x, Clearing.high(feet) + 0.11, feet.y)
	var q := Vector3(head.x, Clearing.high(head) + 0.11, head.y)
	y = (q - p).normalized()
	var z := y.cross(Vector3.UP).normalized()
	_to = Transform3D(Basis(y.cross(z), y, z), p)
	_look = _to * _it.shapes_middle()


func lost() -> bool:
	return _travel() == null or _what in [OVER, DOWN] and f.hand().held != _it


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var t := _travel()
	var h := f.hand()
	match _what:
		OVER:
			var goal := _to
			goal.origin += _above(t)
			if _t > 0.22 and h.held.global_position.distance_to(goal.origin) < 0.05 and h.held.global_basis.y.dot(goal.basis.y) > 0.995 or _t > 1.6:
				_what = DOWN
				_t = 0.0
			return goal
		DOWN:
			if _t > 0.10 and h.held.global_position.distance_to(_to.origin) < 0.022 or _t > 0.45:
				_let_go(t)
				return h.aim
			return _to
		OPEN:
			_told += dt
			_far = clampf(_far + (absf(drag.x) + maxf(0.0, drag.y)) / LONG, 0.0, 1.0)
			if _self and _t > 0.28:                              # first the hands are at the legs
				_far = move_toward(_far, 1.0, dt * lerpf(0.9, 2.6, _far))
			if _far >= 1.0 and _t > 0.20:
				t.act("open", [1.0])
				Sfx.buzz(45)
				_what = DONE
				_t = 0.0
			elif _told > 0.07 and _t > 0.28:
				_told = 0.0
				t.act("open", [minf(_far, 0.97)])
			var p := hold(t.poles, f.cook, h.side)
			_was[h.number] = h.clasp(p[0], p[1], 0.05)
			return _was[h.number]
	if _where == "stand" and _t < 0.22:
		var p := hold(t.poles, f.cook, h.side)
		_was[h.number] = h.clasp(p[0], p[1], 0.05)
		return _was[h.number]
	return lets_go(h, _was[h.number], _t - (0.22 if _where == "stand" else 0.0), _way_out(h))


var _was := [Transform3D(), Transform3D()]      # where the hands were when they let go


## An open hand goes straight back from what it held, a hand's breadth, before it hangs down again. Or one saw it turn over on the spot
static func lets_go(h: Hand, from: Transform3D, secs: float, out := Vector3.ZERO) -> Transform3D:
	h.push = 0.0
	h.mood = "busy"
	return Transform3D(from.basis, from.origin + (out if out else from.basis.y.normalized()) * 0.11 * smoothstep(0.0, 0.26, secs))


## under the cart's back board there is no room above the handle: there the hands come out towards you
func _way_out(h: Hand) -> Vector3:
	if _where != "cart" or _kind != "cauldron":
		return Vector3.ZERO
	var to: Vector3 = f.cook.shoulder(h.side) - _was[h.number].origin
	return (Vector3(to.x, 0, to.z).normalized() + Vector3.UP * 0.12).normalized()


## it comes from a little above, or from under the board
func _above(t: Travel) -> Vector3:
	match [_kind, _where]:
		["cauldron", "chain"]:
			return Vector3.UP * 0.07
		["cauldron", "cart"]:                                 # over the point of the hook, from behind
			return -t.cart.global_basis.x * 0.10 + Vector3.UP * 0.035
		["travel_poles", "cart"]:
			return Vector3.UP * 0.17 - t.cart.global_basis.z * 0.03
		["travel_wedge", "wheel"]:
			return -t.cart.global_basis.x * 0.16 + Vector3.UP * 0.02
		["travel_wedge", "peg"]:
			return -t.cart.global_basis.z * 0.10 + Vector3.UP * 0.03
	return Vector3.UP * 0.05


func _let_go(t: Travel) -> void:
	var k := f.cook.kitchen
	var it := _it
	it.follow(0.0)
	f._bare = true                                           # from here on it is work for empty hands
	for h: Hand in [f.other(), f.hand()]:
		h.aim = h.shown                                         # as one sees it: on its way there it may have taken another hold
		_was[h.number] = h.aim
		if h.held == it:
			k.release(h)
	f._l.set_to(f.cook.global_frame().affine_inverse() * f.other().aim)
	_t = 0.0
	_what = DONE
	if _where:
		t.act("lay", [it.id, _where, _turn])
		Sfx.buzz(30)
		if _where == "stand":
			_what = OPEN
	else:
		it.laid = true
		k.knock(it, "wood", 0.5)


## Where a hand has the leg that comes to stand on its side: [place, along it]
static func hold(it: FoldTripod, c: Cook, side: float) -> Array:
	var g := it.global_transform
	var best := 0
	var most := -INF
	for i in 3:
		var a := deg_to_rad(Tripod.TURN[i])
		var much := (g.basis * Vector3(sin(a), 0, -cos(a))).dot(c.facing().x) * side
		if much > most:
			most = much
			best = i
	var leg := g * FoldTripod.leg(best, it.open)
	return [leg * Vector3(0, ON_LEG, 0), leg.basis.y]


func left(_dt: float) -> Variant:
	var o := f.other()
	if _where != "stand" or _what not in [OPEN, DONE] or _what == DONE and _t > 0.22:
		return [lets_go(o, _was[o.number], _t - (0.22 if _where == "stand" else 0.0), _way_out(o)), pace()] if o.held == null and _what == DONE and _kind != "travel_wedge" else null
	var p := hold(_travel().poles, f.cook, o.side)
	_was[o.number] = o.clasp(p[0], p[1], 0.05)
	return [_was[o.number], pace()]


func pace() -> float:
	match _what:
		OVER:
			return 0.34 if _kind == "travel_poles" else 0.28
		DOWN:
			return 0.16
		OPEN:
			return lerpf(0.18, 0.012, smoothstep(0.08, 0.30, _t))
	return 0.12


## before it, and between the two legs that open to the cart
func stands() -> Variant:
	var t := _travel()
	if t == null or _where == "":
		return null
	var c := f.cook
	var x := t.cart.global_basis.x
	var z := t.cart.global_basis.z
	var p := Vector3.ZERO
	match [_kind, _where]:
		["travel_poles", "stand"]:
			p = t.spot() + t.yard().basis.z * lerpf(0.62, 0.86, t.poles.open if _what in [OPEN, DONE] else 0.0)
		["travel_poles", "cart"]:
			p = _to * Vector3(0, (FoldTripod.HANDS[0] + FoldTripod.HANDS[1]) * 0.5, 0) - z * 0.56
		["cauldron", "cart"]:
			p = _to.origin - x * 0.70
		["cauldron", "chain"]:
			var way := Vector3(c.place.x - _to.origin.x, 0, c.place.y - _to.origin.z)
			way = way.normalized() if way.length() > 0.1 else z
			p = _to.origin + way * 0.78
		_:
			p = _to.origin - z * (0.66 if _where == "peg" else 0.70) + x * 0.16
	return Vector2(p.x, p.z)


func work_at() -> Vector3:
	if _where == "stand":
		return _travel().spot() + Vector3.UP * 1.30
	return _look


func near() -> float:
	return {stand = 0.72, chain = 0.72, cart = 0.68}.get(_where, 0.62) if _where else 1.1


func low() -> float:
	match _where:
		"cart":
			return 0.22 if _kind == "cauldron" else 0.0
		"wheel":
			return 0.45
		"peg":
			return 0.42
		"":
			return 0.45
	return 0.0


func sure() -> bool:
	return true


func knows_its_way() -> bool:
	return true


func end(_moved: float, _seconds: float) -> void:
	_self = true


func busy() -> bool:
	return _what != DONE and _t < 2.5 or _what == DONE and _t < (0.24 if _where != "stand" else 0.48)


func forget() -> void:
	super()
	_what = DONE
	f.hand().push = 0.0
	f.other().push = 0.0
