class_name Wraps
extends Node
## Off the iron: the meat and the pieces come off a skewer, on to a board, a plate or a flatbread. And whatever lies in a bread: it goes
## wherever the bread goes, closes up with it, is judged and eaten together with it. A child of the Manqal.
##
## A bread is anything with  wrap(length, width, thickness, shut)  and  soak(place, grams, color), see dough/flatbread.gd. Its zero is on
## the inside of its floor, its length runs along Z. What another part has put into it as mere numbers (`filling`, and `full()` says how large
## all of that is) is closed up the same way.

const OPEN := 0.215               # so far a bread falls open again when it lies there with food in it
const HELD := 0.50               # and so far a hand closes it: one still sees the meat (the shawarma thread measured it)
const ROLLS := 0.8               # seconds a traveler takes to roll up what nobody has rolled
const LONG := 0.171              # half as long as a bread is
const CORE := Vector4(0.046, 0.066, 0.036, 0.056)      # what is rolled up in it is pressed to at least and at most so wide, so high
const OUT := 0.016               # so far the meat looks out of a rolled one
const FAT := Color(0.62, 0.36, 0.13)

var kitchen: Kitchen
var manqal: Manqal
var fills := {}                  # number of a bread -> Stowed: what lies in it
var shuts := {}                  # number of a bread -> {now, goal, speed, size: how wide and high its food is, shown}: 0 flat .. 1 closed all round. And rolled up for good: tube, tube_goal, tube_speed, 0 .. 1, from `open` to `tuck`
var _mine := -1                  # the bread in my own hand
var _look := 0.0


func _init() -> void:
	process_priority = 40                                  # after the hands: what lies in a bread is exactly where the bread is


static func is_bread(it: Item) -> bool:
	return it != null and it.has_method("wrap")


## may a skewer be pulled out over this?
static func takes(it: Item) -> bool:
	return it != null and it.holders.is_empty() and it.inside == null and (is_bread(it) or it.kind == "board" or _is_plate(it)) and not Item.near_ground(it.global_position, 0.5)


static func _is_plate(it: Item) -> bool:
	var first: Dictionary = it.card.solid[0]
	return it.card.has("tray") or first.has("wall") and float(first.wall[-1][1]) < 0.036 and float(first.wall[-1][0]) > 0.09 and not it.card.has("pool")


## how high the food lies on it, over its zero
static func floor_of(on: Item) -> float:
	if is_bread(on):
		return 0.0
	var first: Dictionary = on.card.solid[0]
	return float(first.wall[-1][1]) if first.has("wall") else first.box.y + first.half.y


func fill_of(bread: Item) -> Stowed:
	return fills.get(bread.id) if bread else null


## somebody has put something into it that is no thing of its own: slices of shawarma
static func stuffed(bread: Item) -> bool:
	return bread != null and "filling" in bread and not bread.filling.is_empty()


func has_food(bread: Item) -> bool:
	return bread != null and (fills.has(bread.id) or stuffed(bread))


# ------------------------------------------------------------ off the iron

## Everything on this skewer stays here while the iron is pulled out. Whoever pulls says so. Gives back the kebab, if there was one
func take_off(s: Skewer, on: Item) -> void:
	var at := s.global_transform
	var kid := -1
	var where := []
	if not s.meat.bare():
		kid = kitchen.new_id()
	for it in s.pieces.things():
		where.append([it.id, it.global_transform])
	_take_off(kitchen.me(), s.id, on.id, kid, at, where)
	if manqal._friends():
		_say_take_off.rpc(s.id, on.id, kid, at, where)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_take_off(s: int, on: int, kid: int, at: Transform3D, where: Array) -> void:
	if at.is_finite() and where.size() <= 40 and kitchen.thing(kid) == null:
		_take_off(multiplayer.get_remote_sender_id(), s, on, kid, at, where)


