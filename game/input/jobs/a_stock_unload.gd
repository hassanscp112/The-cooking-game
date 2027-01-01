extends HandJob
## Home with a full basket. Look towards the crates and press R, or the small button that puts things away: what is in the basket goes where it belongs, a handful
## at a time, and a bag of lentils or a flask of oil is poured into its jar. What has no room stays in the basket, and so does what belongs further away.
## A bag in the hand goes the same way, also with a click on its jar. Only where food runs out, see stock/README.md

enum { NEXT, DIP, SWING, TAKE, BRING, POUR, AWAY, OVER }

const FAR := 2.6                 # metres: one throws an onion that far, and steps that far to a jar
const CLOSE := 1.02              # from here the arm is long enough to pour
const WIDE := 0.15               # what lies behind you isn't meant: the cosine of how far to the side
const LOOKS := 0.2               # seconds from one look around to the next
const OVER_IT := 0.11            # metres between the two mouths
const TIPPED := 1.95             # radians

var _st: Stock
var _g: Gather
var _can: Array[String] = []     # what in the basket has a place here
var _asked := ""                 # the basket and where you were at that look
var _ago := -9.0
var _what := OVER
var _t := 0.0
var _p := 0.0
var _kind := ""
var _to: Node3D                  # a crate, or a jar
var _tries := {}                 # a food -> so many handfuls may still go
var _bag: Item
var _e := {}
var _turn := Basis()
var _did := false


func title() -> String:
	return "put"


func word() -> String:
	return "Pour it in" if f.hand().held else "Unload the basket"


func _trug() -> Trug:
	return _g.trug_of(f.cook.peer) if _g else null


func _finds() -> bool:
	if not Stock.counts or f.cook.sits.is_valid():
		return false
	var k := f.cook.kitchen
	_st = k.get_node_or_null("Stock") as Stock
	_g = k.get_node_or_null("Gather") as Gather
	return _st != null and _g != null


## Is it near, and before you? `begun`: you turn while you pour, and what you meant stays meant
func _here(n: Node3D, begun := false) -> bool:
	if n == null:
		return false
	var c := f.cook
	var way := _flat(n) - c.place
	var ahead := -c.facing().z
	return way.length() < (FAR + 0.6 if begun else FAR) and absf(n.global_position.y - c.head.y) < 2.2 and (begun or way.normalized().dot(Vector2(ahead.x, ahead.z).normalized()) > WIDE)


func fits_back(held: Item, _hit: Dictionary) -> bool:
	if not _finds():
		return false
	if held:
		return held.kind.begins_with(Stock.BAG) and not Stock.is_open(held) and _here(_st.belongs_in(held.kind))
	var t := _trug()
	if t == null or t.things.is_empty() or f.other().held:
		return false
	_looks(t)
	return not _can.is_empty()


## All jars are asked for that, so not in every picture
func _looks(t: Trug) -> void:
	var now := Engine.get_physics_frames() / 60.0
	var asked := "%d %d %.1f %.1f %.1f" % [t.id, t.things.size(), f.cook.place.x, f.cook.place.y, f.cook.yaw]
	if now - _ago < (1.0 if asked == _asked else LOOKS):
		return
	_asked = asked
	_ago = now
	_can.clear()
	for e in t.things:
		if not e.kind in _can and _here(_st.belongs_in(e.kind)):
			_can.append(e.kind)


## with a click: a bag on its jar
func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or not held.kind.begins_with(Stock.BAG) or Stock.is_open(held) or hit.is_empty() or not hit.collider is Item or not _finds():
		return null
	var v: Item = hit.collider
	return v if v in _st.vessels(held.kind.trim_prefix(Stock.BAG)) and _st.belongs_in(held.kind) else null


## and an empty crate, for what is in the basket. Or the butter's pot, which is one too, for a full one in the hand
func fits_place(held: Item, hit: Dictionary) -> bool:
	if hit.is_empty() or held and not held.kind.begins_with(Stock.BAG) or not _finds():
		return false
	var c := _st.pantry().crate_of(hit.collider) if _st.pantry() else null
	if c == null or c.left > 0 and not held:
		return false
	var fits_in := func(kind: String) -> bool: return kind.trim_prefix(Stock.BAG) == c.kind and _st.belongs_in(kind) == c
	if held:
		return not Stock.is_open(held) and fits_in.call(held.kind)
	var t := _trug()
	return t != null and f.other().held == null and t.things.any(func(e: Dictionary) -> bool: return fits_in.call(e.kind))


