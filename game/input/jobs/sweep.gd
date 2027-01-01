extends HandJob
## Swiping cut pieces up, many at once. With the knife: its flat side goes over the board, and what it passes hops onto it.
## With an empty hand: you take one piece and the ones around it come along; hold on and swipe, and the hand gathers the rest.
## A short press is enough too, or holding still: then it fetches by itself what lies close by. Go on over a pot without letting go, and it all goes in.
##
## On slices the knife can also chop them smaller, see chop.gd: press and stay there a moment and it chops. A swipe or a click sweeps.
##
## With the knife the whole way is one movement: cut.gd and chop.gd go over into this when you push away from the food (go_on). It gathers
## everything in one long stroke, comes along with you, and over a pot it all goes in. A click on a pot does the same by itself.

const MOUSE := 0.62              # metres for a movement as high as the picture
const FINGER := 0.62
const LEAN := 0.20               # the handle is higher than the tip, so that the fingers don't scrape along the board
const FAR := 0.12                # this close to a piece the board belongs to the sweep
const FETCH := 0.14              # a short press fetches what lies this close, and on from there: the whole trail of pieces
const TINY := 0.012              # this close is on it
const HESITATE := 0.17           # seconds in which a press on a slice decides: chop or sweep
const HAND := 0.062              # an empty hand takes what is this close to its middle
const BOARD := 0.30              # a cutting board is there for nothing else: there it is enough to point at it
const INTO := 0.80               # so far from the pot you point at your pieces may lie
const STROKE := 0.062            # the knife goes this far ahead of itself while it gathers by itself: about 1.2 metres a second
const PATIENCE := 0.45           # seconds without another piece, and it is done
const FLING := 0.12              # let go on the way to a pot this close, and it still goes there
const PUSHED := 0.60             # and this close, if you pushed them away right after cutting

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
var _stayed := false             # you only held, and it began to fetch on its own
var _spent := 0.0
var _dwell := 0.0
var _hiss := 0.0
var _touch: Food                 # what the player points at, if it is a food and not the board
var _peel := false               # it was a click on an empty peel: then only peels come along, otherwise none
var _tray: Item                  # the stroke began on this tray: it takes from there, it brings nothing there
var _into: Item                  # everything goes in there afterwards, or null
var _plan: Array[Vector3] = []   # the long stroke through all of them
var _idle := 0.0                 # seconds since it last got one
var _first := true               # it hasn't got any yet: it may be further to the first one
var _ahead_of := Vector3.ZERO    # where you have moved on to while it was still gathering
var _pace := Vector3.ZERO        # which way you move and how fast, metres a second
var _pushed := false             # it began with a push away from the food
var _from := Vector3.ZERO        # there
var _sent := Vector3.ZERO        # and that way, all of it added up
var _waits := 0.0
var _nub: Food                   # the last end of what was cut: nobody wants to fetch that on its own
var _slicer: HandJob             # cut.gd: it knows what I was cutting last


func _heap() -> Heap:
	return f.cook.kitchen.get_node("Cuts").heap


func _husk(o: Food) -> bool:
	return o.traits.get("husk", false)


func title() -> String:
	return "take" if f.hand().held == null else "cut" if _direct and not _heap().loaded(f.hand().held) else "sweep"


func motion() -> String:
	return easiest("side")


func _find_jobs() -> void:
	if _cut == null:
		for j in f.jobs:
			var file := (j.get_script() as Script).resource_path.get_file()
			if file == "chop.gd":
				_cut = j
			elif file == "tip.gd":
				_tip = j
			elif file == "cut.gd":
				_slicer = j


