class_name Threads
extends Node3D
## What is pushed on to the narrow irons: shrimps, chunks of fish, onion, tomato ... the real pieces, just as somebody cut them.
## They sit there in the order they came, the first one nearest to the handle, and the iron goes through the middle of each.
##
## Over a fire every piece browns on the six sides of its box by itself. The host counts that and tells it; how done they are goes
## through the shared rules (cooking/morsels.gd). A child of Seafood.

const FIRST := 38830                     # numbers of the irons
const MANY := 4
const JAR := Vector3(1.605, Kitchen.TOP, -0.080)      # where it stands at first
const STARTS := 0.030                    # metres from the handle to the first piece
const ENDS := 0.425                      # and to the end of the last one
const WIDEST := 0.105                    # a longer piece doesn't stay on it
const LEAST := 0.007                     # and a thinner one breaks
const FLIES := 0.20                      # seconds from where it lay to the tip
const TICK := 0.25
const TELL := 0.6
const TRUTH := 4.0
const QUICK := 1.50                      # thin pieces over open coals

var kitchen: Kitchen
var on := {}                             # number of an iron -> Array of Bit
var shift := {}                          # number of an iron -> metres somebody has pushed everything on it towards the tip
var jar: Jar
var _t := 0.0
var _tell := 0.0
var _truth := 0.0
var _news := {}                          # irons my friends must hear of


## whatever part of the jar you point at, you mean an iron
class Jar:
	extends Pantry.Crate

	func gives(_p: Vector3) -> Item:
		for i in Threads.MANY:
			var s := kitchen.thing(Threads.FIRST + i)      # a crate has a FIRST of its own
			if s and s.shelved and s.global_position.distance_to(s.home.origin) < 0.05:
				return s
		return null


class Bit:
	var id := 0
	var sear := Skillet.Sear.new()
	var from := Transform3D()            # where it lay
	var way := 1.0                       # 0 it still lies there, 1 it is on the iron
	var at := 0.5                        # metres along the iron
	var goal := 0.0
	var half := 0.01                     # half its length along the iron
	var flip := 1.0                      # shrimps look to one side and the other in turn
	var told := -1.0


func _ready() -> void:
	jar = Jar.new()
	jar.kitchen = kitchen
	jar.collision_layer = 1
	jar.collision_mask = 0
	jar.position = JAR
	var m := MeshInstance3D.new()
	m.mesh = Seafood._mesh("Skewer_Jar")
	m.material_override = Paint.mat(Seafood.SHEET)
	jar.add_child(m)
	var c := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = 0.055
	s.height = 0.15
	c.shape = s
	c.position.y = 0.075
	jar.add_child(c)
	add_child(jar)
	for i in MANY:
		if kitchen.thing(FIRST + i) == null:
			kitchen.make("thin_skewer", FIRST + i, stands(i)).shelve(true)
		(kitchen.thing(FIRST + i) as ThinSkewer).threads = self


## its place in the jar: tip down in the sand, leaning to its rim
func stands(i: int) -> Transform3D:
	var a := i * TAU / MANY + 0.6 + 0.25 * (i % 2)
	var out := Vector3(cos(a), 0, sin(a))
	var up := (Vector3.UP + out * (0.11 + 0.03 * i)).normalized()                      # from the tip to the handle: its +z
	var x := up.cross(Vector3(0, 0, 1)).normalized()
	return jar.transform * Transform3D(Basis(x, up.cross(x), up), Vector3(0, 0.085, 0) + out * 0.004 + up * 0.46)


func home_for(it: Item, hit: Dictionary) -> Variant:
	if not it is ThinSkewer or has(it):
		return null
	var h: Variant = hit.get("collider")
	if h == jar or h is ThinSkewer and (h as Item).shelved and (h as Item).global_position.distance_to((h as Item).home.origin) < 0.05:
		return it.home
	return null


# ------------------------------------------------------------ what others ask

func has(iron: Item) -> bool:
	return on.has(iron.id) and not on[iron.id].is_empty()


func length(iron: Item) -> float:
	var l := 0.0
	for b: Bit in on.get(iron.id, []):
		l += b.half * 2.0
	return l


## Can this be pushed on to it? A food, cut or small enough, neither paper thin nor bigger than a hand, and not one a hand holds
func takes(iron: Item, o: Item) -> bool:
	if not o is Food or o.holders or o.afloat or o.carrier or o.is_heap() or o.dice or o is Carp and o.lump.volume > 9e-5:
		return false
	var b: Array = o.box()
	return (o is Shrimp or b[0][b[0].max_axis_index()] * 2.0 < WIDEST) and o.thin() > LEAST and length(iron) + _half(o) * 2.0 < ENDS - STARTS


