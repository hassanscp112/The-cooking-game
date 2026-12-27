extends HandJob
## The giant on the grass, with empty hands. While it throws itself about: hold on it and you lie down on it, and it gets tired sooner. When it is calm: a
## click takes it by its kettle or by its tail, and you drag it with you, another click lets go. Hold on the kettle and pull, again and again: it comes off.

enum { NOTHING, HUG, TAKE, PULL, DOWN }
const STANDS := 0.46             # so far before what you take hold of
const SLIPS := 0.26              # so much of a pull it slips back in a second
const FAR := 0.42                # so far one pulls in all, as part of the picture's height
const FAR_FINGER := 0.34         # a finger has less room under it
const AGAIN := 0.9               # seconds: whoever takes hold again so soon goes on where they were

var _g: Giant
var _end: GiantEnd
var _what := NOTHING
var _t := 0.0
var _over := true
var _at := 0.0                   # where along it you lie on it
var _side := 1.0                 # on which side of it you are
var _pull := 0.0
var _said := 0.0
var _off := false
var _was: Giant                  # the last one whose kettle you had, and until when that counts
var _until := 0


func title() -> String:
	return ["", "hold", "take", "pull", "put"][_what]


func motion() -> String:
	return "down" if _what == PULL else ""


func glass() -> String:
	return "look" if _what == DOWN else "hand"


func walks() -> bool:
	return true


func fits(held: Item, hit: Dictionary) -> Item:
	if held is GiantEnd:
		_what = DOWN
		return held
	_what = NOTHING
	if held or hit.is_empty() or f.cook.sits.is_valid():           # nor from the back of a horse or from a log
		return null
	var there: Variant = hit.collider.fish if hit.collider is GiantEnd else hit.collider          # an end can be there a moment longer than its fish
	if not is_instance_valid(there) or not there is Giant:
		return null
	var g: Giant = there
	if g.flung > 0.0 or g.ends.size() < 2 or Vector2(hit.position.x, hit.position.z).distance_to(f.cook.place) > 2.0:
		return null
	_g = g
	_at = g.to_local(hit.position).z
	if not g.calm():
		_what = HUG
		return g
	var on_kettle := _at < -Giant.FRONT + 0.10
	_end = g.ends[0 if _at < -0.10 else 1]
	if on_kettle and not g.hauled():
		_what = PULL
		return g
	if _end.holders:
		_end = g.ends[1 - _end.which]
	if _end.holders:
		return null
	_what = TAKE
	return g


func hover(_dt: float) -> Variant:
	return f.hand().held.global_transform if f.hand().held is GiantEnd else null


func begin(_on: Item, _at_: Vector3) -> void:
	_t = 0.0
	_over = _what == NOTHING
	_off = false
	_pull = _pull * 0.8 if _what == PULL and _was == _g and Time.get_ticks_msec() < _until else 0.0
	_said = 0.0
	if _what == HUG:
		var x := _across()
		_side = 1.0 if (f.cook.place - _flat(_g.global_position)).dot(x) >= 0.0 else -1.0
		_at = clampf(_at, -0.42, 0.10)
		_g.fishing.tell("hug", [_g.id, f.cook.peer, true])
		Sfx.play("grab", _g.global_position, 0.8)


static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


## over the ground, at right angles to it
func _across() -> Vector2:
	var z := _flat(_g.global_basis.z).normalized()
	return Vector2(-z.y, z.x)


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var c := f.cook
	if _what == DOWN:
		if _t > 0.22 and not _over:
			_over = true
			f._let_go_left()
			c.kitchen.release(f.hand())
		return f.hand().held.global_transform if f.hand().held else c.rest_place(0, 0.0)
	if _over or not is_instance_valid(_g):
		_over = true
		f.hand().mood = "rest"
		return f.hand().aim if f.hand().held else c.rest_place(0, 0.0)
	match _what:
		HUG: return _hug(dt)
		TAKE: return _take(dt)
		PULL: return _tug(dt, drag)
	return c.rest_place(0, 0.0)