func _take_off(who: int, sid: int, on: int, kid: int, at: Transform3D, where: Array) -> void:
	var s := kitchen.thing(sid) as Skewer
	var o := kitchen.thing(on)
	if s == null:
		return
	if kid >= 0 and not s.meat.bare():
		var span := s.meat.span()
		var k := kitchen.make("kebab", kid, at * Transform3D(Basis(), Vector3(0, 0, -(span.x + span.y) * 0.5))) as Kebab
		k.becomes(s.meat.pack())                              # everybody has the same meat, it need not be sent
		k.set_boss(who)
		s.meat.clear()
		manqal.dusting.moves(sid, k)
		_lie(k, o, s.global_position)
		if is_bread(o):
			for i in 5:
				o.call("soak", k.global_transform * Vector3(0, 0, (i - 2) * k.long * 0.2), 1.2, FAT)
	for n: Array in where:
		var it := s.pieces.drop(n[0])
		if it and (n[1] as Transform3D).is_finite():
			it.set_boss(who)
			it.global_transform = n[1]
			it.reset_physics_interpolation()
			_lie(it, o, s.global_position)


func _lie(it: Item, on: Item, _from: Vector3) -> void:
	if is_bread(on):
		if not fills.has(on.id):
			fills[on.id] = Stowed.new(on)
		(fills[on.id] as Stowed).add(it, _laid(it, on.global_transform.affine_inverse() * it.global_transform))
		_measure(on.id)
	else:
		it.quiet = 0.0
		it.sleeping = false


## the same place, but lying on the bread: the meat flat and level, a piece as it is
static func _laid(it: Item, seat: Transform3D) -> Transform3D:
	if it is Kebab:
		var z := Vector3(seat.basis.z.x, 0, seat.basis.z.z).normalized()
		var y := Vector3.UP * (1.0 if seat.basis.y.y >= 0.0 else -1.0)
		seat = Transform3D(Basis(y.cross(z), y, z), seat.origin)
	seat.origin.y -= Pile._flat(it, seat).position.y - 0.001
	return seat


# ------------------------------------------------------------ what lies in a bread

func _process(dt: float) -> void:
	_look_at_hand()
	_look += dt
	if _look > 0.2:                                         # something may have been put into a bread
		_look = 0.0
		for it in kitchen.items:
			if stuffed(it) and not it.shelved and shuts.get(it.id, {}).get("many", 0) != it.filling.size():
				if not shuts.has(it.id):
					shuts[it.id] = _begun()
				shuts[it.id].many = it.filling.size()
				_measure(it.id)
			elif kitchen.host() and is_bread(it) and _served(it):
				var loose := riders(it)
				if loose and loose.all(func(o: Item) -> bool: return o.quiet > 0.2):
					gather(it)
	for id: int in fills.keys():
		var f: Stowed = fills[id]
		var b := kitchen.thing(id)
		if b == null:                                          # eaten, thrown away: with everything in it
			if kitchen.host():
				for it in f.things():
					kitchen.vanish(it)
			fills.erase(id)
			shuts.erase(id)
			continue
		_bend(b, dt)
		f.base = b
		if shuts.has(id) and shuts[id].tube > 0.0 and b is Flatbread:
			var s: Dictionary = shuts[id]
			f.carry(dt, b.drawn() * (b as Flatbread).food_at(), smoothstep(0.10, 0.34, s.tube), _core(s))
		else:
			f.carry(dt, b.drawn())
		if f.empty():
			fills.erase(id)
			_handle(b, stuffed(b), shuts.get(id, _begun()))
	for id: int in shuts.keys():
		if not fills.has(id):
			var b := kitchen.thing(id)
			if b:
				_bend(b, dt)
			if b == null or shuts[id].now <= 0.0 and shuts[id].goal <= 0.0 and not stuffed(b):
				shuts.erase(id)


## lies on the fire's side of the counter, where a traveler takes it: what is on it goes along
static func _served(it: Item) -> bool:
	var p := it.global_position
	return p.z > Places.front("served") and p.y > 0.9 and absf(p.x) < Kitchen.TABLE.x - 0.37 and it.holders.is_empty() and it.inside == null and not it.shelved and it.quiet > 0.2 and it.boss != Guests.NOBODY


# ------------------------------------------------------------ how far it is closed

func shut_of(bread: Item) -> float:
	return shuts[bread.id].now if shuts.has(bread.id) else 0.0


## it is folded all round and stays so
func folded(bread: Item) -> bool:
	return shuts.has(bread.id) and shuts[bread.id].goal >= 1.0


