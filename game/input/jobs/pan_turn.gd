extends HandJob
## The turner. Press in the pan and move: its blade goes over the iron, pushes everything along and scrapes off what sticks.
## A click on a piece: the blade slides under it, the wrist turns, and it lies on its other side.
## Press on a piece and hold still: up it comes, with all that lies on the blade. Then point where it should go and press again.
## Meat that is done on both sides, or has something lying on it, is what one wants to take off: there the click lifts it, and holding turns it over.

const MOUSE := 0.50              # metres for a movement as high as the picture
const SLIPS := 0.09              # a click whose mouse slips so far is a click all the same
const HOLDS := 0.34              # held still so long: it is to be lifted
const SLIDES := 0.13             # seconds until the blade is under it
const TURNS := 0.34
const MOST := 12                 # pieces on the blade
const NEAR := 0.035              # a click so far beside a piece still means it
const WIDE := 0.032              # wider than this it goes over alone, smaller ones go by the bladeful

enum { DOWN, PUSH, FLIP, LIFT, LAY }

var _pan: Item                   # the pan, or whatever something is laid down in or on
var _state := DOWN
var _t := 0.0
var _high := 0.0                 # so far above the iron the blade goes under it
var _at := Vector3.ZERO          # under the middle of the blade, in the pan's own space
var _want := Vector3.ZERO
var _from := Vector3.ZERO
var _under := PackedInt32Array()
var _from_seat: Array[Transform3D] = []      # where they lay when the blade got under them, seen from it
var _to_seat: Array[Transform3D] = []        # and where they lie on it
var _roll := 0.0
var _up := 0.0
var _moved := 0.0
var _over := false
var _did := false
var _spot := Vector3.ZERO
var _side := 1.0
var _one := false                # it is over one wide piece: a patty, an egg, a slice
var _on := Vector3.ZERO          # where it lay when the button went down
var _which := -1                 # its number
var _wide := 0.0                 # and so wide it is
var _off := false                # a click takes this one off the iron


func _frying() -> Frying:
	return f.cook.kitchen.get_node_or_null("Frying") as Frying


func title() -> String:
	return "lay" if _laden() else "turn" if not _clicks() else "take off" if _off else "flip once"


## Meat on the iron that isn't brown below yet: how it is, and nothing that sounds like "do it now". A click turns it all the same
func says() -> String:
	var p := meant_one() as Patty
	return "%s, %s" % [Names.of(p), p.word()] if p and not _off and p.word() in Patty.WAITS else ""


## what holding does instead, until it was done once
func more() -> String:
	return "" if _laden() or not _clicks() or f.done.has("held off" if not _off else "held over") else "Hold to lift" if not _off else "Hold to flip"


func meant_one() -> Item:
	return f.cook.kitchen.thing(_which) if _clicks() and not _laden() else null


func motion() -> String:
	return "" if _laden() or f.working() and _state == LIFT else "click" if _clicks() else "fro"


func _laden() -> bool:
	return f.hand().held != null and not f.hand().held.cargo.is_empty()


## a click would turn over one wide piece here
func _clicks() -> bool:
	return _one and not (f.working() and _state in [PUSH, LIFT])


func pace() -> float:
	return 0.05 if _state != DOWN else 0.09


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or not held.card.get("flips", false) or hit.is_empty() or _frying() == null:
		return null
	var k := f.cook.kitchen
	var it := hit.collider as Item
	var v: Item = it if it and it.is_vessel() else k.vessel_at(hit.position, held)
	if held.cargo.is_empty():
		if v == null or not Frying.fries(v) or not _frying().pans.has(v.id) or not _frying().open(v):
			return null
		if not working_on(v):
			_aim(v, hit.position)
		return v
	_spot = hit.position
	if v == null and ((hit.normal as Vector3).y < 0.5 or k.table_gap(Vector2(_spot.x, _spot.z)) > 0.0):
		return null
	_pan = v
	return v if v else held


## what lies on the blade goes onto the plate in your other hand
func into(held: Item, v: Item, _ever: bool) -> bool:
	return held.card.get("flips", false) and not held.cargo.is_empty() and Plates.is_one(v)


func working_on(v: Item) -> bool:
	return f.working() and _pan == v