## goes there by itself, round the fish and not through it
func _step(to: Vector2, dt: float) -> float:
	var c := f.cook
	c.place = c.kitchen.way_for(c.place, c.place.move_toward(to, dt * 4.2), c.stride.feet)
	c.stride.v = Vector2.ZERO
	return c.place.distance_to(to)


# ---------------------------------------------------------------- lying on it

func _hug(dt: float) -> Transform3D:
	if not _g.lying.has(f.cook.peer) and _t > 0.4 or _g.calm():      # thrown off, or it has had enough
		_over = true
		return f.hand().aim
	var p := _g.global_transform * Vector3(0, 0, _at)
	_step(_flat(p) + _across() * _side * 0.50, dt)
	return _arm_over(1.0)


## an open hand on its far side
func _arm_over(side: float) -> Transform3D:
	var h := f.hand() if side > 0.0 else f.other()
	h.mood = "steady"
	h.push = 0.0
	h.reach_to = null
	var z := _g.global_basis.z
	var along := z * (0.20 if z.dot(f.cook.facing().x) * side > 0.0 else -0.20)
	var away := Vector3(_across().x, 0, _across().y) * -_side
	var p := _g.global_transform * Vector3(0, 0, _at) + along + away * 0.05 + Vector3.UP * (Giant.THICK + 0.035)
	var fwd := (away + Vector3.DOWN * 0.25).normalized()
	var x := fwd.cross(Vector3.UP).normalized()
	return Transform3D(Basis(x, x.cross(fwd) * 1.0, -fwd), p)


# ---------------------------------------------------------------- taking it

func _take(dt: float) -> Transform3D:
	var c := f.cook
	if _end.holders or not _g.calm():
		_over = true
		return f.hand().aim
	var e := _end.global_position
	var out := _flat(_g.global_basis.z).normalized() * (1.0 if _end.which == 1 else -1.0)
	var to := _flat(e) + out * STANDS
	var goal := to
	var from := c.place - _flat(e)
	if from.dot(out) < 0.05 and absf(from.dot(_across())) < 0.7:      # beside its body: first out along it
		goal = _flat(e) + out * 0.1 + _across() * signf(from.dot(_across()) + 0.001) * 0.62
	var left := minf(_step(goal, dt), c.place.distance_to(to))
	var h := f.hand()
	h.mood = "reach"
	h.reach_to = null
	h.near = 0.6
	var g := _grip(h)
	if left < 0.08 or _t > 1.4:
		_over = true
		h.mood = "rest"
		if _t > 1.4 and left > 0.7:
			return h.aim
		f.over = null
		for o in c.hands:
			if o.held:
				c.kitchen.release(o)
		for o in c.hands:
			var own := _grip(o)
			o.aim = _end.global_transform * own
			c.kitchen.grab(o, _end, own)
	return _end.global_transform * g


func _grip(h: Hand) -> Transform3D:
	var arm := f.cook.head + f.cook.facing() * Vector3(h.side * 0.18, -0.25, 0.0) - _end.global_position
	return _end.easy_grip(h.side, Vector3.ZERO, _end.global_basis.inverse() * (arm + f.cook.facing().x * h.side * 2.0))


# ---------------------------------------------------------------- the kettle

func _tug(dt: float, drag: Vector2) -> Transform3D:
	var c := f.cook
	if _off or _g.hauled():
		_over = true
		return f.hand().aim
	var out := -_flat(_g.global_basis.z).normalized()
	_step(_flat(_bow(0.0)) + out * (0.40 + 0.14 * _pull) + _across() * _shoulder_to_shoulder(), dt)
	_pull = clampf(_pull + maxf(drag.y, drag.length() * 0.45) / (FAR_FINGER if f.by_finger else FAR) * (1.25 - 0.55 * _pull) - SLIPS * _pull * dt * 2.0, 0.0, 1.12)
	_said -= dt
	if _said <= 0.0:
		_said = 0.08
		_g.fishing.tell("tugs", [_g.id, _pull, c.peer])
		if drag.length() > 0.004:
			Sfx.play("squish", _bow(0.0), 0.10 + 0.25 * _pull, 0.7)
	if _g.pulled() >= 1.0 and _g.leads(c.peer):
		_plop(out)
	return _hold_bow(1.0)