## The bread closes or opens as far as this, 0 to 1, within so many seconds. Whoever has his hands on it says so.
## `room`: how wide and high the food is that comes into it, when it isn't in there yet. `tube`: rolled up so far, see Flatbread.roll_up()
func shut_to(bread: Item, goal: float, secs: float, room := Vector2.ZERO, tube := 0.0) -> void:
	if shuts.has(bread.id) and absf(shuts[bread.id].goal - goal) < 0.004 and absf(shuts[bread.id].tube_goal - tube) < 0.004:
		return
	_shut(bread.id, goal, secs, room, tube)
	if manqal._friends():
		_say_shut.rpc(bread.id, goal, secs, room, tube)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_shut(id: int, goal: float, secs: float, room: Vector2, tube: float) -> void:
	if is_finite(goal) and is_finite(secs) and room.is_finite() and is_finite(tube):
		_shut(id, clampf(goal, 0.0, 1.0), clampf(secs, 0.0, 2.0), room.clampf(0.0, 0.10), clampf(tube, 0.0, 1.0))


func _shut(id: int, goal: float, secs: float, room: Vector2, tube: float) -> void:
	if not shuts.has(id):
		shuts[id] = _begun()
		_measure(id)
	var s: Dictionary = shuts[id]
	if room != Vector2.ZERO and not has_food(kitchen.thing(id)):
		s.size = room
	s.goal = goal
	s.speed = absf(goal - s.now) / maxf(secs, 0.01)
	s.tube_goal = tube
	s.tube_speed = absf(tube - s.tube) / maxf(secs, 0.01)


static func _begun() -> Dictionary:
	return {now = 0.0, goal = 0.0, speed = 1.0, size = Vector2(0.05, 0.022), long = 0.20, shown = -1.0, tube = 0.0, tube_goal = 0.0, tube_speed = 1.0, open = 0.10, tuck = 0.09}


## how wide and high the food is once it is rolled up tight
static func _core(s: Dictionary) -> Vector2:
	var high := clampf(s.size.y, CORE.z, CORE.w)
	return Vector2(clampf(s.size.x, maxf(CORE.x, high), CORE.y), high)


## how much room the food in it takes: across, upwards and along
func _measure(id: int) -> void:
	var bread := kitchen.thing(id)
	if not shuts.has(id) or not has_food(bread):
		return
	var wide := 0.036
	var high := 0.016
	var long := 0.10
	var from := INF                                         # its food reaches from here to there along the bread
	var to := -INF
	if stuffed(bread) and bread.has_method("full"):
		var all: Vector3 = bread.full()
		long = maxf(long, all.x)
		from = -all.x * 0.5
		to = all.x * 0.5
		wide = maxf(wide, all.y)
		high = maxf(high, all.z)
	for e in (fills[id] as Stowed).all if fills.has(id) else []:
		if not is_instance_valid(e.it):
			continue
		var seat: Transform3D = e.seat
		for p: Vector3 in _corners(e.it):
			var q := seat * p
			wide = maxf(wide, absf(q.x) * 2.0)
			high = maxf(high, q.y)
			long = maxf(long, absf(q.z) * 2.0)
			from = minf(from, q.z)
			to = maxf(to, q.z)
	shuts[id].size = Vector2(minf(wide, 0.100), minf(high, 0.080))
	shuts[id].long = minf(long, 0.30)
	shuts[id].open = clampf(-from - OUT, 0.074, 0.125)
	shuts[id].tuck = clampf(to + 0.012, 0.080, 0.118)
	shuts[id].shown = -1.0


static func _corners(it: Item) -> PackedVector3Array:
	if it is Food:
		return (it as Food)._pts
	var out := PackedVector3Array()
	var half: Vector3 = it.card.solid[0].half if it.card.solid[0].has("half") else Vector3.ONE * 0.02
	for x in [-1, 1]:
		for y in [-1, 1]:
			for z in [-1, 1]:
				out.append(half * Vector3(x, y, z))
	return out


