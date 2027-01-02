class_name Laying
extends RefCounted
## Where the thing in your hand will lie, shown before you let it go, and how it is turned there. Hassan: "There should be like an outline where you can put
## the cutting table and the tray, just like how you change the places of stuff, like a shadow or something, and the ability to rotate the stuff that you move".
## The line and the shadow are the same as under a station that is carried (moves/mark.gd). They show the very place where FlatHands puts it on a click, also
## when that is beside the one you look at, because something stands there. One step of the wheel, F, or the button on a phone turns it by STEP.

const NOTCH := 0.13                          # FlatHands.turn for one step of the wheel
const STEP := PI / 12.0                      # and so far that turns what is put down: 15 degrees, along the sides of the table
const AGAIN := Vector2(0.34, 0.10)           # held down the button goes on turning: after so many seconds, and then every so many
const EVERY := 0.04                          # so often a place is looked for while you look round, seconds
const COSTS := 14.0                          # and never more than one part in so many of the time: with a full table that is work for a phone
const STAYS := 1.6                           # seconds it is to be seen on a phone after a turn: there is no dot, a finger says where
const ROUND := 1.15                          # this much longer than wide, or one doesn't see that it turns

var f: FlatHands
var lie: Variant = null                      # Basis: how it is to lie, once you have turned it. Null: as your hand lays it down
var _it := 0                                 # of this thing
var _press := 0.0
var _rest := 0.0                             # of the wheel: less than a step
var _mark: Mark
var _for := {}                               # the thing the line is made for, and how it was tipped
var _now := Transform3D()                    # where the line is, it glides after the place
var _next := 0.0
var _asked := Vector3.INF
var _turned := 0.0                           # seconds since the last turn
var _t := 0.0


## F, or the button on a phone: like so many steps of the wheel. Before anything asks for FlatHands.turn
func press(dt: float) -> void:
	if not f.turning:
		_press = 0.0
		return
	if _press == 0.0:                                        # a stick may have left a part of a step
		_rest = 0.0
	if _press == 0.0 or _press > AGAIN.x:
		f.turn += NOTCH
		_press = maxf(_press - AGAIN.y, 0.001) if _press > AGAIN.x else 0.001
	_press += dt


## is it on its way to a table or the ground, and not into something?
func lays() -> bool:
	var it := f.hand().held
	return f.state in [FlatHands.CARRY, FlatHands.OUT] and f._job == null and f.job == "put" and f._spot != Vector3.INF and it != null \
		and not (it is Haul or it is FireLoad or it is RoofPart or it.card.has("hangs")) and not f.tray.gets(it)


## can the thing in the hand be turned right now? For the picture of the wheel and the button on a phone. Not for what is round
func can_turn() -> bool:
	var it := f.hand().held
	return it is Haul or lays() and _long(it)


func frame(dt: float) -> void:
	var it := f.hand().held
	var id := it.get_instance_id() if it else 0
	if id != _it:
		_it = id
		lie = null
		_low = 0.0
		_gripped = 0.0
		_rest = 0.0
		_turned = INF
	_t += dt
	_turned += dt
	var on := lays()
	_low = move_toward(_low, 1.0 if on and f.hover and it.card.has("two") else 0.0, dt * 3.5)
	_hands_go_round(dt)
	if on and f.turn != 0.0:
		_turn()
	elif not on:
		_rest = 0.0
	var shown := on and (not (it is Food) or lie != null) and (f.hover or f.state == FlatHands.OUT or _turned < STAYS)
	if shown and (_t >= _next or lie != null and _turned == 0.0):
		var was := Time.get_ticks_usec()
		if f._spot.distance_to(_asked) > (0.03 if promised() else 0.004) or _t >= _next + 0.2 and not promised() or _turned == 0.0:      # somebody may have put something there
			_asked = f._spot
			f._place_for = Vector3.INF
			f._find_place(true)
			_next = _t + maxf(EVERY, (Time.get_ticks_usec() - was) * 1e-6 * COSTS)
	if f.state == FlatHands.PUTTING and _mark and _mark.visible and _it == int(_for.get("of", 0)):      # on its way there
		_show(1.0 - smoothstep(f._long * 0.4, f._long, f._t), dt)
	elif shown and f._place_ok and not _in_a_pot():
		_draw(it)
		_show(move_toward(_mark.clear, 1.0, dt * 9.0), dt)
	elif _mark:
		_show(move_toward(_mark.clear, 0.0, dt * 9.0), dt, false)


## back into the pot it hung in, like a ladle: a line in there is only seen through the iron, as if it lay in the flames
func _in_a_pot() -> bool:
	var at := f._place.origin
	return f.cook.kitchen.of("cauldron").any(func(v: Item) -> bool: return Vector2(at.x - v.global_position.x, at.z - v.global_position.z).length() < v.round_part() and at.y < f.cook.kitchen.rim_of(v))