## half the way the iron goes through it
func _half(o: Item) -> float:
	if o is Shrimp:
		return (o as Shrimp).takes_up() * (0.86 if o.lump == Foods.whole(o.kind) else 0.7)
	return (o.box()[0] as Vector3)[_axis(o)]


## The axis of its box that lies along the iron: slices one behind the other like coins, long pieces the long way
static func _axis(o: Item) -> int:
	var h: Vector3 = o.box()[0]
	var least := h.min_axis_index()
	return least if h[least] > 0.0055 or h[h.max_axis_index()] < 0.018 else 3 - least - h.max_axis_index()


## how it sits on the iron, as seen from there: x across its broad side, y up, -z to the tip. Zero is where the iron goes through
static func _sits(o: Item, flip: float) -> Transform3D:
	if o is Shrimp:                                           # it lies flat, its back to one side, and the iron goes through it twice
		var b := Basis(Vector3(0, 1, 0), Vector3(flip, 0, 0), Vector3(0, 0, -flip))
		return Transform3D(b, -(b * (o as Shrimp).eye()))
	var box: Basis = o.box()[1]
	var k := _axis(o)
	var h: Vector3 = o.box()[0]
	var i := (k + 1) % 3
	var j := (k + 2) % 3
	if h[i] < h[j]:                                           # its broad side lies flat over the coals
		var n := i
		i = j
		j = n
	var z: Vector3 = box[k]
	var x: Vector3 = box[i]
	var to := Basis(x, z.cross(x), z).inverse()               # from its own space to the iron's
	var lean := Basis(Vector3.BACK, 0.20 * flip) * Basis(Vector3.UP, 0.07 * flip)
	return Transform3D(lean * to, -(lean * to * o.heart()))


## salt, pepper, lemon that falls on a full iron: most of it on the pieces right there
func season(iron: Item, what: String, grams: float, place: Vector3) -> void:
	var all := Morsels.at(kitchen)
	var near := []
	for b: Bit in on.get(iron.id, []):
		var o := kitchen.thing(b.id)
		if o and o.global_position.distance_to(place) < 0.09:
			near.append(o)
	for o: Item in near:
		if all:
			all.season(o, Flavour.of(what, grams / near.size()))


func eats(iron: Item) -> Dictionary:
	var all := Morsels.at(kitchen)
	if all == null or not has(iron):
		return {}
	var bites: Array = on[iron.id].filter(func(b: Bit) -> bool: return kitchen.thing(b.id) != null).map(func(b: Bit) -> Dictionary: return all.bite(kitchen.thing(b.id)))
	return {how = "coals" if bites.any(func(m: Dictionary) -> bool: return m.how == "coals") else "none", bites = bites} if bites else {}


# ------------------------------------------------------------ on and off

## Pushes this piece on to the iron: it flies to the tip and slides down behind the others
func push(iron: Item, o: Item) -> void:
	_push(iron.id, o.id)
	if _friends():
		_say_push.rpc(iron.id, o.id)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_push(iron: int, id: int) -> void:
	_push(iron, id)


func _push(iron: int, id: int, there := false) -> Bit:
	var s := kitchen.thing(iron) as ThinSkewer
	var o := kitchen.thing(id)
	if s == null or not o is Food or o.holders or o.inside:
		return null
	var b := Bit.new()
	b.id = id
	b.from = o.global_transform
	b.way = 1.0 if there else 0.0
	var bits: Array = on.get_or_add(iron, [])
	b.flip = 1.0 if o is Shrimp or bits.size() % 2 == 0 else -1.0             # shrimps lie in one row, all the same way round
	bits.append(b)
	var m := Morsels.at(kitchen)
	if m and m.all.has(id):
		b.sear.done = m.all[id].done
		b.sear.brown.fill(m.all[id].brown)
	b.sear.wet.fill(0.55)
	o.ride(null)
	o.inside = s
	o.afloat = true
	o.by_spoon = true                                         # a hand means the iron, not what is on it
	o.settle()
	if o is Shrimp:
		o.bent = 1.0
		o.show_curl()
	if not there:
		Sfx.play("grab", o.global_position, 0.35, 1.3)
	return b