func _bend(b: Item, dt: float) -> void:
	if not shuts.has(b.id):
		return
	var s: Dictionary = shuts[b.id]
	if b.mine() and s.goal < 1.0:                            # a hand closes it a little, on the table it falls open again
		var want := HELD if b.holders else OPEN
		if has_food(b) and not s.get("busy", false) and absf(s.goal - want) > 0.004:
			shut_to(b, want, 0.22)
	if b.boss == Guests.NOBODY and kitchen.host() and s.goal < 1.0:       # a traveler rolls it up before the first bite
		gather(b, true)
		shut_to(b, 1.0, ROLLS, Vector2.ZERO, 1.0)
	s.now = move_toward(s.now, s.goal, s.speed * dt)
	s.tube = move_toward(s.tube, s.tube_goal, s.tube_speed * dt)
	var shown: float = s.now + s.tube * 2.0
	if has_food(b) and b.card.grips and not b.card.grips[0].has("wrap"):      # the bread has thought of a handle of its own again
		s.shown = -1.0
	if absf(shown - s.shown) > 0.008 or s.now == s.goal and s.tube == s.tube_goal and s.shown != shown:
		s.shown = shown
		if s.now <= 0.0 and s.tube <= 0.0 and not has_food(b):
			b.call("flat")
		elif s.tube > 0.0 and b.has_method("roll_up"):
			b.call("wrap", s.long, _core(s).x, _core(s).y, s.now)
			b.call("roll_up", s.tube, s.open, s.tuck)
		else:
			b.call("wrap", s.long, s.size.x, s.size.y, s.now)
	_handle(b, has_food(b), s)


## With food in it a bread is held by its lower end, a fist all round it, and stands up from there so that one sees into it.
## It is bitten from the other end
func _handle(b: Item, filled: bool, s: Dictionary) -> void:
	var c := b.card
	if filled:
		var up: bool = s.tube_goal >= 1.0
		var size: Vector2 = _core(s) + Vector2(0.008, 0.010) if up else s.size
		var mid := Vector3(0, size.y * 0.5, 0)
		var thick := clampf(maxf(size.x, size.y) * 0.5 + 0.004, 0.020, 0.036)
		var low: float = s.tuck - 0.010 if up else 0.125
		if not c.has("bare_grips"):
			c.bare_grips = c.grips
			c.carry = Vector3(48, 0, 30)                         # turned to you, so that you see what is in it
		var g: Dictionary = c.grips[0] if c.grips else {}
		if g.get("wrap", 0.0) != thick or g.get("low", 0.0) != low:
			if not g.is_empty() and not g.has("wrap"):
				c.bare_grips = c.grips                         # the bread has just thought of new ones for its own shape
			c.grips = [{bar = mid + Vector3(0, 0, low), to = mid + Vector3(0, 0, low - 0.050), r = thick, wrap = thick, low = low}]
			b.set_meta("shape", {from = mid + Vector3(0, 0, -s.open if up else -LONG), to = mid + Vector3(0, 0, s.tuck if up else LONG), up = Vector3.UP, half = thick})      # so a traveler holds it, see travelers/ware.gd
	elif c.has("bare_grips"):
		b.remove_meta("shape")
		c.grips = c.bare_grips
		c.erase("bare_grips")
		c.erase("carry")


## a job has its hands on it: nothing moves by itself meanwhile
func busy(bread: Item, yes: bool) -> void:
	if shuts.has(bread.id):
		shuts[bread.id].busy = yes


# ------------------------------------------------------------ what was laid on it

## what lies loose on an open bread
func riders(bread: Item) -> Array[Item]:
	var out: Array[Item] = []
	var inv := bread.global_transform.affine_inverse()
	var half: Vector3 = bread.card.solid[0].half if bread.card.solid[0].has("half") else Vector3(0.12, 0.004, 0.16)
	for it in kitchen.items:
		if it != bread and (it is Food or it is Kebab) and it.holders.is_empty() and it.inside == null and not it.shelved:
			var p := inv * (it.global_transform * it.shapes_middle())
			if absf(p.x) < half.x + 0.01 and absf(p.z) < half.z + 0.01 and p.y > -0.028 and p.y < 0.09:      # it may lie on a spoon, and what is on it hangs down with it
				out.append(it)
	return out


