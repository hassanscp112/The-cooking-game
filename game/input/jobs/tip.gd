extends HandJob
## What you gathered goes where you point, all of it with one press. It slides off the knife over its edge, a hand turns over,
## and a whole cutting board leans until everything on it has slid into the pot. On the table the pile is laid down.
## A short press does all of it; if you keep pressing and let go, the rest stays.
## Onto a tray it all goes the same way: together, where you point, or where there is most room when a push of the knife meant the tray.

const SLOW := 0.15               # metres a second at most, while you keep a tray tilted
const SLOW_LEAN := 0.26
const RIM := 0.10                # this high over the rim: the fall is worth seeing

var _v: Item                     # the pot, or null: the table
var _spot := Vector3.ZERO
var _aim := Vector3.ZERO
var _t := 0.0
var _done := true
var _lean := 0.0
var _slid := 0.0
var _rest := 0.0
var _left := 0                   # so many are still on what is tipped, and how long nothing has fallen off, seconds
var _stuck := 0.0
var _from := {}                  # number of a piece -> [where it sat, how long it still sticks]
var _order: Array[Item] = []     # a hand: who falls first
var _all := 1.0
var _blade := Vector3.FORWARD
var _rng := RandomNumberGenerator.new()
var _pressed := false            # the button is still down
var _aside := NAN                # through the handle of the pot on the tripod, so far to the side. NAN: over its far side, as over any other pot
var whole := false               # it goes on to the end, however long you have been pressing


func _heap() -> Heap:
	return f.cook.kitchen.get_node("Cuts").heap


func title() -> String:
	return "tip" if _v else "lay"


func _board(it: Item) -> bool:
	return it.card.has("tray") and it.cargo and (not it.card.has("takes") or _food_on(it)) and not it.cargo.any(func(o: Item) -> bool: return o.is_vessel())      # nobody tips a tray of full glasses, or soup and onions together


static func _food_on(it: Item) -> bool:                      # else there is nothing to tip: a knife stays on the tray
	return it.cargo.any(func(o: Item) -> bool: return o is Food or not it.card.has("takes"))


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or not f.cook.kitchen.has_node("Cuts"):
		return null
	var full := _heap().loaded(held)
	if not full and not _board(held) or hit.is_empty():
		return null
	var it := hit.collider as Item
	var v: Item = it if it and it.is_vessel() else f.cook.kitchen.vessel_at(hit.position, held)
	if v and v != held and v.round_part() > 0.05:
		if v.round_part() < 0.06:                                # a kettle: nothing falls in there
			return null
		_v = v
		return v
	var tray := _heap().tray_at(hit.position)
	if tray and tray != held and (full or tray.kind != held.kind):
		_v = tray
		_aim = hit.position
		return tray
	if not full or (hit.normal as Vector3).y < 0.5 and it == null or f.cook.kitchen.table_gap(Vector2(hit.position.x, hit.position.z)) > 0.0:
		return null
	_v = null
	_aim = hit.position
	return held


# ---------------------------------------------------------------- over the pot

func _flat() -> bool:
	return _v != null and Heap.takes(_v)


## Where a heap has room on the tray, as near as can be to `at`; Vector3.INF: where there is most
func _room_on(tray: Item, at: Vector3) -> Vector3:
	var t: Vector3 = tray.card.tray
	var inv := tray.global_transform.affine_inverse()
	var half := Vector2(t.x, t.z) - Vector2.ONE * 0.075
	var all: Array[Vector2] = []
	for o in f.cook.kitchen.items:
		if o != tray and o != f.hand().held and o.inside == null and Heap.lies_on(o, tray):
			var q := inv * o.global_position
			all.append(Vector2(q.x, q.z))
	var want := inv * at if at.is_finite() else Vector3.ZERO
	var best := Vector2(want.x, want.z).clamp(-half, half)
	if not at.is_finite() and all:
		var most := -INF
		for i in 25:
			var c := Vector2(i % 5 - 2, i / 5 - 2) * 0.5 * half
			var free := INF
			for q in all:
				free = minf(free, c.distance_to(q))
			free = minf(free, 0.16) - c.length() * 0.05
			if free > most:
				most = free
				best = c
	return tray.global_transform * Vector3(best.x, t.y, best.y)