## The button is pressed and the line is there: that is where it goes. The head moves a little while one presses, and the next free place may be another one
func promised() -> bool:
	return f.state == FlatHands.OUT and _mark != null and is_instance_valid(_mark) and _mark.visible and _mark.clear > 0.5 and f._place_ok and _asked != Vector3.INF


func _turn() -> void:
	_rest += f.turn
	var n := int(_rest / NOTCH + 0.01 * signf(_rest))
	if n == 0:
		return
	_rest -= n * NOTCH
	if lie == null:                                          # from how it lies there now
		lie = f._place.basis if f._place_ok and _asked != Vector3.INF and f._spot.distance_to(_asked) < 0.10 else f._turned(f._spot, true)
	lie = Basis(Vector3.UP, n * STEP) * (lie as Basis)
	if _by_handles(f.hand().held):
		lie = _within_arms(f._turned(f._spot, true))
	_turned = 0.0
	f.done["wheel"] = true
	Sfx.play("wood_knock", f._spot, 0.16, 1.7)


## how it lies down: `b` if nobody has turned it. `square`: the way the table stands, its steps go along with that
func basis(b: Basis, square := NAN) -> Basis:
	if lie == null or f.hand().held == null or f.hand().held.get_instance_id() != _it:
		return b
	if _by_handles(f.hand().held):
		return _within_arms(b)
	if is_nan(square):
		return lie
	var yaw := _yaw(lie)
	return Basis(Vector3.UP, snappedf(wrapf(yaw - square, -PI, PI), STEP) + square - yaw) * (lie as Basis)


## a pot hangs in two hands by its two handles: further round than this one arm would have to reach across the other
const ARMS := PI / 4.0


func _by_handles(it: Item) -> bool:
	return it.card.has("two") and not _by_edge(it)


func _by_edge(it: Item) -> bool:
	return it.card.grips.any(func(g: Dictionary) -> bool: return g.has("edge") or g.has("rim"))


## `b`: as it would lie if nobody had turned it
func _within_arms(b: Basis) -> Basis:
	return Basis(Vector3.UP, clampf(wrapf(_yaw(lie) - _yaw(b), -PI, PI), -ARMS, ARMS)) * b


func is_turned() -> bool:
	return lie != null


static func _yaw(b: Basis) -> float:
	var x := b.x if Vector2(b.x.x, b.x.z).length() > 0.4 else b.z.rotated(Vector3.UP, PI / 2.0)
	return atan2(-x.z, x.x)


# ---------------------------------------------------------------- in both hands it turns too

const ROUND_IT := 0.24                       # radians it turns before the hands take hold a bit further on
const LOWER := Vector3(0.0, -0.075, 0.055)   # so much out of the way it is held while one sees where it will lie
var _gripped := 0.0                          # how it was turned, seen from its cook, when they did
var _grip_t := 0.0
var _low := 0.0


## a board or a basket: held by its edge, wherever that is. What has two handles is only turned on its way down
func turns_in_hands(it: Item) -> bool:
	return lie != null and it == f.hand().held and it.card.has("two") and it.get_instance_id() == _it and _by_edge(it)


## where on it this hand belongs when it lies like this before its cook: at its own side
func side_of(it: Item, side: float, b: Basis) -> Vector3:
	return it.shapes_middle() + b.inverse() * f.cook.facing().x * side * it.wide()


## how it is held then. `own`: as it is tipped in the hand
func carried(own: Basis) -> Basis:
	return Basis(Vector3.UP, _yaw(lie) - _yaw(own)) * own


func makes_way() -> Vector3:
	return LOWER * smoothstep(0.0, 1.0, _low)


func _hands_go_round(dt: float) -> void:
	_grip_t += dt
	var it := f.hand().held
	if it == null or not turns_in_hands(it) or f.state != FlatHands.CARRY or f.other().held != it:
		return
	var now := wrapf(_yaw(lie) - f.cook.yaw, -PI, PI)
	var off := absf(wrapf(now - _gripped, -PI, PI))
	if _grip_t < 0.11 or off < 0.05 or off < ROUND_IT and _turned < 0.25:
		return
	if off < ROUND_IT and _turned > 0.5:                     # you only look round a bit
		return
	_grip_t = 0.0
	_gripped = now
	var b := carried(Basis())
	var as_ := Transform3D(b, it.global_transform * it.shapes_middle() - b * it.shapes_middle())
	var across := f.cook.facing().x
	for h in f.cook.hands:
		var arm := f._arm(as_ * it.shapes_middle() + across * h.side * minf(it.wide(), 0.25), h.side)
		var g := it.easy_grip(h.side, side_of(it, h.side, b), b.inverse() * arm, as_)
		f.cook.kitchen.shift(h, it.use_grip(h.side, g, b.inverse() * arm), 0.16)


