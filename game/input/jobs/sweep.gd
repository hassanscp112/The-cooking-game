extends HandJob
## Swiping cut pieces up, many at once. With the knife: its flat side goes over the board, and what it passes hops onto it.
## With an empty hand: you take one piece and the ones around it come along; hold on and swipe, and the hand gathers the rest.
## A short press is enough too: then it fetches by itself what lies close by. Go on over a pot without letting go, and it all goes in.
##
## On slices the knife can also chop them smaller, see chop.gd: press and stay there a moment and it chops. A swipe or a click sweeps.

const MOUSE := 0.62              # metres for a movement as high as the picture
const FINGER := 0.62
const LEAN := 0.20               # the handle is higher than the tip, so that the fingers don't scrape along the board
const FAR := 0.12                # this close to a piece the board belongs to the sweep
const FETCH := 0.14              # a short press fetches what lies this close, and on from there: the whole trail of pieces
const TINY := 0.012              # this close is on it
const HESITATE := 0.17           # seconds in which a press on a slice decides: chop or sweep
const HAND := 0.062              # an empty hand takes what is this close to its middle

enum { DECIDE, REACH, SWEEP }

var _cut: HandJob                # the knife's other job: chop.gd
var _tip: HandJob                # what comes after this
var _on: Food
var _aim := Vector3.ZERO
var _direct := false             # right on a piece, not beside it
var _state := SWEEP
var _t := 0.0
var _bare := false
var _grip := Transform3D()
var _moved := 0.0
var _at := Vector3.ZERO          # on the board under the middle of the blade, or of the hand
var _want := Vector3.ZERO
var _was := Vector3.ZERO
var _blade := Vector3.FORWARD
var _high := 1.0                 # height of the ground there
var _clear := 0.0                # and how high above it something stands in the way
var _fetch := false              # short press: it goes on by itself
var _spent := 0.0
var _dwell := 0.0
var _hiss := 0.0
var _touch: Food                 # what the player points at, if it is a food and not the board
var _peel := false               # it was a click on an empty peel: then only peels come along, otherwise none


func _heap() -> Heap:
	return f.cook.kitchen.get_node("Cuts").heap


func _husk(o: Food) -> bool:
	return o.traits.get("husk", false)


func title() -> String:
	return "take" if f.hand().held == null else "cut" if _direct and not _heap().loaded(f.hand().held) else "sweep"


func motion() -> String:
	return "side"


func _find_jobs() -> void:
	if _cut == null:
		for j in f.jobs:
			var file := (j.get_script() as Script).resource_path.get_file()
			if file == "chop.gd":
				_cut = j
			elif file == "tip.gd":
				_tip = j


func fits(held: Item, hit: Dictionary) -> Item:
	if hit.is_empty() or not f.cook.kitchen.has_node("Cuts"):
		return null
	_find_jobs()
	var h := _heap()
	var o := hit.collider as Food
	if held == null:
		if o == null or not h.loose(o) or f.cook.kitchen.vessel_at(o.global_position, o):
			return null
		_direct = true
		_aim = hit.position
		return o
	if held.kind != "knife" and not h.loaded(held) or f.cook.kitchen.vessel_at(hit.position, held):
		return null
	var full := h.loaded(held)
	if o and not h.bit(o):                                   # something to cut
		return null
	var best := h.near(hit.position, FAR if held.kind == "knife" else HAND)
	if best == null:
		return null
	_touch = o
	if o and _husk(o):
		best = o
	_direct = o != null or h.near(hit.position, TINY) != null
	if _direct and not full:
		best = o if o else h.near(hit.position, TINY)
		if not h.slice(best):
			if o and not h.whole(o):                           # a thick piece: that is for the blade
				return null
			_direct = false                                    # but beside it, on the board, the knife sweeps
	_aim = hit.position
	return best


# ---------------------------------------------------------------- how the knife lies

## with its flat side on the board, the tip a little lower than the handle
static func flat_knife(knife: Item, blade: Vector3, lean: float, at: Vector3) -> Transform3D:
	var z := -(blade * cos(lean) + Vector3.DOWN * sin(lean))
	var x := (Vector3.UP - z * z.y).normalized()
	var b := Basis(x, z.cross(x), z)
	return Transform3D(b, at - b * (knife.card.solid[0].box as Vector3))


func _knife() -> bool:
	return f.hand().held != null and f.hand().held.kind == "knife"


func _ahead() -> Vector3:
	return (f.cook.facing() * Vector3(-0.42, 0, -1.0)).normalized()