func _middle() -> Vector3:
	if _flat():
		return _spot
	return Vector3(_v.global_position.x, f.cook.kitchen.rim_of(_v), _v.global_position.z) if _v else _spot


func _pose() -> Transform3D:
	var it := f.hand().held
	var c := _middle()
	if it.kind == "knife":                                    # across the pot from your side, and it rolls over its edge towards you
		var nose := 0.10 + 0.12 * minf(1.0, _lean)
		var z := -(_blade * cos(nose) + Vector3.DOWN * sin(nose))
		var up := (Vector3.UP - z * z.y).normalized().rotated(-z, _lean)
		var b := Basis(up, z.cross(up), z)
		var right := _blade.cross(Vector3.UP)
		return Transform3D(b, c + Vector3.UP * ((RIM if _v and not _flat() else 0.05) + 0.05 * minf(1.0, _lean)) - right * 0.035 * minf(1.0, _lean) - b * (it.card.solid[0].box as Vector3))
	if it.card.has("two"):
		return _over_near_edge(it) if is_nan(_aside) else _through_its_handle(it)
	var p := c + Vector3.UP * (RIM + 0.03 if _v and not _flat() else 0.085)
	p += f.cook.facing().x * 0.04
	var level := f._turned(p, false)
	var axis := (level * f.hand().use.basis.z)
	axis = Vector3(axis.x, 0, axis.z).normalized()
	return Transform3D(Basis(axis, _lean) * level, p)


## The board is held over the far side of the pot and leans towards you, so you see everything slide down and fall in.
## Leaning away from you, its back would hide all of it
func _over_near_edge(it: Item) -> Transform3D:
	var to := f.cook.facing().z
	var level := f._turned(_middle(), true)
	var hands := f.hand().use.origin - f.other().use.origin      # the edge between your hands: a tray may be held at its ends or at its sides
	var edge := level.z if it.card.has("ends") and absf(hands.x) > absf(hands.z) else level.x
	edge = edge if edge.dot(to) > 0.0 else -edge
	level = Basis(Vector3.UP, edge.signed_angle_to(to, Vector3.UP) * 0.7) * level      # its long edge almost straight in front of you
	var lean := 0.25 + _lean
	var b := Basis(Vector3.UP.cross(to).normalized(), lean) * level
	var half: Vector3 = it.card.tray
	var lip := absf(to.dot(level.x)) * half.x + absf(to.dot(level.z)) * half.z
	var back := 0.05 if _flat() else _v.round_part() * 0.25      # behind the bow a big pot hangs from
	var t := Transform3D(b, _middle() + Vector3.UP * 0.05 - to * back - b * (level.inverse() * to * lip + Vector3.UP * half.y))
	return f.nearer_to_you(it, t) if _v and _v.card.has("hangs") else t      # the tripod's back pole


## The narrow side of the tray goes through the handle the pot hangs from. Its near edge stays over the pot before the handle, and so do both arms
func _through_its_handle(it: Item) -> Transform3D:
	var g := f.gate(_v)
	var s := signf(f.hand().use.origin.z * f.hand().side)
	var level := Basis(-s * g.basis.z, Vector3.UP, s * g.basis.x)
	var b := Basis(g.basis.x, 0.12 + _lean) * level
	return Transform3D(b, g * Vector3(_aside, 0.055, 0.020) - b * Vector3(-s * (it.card.tray as Vector3).x, (it.card.tray as Vector3).y, 0))