## friends who pull too stand beside you: metres to that side of the fish
func _shoulder_to_shoulder() -> float:
	var row := _g.pulling.keys().filter(func(who: int) -> bool: return who == f.cook.peer or _g.pulling[who] > 0.0 and f.cook.kitchen.cooks.has(who))
	if row.size() < 2 or not f.cook.peer in row:
		return 0.0
	var cooks := f.cook.kitchen.cooks
	var along := func(who: int) -> float: return (cooks[who] as Cook).place.dot(_across())
	row.sort_custom(func(a: int, b: int) -> bool:                # each on the side where they came from
		var d: float = along.call(a) - along.call(b)
		return d < 0.0 if absf(d) > 0.08 else a < b)
	return (row.find(f.cook.peer) - (row.size() - 1) * 0.5) * 0.46


## a place on the bow of its kettle, so far from its middle to its back
func _bow(y: float) -> Vector3:
	return _g.global_transform * (_g.hood.transform * Vector3(0.006, y, -0.284 + y * y * 2.6))


func _hold_bow(side: float) -> Transform3D:
	var h := f.hand() if side > 0.0 else f.other()
	var y := _g.global_basis.y
	var way := side * (1.0 if y.dot(f.cook.facing().x) >= 0.0 else -1.0)
	return h.clasp(_bow(0.075 * way), y, 0.012)


func _plop(out: Vector2) -> void:
	_off = true
	var k := f.cook.kitchen
	var ids := []
	for i in 6:
		ids.append(k.new_id())
	_g.fishing.tell("unhood", [_g.id, ids, Vector3(out.x, 0, out.y) * 1.5 + Vector3.UP * 1.6])
	Sfx.buzz(80)


func left(_dt: float) -> Variant:
	if _over or not is_instance_valid(_g):
		return null
	match _what:
		HUG: return _arm_over(-1.0)
		PULL: return _hold_bow(-1.0) if not _off else null
		TAKE:
			f.other().mood = "reach"
			f.other().near = 0.6
			return _end.global_transform * _grip(f.other())
	return null


func work_at() -> Vector3:
	if _what == DOWN or not is_instance_valid(_g):
		return f.cook.head + f.cook.facing() * Vector3(0, -0.45, -0.7)
	if _what == PULL:
		return _g.global_transform * Vector3(0, 0, -0.75)
	return _end.global_position if _what == TAKE else _g.global_transform * Vector3(0, 0, _at)


func near() -> float:
	return 0.24 if _what == HUG else 0.62 if _what == PULL else FishingRod.upright(f, work_at())


func low() -> float:
	return 0.40 if _what == HUG else 0.12 if _what == PULL else 0.0


## a short click on the kettle only takes it
func end(moved: float, seconds: float) -> void:
	if _what == PULL and not _off and moved < 0.03 and seconds < 0.3 and is_instance_valid(_g):
		_g.fishing.tell("tugs", [_g.id, 0.0, f.cook.peer])
		_what = TAKE
		_t = 0.0
		return
	if _what in [TAKE, DOWN]:
		return
	_over = true
	if is_instance_valid(_g):
		if _what == HUG:
			_g.fishing.tell("hug", [_g.id, f.cook.peer, false])
		elif not _off:
			_g.fishing.tell("tugs", [_g.id, 0.0, f.cook.peer])
			_was = _g
			_until = Time.get_ticks_msec() + int(AGAIN * 1000.0)
	for h in f.cook.hands:
		h.mood = "rest"


func busy() -> bool:
	return not _over and _t < 2.0