## Are there pieces that belong into this pot? What I have just cut comes first, then what lies nearest to me. One of them, or null
func _for_pot(v: Item) -> Food:
	var h := _heap()
	var best: Food = null
	var least := INF
	for it in f.cook.kitchen.items:
		var o := it as Food
		if o == null or not h.loose(o) or _husk(o) or o.afloat or Heap.takes(v) and Heap.lies_on(o, v):
			continue
		var d := Vector2(o.global_position.x - v.global_position.x, o.global_position.z - v.global_position.z).length()
		if d > INTO + (0.20 if Heap.takes(v) else 0.0) or absf(o.global_position.y - v.global_position.y) > 0.25 or not f._near(o.global_position):
			continue
		d = Vector2(o.global_position.x - f.cook.place.x, o.global_position.z - f.cook.place.y).length()
		if _slicer and o.root == _slicer._root:
			d -= 5.0
		if d < least and f.cook.kitchen.vessel_at(o.global_position, o) == null:
			least = d
			best = o
	return best


## a cutting board under the pointer, and nothing in the other hand that could go there
func _on_board(hit: Dictionary) -> bool:
	var it := hit.collider as Item
	return it != null and it.kind == "board" and f.second() == null


func on_tray() -> bool:
	return true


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
	_into = null
	var full := h.loaded(held)
	var pot: Item = null
	if held.kind == "knife" and not full:                      # a click on a pot, and all you have cut goes in there
		pot = hit.collider as Item
		if pot and Heap.in_hand(pot.inside):
			pot = pot.inside
		if pot == null or not pot.is_vessel() and not Heap.takes(pot):
			pot = f.cook.kitchen.vessel_at(hit.position, held)
		if pot and pot != held and Heap.goal(pot) and f._near(pot.global_position):
			_on = _for_pot(pot)
			if _on:
				_into = pot
				_direct = false
				_aim = _on.global_position
				_touch = null
				return pot
	if _into == null and hit.collider is Item and (Heap.in_hand(hit.collider) or Heap.in_hand(hit.collider.inside)):      # nothing more to fetch for the tray in your other hand
		return null
	var tray := h.tray_at(hit.position) if full else null
	if tray and tray != _tray:                                # what you have goes on there. Unless you are just taking things off it
		return null
	if held.kind != "knife" and not full or f.cook.kitchen.vessel_at(hit.position, held) or ToolRest.meant(hit) and not full:
		return null
	if o and not h.bit(o):                                   # something to cut
		return null
	var best := h.near(hit.position, (BOARD if _on_board(hit) else FAR) if held.kind == "knife" else HAND)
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
		if it is Food and it.holders.is_empty() and it.inside == null and it != _nub and not h.bit(it) and _gap(it) < 0.012:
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
	if _knife() and not _heap().loaded(f.hand().held):         # it waits out of the way, or your arm would lie over all of them. They light up instead
		var first := _on if _into else f.over as Food
		_peel = _touch != null and _husk(_touch)
		_tray = _heap().tray_at(first.global_position) if first else null
		if Engine.get_process_frames() % 10 == 0 or _shine.is_empty() or first and not first in _shine:
			_shine = _trail(first.global_position if first else _aim, FETCH, 0.02) if first else [] as Array[Food]
		_heap().get_parent().glow(_shine.filter(func(o: Variant) -> bool: return is_instance_valid(o)) as Array[Food])
		return null
	_blade = _ahead()
	_at = _aim
	_was = _at
	_feel(0.0)
	return _pose(0.035)


var _shine: Array[Food] = []


# ---------------------------------------------------------------- sweeping

## Another job goes over into this without letting go: the knife turns flat where it is and takes along all of what was cut there
func go_on(from: HandJob, first: Food) -> void:
	var at := Vector3(from._at.x, 0, from._at.z)
	_find_jobs()
	_into = null
	_touch = null
	_direct = false
	f.over = first
	f._job = self
	begin(first, at)
	_pushed = true
	_waits = 0.0
	_from = at
	_sent = from._sent
	_blade = from._blade if from._blade.dot(_ahead()) > 0.3 else _ahead()
	_start_fetching()