## Everything that lies on this bread belongs to it from now on. It moves together a little: beside the meat and over it, along the whole
## bread, so that the bread closes round it. What finds no room any more stays behind. `tight`: it is going to be rolled up, everything
## lies close to the meat, and the meat a little nearer to the open end
func gather(bread: Item, tight := false) -> void:
	if folded(bread):                                          # what lies beside a rolled one is not in it
		return
	var where := []
	var old := fill_of(bread)
	var inv := bread.global_transform.affine_inverse()
	var pile := Pile.new()
	var all := riders(bread)
	if all.is_empty() and old == null:
		return
	if tight:
		pile.tight()
	if old and tight:
		all.append_array(old.things())
	elif old:
		for e in old.all:
			if is_instance_valid(e.it) and not e.it is Kebab:
				pile.on_it(e.it, e.seat)
			elif is_instance_valid(e.it) and absf((e.seat as Transform3D).basis.z.x) > 0.02:
				all.append(e.it)
			elif is_instance_valid(e.it):
				pile.on_it(e.it, e.seat)
	all.sort_custom(func(a: Item, b: Item) -> bool: return a.mass + float(a is Kebab) > b.mass + float(b is Kebab))      # the meat first, then the big ones, crumbs fill the gaps
	for it in all:
		var seat := inv * it.global_transform
		if it is Kebab:                                        # it lies along the bread
			var y := Vector3.UP * (1.0 if seat.basis.y.y >= 0.0 else -1.0)
			var z := Vector3.BACK * (1.0 if seat.basis.z.z >= 0.0 else -1.0)
			seat = Transform3D(Basis(y.cross(z), y, z), Vector3(seat.origin.x * 0.4, seat.origin.y, seat.origin.z * 0.6))
			if tight:
				seat.origin.x = 0.0
				seat.origin.z = minf(-0.022, 0.104 - it.long * 0.5)
		var place := pile.room_for(it, seat, it is Kebab)
		if place == Transform3D.IDENTITY and tight and (old and old.has(it.id) or where.size() < 40 and Pile._flat(it, seat).get_longest_axis_size() < 0.045):
			place = Transform3D(seat.basis, Vector3(clampf(seat.origin.x, -0.014, 0.014), 0.03, clampf(seat.origin.z, -0.07, 0.05)))       # pressed in between: nothing small stays behind
		seat = place
		if seat != Transform3D.IDENTITY:
			pile.on_it(it, seat)
			where.append([it.id, seat])
	if where.is_empty():
		return
	_gather(kitchen.me(), bread.id, where)
	if manqal._friends():
		_say_gather.rpc(bread.id, where)


