class_name Wraps
extends Node
## Off the iron: the meat and the pieces come off a skewer, on to a board, a plate or a flatbread. And whatever lies in a bread: it goes
## wherever the bread goes, closes up with it, is judged and eaten together with it. A child of the Manqal.
##
## A bread is anything with  wrap(length, width, thickness, shut)  and  soak(place, grams, color), see dough/flatbread.gd. Its zero is on
## the inside of its floor, its length runs along Z. What another part has put into it as mere numbers (`filling`, and `full()` says how large
## all of that is) is closed up the same way.

const OPEN := 0.36               # so far a bread falls open again when it lies there with food in it
const HELD := 0.50               # and so far a hand closes it: one still sees the meat (the shawarma thread measured it)
const EATS := 0.90               # and so far a traveler
const LONG := 0.171              # half as long as a bread is
const FAT := Color(0.62, 0.36, 0.13)

var kitchen: Kitchen
var manqal: Manqal
var fills := {}                  # number of a bread -> Stowed: what lies in it
var shuts := {}                  # number of a bread -> {now, goal, speed, size: how wide and high its food is, shown}: 0 flat .. 1 closed all round
var _mine := -1                  # the bread in my own hand
var _look := 0.0


func _init() -> void:
	process_priority = 40                                  # after the hands: what lies in a bread is exactly where the bread is


static func is_bread(it: Item) -> bool:
	return it != null and it.has_method("wrap")


## may a skewer be pulled out over this?
static func takes(it: Item) -> bool:
	return it != null and it.holders.is_empty() and it.inside == null and it.global_position.y > 0.5 and (is_bread(it) or it.kind == "board" or _is_plate(it))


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
		f.carry(dt, b.drawn())
		if f.empty():
			fills.erase(id)
			_handle(b, stuffed(b), Vector2.ZERO)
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
	return p.z > 0.20 and p.y > 0.9 and absf(p.x) < 1.35 and it.holders.is_empty() and it.inside == null and not it.shelved and it.quiet > 0.2 and it.boss != Guests.NOBODY


# ------------------------------------------------------------ how far it is closed

func shut_of(bread: Item) -> float:
	return shuts[bread.id].now if shuts.has(bread.id) else 0.0


## it is folded all round and stays so
func folded(bread: Item) -> bool:
	return shuts.has(bread.id) and shuts[bread.id].goal >= 1.0


## The bread closes or opens as far as this, 0 to 1, within so many seconds. Whoever has his hands on it says so.
## `room`: how wide and high the food is that comes into it, when it isn't in there yet
func shut_to(bread: Item, goal: float, secs: float, room := Vector2.ZERO) -> void:
	if shuts.has(bread.id) and absf(shuts[bread.id].goal - goal) < 0.004:
		return
	_shut(bread.id, goal, secs, room)
	if manqal._friends():
		_say_shut.rpc(bread.id, goal, secs, room)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_shut(id: int, goal: float, secs: float, room: Vector2) -> void:
	if is_finite(goal) and is_finite(secs) and room.is_finite():
		_shut(id, clampf(goal, 0.0, 1.0), clampf(secs, 0.0, 2.0), room.clampf(0.0, 0.10))


func _shut(id: int, goal: float, secs: float, room: Vector2) -> void:
	if not shuts.has(id):
		shuts[id] = _begun()
		_measure(id)
	var s: Dictionary = shuts[id]
	if room != Vector2.ZERO and not has_food(kitchen.thing(id)):
		s.size = room
	s.goal = goal
	s.speed = absf(goal - s.now) / maxf(secs, 0.01)


static func _begun() -> Dictionary:
	return {now = 0.0, goal = 0.0, speed = 1.0, size = Vector2(0.05, 0.022), long = 0.20, shown = -1.0}


## how much room the food in it takes: across, upwards and along
func _measure(id: int) -> void:
	var bread := kitchen.thing(id)
	if not shuts.has(id) or not has_food(bread):
		return
	var wide := 0.036
	var high := 0.016
	var long := 0.10
	if stuffed(bread) and bread.has_method("full"):
		var all: Vector3 = bread.full()
		long = maxf(long, all.x)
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
	shuts[id].size = Vector2(minf(wide, 0.100), minf(high, 0.080))
	shuts[id].long = minf(long, 0.30)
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
	if b.boss == Guests.NOBODY and kitchen.host() and s.goal < EATS:      # a traveler closes it before the first bite
		shut_to(b, EATS, 0.35)
	s.now = move_toward(s.now, s.goal, s.speed * dt)
	if absf(s.now - s.shown) > 0.008 or s.now == s.goal and s.shown != s.now:
		s.shown = s.now
		if s.now <= 0.0 and not has_food(b):
			b.call("flat")
		else:
			b.call("wrap", s.long, s.size.x, s.size.y, s.now)
	_handle(b, has_food(b), s.size)