# ---------------------------------------------------------------- the line

func _show(clear: float, dt: float, there := true) -> void:
	if _mark.clear <= 0.0 or not _mark.visible:              # it wasn't there: no gliding
		_now = _flat()
	_mark.clear = clear
	_mark.visible = clear > 0.0
	if there:
		var to := _flat()
		_now = to if _now.origin.distance_to(to.origin) > 0.8 else _now.interpolate_with(to, 1.0 - exp(-26.0 * dt))
	if _mark.visible:
		_mark.shows(_now, true, dt)


## the place, without how the thing is tipped
func _flat() -> Transform3D:
	var p := f._place
	return Transform3D(Basis(Vector3.UP, _yaw(p.basis)), p.origin + Vector3.UP * float(_for.get("low", 0.0)))


func _draw(it: Item) -> void:
	if _mark and not is_instance_valid(_mark):
		_mark = null
	if _mark == null:
		_mark = Mark.new()
		_mark.visible = false
		_mark.clear = 0.0
		f.cook.kitchen.add_child(_mark)
	var tip := Basis(Vector3.UP, -_yaw(f._place.basis)) * f._place.basis
	_mark.over = 0.012 if f._place.origin.y > Kitchen.TOP - 0.3 else 0.05      # a table is even, what stands on it hides the line. On the ground lie leaves
	if _for.get("of") == it.get_instance_id() and (_for.tip as Basis).x.distance_to(tip.x) + (_for.tip as Basis).y.distance_to(tip.y) < 0.03:
		return
	var s := seen_from_above(f._outline(it), it, tip)
	_for = {of = it.get_instance_id(), tip = tip, low = s[1]}
	var size := clampf(it.round_part(), 0.05, 0.25) / 0.25
	_mark.out = lerpf(0.005, 0.014, size)
	_mark.wide = lerpf(0.010, 0.018, size)
	_mark.rings = s[0]
	_mark.build()


func _long(it: Item) -> bool:
	if _for.get("of") != it.get_instance_id():
		return it.card.has("tray") or it.card.solid.size() > 1
	var least := INF
	var most := 0.0
	for i in 12:
		var way := Vector2.from_angle(PI * i / 12.0)
		var a := INF
		var b := -INF
		for ring: PackedVector2Array in _mark.rings:
			for p in ring:
				a = minf(a, p.dot(way))
				b = maxf(b, p.dot(way))
		least = minf(least, b - a)
		most = maxf(most, b - a)
	return most > least * ROUND


## [its outlines, how far its lowest point is from its zero]. `shapes`: as FlatHands._outline() gives them
static func seen_from_above(shapes: Array, it: Item, tip: Basis) -> Array:
	var rings: Array[PackedVector2Array] = []
	var low := INF
	for s: Array in shapes:
		var t := Transform3D(tip, Vector3.ZERO) * (s[1] as Transform3D)
		low = minf(low, -ShapeMath.reach(s[0], t, Vector3.DOWN))
		var flat := PackedVector2Array()
		for p in _points(s[0], it):
			var q := t * p
			flat.append(Vector2(q.x, q.z))
		var ring := Geometry2D.convex_hull(flat)
		if ring.size() < 4:
			continue
		ring.remove_at(ring.size() - 1)
		if Geometry2D.is_polygon_clockwise(ring):
			ring.reverse()
		var i := 0
		while i < rings.size():                                # all it touches become one with it
			var both := Geometry2D.merge_polygons(rings[i], ring).filter(func(r: PackedVector2Array) -> bool: return not Geometry2D.is_polygon_clockwise(r))
			if both.size() == 1:
				ring = both[0]
				rings.remove_at(i)
				i = 0
			else:
				i += 1
		rings.append(ring)
	return [rings, low if is_finite(low) else 0.0]


static func _points(shape: Shape3D, it: Item) -> PackedVector3Array:
	if shape is ConvexPolygonShape3D:
		return shape.points
	var out := PackedVector3Array()
	if shape is BoxShape3D:
		for i in 8:
			out.append(shape.size * 0.5 * Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1))
		return out
	var r: float = shape.radius
	if shape is CylinderShape3D:
		var squash: float = it.card.solid[0].get("squash", 1.0)
		for i in 20:
			var a := TAU * i / 20.0
			for y: float in [-0.5, 0.5]:
				out.append(Vector3(cos(a) * r, y * shape.height, sin(a) * r * squash))
		return out
	var half: float = shape.height * 0.5 - r if shape is CapsuleShape3D else 0.0
	for j in range(-2, 3):
		var up := j * PI / 4.0
		for i in 12:
			var a := TAU * i / 12.0
			for y: float in [-half, half]:
				out.append(Vector3(cos(a) * cos(up) * r, sin(up) * r + y, sin(a) * cos(up) * r))
	return out