func begin(on: Item, at: Vector3) -> void:
	if _into:                                                  # the pot was meant, and the pieces lie somewhere else
		at = _on.global_position
	else:
		_on = on as Food
	_plan.clear()
	_nub = null
	_pushed = false
	_ahead_of = Vector3.ZERO
	_pace = Vector3.ZERO
	_bare = f.hand().held == null
	_blade = _ahead()
	_t = 0.0
	_moved = 0.0
	_fetch = false
	_stayed = false
	_spent = 0.0
	_dwell = 0.0
	_aim = at
	_at = at
	_was = at
	_want = at
	_peel = _husk(_on) and (_bare or _touch == _on or not _heap().any_near(at, FAR, false))
	_feel(0.0)
	_tray = _heap().tray_at(Vector3(_at.x, _high, _at.z))
	_state = SWEEP
	if _bare:
		_state = REACH
		f._spot = at
		f._choose_grip(f.hand(), on)
		_grip = f.hand().grip
	elif _direct and not _heap().loaded(f.hand().held):
		_state = DECIDE
	elif _into:
		_start_fetching()


func work_at() -> Vector3:
	return Vector3(_at.x, _high + 0.02, _at.z)


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	_moved += drag.length()
	var go := f.cook.facing() * Vector3(drag.x, 0, drag.y) * (FINGER if f.by_finger else MOUSE)
	_pace = _pace.lerp(go / maxf(dt, 0.001), 1.0 - exp(-dt * 12.0))
	if _pushed:
		_sent += go
	if _fetch:                                                 # it is busy: it comes after you when it has them
		_ahead_of = (_ahead_of + go).limit_length(0.7)
	else:
		_want += go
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
	if not _stayed and helped() and not _fetch and not _pushed and f.grip and f._still > FlatHands.WAITS and _moved < 0.06:      # you only hold: it fetches what lies there by itself, as after a click
		_stayed = true
		if _bare:
			_fetch_bare()
		else:
			_start_fetching()
	var k := f.cook.kitchen
	var it := f.hand().held
	var heap := _heap()
	var tick := minf(dt, 0.1)                                 # one long stutter must not make it give up on the last slice
	_spent += tick
	var low := it.global_position.distance_to(_pose(0.0).origin) < 0.06 or _spent > (0.40 if _into else 0.25)
	if _fetch and low:
		_idle += tick
		_go_and_fetch(heap)
		if not _fetch and _into and heap.loaded(it):
			return _tip_into(_into)
	elif _pushed and not _fetch and heap.loaded(it) and _pace.length() < 0.05 and _t > 0.5:      # pushed, and you wait with the button down: it goes on by itself
		_waits += tick
		if _waits > 0.25:
			_pushed = false
			var there := _sent_to()
			if there:
				return _tip_into(there)
	elif not _fetch and _ahead_of != Vector3.ZERO:             # after you
		var some := _ahead_of.limit_length(maxf(1.5 * dt, _ahead_of.length() * (1.0 - exp(-9.0 * dt))))
		_ahead_of -= some
		_want += some
		if _ahead_of.length() < 0.001:
			_ahead_of = Vector3.ZERO
	_was = _at
	_want = _at + (_want - _at).limit_length(0.14)
	var step := (_want - _at) * (1.0 - exp(-20.0 * dt))
	_at += Vector3(step.x, 0, step.z).limit_length(1.6 * dt)
	var v := k.vessel_at(Vector3(_at.x, k.top_at(Vector2(_at.x, _at.z)) + 0.3, _at.z), it)
	var on := v if v else _tray_at(_at)
	if on and (Heap.pot(on) or on != v) and heap.loaded(it) and _tip:                        # on over the pot without letting go: in with it
		_dwell += dt
		if _dwell > 0.10:
			return _tip_into(on)
	else:
		_dwell = 0.0
	_feel(dt)
	if v:
		_clear = maxf(_clear, k.rim_of(v) - _high + 0.03)
	# down on the board: what it passes hops on
	if low and on == null:
		var got := 0
		for o in k.items.duplicate():
			if o is Food and _husk(o) != _peel:
				if _husk(o) and absf(o.global_position.y - _high) < 0.12:
					_shove(o, dt)
				continue
			if o is Food and absf(o.global_position.y - _high) < 0.16 and _gap(o) < (0.045 if o.ops else 0.004 if _knife() else 0.012) and _takes(o) and k.vessel_at(o.global_position, o) == null:
				if heap.add(it, o):
					got += 1
					if got >= 4:
						break
		if got:
			_idle = 0.0
			_first = false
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