func begin(_o: Item, _at: Vector3) -> void:
	_t = 0.0
	_tries = {}
	_bag = f.hand().held
	if _bag:
		_kind = _bag.kind
		_to = _st.belongs_in(_kind)
		_turns()
		_next(BRING if _to else OVER)
	else:
		f._lead_with(0)
		for e in _trug().things.filter(func(o: Dictionary) -> bool: return _here(_st.belongs_in(o.kind))) if _trug() else []:
			_tries[e.kind] = int(_tries.get(e.kind, 0)) + 1
		for k: String in _tries:
			_tries[k] = ceili(float(_tries[k]) / (1.0 if k.begins_with(Stock.BAG) else float(Stock.HANDFUL)))
		_next(NEXT)
	f._bare = true


func _next(to: int) -> void:
	_what = to
	_p = 0.0
	_did = false


## what has its place nearest to the last one. First what one throws, then what one has to go to
func _chooses(t: Trug) -> bool:
	var from := _to.global_position if is_instance_valid(_to) else f.cook.head
	var near := INF
	_kind = ""
	for k: String in _tries:
		if _tries[k] < 1 or not t.things.any(func(e: Dictionary) -> bool: return e.kind == k and not e.air):
			continue
		var n := _st.belongs_in(k)
		var d := (n.global_position.distance_to(from) if n else 0.0) + (10.0 if k.begins_with(Stock.BAG) else 0.0)
		if _here(n, true) and d < near:
			near = d
			_kind = k
			_to = n
	return _kind != ""


func work_at() -> Vector3:
	if _what in [BRING, POUR] and is_instance_valid(_to):
		return _to.global_position + Vector3.UP * 0.15
	return f.cook.head + f.cook.gaze() * Vector3.FORWARD * 0.6


func near() -> float:
	return 0.72


func _flat(n: Node3D) -> Vector2:
	return Vector2(n.global_position.x, n.global_position.z)


func stands() -> Variant:
	if not _what in [TAKE, BRING] or not is_instance_valid(_to) or f.cook.place.distance_to(_flat(_to)) < CLOSE:
		return null
	var q := _flat(_to) + (f.cook.place - _flat(_to)).limit_length(CLOSE - 0.15)
	return Clearing.room_for(q, Clearing.high(f.cook.place), true)


func lost() -> bool:
	return _what == OVER and _p > 0.06


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	_p += dt
	var h := f.hand()
	var t := _trug()
	if _what in [BRING, POUR, AWAY]:
		return _with_bag(h, t)
	if t == null or h.held:
		_what = OVER
	if _what == NEXT:
		if _chooses(t):
			_tries[_kind] -= 1
			_next(TAKE if _kind.begins_with(Stock.BAG) else DIP)
		else:
			_next(OVER)
	if _what == OVER:
		return f._in_hand(dt, h) if h.held else _rest(h)
	t.fill_t = 0.45                                          # the arm holds it out in front, where one sees it
	var rim := t.global_position + t.global_basis.y * 0.20
	h.mood = "steady"
	h.reach_to = null
	match _what:
		DIP:
			if _p > 0.13 and not _did:
				_did = true
				_st.sends_home(t, _kind)
				Sfx.play("grab", rim, 0.5, randf_range(0.9, 1.1))
				Sfx.buzz(12)
				_next(SWING)
			return _open_hand(h, rim - Vector3.UP * 0.03 * sin(minf(_p / 0.13, 1.0) * PI), 0.0)
		SWING:
			var way := (_to.global_position + Vector3.UP * 0.06 - rim).limit_length(0.34) if is_instance_valid(_to) else Vector3.ZERO
			var k := smoothstep(0.0, 0.16, _p) * (1.0 - 0.75 * smoothstep(0.18, 0.30, _p))      # out with them, and most of the way back
			if _p > 0.30:
				_next(NEXT)
			return _open_hand(h, rim + way * k + Vector3.UP * 0.03 * sin(k * PI), k)
		TAKE:
			return _takes(h, t)
	return _rest(h)


func _open_hand(h: Hand, p: Vector3, k: float) -> Transform3D:
	var b := Basis(Vector3.UP, f.cook.yaw - 0.3 * h.side) * Basis(Vector3.RIGHT, -0.55) * Basis(Vector3.BACK, -0.8 * k * h.side)
	return Transform3D(b, p - b * Vector3(0, -0.020, -0.085))