## All of it off again, in this order: what is at the tip goes first. Whoever pulls moves it from then on
func pull(iron: Item, n: int, v: Vector3) -> void:
	_pull(iron.id, n, v, kitchen.me())
	if _friends():
		_say_pull.rpc(iron.id, n, v)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_pull(iron: int, n: int, v: Vector3) -> void:
	if v.is_finite() and v.length() < 6.0:
		_pull(iron, n, v, multiplayer.get_remote_sender_id())


func _pull(iron: int, n: int, v: Vector3, who: int) -> void:
	var bits: Array = on.get(iron, [])
	for i in mini(n, bits.size()):
		var b: Bit = bits.pop_back()
		var o := kitchen.thing(b.id)
		if o:
			_loose(o)
			o.set_boss(who)
			if o.mine():
				o.fly(v, Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4)))
	if bits.is_empty():
		on.erase(iron)
		var s := kitchen.thing(iron) as ThinSkewer
		if s:
			s.covers(0, 0)


func _loose(o: Item) -> void:
	o.afloat = false
	o.by_spoon = false
	o.inside = null
	o.skin.visible = true
	if o is Shrimp:
		o.bent = 0.0
		o.show_curl()
	o.settle()
	o.reset_physics_interpolation()


## it gets less from the tip. What is all gone is taken away for good by the host
func eaten_to(iron: Item, share: float) -> void:
	var bits: Array = on.get(iron.id, [])
	var left := ceili(bits.size() * (1.0 - share) - 0.02)
	for i in bits.size():
		var o := kitchen.thing(bits[i].id)
		if o:
			o.skin.visible = i < left
	if share >= 0.999 and kitchen.host():
		for b: Bit in bits.duplicate():
			var o := kitchen.thing(b.id)
			if o:
				kitchen.vanish(o)


# ------------------------------------------------------------ every frame

func _process(dt: float) -> void:
	for i in MANY:                                            # back in the jar it stands fast again
		var it := kitchen.thing(FIRST + i)
		if it and not it.shelved and it.holders.is_empty() and it.inside == null and it.carrier == null and it.global_position.distance_squared_to(it.home.origin) < 0.0009 and it.global_basis.z.dot(it.home.basis.z) > 0.98:
			it.shelve(true)
			it.global_transform = it.home
	for id: int in on.keys():
		var s := kitchen.thing(id) as ThinSkewer
		if s == null:
			for b: Bit in on[id]:
				if kitchen.thing(b.id):
					_loose(kitchen.thing(b.id))
			on.erase(id)
			continue
		_keep(s, on[id], dt)
	_t += dt
	if _t >= TICK:
		if kitchen.host():
			for id: int in on:
				_cook(kitchen.thing(id), on[id], _t * (get_parent() as Seafood).haste)
		_t = 0.0
	if kitchen.host() and _friends():
		_tell += dt
		_truth += dt
		if _tell > TELL and _news:
			_tell = 0.0
			for id: int in _news:
				if on.has(id):
					_say_brown.rpc(id, _browns(on[id]))
			_news.clear()
		if _truth > TRUTH:
			_truth = 0.0
			_say_who.rpc(_who())


func _keep(s: ThinSkewer, bits: Array, dt: float) -> void:
	var at := STARTS
	var t := s.drawn()
	for i in range(bits.size() - 1, -1, -1):
		if kitchen.thing(bits[i].id) == null or kitchen.thing(bits[i].id).inside != s:
			bits.remove_at(i)
	for b: Bit in bits:
		var o := kitchen.thing(b.id)
		b.half = _half(o)
		b.goal = at + b.half + float(shift.get(s.id, 0.0))
		at += b.half * 2.0 + 0.0015
		var tip := 0.462 + b.half
		if b.way < 1.0:
			b.way = minf(1.0, b.way + dt / FLIES)
			b.at = tip
		else:
			b.at = b.goal + (b.at - b.goal) * exp(-dt * 13.0) if absf(b.at - b.goal) > 0.0002 else b.goal
		var seat := t * Transform3D(Basis(), Vector3(0, 0, -b.at)) * _sits(o, b.flip)
		if b.way < 1.0:
			var k := smoothstep(0.0, 1.0, b.way)
			seat = b.from.interpolate_with(seat, k)
			seat.origin.y += 0.05 * sin(PI * k)
		o.global_transform = seat.orthonormalized()
	s.covers(STARTS, at if bits else 0.0)


## the piece of an iron that is on its way to the tip just now, or null
func flying(iron: Item) -> Item:
	for b: Bit in on.get(iron.id, []):
		if b.way < 1.0:
			return kitchen.thing(b.id)
	return null


# ------------------------------------------------------------ the fire