## the tray under the knife or the hand that things can be laid on now, or null. Not the one they are just taken from
func _tray_at(p: Vector3) -> Item:
	var t := _heap().tray_at(Vector3(p.x, _high, p.z))
	return t if t != _tray else null


func _tip_into(v: Item) -> Transform3D:
	_into = null
	_fetch = false
	f._job = _tip
	f.over = v
	_tip.begin(v, v.global_position)
	_tip.whole = true
	return _tip.frame(0.0, Vector2.ZERO)


## Little is left of the vegetable these slices are from, a quarter of them at most: that goes along
func _find_nub() -> void:
	_nub = null
	if _bare or not is_instance_valid(_on):
		return
	var h := _heap()
	var much := 0.0
	var end: Food = null
	for it in f.cook.kitchen.items:
		var o := it as Food
		if o and o.root == _on.root and Vector2(o.global_position.x - _at.x, o.global_position.z - _at.z).length() < BOARD:
			if h.stub(o) and not h.loose(o):
				end = o
			elif h.loose(o):
				much += o.volume()
	if end and end.volume() * 3.0 < much:
		_nub = end


func _takes(o: Food) -> bool:
	if not (_heap().loose(o) or o == _nub and _heap().stub(o)):
		return false
	var on := _heap().tray_at(o.global_position)              # what lies on a tray already stays there
	return on == null or on == _tray


func _fetch_bare() -> void:
	_fetch = true
	_first = true
	_spent = 0.0
	_idle = 0.0


func _start_fetching() -> void:
	_find_nub()
	_state = SWEEP
	_fetch = true
	_first = true
	_spent = 0.0
	_idle = 0.0
	_plan_stroke()


## all pieces that lie there one next to the other
func _trail(at: Vector3, gap: float, more: float) -> Array[Food]:
	var out: Array[Food] = []
	var h := _heap()
	var rest: Array[Food] = []
	for o in f.cook.kitchen.items:
		if o is Food and absf(o.global_position.y - at.y) < 0.12 and _husk(o) == _peel and _takes(o) and f.cook.kitchen.vessel_at(o.global_position, o) == null:
			rest.append(o)
	var ask: Array[Vector3] = [at]
	var first := more
	while ask and rest:
		var p: Vector3 = ask.pop_back()
		for k in range(rest.size() - 1, -1, -1):
			var o := rest[k]
			if Vector2(o.global_position.x - p.x, o.global_position.z - p.z).length() < gap + first + (o.reach() - 0.025) * 0.6:
				out.append(o)
				ask.append(o.global_position)
				rest.remove_at(k)
		first = 0.0
	return out


## One stroke through all of them, from the nearer end to the other one. What is left then is fetched one by one
func _plan_stroke() -> void:
	_plan.clear()
	if _bare:
		return
	var all := _trail(Vector3(_at.x, _high, _at.z), FETCH, BOARD - FETCH if _into == null else 0.02)
	if all.size() < 3:
		return
	var n := _blade.cross(Vector3.UP)
	var a := Vector2(INF, -INF)
	var b := Vector2(INF, -INF)
	for o in all:
		var d := o.global_position - _at
		a = Vector2(minf(a.x, d.dot(n)), maxf(a.y, d.dot(n)))
		b = Vector2(minf(b.x, d.dot(_blade)), maxf(b.y, d.dot(_blade)))
	var half: float = f.hand().held.card.solid[0].half.z
	var ends: Array[Vector3]
	if a.y - a.x > b.y - b.x - half * 1.4:                     # sideways, with the whole length of the blade
		var m := _blade * (b.x + b.y) * 0.5
		ends = [n * a.x + m, n * a.y + m]
	else:                                                      # or ahead, along a row that lies as the blade does
		var m := n * (a.x + a.y) * 0.5
		ends = [_blade * b.x + m, _blade * b.y + m]
	if ends[1].length() < ends[0].length():
		ends.reverse()
	_plan = [_at + ends[0], _at + ends[1]]