## With food in it a bread is held by its lower end, a fist all round it, and stands up from there so that one sees into it.
## It is bitten from the other end
func _handle(b: Item, filled: bool, size: Vector2) -> void:
	var c := b.card
	if filled:
		var mid := Vector3(0, size.y * 0.5, 0)
		var thick := clampf(maxf(size.x, size.y) * 0.5 + 0.004, 0.020, 0.036)
		if not c.has("bare_grips"):
			c.bare_grips = c.grips
			c.carry = Vector3(48, 0, 30)                         # turned to you, so that you see what is in it
		if c.grips.is_empty() or c.grips[0].get("wrap", 0.0) != thick:
			if not c.grips.is_empty() and not c.grips[0].has("wrap"):
				c.bare_grips = c.grips                         # the bread has just thought of new ones for its own shape
			c.grips = [{bar = mid + Vector3(0, 0, 0.125), to = mid + Vector3(0, 0, 0.075), r = thick, wrap = thick}]
			b.set_meta("shape", {from = mid + Vector3(0, 0, -LONG), to = mid + Vector3(0, 0, LONG), up = Vector3.UP, half = thick})      # so a traveler holds it, see travelers/ware.gd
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
			if absf(p.x) < half.x + 0.01 and absf(p.z) < half.z + 0.01 and p.y > -0.01 and p.y < 0.09:
				out.append(it)
	return out


## Everything that lies on this bread belongs to it from now on. It moves together a little: beside the meat and over it, along the whole
## bread, so that the bread closes round it. What finds no room any more stays behind
func gather(bread: Item) -> void:
	var where := []
	var old := fill_of(bread)
	var inv := bread.global_transform.affine_inverse()
	var pile := Pile.new()
	var all := riders(bread)
	if all.is_empty() and old == null:
		return
	if old:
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
		seat = pile.room_for(it, seat)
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

	func _init() -> void:
		high.resize(MANY_X * MANY_Z)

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
	func room_for(it: Item, seat: Transform3D) -> Transform3D:
		var box := _flat(it, seat)
		var mid := box.get_center()
		var best := INF
		var at := Vector3.ZERO
		for z in range(1, MANY_Z - 1):
			for x in MANY_X:
				var p := Vector3((x + 0.5 - MANY_X * 0.5) * CELL, 0, (z + 0.5 - MANY_Z * 0.5) * CELL)
				if absf(p.x) + box.size.x * 0.5 > 0.056 and x != MANY_X / 2:
					continue
				var c := _cells(AABB(box.position + Vector3(p.x - mid.x, 0, p.z - mid.z), box.size))
				var y := 0.0
				for cz in range(c.position.y, c.end.y):
					for cx in range(c.position.x, c.end.x):
						y = maxf(y, high[cz * MANY_X + cx])
				var cost := y + absf(p.z - mid.z) * 0.10 + absf(p.x - mid.x) * 0.05 + absf(p.x) * 0.06
				if y + box.size.y < HIGH and cost < best:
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
		out[id] = [(fills[id] as Stowed).pack(), s.get("goal", 0.0), s.get("size", Vector2(0.05, 0.022)), s.get("long", 0.20)]
	for id: int in shuts:
		if not out.has(id):
			out[id] = [[], shuts[id].goal, shuts[id].size, shuts[id].long]
	return out


func unpack(w: Dictionary) -> void:
	fills.clear()
	shuts.clear()
	for id: int in w:
		if w[id][0]:
			var f := Stowed.new(null)
			f.unpack(w[id][0])
			fills[id] = f
		shuts[id] = _begun().merged({now = w[id][1], goal = w[id][1], size = w[id][2], long = w[id][3]}, true)


func tidy() -> void:
	for id: int in fills:
		(fills[id] as Stowed).clear()
	fills.clear()
	shuts.clear()