func _aim(v: Item, p: Vector3) -> void:
	_pan = v
	# the food itself stops no look: where does this one meet it, or the iron?
	var from := f.cook.camera.project_ray_origin(f.at)
	var n := f.cook.camera.project_ray_normal(f.at)
	var y := v.global_position.y + 0.014
	if n.y < -0.05:
		p = from + n * ((y - from.y) / n.y)
		var least := 0.6
		for b: Tumble.Bit in _frying().pans[v.id].bits:
			var q := from + n * (b.at.origin - from).dot(n)
			var off := q.distance_to(b.at.origin) / maxf(b.flat, 0.01)
			if off < least:
				least = off
				p = b.at.origin
	var l := v.global_transform.affine_inverse() * p
	_want = Vector3(l.x, 0, l.z).limit_length(_room())
	var first := _first((_frying().pans[v.id] as Tumble).around(v.drawn() * _want, NEAR))
	_one = first != null and first.flat >= WIDE and not first.wet      # a raw egg is stirred, not turned
	_wide = first.flat if first else 0.0
	_which = first.id if first else -1
	_off = first != null and _comes_off(f.cook.kitchen.thing(first.id))


func _comes_off(it: Item) -> bool:
	var b := f.cook.kitchen.get_node_or_null("Burger") as Burgers
	return it is Patty and (it as Patty).through() or b != null and it != null and b.towers.all.has(it.id)


## Where the blade waits: over small ones, but before a wide piece, at its near edge. So one sees it, and sees what a click will do
func _waits() -> Vector3:
	if not _one:
		return _want
	var back := _pan.global_basis.inverse() * _back()
	return (_want + Vector3(back.x, 0, back.z).normalized() * (_wide + 0.038)).limit_length(_room())


## this far from the middle the blade goes
func _room() -> float:
	return (_frying().pans[_pan.id] as Tumble).plain


## the blade over the iron. `high`: metres above it, `roll`: turned round its handle
func _pose(l: Vector3, high: float, roll: float) -> Transform3D:
	var t: Tumble = _frying().pans[_pan.id]
	var pan := _pan.drawn()
	var back := _back()
	var r := Vector2(l.x, l.z).length()
	var p := pan * Vector3(l.x, maxf(t.ground(r).x, t.ground(minf(r + 0.03, t.brim.x - 0.011)).x * 0.8) + 0.0012 + high, l.z)
	# the handle has to clear the rim
	var to := pan.basis.inverse() * back
	var c := Vector2(l.x, l.z)
	var d := Vector2(to.x, to.z).normalized()
	var along := -c.dot(d) + sqrt(maxf(0.0, c.dot(d) * c.dot(d) - c.length_squared() + pow(t.brim.x + 0.005, 2.0)))
	var handle := 0.0052 + 0.115 * smoothstep(0.03, 0.22, along)
	var lean := clampf(atan2(t.brim.y + 0.012 - handle - high, along), 0.02, 0.85)
	var z := (back * cos(lean) + Vector3.UP * sin(lean)).normalized()
	var x := Vector3.UP.cross(z).normalized()
	var b := Basis(x, z.cross(x), z)
	b = Basis(z, roll) * b
	return Transform3D(b, p + Vector3.UP * absf(sin(roll)) * 0.020)


## from the pan to the hand
func _back() -> Vector3:
	return (f.cook.facing() * Vector3(0.42, 0, 1.0)).normalized()


func hover(_dt: float) -> Variant:
	if not f.hand().held.cargo.is_empty():
		return _over_place(0.05, 0.0)
	_at = _waits()
	return _pose(_at, 0.022 if _one else 0.045, 0.0)


func begin(on: Item, at: Vector3) -> void:
	_t = 0.0
	_moved = 0.0
	_over = false
	_did = false
	_roll = 0.0
	_up = 0.0
	_high = 0.0
	_under = []
	if not f.hand().held.cargo.is_empty():
		_state = LAY
		if on == f.other().held:                               # the plate in your other hand
			_pan = on
			_spot = at
		return
	_aim(on, at)
	_on = _want
	_at = _waits()
	_state = DOWN


func work_at() -> Vector3:
	if _state == LAY:
		return _place()
	return _pan.global_transform * (_at * 0.6) + Vector3.UP * 0.03


func near() -> float:
	return 0.50


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	_moved += drag.length()
	if _state == LAY:
		return _lay()
	if not is_instance_valid(_pan):
		_over = true
		return f.hand().aim
	var way := f.cook.facing() * Vector3(drag.x, 0, drag.y) * MOUSE
	_want = (_want + _pan.global_basis.inverse() * way) * Vector3(1, 0, 1)
	_want = _want.limit_length(_room())
	match _state:
		DOWN:
			_at = _at.lerp(_waits(), 1.0 - exp(-dt * 18.0))
			if _moved > (SLIPS if _one and _t < 0.22 else 0.03):
				_state = PUSH
				_t = 0.0 if _one else 1.0
				_at = _on if _one else _at
			elif _over:
				_go_under(FLIP)
			elif _t > HOLDS:
				f.done["held over" if _off else "held off"] = true
				_go_under(FLIP if _off else LIFT)
			# until it is clear what is meant it waits a finger above the food
			return _pose(_at, 0.022 if _one else lerpf(0.045, 0.020 if _bits(0.03).size() else 0.0, minf(1.0, _t / 0.10)), 0.0)
		PUSH:
			if _t > 0.10:                                      # first onto the wide piece it waited before, and off with that
				_at += ((_want - _at) * (1.0 - exp(-dt * 22.0))).limit_length(1.1 * dt)
			return _pose(_at, 0.030 * (1.0 - smoothstep(0.05, 0.10, _t)), 0.0)
		FLIP:
			return _flip()
		LIFT:
			return _lift()
	return f.hand().aim


