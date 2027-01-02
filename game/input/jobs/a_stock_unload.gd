extends HandJob
## Home with a full basket. Look towards the crates and press R, or the small button that puts things away: what is in the basket goes where it belongs, a handful
## at a time, and a bag of lentils or a flask of oil is poured into its jar. What has no room stays in the basket, and so does what belongs further away.
## A bag in the hand goes the same way, also with a click on its jar. A box with many little bags is held by its bar, tipped, and led along over all the bowls it
## fills, in one sweep. Only where food runs out, see stock/README.md

enum { NEXT, DIP, SWING, TAKE, BRING, POUR, SWEEP, AWAY, OVER }

const FAR := 2.6                 # metres: one throws an onion that far, and steps that far to a jar
const CLOSE := 1.02              # from here the arm is long enough to pour
const WIDE := 0.15               # what lies behind you isn't meant: the cosine of how far to the side
const LOOKS := 0.2               # seconds from one look around to the next
const OVER_IT := 0.11            # metres between the two mouths
const TIPPED := 1.95             # radians
const LEANS := 1.15              # and a box with little bags
const BOX := Vector3(0.135, 0.112, 0.046)      # half as long as its bags go, how high its bar is, and how far out their mouths are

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
var _rows: Array[Vector3] = []   # the bowls a box fills, and the line along them: its middle, which way it goes, how far to both sides
var _mid := Vector2.ZERO
var _along := Vector2.RIGHT
var _ends := Vector2.ZERO
var _lean := 1.0                 # towards you: which side of the box that is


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


## Where it goes. What fills several dishes at once goes over the one you look at
func _home_of(kind: String) -> Node3D:
	var n := _st.belongs_in(kind)
	var best := -2.0
	for p in _st.piles_of(kind.trim_prefix(Stock.BAG)) if n else []:
		var way := (p.node.global_position - f.cook.head).normalized().dot(-f.cook.gaze().z)
		if way > best and _here(p.node):
			best = way
			n = p.node
	return n


func fits_back(held: Item, _hit: Dictionary) -> bool:
	if not _finds():
		return false
	if held:
		return held.kind.begins_with(Stock.BAG) and not Stock.is_open(held) and _here(_home_of(held.kind))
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
		if not e.kind in _can and _here(_home_of(e.kind)):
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
	_rows.clear()
	if _bag:
		_kind = _bag.kind
		_to = _home_of(_kind)
		_turns()
		_lines_up()
		_next(BRING if _to else OVER)
	else:
		f._lead_with(0)
		for e in _trug().things.filter(func(o: Dictionary) -> bool: return _here(_home_of(o.kind))) if _trug() else []:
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
		var n := _home_of(k)
		var d := (n.global_position.distance_to(from) if n else 0.0) + (10.0 if k.begins_with(Stock.BAG) else 0.0)
		if _here(n, true) and d < near:
			near = d
			_kind = k
			_to = n
	return _kind != ""


func work_at() -> Vector3:
	if _what in [BRING, SWEEP] and _rows:
		return Vector3(_mid.x, _rows[0].y + 0.12, _mid.y)
	if _what in [BRING, POUR] and is_instance_valid(_to):
		return _to.global_position + Vector3.UP * 0.15
	return f.cook.head + f.cook.gaze() * Vector3.FORWARD * 0.6


func near() -> float:
	return 0.72


func _flat(n: Node3D) -> Vector2:
	return Vector2(n.global_position.x, n.global_position.z)


## what stands under something is filled from this side, not from above
func _front() -> Vector3:
	return _to.call("open_side") if is_instance_valid(_to) and _to.has_method("open_side") else Vector3.ZERO


func _before_it(out: Vector3) -> Vector2:
	return Clearing.room_for(_flat(_to) + Vector2(out.x, out.z) * 0.82, Clearing.high(f.cook.place), true)


func stands() -> Variant:
	if _what == BRING and _rows:                             # before the middle of them, on your side of the table
		var q := _stands_before()
		return null if f.cook.place.distance_to(q) < 0.10 else q
	if _what in [TAKE, BRING] and _front():
		var q := _before_it(_front())
		return null if f.cook.place.distance_to(q) < 0.25 else q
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
	if _what in [BRING, POUR, SWEEP, AWAY]:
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
	_lines_up()
	_next(BRING)
	return h.aim


## its own way round stays as it is, so the hand keeps its grip
func _turns() -> void:
	_turn = Basis(Vector3.UP, _bag.global_basis.get_euler().y)