## out of the basket it is a thing in the hand
func _takes(h: Hand, t: Trug) -> Transform3D:
	var k := f.cook.kitchen
	if not t.has_place(_e) or _e.kind != _kind:
		_e = {}
		for e in t.things:
			if e.kind == _kind and not e.air:
				_e = e
		if _e.is_empty():
			_next(NEXT)
			return h.aim
	var at := t.global_transform * t.place(_e)
	var mid := at * (Gather.model(_kind).mid as Vector3)
	var b := f.cook.facing() * Basis(Vector3.RIGHT, -0.9)
	var there := Transform3D(b, mid - b * Vector3(0, -0.035, -0.06))
	if h.aim.origin.distance_to(there.origin) > 0.05 and _p < 0.40:
		return there
	var id := k.new_id()
	_g.act("take_out", [t.id, _kind, _e.data, id, at, Vector3.ZERO])
	_bag = k.thing(id)
	if _bag == null:
		_next(OVER)
		return h.aim
	f._spot = _bag.global_position
	f._choose_grip(h, _bag)
	k.grab(h, _bag, h.grip)
	_turns()
	_next(BRING)
	return h.aim


## its own way round stays as it is, so the hand keeps its grip
func _turns() -> void:
	_turn = Basis(Vector3.UP, _bag.global_basis.get_euler().y)


## Held over the jar, tipped over by so much, its mouth right above the other one. The hand stays on its own side of it
func _tips(h: Hand, much: float, high := 0.0) -> Transform3D:
	var v := _to as Item
	var box := v.skin.get_aabb() if v else AABB(Vector3.ZERO, Vector3.UP * (_to as Pantry.Crate).half.y * 2.0)
	var top := _to.global_transform * Vector3(box.get_center().x, box.end.y, box.get_center().z)
	var b := Basis(f.cook.facing().z, TIPPED * much * h.side) * _turn
	var mesh: AABB = Gather.model(_kind).mesh.get_aabb()
	var lip := Vector3(mesh.get_center().x, mesh.end.y, mesh.get_center().z)
	if is_instance_valid(_bag) and much > 0.5:
		lip = Stock.mouth(_bag)
	return Transform3D(b, top + Vector3.UP * (OVER_IT + high) - b * lip)


func _with_bag(h: Hand, t: Trug) -> Transform3D:
	if not is_instance_valid(_bag) or h.held != _bag:
		_next(NEXT if t and _what == AWAY and _tries else OVER)
		return h.aim
	if _what != AWAY and not is_instance_valid(_to):
		_next(OVER)
		return h.held.global_transform
	if t and _what != AWAY and f.cook.place.distance_to(_flat(_to)) < CLOSE + 0.2:
		t.aside = 1.0                                        # the basket doesn't hang before the jar
	match _what:
		BRING:
			var goal := _tips(h, 0.25, 0.05)
			if f.cook.place.distance_to(_flat(_to)) > CLOSE + 0.05:
				if _p > 1.8:                                 # something is in the way: the hand keeps it
					_next(OVER)
				return f._in_hand(0.0, h)
			if h.held.global_position.distance_to(goal.origin) < 0.05 or _p > 2.4:
				_next(POUR)
			return goal
		POUR:
			if _p > 0.20 and not _did:
				_did = true
				_st.opens(_bag)
				Sfx.buzz(12)
			if _p > 0.20 + Stock.POURS:
				_next(AWAY)
			return _tips(h, 0.25 + 0.75 * smoothstep(0.0, 0.20, _p))
	var k := f.cook.kitchen
	var side := t.global_position + t.global_basis.y * 0.18 if t else f.cook.head + f.cook.facing() * Vector3(0.24 * h.side, -0.62, -0.20)
	if _p > 0.26:
		_st.act("folds", [_bag.id])
		f._let_go_left()
		_bag = null
		_next(NEXT if t and _tries else OVER)
		return h.aim
	return Transform3D(_turn, side - _turn * h.held.shapes_middle())


func _rest(h: Hand) -> Transform3D:
	h.mood = "rest"
	h.push = 0.0
	return f.cook.rest_place(h.number)


func pace() -> float:
	return 0.09 if _what in [DIP, SWING] else 0.13 if _what != OVER else 0.25


func busy() -> bool:
	return _what != OVER and _t < 25.0


func forget() -> void:
	_what = OVER
	_ago = -9.0