## for that both hands go under it. Is it held at its handles, then it turns on them
func _bear(it: Item) -> void:
	var r := f.hand() if f.hand().side > 0.0 else f.other()
	var ends := absf(r.use.origin.x) > absf(r.use.origin.z)
	var s := 1.0 if ends else signf(r.use.origin.z)
	var g := f.gate(_v)
	var me := g.affine_inverse() * f.cook.head
	var turn := 0.0 if _aside * me.x < 0.0 else clampf(atan2(me.x, me.z), -0.5, 0.5)      # where you stand: the arms come from there, but not over the ladle
	var back := Vector3(-s * cos(turn), 0, s * sin(turn))
	var grips: Array[Transform3D] = []
	for h in f.cook.hands:
		grips.append(Grips.borne(it.card, Vector3(0, 0, s * h.side), Vector3(-s, 0, 0), back))
	f.bear(it, grips, 0.45 if ends else 0.30, ends)


func _set_out() -> void:
	_blade = (f.cook.facing() * Vector3(-0.90, 0, -0.45)).normalized()


func hover(_dt: float) -> Variant:
	if _v == null:
		return null
	_lean = 0.0
	if _flat():
		_spot = _room_on(_v, _aim)
	_set_out()
	var it := f.hand().held
	_aside = f.gate_free(_v, not is_nan(_aside)) if it and it.card.has("ends") and f.other().held == it else NAN
	if not is_nan(_aside) and not f.bears(it):
		_bear(it)
	if f.hand().held and f.hand().held.card.has("two"):      # only the button pours, never the way there
		for o in f.hand().held.cargo:
			o._slide = 0.0
	return _pose()


# ---------------------------------------------------------------- tipping

func begin(on: Item, at: Vector3) -> void:
	_v = on if on != f.hand().held else null
	_spot = _aim if _v == null else _room_on(_v, Vector3.INF if at == _v.global_position else at) if _flat() else at
	if _v:
		_heap().used(_v)
	_t = 0.0
	whole = false
	_pressed = true
	_done = false
	_lean = 0.0
	_slid = 0.0
	_rest = 0.0
	_left = 100000
	_stuck = 0.0
	_from.clear()
	_order.clear()
	_set_out()
	var it := f.hand().held
	_all = maxf(1.0, it.cargo.size())
	if _heap().loaded(it):
		_order.assign(it.cargo)
		var side := it.global_basis.inverse() * f.cook.facing().x
		_order.sort_custom(func(a: Item, b: Item) -> bool: return a.seat.origin.y - a.seat.origin.dot(side) > b.seat.origin.y - b.seat.origin.dot(side))
		if it.kind == "knife":                                 # the edge is the low side, and what lies on top goes first
			_order.sort_custom(func(a: Item, b: Item) -> bool: return a.seat.origin.x - a.seat.origin.y > b.seat.origin.x - b.seat.origin.y)
		var last := 0.20 + 0.40 * _all / Heap.MOST
		for i in _order.size():
			_from[_order[i].id] = [_order[i].seat, last * i / _all + _rng.randf() * 0.05]


func work_at() -> Vector3:
	return _middle() + Vector3.UP * (0.02 if _v else 0.0)


func frame(dt: float, drag: Vector2) -> Transform3D:
	var it := f.hand().held
	if it == null:
		_done = true
		return f.hand().aim
	_t += dt
	var there := it.global_position.distance_to(_pose().origin) < 0.07 or _t > (0.45 if is_nan(_aside) else 1.6)      # through the handle it takes the long way
	if _done:
		_lean = move_toward(_lean, 0.0, dt * 5.0)
		if it.card.has("two"):                                # what was sliding stops at once, it doesn't fall in afterwards
			for o in it.cargo:
				o._slide = 0.0
	elif it.card.has("two"):
		if there or _lean > 0.0:
			if it.card.has("takes") and _pressed and not whole:      # as long as you press, heap after heap, slowly enough to stop in between. A click does it at once
				_lean = lerpf(_lean, SLOW_LEAN + (0.0 if is_nan(_aside) else 0.13), 1.0 - exp(-8.0 * dt))
				for o in it.cargo:
					o._slide = minf(o._slide, SLOW)
			else:
				_lean = minf(1.12 if is_nan(_aside) else 0.63, _lean + dt * (1.5 + maxf(0.0, drag.y) * 10.0))
		if not _food_on(it):
			_rest += dt                                        # it stays up there until you have seen them fall in
		if it.cargo.size() < _left:
			_left = it.cargo.size()
			_stuck = 0.0
		_stuck += dt
		if _rest > 0.55 or _t > 3.0 and _stuck > 0.8:
			_done = true
	elif there or _lean > 0.0:
		if it.kind == "knife":
			_off_the_blade(it, dt)
		else:
			_out_of_the_hand(it, dt)
			if f.hand().held == null:
				return f.hand().aim
	return _pose()