func _pose(up: float) -> Transform3D:
	var it := f.hand().held
	if _knife():
		var half: float = it.card.solid[0].half.z
		return flat_knife(it, _blade, LEAN, Vector3(_at.x, _high + _clear + up + sin(LEAN) * half + 0.006, _at.z))
	var p := Vector3(_at.x, _high + _clear + up + 0.055, _at.z)
	return Transform3D(f._turned(p, false), p)


## the board there, and how high what is no loose piece stands in the way
func _feel(dt: float) -> void:
	var k := f.cook.kitchen
	var but: Array[RID] = []
	for it in k.items:
		if it is Food or it.holders or it.inside:
			but.append(it.get_rid())
	var top := k.top_at(Vector2(_at.x, _at.z))
	var hit := f.cook.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(_at.x, top + 0.35, _at.z), Vector3(_at.x, top - 0.02, _at.z), 1 | Item.LAYER, but))
	var high: float = hit.position.y if hit else top
	var clear := 0.0
	var h := _heap()
	for it in k.items:
		if it is Food and it.holders.is_empty() and it.inside == null and not h.bit(it) and _gap(it) < 0.012:
			clear = maxf(clear, it.top() - high + 0.004)
	_high = lerpf(_high, high, 1.0 - exp(-30.0 * dt)) if dt > 0.0 else high
	_clear = lerpf(_clear, clear, 1.0 - exp(-(22.0 if clear > _clear else 9.0) * dt)) if dt > 0.0 else 0.0


## how far a piece is from what sweeps, seen from above; 0: it is over it
func _gap(o: Item) -> float:
	var r: float = o.reach() * 0.62 if o is Food else o.wide()
	var best := INF
	for p: Vector3 in [_at, _was.lerp(_at, 0.5)]:             # also what it passed since the last frame
		var d := o.global_position - p
		d.y = 0.0
		if not _knife():
			best = minf(best, d.length() - 0.045 - r)
			continue
		var s: Vector3 = f.hand().held.card.solid[0].half
		var along := maxf(0.0, absf(d.dot(_blade)) - s.z)
		var across := maxf(0.0, absf(d.dot(_blade.cross(Vector3.UP))) - s.y)
		best = minf(best, Vector2(along, across).length() - r)
	return best


# ---------------------------------------------------------------- waiting

func hover(dt: float) -> Variant:
	if f.hand().held == null:
		return null
	if _direct and not _heap().loaded(f.hand().held):
		return _cut.hover(dt)
	_blade = _ahead()
	_at = _aim
	_was = _at
	_feel(0.0)
	return _pose(0.035)


# ---------------------------------------------------------------- sweeping

func begin(on: Item, at: Vector3) -> void:
	_on = on as Food
	_bare = f.hand().held == null
	_blade = _ahead()
	_t = 0.0
	_moved = 0.0
	_fetch = false
	_spent = 0.0
	_dwell = 0.0
	_aim = at
	_at = at
	_was = at
	_want = at
	_peel = _husk(_on) and (_bare or _touch == _on or not _heap().any_near(at, FAR, false))
	_feel(0.0)
	_state = SWEEP
	if _bare:
		_state = REACH
		f._spot = at
		f._choose_grip(f.hand(), on)
		_grip = f.hand().grip
	elif _direct and not _heap().loaded(f.hand().held):
		_state = DECIDE


func work_at() -> Vector3:
	return Vector3(_at.x, _high + 0.02, _at.z)


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	_moved += drag.length()
	_want += f.cook.facing() * Vector3(drag.x, 0, drag.y) * (FINGER if f.by_finger else MOUSE)
	_want = f.cook.kitchen.table_at(Vector2(_at.x, _at.z)).keep(_want, 0.03)
	if _state == DECIDE:
		if _moved > 0.03:
			_state = SWEEP
		elif _t > HESITATE:
			return _chop().frame(dt, Vector2.ZERO)
		else:
			f.over = _on
			return _cut.hover(dt)
	if _state == REACH:
		return _reach(dt)
	if f.hand().held == null:                                 # somebody took it
		return f.hand().aim
	return _sweep(dt)


## held still on a slice: all of them are chopped smaller
func _chop() -> HandJob:
	f._job = _cut
	_cut.begin(_on, _aim)
	return _cut


## the empty hand goes to the piece, takes it, and turns over
func _reach(dt: float) -> Transform3D:
	var h := f.hand()
	if not is_instance_valid(_on) or _on.holders or _on.inside:
		_spent = 9.0
		return h.aim
	var there := _on.global_transform * _grip
	var close := h.aim.origin.distance_to(there.origin)
	h.mood = "reach"
	h.reach_to = _on
	h.near = smoothstep(0.12, 0.015, close)
	if close > 0.014 and _t < 0.34:
		return there
	var p := _on.global_position
	h.reach_to = null
	f.cook.kitchen.grab(h, _on, _grip)
	h.squeeze = 1.0
	_state = SWEEP
	_at = Vector3(p.x, 0, p.z)
	_was = _at
	_want += _at - _aim
	_spent = 0.0
	return _sweep(dt)