## A box for many bowls: where they stand in a row, and from which end to begin
func _lines_up() -> void:
	_rows.clear()
	if not is_instance_valid(_to) or not _st.sweeps(_kind.trim_prefix(Stock.BAG)):
		return
	for v in _st.vessels(_kind.trim_prefix(Stock.BAG)):
		if v.holders.is_empty() and v.global_position.distance_to(_to.global_position) < 1.5:
			_rows.append(v.global_position)
	var far := [_flat(_to), _flat(_to), 0.0]
	for a in _rows:
		for b in _rows:
			var d := Vector2(b.x - a.x, b.z - a.z).length()
			if d > far[2]:
				far = [Vector2(a.x, a.z), Vector2(b.x, b.z), d]
	_mid = (far[0] + far[1]) * 0.5
	_along = (far[1] - far[0]).normalized() if far[2] > 0.1 else Vector2(f.cook.facing().x.x, f.cook.facing().x.z).normalized()
	var mine := Vector2(f.hand().aim.origin.x, f.hand().aim.origin.z) - _mid
	if mine.dot(_along) > 0.0:                               # it begins where your hand is
		_along = -_along
	_ends = Vector2(INF, -INF)
	for a in _rows:
		var s := (Vector2(a.x, a.z) - _mid).dot(_along)
		_ends = Vector2(minf(_ends.x, s), maxf(_ends.y, s))
	var slack := minf(BOX.x * 0.8, (_ends.y - _ends.x) * 0.5)
	_ends += Vector2(slack, -slack)


func _stands_before() -> Vector2:
	var out := _along.orthogonal()
	if out.dot(f.cook.place - _mid) < 0.0:
		out = -out
	return Clearing.room_for(_mid + out * 0.80, Clearing.high(f.cook.place), true)


## The box so far along them, 0..1, and tipped so much. Its bags look towards you, and their mouths are right over the bowls that stand there
func _over_rows(much: float, lean: float) -> Transform3D:
	var s := lerpf(_ends.x, _ends.y, much)
	var out := _along.orthogonal()
	var side := 0.0
	var all := 0.0
	var top := -INF
	for a in _rows:
		var q := Vector2(a.x, a.z) - _mid
		var w := exp(-pow((q.dot(_along) - s) / 0.13, 2.0)) + 0.0001
		side += q.dot(out) * w
		all += w
		top = maxf(top, a.y)
	var x := Vector3(_along.x, 0, _along.y)
	if x.dot(_turn.x) < 0.0:                                 # the way round it is in the hand already
		x = -x
	var flat_ := Basis(x, Vector3.UP, x.cross(Vector3.UP))
	var you := f.cook.place - _mid
	_lean = 1.0 if flat_.z.dot(Vector3(you.x, 0, you.y)) > 0.0 else -1.0
	var b := Basis(x, LEANS * lean * _lean) * flat_
	var q := _mid + _along * s + out * side / all
	return Transform3D(b, Vector3(q.x, top + 0.145, q.y) - b * Vector3(0, 0.050, BOX.z * _lean))


## Held over the jar, tipped over by so much, its mouth right above the other one. The hand stays on its own side of it
func _tips(h: Hand, much: float, high := 0.0) -> Transform3D:
	var v := _to as Item
	var box := v.skin.get_aabb() if v else AABB(Vector3.ZERO, Vector3.UP * (_to as Pantry.Crate).half.y * 2.0)
	var top := _to.global_transform * Vector3(box.get_center().x, box.end.y, box.get_center().z)
	var b := Basis(f.cook.facing().z, TIPPED * much * h.side) * _turn
	var out := _front()
	if out:
		b = Basis(out.cross(Vector3.UP), TIPPED * much) * _turn
		top += out * lerpf(0.27, 0.055, much) - Vector3.UP * 0.040 * much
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
	if _what == SWEEP or _what == BRING and _rows:
		return _with_box(h, t)
	if t and _what != AWAY and f.cook.place.distance_to(_flat(_to)) < CLOSE + 0.2:
		t.aside = 1.0                                        # the basket doesn't hang before the jar
	match _what:
		BRING:
			var goal := _tips(h, 0.25, 0.05)
			if f.cook.place.distance_to(_flat(_to)) > CLOSE + 0.05 or _front() and f.cook.place.distance_to(_before_it(_front())) > 0.35:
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
	if _p > (0.42 if _rows else 0.26):
		_st.act("folds", [_bag.id])
		f._let_go_left()
		_bag = null
		_rows.clear()
		_next(NEXT if t and _tries else OVER)
		return h.aim
	return Transform3D(_turn, side - _turn * h.held.shapes_middle())


func _with_box(h: Hand, t: Trug) -> Transform3D:
	if t:
		t.aside = 1.0
	if _what == BRING:
		var goal := _over_rows(0.0, 0.0)
		goal.origin.y += 0.05
		if f.cook.place.distance_to(_stands_before()) > 0.14 and _p < 1.8:
			return f._in_hand(0.0, h)
		if h.held.global_position.distance_to(goal.origin) < 0.05 or _p > 2.6:
			_next(SWEEP)
		return goal
	if _p > 0.20 and not _did:
		_did = true
		_st.opens(_bag)
		Sfx.buzz(12)
	if _p > 0.20 + Stock.SWEEP:
		_next(AWAY)
	return _over_rows(smoothstep(0.0, 1.0, clampf((_p - 0.28) / (Stock.SWEEP - 0.20), 0.0, 1.0)), smoothstep(0.0, 0.26, _p) * (1.0 - smoothstep(Stock.SWEEP + 0.04, Stock.SWEEP + 0.20, _p)))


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