## it leans, and they slide down over its edge: the ones on top first, the whole length of the blade
func _off_the_blade(it: Item, dt: float) -> void:
	if _lean == 0.0:
		Sfx.play("scrape", it.global_position, 0.35, 1.2)
	_lean = minf(1.35, _lean + dt * 5.5)
	if _lean > 0.45:
		_slid += dt
	var edge: float = (it.card.solid[0].box as Vector3).y - (it.card.solid[0].half as Vector3).y
	for o: Item in it.cargo.duplicate():
		if not _from.has(o.id):
			_from[o.id] = [o.seat, 0.0]
		var from: Array = _from[o.id]
		var t := maxf(0.0, _slid - float(from[1]))
		o.seat = from[0]
		o.seat.origin.y -= 2.6 * t * t + 0.12 * t
		if t > 0.0 and o.seat.origin.y < edge + 0.006:
			o.global_transform = (it.global_transform * o.seat).orthonormalized()
			_heap().drop(o, _fall(o, Vector3.DOWN * 0.3), _v)
			if _v:
				ToolRest.gave = Time.get_ticks_msec()
	if it.cargo.is_empty():
		_done = true


## it turns over
func _out_of_the_hand(it: Item, dt: float) -> void:
	_lean = minf(2.3, _lean + dt * (6.5 if _lean < 0.6 else lerpf(6.5, 3.4, _all / Heap.MOST)))
	var due := clampf((_lean - 0.65) / 1.35, 0.0, 1.0) * (_all + 1.0)
	while _order and _all - _order.size() < due - 0.5:
		var o: Variant = _order.pop_front()
		if is_instance_valid(o) and o.inside == it:
			_heap().drop(o, _fall(o, Vector3.DOWN * 0.2), _v)
	if _lean >= 2.0 and _order.is_empty():
		var h := f.hand()
		var v := _fall(it, Vector3.DOWN * 0.2)
		f.cook.kitchen.release(h)
		it.fly(v, Vector3(_rng.randfn(), 0, _rng.randfn()) * 3.0)
		h.squeeze = 0.0
		_done = true


## A cook's aim: what is tipped over a pot lands in the pot, spread over it. On the table it stays together
func _fall(o: Item, v: Vector3) -> Vector3:
	var c := _middle()
	var pot := _v != null and not _flat()
	var high := maxf(0.03, o.global_position.y - c.y + (0.06 if pot else 0.0))
	var t := sqrt(2.0 * high / 9.8)
	var room := maxf(0.0, _v.round_part() - minf(o.wide(), 0.05) - 0.03) * 0.75 if pot else 0.035 + 0.0008 * _all
	var a := _rng.randf() * TAU
	var to := c + Vector3(cos(a), 0, sin(a)) * room * sqrt(_rng.randf()) - o.global_position
	var out := Vector3(to.x, 0, to.z) / t
	return out.limit_length(1.3 if pot else 0.8) + Vector3(0, minf(0.0, v.y) * 0.5, 0)


func busy() -> bool:
	var it := f.hand().held
	return it != null and (not _done or it.card.has("two") and (it.cargo or it.card.has("ends")) and _lean > 0.02)      # an empty tray too gets level over the pot first, or it would whip past the ladle


## a long press stops where you let go
func end(_moved: float, seconds: float) -> void:
	_pressed = false
	if seconds > 0.45 and not whole:
		_done = true