## How high the food in a bread reaches already, square by square
class Pile:
	const CELL := 0.012
	const MANY_X := 9                # across: 10.8 cm
	const MANY_Z := 22               # along: 26 cm
	const HIGH := 0.084
	var high := PackedFloat32Array()
	var side := 0.056                # so far to each side
	var most := HIGH
	var from := -1.0                 # and along it
	var to := 1.0

	func _init() -> void:
		high.resize(MANY_X * MANY_Z)

	func tight() -> void:
		side = 0.034
		most = 0.066
		from = -0.122
		to = 0.094

	static func _flat(it: Item, seat: Transform3D) -> AABB:
		var points := Wraps._corners(it)
		var box := AABB(seat * points[0], Vector3.ZERO)
		for p in points:
			box = box.expand(seat * p)
		return box

	func _cells(box: AABB) -> Rect2i:
		var x0 := clampi(int(floor(box.position.x / CELL + MANY_X * 0.5 + 0.35)), 0, MANY_X - 1)
		var x1 := clampi(int(floor(box.end.x / CELL + MANY_X * 0.5 - 0.35)), x0, MANY_X - 1)
		var z0 := clampi(int(floor(box.position.z / CELL + MANY_Z * 0.5 + 0.35)), 0, MANY_Z - 1)
		var z1 := clampi(int(floor(box.end.z / CELL + MANY_Z * 0.5 - 0.35)), z0, MANY_Z - 1)
		return Rect2i(x0, z0, x1 - x0 + 1, z1 - z0 + 1)

	func on_it(it: Item, seat: Transform3D) -> void:
		var box := _flat(it, seat)
		var c := _cells(box)
		for z in range(c.position.y, c.end.y):
			for x in range(c.position.x, c.end.x):
				high[z * MANY_X + x] = maxf(high[z * MANY_X + x], lerpf(box.position.y, box.end.y, 0.92))

	## where it fits best, near to where it lies now. IDENTITY: nowhere
	func room_for(it: Item, seat: Transform3D, long := false) -> Transform3D:
		var box := _flat(it, seat)
		var mid := box.get_center()
		var best := INF
		var at := Vector3.ZERO
		for z in range(1, MANY_Z - 1):
			for x in MANY_X:
				var p := Vector3((x + 0.5 - MANY_X * 0.5) * CELL, 0, (z + 0.5 - MANY_Z * 0.5) * CELL)
				if absf(p.x) + box.size.x * 0.5 > side and x != MANY_X / 2 or not long and (p.z - box.size.z * 0.5 < from or p.z + box.size.z * 0.5 > to):
					continue
				var c := _cells(AABB(box.position + Vector3(p.x - mid.x, 0, p.z - mid.z), box.size))
				var y := 0.0
				for cz in range(c.position.y, c.end.y):
					for cx in range(c.position.x, c.end.x):
						y = maxf(y, high[cz * MANY_X + cx])
				var cost := y + absf(p.z - mid.z) * 0.10 + absf(p.x - mid.x) * 0.05 + absf(p.x) * 0.06
				if y + box.size.y < most and cost < best:
					best = cost
					at = Vector3(p.x, y + box.size.y * 0.5, p.z)
		return Transform3D(seat.basis, seat.origin + at - mid) if best < INF else Transform3D.IDENTITY


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_gather(id: int, where: Array) -> void:
	if where.size() <= 60:
		_gather(multiplayer.get_remote_sender_id(), id, where)


func _gather(who: int, id: int, where: Array) -> void:
	var b := kitchen.thing(id)
	if b == null:
		return
	if not fills.has(id):
		fills[id] = Stowed.new(b)
	for n: Array in where:
		var it := kitchen.thing(n[0])
		if it and it.holders.is_empty() and (it.inside == null or it.inside == b) and (n[1] as Transform3D).is_finite():
			it.set_boss(who)
			(fills[id] as Stowed).add(it, n[1])
	if not shuts.has(id):
		shuts[id] = _begun()
	_measure(id)


## whoever takes a bread takes what lies on it, too
func _look_at_hand() -> void:
	var c := kitchen.my_cook()
	var now := -1
	if c:
		for h in c.hands:
			if is_bread(h.held):
				now = h.held.id
				if now != _mine:
					gather(h.held)
					if has_food(h.held) and not folded(h.held):
						shut_to(h.held, HELD, 0.25)
	_mine = now
	_holds_again(c)


## It had the flat bread by its edge. Once that closes round the meat there is no edge any more: the fist goes round its lower end. So it is
## wherever the food came from, and for the other hand too
func _holds_again(mine: Cook) -> void:
	for c: Cook in kitchen.cooks.values():
		for h in c.hands:
			if not is_bread(h.held) or not h.holds_old():
				continue
			elif c != mine:
				h.looks_again()
			elif kitchen.flat and not shuts.get(h.held.id, {}).get("busy", false):
				kitchen.flat.holds_anew(h)


## a traveler has eaten so much of the bread, or of what is on a plate
func eaten_from(bread: Item, share: float) -> void:
	var f := fill_of(bread)
	if f == null:
		var all := on_plate(bread)
		for i in all.size():
			all[i].eaten_to(clampf(share * all.size() - i, 0.0, 1.0))
		return
	var line: float = bread.call("edge") if bread.has_method("edge") else lerpf(-LONG, LONG, share)      # it is bitten from its -Z end
	line -= 0.007                                             # soft bread gives way: the meat looks out of it
	if share <= 0.0:
		line = -1.0
	for e in f.all:
		if not is_instance_valid(e.it):
			continue
		var seat: Transform3D = e.seat
		if e.it is Kebab:
			var tip_first := seat.basis.z.z > 0.0
			var from: float = seat.origin.z - e.it.long * 0.5
			e.it.meat.bitten(clampf((line - from) / e.it.long, 0.0, 1.0), tip_first)
		else:
			e.it.skin.visible = seat.origin.z > line