func _cook(s: Item, bits: Array, dt: float) -> void:
	var all := Morsels.at(kitchen)
	if s == null or all == null:
		return
	for b: Bit in bits:
		var o := kitchen.thing(b.id) as Food
		if o == null or Heat.at(kitchen, o.global_transform * o.heart()) < 0.03:
			continue
		var box: Basis = o.box()[1]
		var place := o.global_transform * o.heart()
		var sum := 0.0
		for i in 6:
			b.sear.heats[i] = Heat.at(kitchen, place, o.global_basis * (box * Skillet.SIDES[i]))
			sum += b.sear.heats[i]
		Browning.step(b.sear.brown, b.sear.wet, b.sear.heats, dt)
		b.sear.done = Larder.cook(o.kind, b.sear.done, o.thin(), sum / 6.0 * 2.0 * QUICK, dt)
		var brown := b.sear.average()
		all.tell(o, {done = b.sear.done, brown = brown, black = b.sear.black(), how = "coals", heat = lerpf(all.of(o).heat(all.now), 92.0, 1.0 - exp(-dt / 9.0))})
		_drip(o, b, dt)
		if absf(brown + b.sear.done * 0.2 - b.told) > 0.012:
			b.told = brown + b.sear.done * 0.2
			o.set_brown(b.sear.brown)
			_news[s.id] = true


## juice and fat fall into the coals and hiss
func _drip(o: Food, b: Bit, dt: float) -> void:
	if randf() < dt * 0.30 * smoothstep(0.2, 0.8, b.sear.done) * (1.0 - smoothstep(1.2, 1.8, b.sear.done)):
		for p in kitchen.parts:
			if p.has_method("drip"):
				p.drip(o.global_position, 0.5)
		if randf() < 0.4:
			Sfx.play("hiss", o.global_position, 0.22, 1.35)


func _browns(bits: Array) -> PackedByteArray:
	var out := PackedByteArray()
	for b: Bit in bits:
		for x in b.sear.brown:
			out.append(clampi(int(x * 200.0 + 0.5), 0, 255))
	return out


@rpc("authority", "unreliable_ordered", "call_remote", 4)
func _say_brown(iron: int, w: PackedByteArray) -> void:
	_take_browns(on.get(iron, []), w)


func _take_browns(bits: Array, w: PackedByteArray) -> void:
	if w.size() != bits.size() * 6:
		return
	for n in bits.size():
		for i in 6:
			bits[n].sear.brown[i] = w[n * 6 + i] / 200.0
		var o := kitchen.thing(bits[n].id) as Food
		if o:
			o.set_brown(bits[n].sear.brown)


# ------------------------------------------------------------ playing together

func _friends() -> bool:
	return kitchen.linked() and not multiplayer.get_peers().is_empty()


func _who() -> Dictionary:
	var out := {}
	for id: int in on:
		out[id] = PackedInt32Array(on[id].map(func(b: Bit) -> int: return b.id))
	return out


## two friends took the same piece, or a message came late: as the host has it, so it is
@rpc("authority", "reliable", "call_remote", 4)
func _say_who(w: Dictionary) -> void:
	for iron: int in on.keys():
		for b: Bit in on[iron].duplicate():
			if not b.id in w.get(iron, PackedInt32Array()) and b.way >= 1.0 and absf(b.at - b.goal) < 0.01:
				on[iron].erase(b)
				if kitchen.thing(b.id):
					_loose(kitchen.thing(b.id))
	for iron: int in w:
		for id: int in w[iron]:
			if not on.get(iron, []).any(func(b: Bit) -> bool: return b.id == id):
				_push(iron, id, true)


func pack() -> Dictionary:
	var out := {}
	for id: int in on:
		out[id] = [PackedInt32Array(on[id].map(func(b: Bit) -> int: return b.id)), _browns(on[id])]
	return out


func unpack(w: Dictionary) -> void:
	_empty()
	for iron: int in w:
		for id: int in w[iron][0]:
			_push(iron, id, true)
		_take_browns(on.get(iron, []), w[iron][1])


func _empty() -> void:
	for id: int in on.keys():
		for b: Bit in on[id]:
			if kitchen.thing(b.id):
				_loose(kitchen.thing(b.id))
	on.clear()


func tidy() -> void:
	_empty()
	for i in MANY:
		var s := kitchen.thing(FIRST + i) as ThinSkewer
		if s and s.holders.is_empty():
			s.covers(0, 0)
			s.global_transform = s.home
			s.shelve(true)