func _bits(far: float) -> Array[Tumble.Bit]:
	var t: Tumble = _frying().pans[_pan.id]
	return t.around(_pan.drawn() * _at, far)


## the one that is meant, of these, the nearest first
func _first(some: Array[Tumble.Bit]) -> Tumble.Bit:
	if some.is_empty() or some[0].flat >= WIDE:
		return some[0] if some else null
	for b in some:                                             # a crumb on an egg: you mean the egg
		if b.flat >= WIDE and _apart(_frying().pans[_pan.id], b, some[0]) < b.flat * 0.85 and b.at.origin.y < some[0].at.origin.y:
			return b
	return some[0]


## a piece, and the small ones that lie on the blade with it
func _go_under(what: int) -> void:
	var t: Tumble = _frying().pans[_pan.id]
	var first := t.find(_which) if _one else _first(_bits(NEAR))      # the one you looked at, also when the mouse slipped
	if first == null:
		_state = PUSH
		return
	_state = what
	_t = 0.0
	var l := t.now.affine_inverse() * first.at.origin
	_high = maxf(0.0, l.y - first.tall - t.ground(Vector2(l.x, l.z).length()).x - 0.002) if first.under else 0.0      # it lies on another one: between the two
	_want = Vector3(l.x, 0, l.z).limit_length(_room())
	_from = _at
	_side = -1.0 if l.dot(_pan.global_basis.inverse() * f.cook.facing().x) > 0.0 else 1.0      # it turns towards the middle
	_under = [first.id]
	if first.flat < WIDE:
		for b in t.around(first.at.origin, 0.026 if what == FLIP else 0.040):
			if b != first and b.flat < WIDE and _under.size() < MOST:
				_under.append(b.id)
	else:                                                      # what lies on it comes along
		for b in t.around(first.at.origin, 0.0):
			if b != first and b.under and b.flat < WIDE and b.at.origin.y > first.at.origin.y and _apart(t, b, first) < first.flat * 0.85 and _under.size() < MOST:
				_under.append(b.id)
	_frying().under(_pan, _under)


static func _apart(t: Tumble, a: Tumble.Bit, b: Tumble.Bit) -> float:
	return ((t.now.affine_inverse().basis * (a.at.origin - b.at.origin)) * Vector3(1, 0, 1)).length()


## it comes from your side, low, and is under it
func _slide_in(s: float) -> Transform3D:
	var back := _pan.global_basis.inverse() * _back()
	var start := _want + Vector3(back.x, 0, back.z) * 0.055
	_at = _from.lerp(start, minf(1.0, s * 2.0)) if s < 0.5 else start.lerp(_want, s * 2.0 - 1.0)
	return _pose(_at, _high + 0.018 * (1.0 - minf(1.0, s * 2.2)), 0.0)


func _flip() -> Transform3D:
	if _t < SLIDES:
		return _slide_in(_t / SLIDES)
	var s := (_t - SLIDES) / TURNS
	if not _did and s > 0.10:
		_did = true
		f.done["flip once"] = true
		_frying().turn(_pan, _under, _pose(_at, 0.0, 0.0).basis.z * _side)
		Sfx.buzz(12)
	_roll = _side * 2.3 * smoothstep(0.0, 0.42, s) * (1.0 - smoothstep(0.55, 1.0, s))
	_up = 0.060 * smoothstep(0.0, 0.30, s) + 0.02 * smoothstep(0.4, 1.0, s)
	if s >= 1.0:
		_over = true
	return _pose(_at - (_pan.global_basis.inverse() * f.cook.facing().x) * _side * 0.03 * smoothstep(0.1, 0.5, s), _high + _up, _roll)