## the kebabs that lie on a plate, and not in a bread on it
func on_plate(plate: Item) -> Array[Kebab]:
	var out: Array[Kebab] = []
	for it in plate.cargo:
		if it is Kebab:
			out.append(it)
	return out


## what the fingers take off a plate: a bit off the end of the first kebab that isn't eaten yet
func handful(plate: Item) -> Node3D:
	for k in on_plate(plate):
		var s := k.meat.span()
		var end := k.meat.end()
		if end - s.x < 0.004 or not k.meat.visible:
			continue
		var one := Node3D.new()
		var m := Meat.new()
		one.add_child(m)
		m.unpack(k.meat.pack())
		var from := maxf(end - 0.034, s.x - 0.01)
		m.only(from, end)
		m.position = Vector3(0, 0, (from + end) * 0.5)
		return one
	return null


# ------------------------------------------------------------ what it is to whoever eats it

func eats(thing: Item) -> Dictionary:
	var all := Morsels.at(kitchen)
	if all == null:
		return {}
	if thing is Kebab:
		return {what = "kebab", how = "coals", bites = (thing as Kebab).meat.bites(all.now)}
	if thing is Skewer and not (thing as Skewer).bare():
		return {what = "kebab", how = "coals", bites = _bites([thing] + (thing as Skewer).pieces.things(), all)}
	var f := fill_of(thing)
	if f == null or f.empty():
		return {}
	var out := {what = "kebab", how = "coals", bread = true, bites = _bites(f.things(), all)}
	for p in kitchen.parts:
		if p != manqal and p.has_method("eats"):
			var said: Dictionary = p.eats(thing)                # the bread itself is the baker's business, and what others have put into it
			if said:
				if not f.things().any(func(it: Item) -> bool: return it is Kebab or it.kind == "lamb"):
					out.what = said.what                       # only onion of ours is in it
					out.how = said.get("how", "")
				out.bites.append_array(said.get("bites", []))
				break
	return out


func _bites(what: Array, all: Morsels) -> Array:
	var out := []
	for it: Item in what:
		if it is Kebab or it is Skewer:
			out.append_array(it.meat.bites(all.now))
		else:
			out.append(all.bite(it))
	return out


## what is meant when something is strewn over this: in a bread the food nearest to that place, otherwise the thing itself
func nearest(thing: Item, place: Vector3) -> Item:
	var f := fill_of(thing)
	if f == null:
		return thing
	var best := thing
	var far := INF
	for it in f.things():
		var p := it.global_transform.affine_inverse() * place
		var half: float = (it as Kebab).long * 0.5 if it is Kebab else 0.0
		p.z -= clampf(p.z, -half, half)
		if p.length() < far:
			far = p.length()
			best = it
	return best


# ------------------------------------------------------------ friends

func pack() -> Dictionary:
	var out := {}
	for id: int in fills:
		var s: Dictionary = shuts.get(id, {})
		out[id] = [(fills[id] as Stowed).pack(), s.get("goal", 0.0), s.get("size", Vector2(0.05, 0.022)), s.get("long", 0.20), s.get("tube_goal", 0.0), s.get("open", 0.10), s.get("tuck", 0.09)]
	for id: int in shuts:
		if not out.has(id):
			out[id] = [[], shuts[id].goal, shuts[id].size, shuts[id].long, shuts[id].tube_goal, shuts[id].open, shuts[id].tuck]
	return out


func unpack(w: Dictionary) -> void:
	fills.clear()
	shuts.clear()
	for id: int in w:
		if w[id][0]:
			var f := Stowed.new(null)
			f.unpack(w[id][0])
			fills[id] = f
		shuts[id] = _begun().merged({now = w[id][1], goal = w[id][1], size = w[id][2], long = w[id][3], tube = w[id][4], tube_goal = w[id][4], open = w[id][5], tuck = w[id][6]}, true)


func tidy() -> void:
	for id: int in fills:
		(fills[id] as Stowed).clear()
	fills.clear()
	shuts.clear()