func _go_and_fetch(heap: Heap) -> void:
	if heap.is_full(f.hand().held) or _idle > PATIENCE + 0.3 * float(_first) or _spent > 4.0:
		_fetch = false
		return
	while _plan:
		var d := _plan[0] - _at
		d.y = 0.0
		if d.length() > 0.014:
			_want = _at + d.limit_length(STROKE)
			return
		_plan.remove_at(0)
	var best: Food = null
	var near := INF
	for o in f.cook.kitchen.items:
		if o is Food and absf(o.global_position.y - _high) < 0.12 and _husk(o) == _peel:
			var d := Vector2(o.global_position.x - _at.x, o.global_position.z - _at.z).length()
			if d < near and d < (BOARD if _first else FETCH) + (o.reach() - 0.025) * 0.6 and _takes(o) and f.cook.kitchen.vessel_at(o.global_position, o) == null:
				near = d
				best = o
	if best == null:
		_fetch = false
		return
	var to := best.global_position - _at
	to.y = 0.0
	_want = _at + (to if _bare else to.normalized() * clampf(to.length(), 0.045, STROKE) if to.length() > 0.001 else to)


## a short press is not over until it has what it came for
func busy() -> bool:
	return _state == REACH and _spent < 1.0 and _t < 0.6 or _fetch and f.hand().held != null


func end(_m: float, seconds: float) -> void:
	if _state == DECIDE:                                       # a click on the slices: up with them
		_state = SWEEP
	if _pushed and _t < 1.2 and _knife() and _into == null:    # one push and let go: off to the pot with all of it
		var there := _sent_to()
		if there and _fetch:
			_into = there
		elif there and _heap().loaded(f.hand().held):
			_tip_into(there)
			return
	_pushed = false
	if _fetch:
		if _knife() and _into == null and _ahead_of.length() > 0.08:      # pushed towards a pot and let go before it had them all: it brings them there
			_into = pot_that_way(_at, _ahead_of, _ahead_of.length() + FLING)
		return
	var it := f.hand().held
	if seconds < 0.30 and _moved < 0.05:
		if _bare:
			_fetch_bare()
		else:
			_start_fetching()
	elif it and _heap().loaded(it) and _pace.length() > 0.15:   # let go on the way to a pot: it still gets there
		var v := pot_that_way(_at, _pace, FLING)
		if v:
			_tip_into(v)
			return
	if it and _knife() and _heap().loaded(it) and _trail(Vector3(_at.x, _high, _at.z), FETCH, 0.0):      # a swipe that missed some: it brings the rest by itself
		_start_fetching()


## the pot a push was meant for, seen from where it began. Only roughly that way is enough, and the one you used last comes first
func _sent_to() -> Item:
	var best: Item = null
	var least := INF
	var way := Vector2(_sent.x, _sent.z)
	if way.length() < 0.02:
		return null
	for v in f.cook.kitchen.items:
		if Heap.goal(v) and v != _tray and f._near(v.global_position):
			var d := Vector2(v.global_position.x - _from.x, v.global_position.z - _from.z)
			var off := absf(d.angle_to(way))
			if d.length() - v.round_part() < PUSHED and off < 1.1:
				var cost := d.length() * (1.0 + off) * (0.6 if _heap().just_used(v) else 1.0)
				if cost < least:
					least = cost
					best = v
	return best


## the pot you are moving to, no further off than this, or null
func pot_that_way(from: Vector3, way: Vector3, far: float) -> Item:
	var best: Item = null
	var least := INF
	var go := Vector2(way.x, way.z).normalized()
	for v in f.cook.kitchen.items:
		if Heap.goal(v) and v != _tray and f._near(v.global_position):
			var d := Vector2(v.global_position.x - from.x, v.global_position.z - from.z)
			var off := absf(d.angle_to(go))
			if d.length() - v.round_part() < far and off < 0.6 + atan(v.round_part() / maxf(d.length(), 0.01)):
				var cost := d.length() * (1.0 + off)
				if cost < least:
					least = cost
					best = v
	return best