func _lift() -> Transform3D:
	if _t < SLIDES * 1.5:
		return _slide_in(_t / SLIDES / 1.5)
	if not _did:
		_did = true
		f.done["take off"] = true
		var t: Tumble = _frying().pans[_pan.id]
		var it := f.hand().held
		var blade := _pose(_at, _high, 0.0)
		var ids := PackedInt32Array()
		var seats: Array[Transform3D] = []
		_from_seat = []
		var sinks := 0.0                                       # the first one settles on the blade, and the others with it
		for id in _under:
			var b := t.find(id)
			if b:
				var s := blade.affine_inverse() * t.place(b)
				var half := b.tall
				var mid := blade.affine_inverse() * b.at.origin
				# nothing hangs in the air or in the iron of the blade, and small ones stay on it
				var keep := Vector3(clampf(mid.x, -0.030, 0.030) if b.flat < WIDE else mid.x * 0.4, maxf(mid.y - sinks, 0.003 + half) if ids else 0.003 + half, clampf(mid.z, -0.036, 0.030) if b.flat < WIDE else mid.z * 0.4)
				if ids.is_empty():
					sinks = maxf(0.0, mid.y - keep.y)
				_from_seat.append(s)
				# what stood on its edge lies down on the blade
				var lies := Basis()
				var thin := (blade.basis.inverse() * b.at.basis)[b.half.min_axis_index()].normalized()
				if b.half[b.half.min_axis_index()] < b.flat * 0.7 and absf(thin.y) < 0.85:
					lies = Basis(Quaternion(thin, Vector3.UP * (1.0 if thin.y >= 0.0 else -1.0)))
					keep.y = 0.003 + b.half[b.half.min_axis_index()]
				s = Transform3D(lies, keep) * Transform3D(Basis(), -mid) * s
				ids.append(id)
				seats.append(s)
		_to_seat = seats
		_frying().lift(_pan, it, ids, seats)
		Sfx.buzz(10)
	var on := f.hand().held.cargo
	if on.size() == _to_seat.size():                           # they don't jump there
		var k := smoothstep(0.0, 0.16, _t - SLIDES * 1.5)
		for i in on.size():
			on[i].seat = _from_seat[i].interpolate_with(_to_seat[i], k)
	var s2 := smoothstep(0.0, 0.30, _t - SLIDES * 1.5)
	_up = 0.10 * s2
	if s2 >= 1.0:
		_over = true
	return _pose(_at, _high + _up, 0.0)


# ---------------------------------------------------------------- laying it down

func _place() -> Vector3:
	if _pan == null:
		return _spot
	var o := _pan
	var room := maxf(0.0, o.round_part() - 0.075)
	var to := Vector3(_spot.x - o.global_position.x, 0, _spot.z - o.global_position.z).limit_length(room)
	var y := o.global_position.y + float(o.card.solid[0].floor)
	return Vector3(o.global_position.x, y, o.global_position.z) + to


func _over_place(high: float, tip: float) -> Transform3D:
	var p := _place()
	var back := _back()
	var rim := maxf(0.0, f.cook.kitchen.rim_of(_pan) - p.y) if _pan else 0.0
	var lean := lerpf(0.10, -0.42, tip) + (0.25 if rim > 0.05 else 0.0)
	var z := (back * cos(lean) + Vector3.UP * sin(lean)).normalized()
	var x := Vector3.UP.cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z), p + Vector3.UP * (high + minf(rim, 0.06) * 0.8))


## down to it, the blade tips forwards and goes back from under it
func _lay() -> Transform3D:
	var it := f.hand().held
	var s := _t / 0.42
	if not _did and s > 0.45:
		_did = true
		var places: Array[Transform3D] = []
		var flat := _over_place(0.0, 0.2)
		flat.origin = _place()
		for o in it.cargo:
			var seat := flat * o.seat
			seat.origin.y = maxf(seat.origin.y, flat.origin.y + 0.004) + 0.004
			places.append(seat)
		_frying().lay(it, places, _pan)
		Sfx.play("soft", _place(), 0.3)
		Sfx.buzz(8)
	if s >= 1.0:
		_over = true
	var out := smoothstep(0.42, 0.95, s)
	var t := _over_place(lerpf(0.05, 0.006, smoothstep(0.0, 0.40, s)) + 0.05 * smoothstep(0.7, 1.0, s), smoothstep(0.2, 0.5, s) * (1.0 - smoothstep(0.7, 1.0, s)) * 0.6)
	t.origin += _back() * 0.11 * out
	return t


func end(_m: float, _seconds: float) -> void:
	if _state == DOWN:
		_t = minf(_t, HOLDS)
		_go_under(LIFT if _off and _one else FLIP)
		if _state == PUSH:
			_over = true
	elif _state == PUSH:
		_over = true


func busy() -> bool:
	return not _over and _state in [FLIP, LIFT, LAY] and _t < 1.0