func _sweep(dt: float) -> Transform3D:
	var k := f.cook.kitchen
	var it := f.hand().held
	var heap := _heap()
	_spent += minf(dt, 0.1)                                   # one long stutter must not make it give up on the last slice
	if _fetch:
		_go_and_fetch(heap)
	_was = _at
	_want = _at + (_want - _at).limit_length(0.14)
	var step := (_want - _at) * (1.0 - exp(-20.0 * dt))
	_at += Vector3(step.x, 0, step.z).limit_length(1.6 * dt)
	var v := k.vessel_at(Vector3(_at.x, k.top_at(Vector2(_at.x, _at.z)) + 0.3, _at.z), it)
	if v and heap.loaded(it) and _tip:                        # on over the pot without letting go: in with it
		_dwell += dt
		if _dwell > 0.16:
			f._job = _tip
			f.over = v
			_tip.begin(v, v.global_position)
			return _tip.frame(dt, Vector2.ZERO)
	else:
		_dwell = 0.0
	_feel(dt)
	if v:
		_clear = maxf(_clear, k.rim_of(v) - _high + 0.03)
	# down on the board: what it passes hops on
	var low := it.global_position.distance_to(_pose(0.0).origin) < 0.06 or _spent > 0.25
	if low and v == null:
		var got := 0
		for o in k.items.duplicate():
			if o is Food and _husk(o) != _peel:
				if _husk(o) and absf(o.global_position.y - _high) < 0.12:
					_shove(o, dt)
				continue
			if o is Food and absf(o.global_position.y - _high) < 0.16 and _gap(o) < (0.045 if o.ops else 0.004 if _knife() else 0.012) and heap.loose(o) and k.vessel_at(o.global_position, o) == null:
				if heap.add(it, o):
					got += 1
					if got >= 4:
						break
		if got:
			Sfx.buzz(8)
	if _knife() and _clear < 0.01 and it.piled:
		_hiss -= dt
		if _hiss <= 0.0 and (_at - _was).length() > 0.25 * dt:
			_hiss = 0.34
			Sfx.play("slide", Vector3(_at.x, _high, _at.z), clampf((_at - _was).length() / dt * 0.5, 0.12, 0.4), 1.15)
	return _pose(0.0)


## an empty peel in the way isn't taken along, it gets pushed aside: ahead by the tip, or along by the side of the blade
func _shove(o: Food, dt: float) -> void:
	var heap := _heap()
	if _gap(o) > 0.006 or not heap.loose(o) or f.cook.kitchen.vessel_at(o.global_position, o):
		return
	var d := o.global_position - _at
	d.y = 0.0
	var go := (_at - _was) / maxf(dt, 0.001)
	go.y = 0.0
	var ahead := d.dot(_blade) > 0.05 if _knife() else false
	go = _blade * maxf(0.30, go.dot(_blade)) if ahead or go.length() < 0.05 else go.normalized() * maxf(0.30, go.length())
	f.cook.kitchen.claim(o)
	o.sleeping = false
	o.linear_velocity = Vector3(go.x, minf(o.linear_velocity.y, 0.0), go.z).limit_length(1.2)


## the nearest piece that is left, from one to the next
func _go_and_fetch(heap: Heap) -> void:
	var best: Food = null
	var near := INF
	for o in f.cook.kitchen.items:
		if o is Food and absf(o.global_position.y - _high) < 0.12 and _husk(o) == _peel:
			var d := Vector2(o.global_position.x - _at.x, o.global_position.z - _at.z).length()
			if d < near and d < FETCH + (o.reach() - 0.025) * 0.6 and heap.loose(o) and f.cook.kitchen.vessel_at(o.global_position, o) == null:
				near = d
				best = o
	if best == null or _spent > 1.4 or heap.is_full(f.hand().held):
		_fetch = false
		return
	_want = Vector3(best.global_position.x, 0, best.global_position.z)


## a short press is not over until it has what it came for
func busy() -> bool:
	return _state == REACH and _spent < 1.0 and _t < 0.6 or _fetch and f.hand().held != null


func end(_m: float, seconds: float) -> void:
	if _state == DECIDE:                                       # a click on the slices: up with them
		_state = SWEEP
	if seconds < 0.30 and _moved < 0.05:
		_fetch = true
		_spent = 0.0
