class_name Bakery
extends Node
## Flour, dough, bread and noodles: what they need besides the things themselves. Lays its tools on the table, lets a pin roll out what
## is under it, and tells friends what was done to a dough. Only what the hands do travels, never shapes: everyone's dough does the same with it.

const PIN := 39000               # numbers of what lies here at the start: under Pantry.FIRST, over those of the players
const THICK := 0.021             # the pin
const CUP := 0.04                # so wide water and flour spread where they land
const AGAIN := 5.0               # seconds until the leaven has come up again in its pot
const JAR := 6                   # the number of the first bit of it, from PIN
const JAR_AT := Vector2(-0.76, 0.235)

var kitchen: Kitchen
var table: Table
var batches := {}                # trough id -> what lies loose in it
var _rolls := {}                 # pin id -> where it was, for its turning
var _tell := {}                  # dough id -> seconds until the host's shape counts
var dust: FlourDust              # the flour on the board
var breads: Breads
var slices: NoodleCuts
var sticks: Sticks
var loaves: Loaves
var turnovers: Turnovers             # dough closed over whatever lies on it
var clumps: Clumps                   # a handful of any mix, shaped by hand
var pot: Pantry.Crate            # the leaven pot: point at it and you mean the old dough in it


func _ready() -> void:
	table = kitchen.bring_table("end_left")
	# numbers follow the order here: only add at the end
	# flour, water, leaven and the trough stand together at your left, before the open flour. In the middle it is free for the dough, and at your right for
	# whatever you bring. Nothing tall stands before the step with what goes on a pizza. Where a ring is worn into the wood: tools/stations/bakers_bench.py
	var plan := [
		["pin", on(0.03, 0.265, 0, 0.0205)],
		["dough", on(0.10, -0.06)],
		["trough", on(-0.60, -0.075, 12)],
		["flour_bin", table.global_transform * Transform3D(Basis(), Vector3(1.205, 0.635, 0))],
		["flour_scoop", on(-0.925, -0.06, 172, 0.02)],
		["water_jug", on(-0.94, 0.19, 35)],
		["dough", on(JAR_AT.x, JAR_AT.y, 0, 0.058)],         # JAR
		["flour_dish", on(-0.36, 0.215, 70)],
		["cloth", on(0.86, 0.06, 8)],
	]
	for i in plan.size():
		kitchen.make(plan[i][0], PIN + i, plan[i][1])
	kitchen.thing(PIN + 3).shelve(true)                      # nobody carries that away
	dust = FlourDust.new(table)
	add_child(dust)
	_put_up_pot(on(JAR_AT.x, JAR_AT.y))
	breads = Breads.new()
	add_child(breads)
	breads.set_up(self, PIN + plan.size())
	slices = NoodleCuts.new()
	add_child(slices)
	slices.set_up(self)
	sticks = Sticks.new()
	add_child(sticks)
	sticks.set_up(self, PIN + plan.size() + 1, on(0.98, 0.245))
	loaves = Loaves.new()
	add_child(loaves)
	loaves.set_up(self)
	turnovers = Turnovers.new()
	turnovers.set_up(self)
	add_child(turnovers)
	clumps = Clumps.new()
	clumps.set_up(self)
	add_child(clumps)


## what is in a bread, for whoever judges it, see cooking/dish.gd
func eats(it: Item) -> Dictionary:
	return sticks.eats(it) if it is BreadStick else loaves.eats(it) if it is Loaf else breads.eats(it)


## what goes along when a cook moves the flour table, see moves/
func station_takes(station: String) -> Array:
	return [pot, sticks.jar, dust] if station == "flour" else []


func station_moved(station: String, by: Transform3D) -> void:
	if station == "flour":
		for c: Pantry.Crate in [pot, sticks.jar]:
			for i in c.places.size():
				c.places[i] = by * c.places[i]


## the leaven pot stands fast. What is taken out of it comes up again
## the pile of flat breads can be moved on the cart's table (moves/on_cart.gd)
func counter_pieces() -> Dictionary:
	return {breads = {at = breads.pile.global_transform, half = Vector2(Flatbread.HALF.x, Flatbread.HALF.y) * 0.95, high = Breads.LIES * 0.0098, body = breads.pile}} if breads else {}


func counter_piece_at(_piece: String, to: Transform3D) -> void:
	breads.lies_at(to)


func _put_up_pot(at: Transform3D) -> void:
	pot = Pantry.Crate.new()
	pot.kitchen = kitchen
	pot.kind = "dough"
	pot.half = Vector3(0.05, 0.05, 0.05)
	pot.collision_layer = 1
	pot.collision_mask = 0
	pot.transform = at
	pot.places.append(at * Transform3D(Basis(), Vector3(0, 0.058, 0)))
	pot.ids.append(PIN + JAR)
	pot.gone.append(0.0)
	var skin := Paint.part("res://dough/bakery.glb", "Leaven")
	skin.material_override = Paint.mat("res://dough/bakery.png")
	pot.add_child(skin)
	var c := CollisionShape3D.new()
	c.shape = CylinderShape3D.new()
	c.shape.radius = 0.054
	c.shape.height = 0.080
	c.position.y = 0.040
	pot.add_child(c)
	add_child(pot)
	_old(PIN + JAR)


func _old(id: int) -> void:
	var d := kitchen.thing(id) as Dough
	if d:
		d.old()
		d.shelve(true)
		pot.ids[0] = id


@rpc("authority", "reliable", "call_remote", 4)
func _say_leaven(id: int) -> void:
	if kitchen.thing(id) == null:
		kitchen.make("dough", id, pot.places[0])
		_old(id)
		(kitchen.thing(id) as Dough).comes_up()


func _look_at_pot(dt: float) -> void:
	var it := kitchen.thing(pot.ids[0])
	if it and it.shelved:
		pot.gone[0] = 0.0
		return
	pot.gone[0] += dt
	if kitchen.host() and pot.gone[0] > AGAIN:
		pot.gone[0] = 0.0
		var id := kitchen.new_id()
		if _friends():
			_say_leaven.rpc(id)
		_say_leaven(id)


## a place on the bakery's table as the cook sees it: so far to the right of its middle and so far away, metres, turned by degrees
func on(right: float, far: float, turn := 0.0, up := 0.0) -> Transform3D:
	var p := table.out(Vector2(-right, far))
	return Transform3D(Basis(Vector3.UP, table.turn + PI + deg_to_rad(turn)), Vector3(p.x, table.top + 0.002 + up, p.y))


# ---------------------------------------------------------------- the trough

func batch(v: Item) -> Batch:
	if not batches.has(v.id):
		var b := Batch.new()
		b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		b.top_level = true
		add_child(b)
		batches[v.id] = b
	return batches[v.id]


## Liquids and Grains ask this before they fill something: what falls into a trough belongs to its batch
func takes(v: Item) -> bool:
	return v.kind == "trough"


## every PC works this out for itself
func pour_in(v: Item, what: Dictionary, _degrees: float, place: Vector3) -> void:
	var q := v.global_transform.affine_inverse() * place
	var clean := {}
	for kind: String in what:
		if not kind[0] in "@#":                              # pieces of something have no business in here
			clean["flour" if kind == "flour" else kind] = what[kind]
	var d := dough_in(v)
	if d and Vector2(place.x - d.global_position.x, place.z - d.global_position.z).length() < d.radius:
		d.strew(clean)
	else:
		batch(v).put(clean, q.x, q.z, CUP)


## the trough a dough lies in, or null
func trough_under(d: Item) -> Item:
	for it in kitchen.items:
		if it.kind == "trough" and it.holders.is_empty() and absf(it.global_position.y - d.global_position.y) < 0.09 \
				and Vector2(it.global_position.x - d.global_position.x, it.global_position.z - d.global_position.z).length_squared() < 0.0144:
			return it
	return null


## the dough that lies in this trough
func dough_in(v: Item) -> Dough:
	for it in kitchen.items:
		if it is Dough and it.holders.is_empty() and it.inside == null and Vector2(it.global_position.x - v.global_position.x, it.global_position.z - v.global_position.z).length() < 0.13 and absf(it.global_position.y - v.global_position.y) < 0.08:
			return it
	return null


func _look_at_batches() -> void:
	for id: int in batches.keys():
		var v := kitchen.thing(id)
		if v == null:
			batches[id].queue_free()
			batches.erase(id)
		else:
			batches[id].run(v)


## a hand mixes in there: its place, how low its fingers are, how far it has moved since the last time. All in the trough's own space
func stir(v: Item, at: Vector2, low: float, by: Vector2) -> void:
	var with := [snappedf(at.x, 0.0005), snappedf(at.y, 0.0005), snappedf(low, 0.0005), snappedf(by.x, 0.0002), snappedf(by.y, 0.0002)]
	_stir(v, with)
	if _friends():
		_hear_stir.rpc(v.id, with)


func _stir(v: Item, w: Array) -> void:
	var b := batch(v)
	var d := dough_in(v)
	if d and d.grams() < b.grams() * 0.5:                    # a bit of leaven in the flour: it goes to pieces in it
		if kitchen.host():
			if _friends():
				_say_crumble.rpc(v.id, d.id)
			_say_crumble(v.id, d.id)
		d = null
	if d:                                                    # the lump is there already: going round, it picks up the rest
		_gather(d, 0.12)
		d._work_in(0.05)
	b.stir(w[0], w[1], w[2], Vector2(w[3], w[4]).limit_length(0.06))
	_tell[v.id] = 1.2
	if kitchen.host() and d == null and b.caught():
		_becomes_dough(v)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_stir(id: int, w: Array) -> void:
	if kitchen.thing(id) and takes(kitchen.thing(id)) and _numbers(w, 5):
		_stir(kitchen.thing(id), w)


@rpc("authority", "reliable", "call_remote", 4)
func _say_crumble(trough: int, id: int) -> void:
	var v := kitchen.thing(trough)
	var d := kitchen.thing(id) as Dough
	if v and d:
		var q := v.global_transform.affine_inverse() * d.global_position
		for much: Dictionary in [d.mix, d.loose]:
			batch(v).put(much, q.x, q.z, 0.05, 0.6)
		kitchen._vanish(id, true)


## it has caught together: the host lifts the lump out of the batch, the others get it whole
func _becomes_dough(v: Item) -> void:
	var b := batch(v)
	var l := b.lump()
	var id := kitchen.new_id()
	var at := v.global_transform * Vector3(l.at.x, Batch.floor_at(0.05), l.at.y)
	var d: Dough = kitchen.make("dough", id, Transform3D(v.global_basis.orthonormalized(), at))
	d.lay_over(l)
	if _friends():
		_say_lump.rpc(v.id, id, d.global_transform, d.pack(), b.pack())
	became.emit(v, d)


signal became(trough: Item, dough: Dough)


@rpc("authority", "reliable", "call_remote", 4)
func _say_lump(trough: int, id: int, at: Transform3D, dough: PackedByteArray, rest: PackedByteArray) -> void:
	var v := kitchen.thing(trough)
	if v == null or kitchen.thing(id):
		return
	batch(v).unpack(rest)
	var d: Dough = kitchen.make("dough", id, at)
	d.unpack(dough)
	became.emit(v, d)


@rpc("authority", "reliable", "call_remote", 4)
func _say_batch(id: int, data: PackedByteArray) -> void:
	if kitchen.thing(id) and takes(kitchen.thing(id)):
		batch(kitchen.thing(id)).unpack(data)


func _friends() -> bool:
	return kitchen.linked() and not multiplayer.get_peers().is_empty()


static func _numbers(w: Array, many: int) -> bool:
	return w.size() == many and w.all(func(k: Variant) -> bool: return (k is float or k is int) and is_finite(k) and absf(k) < 2.0)


## for a friend who comes later
func pack() -> Dictionary:
	var out := {dust = dust.pack(), breads = breads.pack(), sticks = sticks.pack(), leaven = pot.ids[0] if kitchen.thing(pot.ids[0]) and kitchen.thing(pot.ids[0]).shelved else 0}
	for id: int in batches:
		out[id] = batches[id].pack()
	out.loaves = {}
	for it in kitchen.items:
		if it is Loaf:
			out.loaves[it.root] = it.made
	return out


## What each loaf was made of comes before everything else: the cuts are made again on the bread as it is, or a big one lost the last slices of it
func unpack_first(w: Dictionary) -> void:
	var l: Variant = w.get("loaves")
	if l is Dictionary:
		for id: Variant in l:
			if id is int and Loaf.good(l[id]):
				Loaf.grown[id] = l[id]


func unpack(w: Dictionary) -> void:
	dust.unpack(w.dust)
	breads.unpack(w.get("breads", 0))
	sticks.unpack(w.get("sticks", 0))
	pot.gone[0] = 0.0
	if w.leaven:
		_old(w.leaven)
	else:
		pot.ids[0] = 0
	for id: Variant in w:
		if id is int and kitchen.thing(id) and takes(kitchen.thing(id)):
			batch(kitchen.thing(id)).unpack(w[id])


## everything from the start. Only the host is asked
func tidy() -> void:
	for it: Item in kitchen.items.duplicate():
		if (it is Dough and it.id != PIN + 1 or it is ShapedDough) and it.holders.is_empty() and not it.shelved:
			kitchen.vanish(it)
		elif it is BreadStick and it.holders.is_empty() and not it.id in sticks.jar.ids:
			kitchen.vanish(it)
		elif it is Cloth:
			cover(it, null)
	_wipe()
	if _friends():
		_wipe.rpc()


@rpc("authority", "reliable", "call_remote", 4)
func _wipe() -> void:
	for b: Batch in batches.values():
		b.clear()
	dust.clear()


# ---------------------------------------------------------------- what is strewn, dusted and laid over

## salt, spices, flour out of somebody's bowl, see strew/strew.gd. It lies on the dough until it is kneaded in, or falls into the trough
func strewn(thing_: Item, what: String, grams: float, place: Vector3) -> bool:
	if not (thing_ is Dough and not thing_.shelved or takes(thing_)):
		return false
	if grams > 0.0:
		_strewn(thing_.id, what, grams, place)
		if _friends():
			_strewn.rpc(thing_.id, what, grams, place)
	return true


@rpc("any_peer", "reliable", "call_remote", 4)
func _strewn(id: int, what: String, grams: float, place: Vector3) -> void:
	var it := kitchen.thing(id)
	if it == null or not is_finite(grams) or grams <= 0.0 or grams > 100.0 or not place.is_finite() or not Larder.ALL.has(what) and what != "flour":
		return
	var much := {("~salt" if what == "salt" else what): grams}
	if it is Dough:
		(it as Dough).strew(much)
	elif takes(it):
		pour_in(it, much, 20.0, place)


## what trickles past everything onto the board stays there, see Strew
func strewed(held: Item, grams: float) -> void:
	if held.card.get("dry", "") is not String or held.card.get("dry", "") != "flour":
		return
	var strew := kitchen.get_node_or_null("Strew") as Strew
	var out := held.global_basis.y
	var p := Strew.lip_of(held) + Vector3(out.x, 0, out.z).normalized() * 0.012
	if strew == null or not on_board(Vector3(p.x, table.top, p.z)) or strew._under(p, held).item != null:
		return
	_bag.z += grams
	_bag_at = _bag_at.lerp(Vector2(p.x, p.z), grams / _bag.z)


var _bag := Vector3.ZERO         # z: grams that are not told yet
var _bag_at := Vector2.ZERO
var _bag_t := 0.0


func _look_at_dust(dt: float) -> void:
	_bag_t += dt
	if _bag_t < 0.10:
		return
	_bag_t = 0.0
	if _bag.z > 0.0:
		var q := table.mine(_bag_at)
		_dust(q, _bag.z)
		if _friends():
			_dust.rpc(q, _bag.z)
		_bag.z = 0.0
	_step += 1
	for it in kitchen.items:                                 # and what lies in it gets floury
		if it is Dough and it.lies() and (it.id + _step) % 3 == 0 and on_board(it.global_position) and trough_under(it) == null:
			var d := it as Dough
			var much := dust.take(table.mine(Vector2(d.global_position.x, d.global_position.z)), d.radius * 0.95, 0.03 if d.floury < 0.95 else 0.0)
			d.floury = maxf(minf(much * 1.6, 1.0), d.floury * 0.985)


var _step := 0


@rpc("any_peer", "reliable", "call_remote", 4)
func _dust(q: Vector2, grams: float) -> void:
	if q.is_finite() and grams > 0.0 and grams < 50.0:
		dust.put(q, grams)


## a place on the board of this table
func on_board(p: Vector3) -> bool:
	return absf(p.y - table.top) < 0.02 and table.gap(Vector2(p.x, p.z)) < 0.001


## the cloth over a dough or a trough, or, with null, off it
func cover(cloth: Cloth, what: Item) -> void:
	kitchen.claim(cloth)
	cloth.lay(what)
	Sfx.play("fold", cloth.global_position, 0.5)
	if _friends():
		_say_cover.rpc(cloth.id, what.id if what else 0)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_cover(id: int, what: int) -> void:
	var on := kitchen.thing(what) if what else null
	if kitchen.thing(id) is Cloth and (on == null or on is Dough or on is ShapedDough or takes(on)):
		(kitchen.thing(id) as Cloth).lay(on)


func _look_at_cloths() -> void:
	var under := {}
	for it in kitchen.items:
		if it is Cloth and it.over:
			under[it.over] = true
			for beside: Variant in it.also:
				if is_instance_valid(beside):
					under[beside.id] = true
	for it in kitchen.items:
		if it is Dough:
			var v := trough_under(it) if under else null
			it.cover = 1.0 if under.has(it.id) or v and under.has(v.id) else 0.0
		elif it is ShapedDough:
			it.cover = 1.0 if under.has(it.id) else 0.0


## Small things that lie on a dough when it is folded go into it: chopped herbs, onion, a piece of leaven beside them. Only the host decides
func _fold_in(d: Dough) -> void:
	for it: Item in kitchen.items.duplicate():
		if it is Dough or it is Cloth or not it.card.get("food", false) or it.shelved or it.holders or it.inside or it.carrier or it.mass > 0.045:
			continue
		var q := d.global_transform.affine_inverse() * it.global_position
		if Vector2(q.x, q.z).length() < d.radius and q.y > -0.01 and q.y < d.tall + 0.06:
			if _friends():
				_say_fold_in.rpc(d.id, it.kind, it.mass * 1000.0)
			_say_fold_in(d.id, it.kind, it.mass * 1000.0)
			kitchen.vanish(it, true)


@rpc("authority", "reliable", "call_remote", 4)
func _say_fold_in(id: int, kind: String, grams: float) -> void:
	if kitchen.thing(id) is Dough:
		(kitchen.thing(id) as Dough).strew({kind: grams})


## what a speck of it looks like
static func tint_of(kind: String) -> Color:
	if not _tints.has(kind):
		var c := Color(0.35, 0.27, 0.14)
		if kind in GREEN:
			c = Color(0.20, 0.30, 0.09)
		elif Foods.ALL.has(kind):
			c = Foods.ALL[kind].get("stain", Foods.ALL[kind].out)
		for card: Dictionary in Cards.all.values():
			if card.get("dry", "") is String and card.get("dry", "") == kind and card.has("dust"):
				c = card.dust
		_tints[kind] = c
	return _tints[kind]


static var _tints := {}
const GREEN := ["parsley", "mint", "dill", "thyme", "wild_garlic", "sorrel", "spinach"]


# ---------------------------------------------------------------- pin and dough

func _physics_process(_dt: float) -> void:
	if Engine.get_physics_frames() % 2:
		return
	for it: Item in kitchen.of("pin"):
		if it.holders and it.mine():
			for d: Dough in kitchen.every(Dough):
				if d.lies():
					d.pinned(it.global_transform * Vector3(-0.23, 0, 0), it.global_transform * Vector3(0.23, 0, 0), THICK)


func _process(dt: float) -> void:
	for id: int in _tell.keys():
		_tell[id] -= dt
		if _tell[id] <= 0.0:
			_tell.erase(id)
			if kitchen.thing(id) is Dough:
				kitchen.press_end(kitchen.thing(id))
			elif batches.has(id) and kitchen.host() and _friends():
				_say_batch.rpc(id, batches[id].pack())
	_look_at_batches()
	_look_at_pot(dt)
	_look_at_dust(dt)
	if Engine.get_process_frames() % 20 == 0:
		_look_at_cloths()
	for it: Item in kitchen.of("pin"):                       # a pin that goes over the table turns, whoever holds it
		if it.holders:
			var p := it.global_position
			var was: Vector3 = _rolls.get(it.id, p)
			_rolls[it.id] = p
			var way := it.global_basis.x.cross(Vector3.UP).normalized()
			if p.y < kitchen.top_at(Vector2(p.x, p.z)) + 0.09 and absf(it.global_basis.x.y) < 0.2:
				it.skin.rotation.x -= (p - was).dot(way) / THICK


## something is done to a dough, here and at everybody's table
##   roll  [ax, az, bx, bz, low, move x, move z, thick]
##   edge  [way x, way z]      by  [metres]      let  [metres, and then turned by]
##   flat  [low, how much of the way]                      the round cushion of the tannour is pressed on it
##   bit   [x, z, wide]        out [x, y, z]     off  []       a bit of it is pulled at, so far, and let go of again
func act(d: Dough, what: String, with: Array) -> void:
	_do(d, what, with)
	tell(d, what, with)


func tell(d: Dough, what: String, with: Array) -> void:
	if _friends():
		_hear.rpc(d.id, what, with)


## a moment after the last touch the host's shape counts for everybody
func done(d: Dough) -> void:
	_tell[d.id] = 0.3


const NEEDS := {roll = 8, edge = 2, by = 1, let = 2, bit = 3, out = 3, off = 0, whirl = 2, flat = 2}


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear(id: int, what: String, with: Array) -> void:
	if not kitchen.thing(id) is Dough or not _numbers(with, NEEDS.get(what, -1)):
		return
	_do(kitchen.thing(id), what, with, true)


func _do(d: Dough, what: String, w: Array, far := false) -> void:
	match what:
		"roll":
			var from := Vector2(w[0], w[1])
			var to := Vector2(w[2], w[3])
			if from.distance_to(to) > 0.1 and w[7] > 0.004 and w[7] < 0.06:
				d.roll(from, to, w[4], Vector2(w[5], w[6]).limit_length(0.08), w[7])
		"edge":
			if Vector2(w[0], w[1]).length() > 0.5:
				d.take_edge(Vector2(w[0], w[1]))
		"by":
			d.fold_to(w[0], far)
		"let":
			d.fold_to(w[0])
			d.let_edge()
			d.spin(w[1])
			_gather(d, 0.5)
			if kitchen.host():
				_fold_in.call_deferred(d)
				_join.call_deferred(d)
		"bit":
			d.take_bit(Vector2(w[0], w[1]), clampf(w[2], 0.015, 0.06))
		"out":
			d.pull_to(Vector3(w[0], w[1], w[2]), far)
		"off":
			d.let_bit()
		"flat":
			d.flatten(w[0], clampf(w[1], 0.0, 1.0))
		"whirl":
			d.whirl = clampf(w[0], -1.0, 1.0) * 12.0
			if w[1] > 0.0:
				d.on_fists(minf(w[1], 0.06))
			else:
				d.off_fists()


## what still lies loose around it in the trough sticks to a dough
func _gather(d: Dough, share: float) -> void:
	var v := trough_under(d)
	if v == null or not batches.has(v.id) or batches[v.id].empty():
		return
	var q := v.global_transform.affine_inverse() * d.global_position
	d.strew(batches[v.id].sticks(q.x, q.z, d.radius + 0.035, share))


# ---------------------------------------------------------------- one dough becomes two, or two one

## A knife goes through: `at` is a point of the line, `n` square to it, in the dough's own space. Gives back what lies on the side n points to
func cut(d: Dough, at: Vector2, n: Vector2) -> Dough:
	if not d.can_cut(at, n):
		return null
	return _two(d, "cut", [snappedf(at.x, 0.0002), snappedf(at.y, 0.0002), n.x, n.y])


## the bit that somebody is pulling at comes off: a dough of its own
func tear(d: Dough) -> Dough:
	return _two(d, "tear", [d.pull.at.x, d.pull.at.y, d.pull.r, d.pull.by.x, d.pull.by.y, d.pull.by.z]) if d.pull else null


## A piece of a dough of about so many grams, from the side that lies nearest to `from` (in the world), as a dough of its own. For whoever needs only some
func piece(d: Dough, grams: float, from: Vector3) -> Dough:
	var r := clampf(sqrt(grams / Dough.DENSE * 1e-6 / (PI * maxf(d.tall, 0.004))), 0.012, d.radius * 0.6)
	var q := d.global_transform.affine_inverse() * from
	var way := Vector2(q.x, q.z).normalized()
	act(d, "bit", [way.x * (d.edge_at(way) - r), way.y * (d.edge_at(way) - r), r])
	return tear(d)


func _two(d: Dough, how: String, w: Array) -> Dough:
	var id := kitchen.new_id()
	var other := _part(d, how, w, id)
	kitchen.claim(other)
	if _friends():
		_hear_part.rpc(d.id, how, w, id)
	done(d)
	done(other)
	return other


func _part(d: Dough, how: String, w: Array, id: int) -> Dough:
	var other: Dough = kitchen.make("dough", id, d.global_transform)
	if how == "cut":
		d.cut(Vector2(w[0], w[1]), Vector2(w[2], w[3]).normalized(), other)
	else:
		d.take_bit(Vector2(w[0], w[1]), clampf(w[2], 0.01, 0.06))
		d.pull_to(Vector3(w[3], w[4], w[5]))
		d.tear(other)
	return other


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_part(id: int, how: String, w: Array, new_id: int) -> void:
	if kitchen.thing(id) is Dough and kitchen.thing(new_id) == null and _numbers(w, {cut = 4, tear = 6}.get(how, -1)):
		_part(kitchen.thing(id), how, w, new_id)


## A dumpling is pinched off the dough that somebody holds, and falls from here. Null: that was the last of it, and it isn't dough any more
func pinch(d: Item, at: Transform3D, speed: Vector3) -> Dumpling:
	var id := kitchen.new_id()
	var o := _pinch(d, id, at)
	o.set_boss(kitchen.me())
	o.fly(speed, Vector3(randf_range(-9, 9), randf_range(-4, 4), randf_range(-9, 9)))
	if _friends():
		_hear_pinch.rpc(d.id, id, at)
	if d.call("grams") < Dumpling.GRAMS * 0.6:
		kitchen.vanish(d)
	return o


func _pinch(d: Item, id: int, at: Transform3D) -> Dumpling:
	var all: float = d.call("grams")
	var share := minf(Dumpling.GRAMS / maxf(all, 0.1), 1.0)
	if all < Dumpling.GRAMS * 1.6:                           # the rest of it goes along
		share = 1.0
	var o := kitchen.make(Dumpling.KIND, id, at) as Dumpling
	o.made_of(d, share)
	if Morsels.at(kitchen) and kitchen.host():
		Morsels.at(kitchen).tell(o, {mix = Dough.known(o.mix)})
	d.call("less", share)
	Sfx.play("dough_pull", at.origin, 0.35, randf_range(1.25, 1.5))
	return o


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_pinch(id: int, new_id: int, at: Transform3D) -> void:
	var d := kitchen.thing(id)
	if (d is Dough or d is ShapedDough) and kitchen.thing(new_id) == null and at.is_finite():
		_pinch(d, new_id, at).set_boss(multiplayer.get_remote_sender_id())


## What touches a dough while it is kneaded becomes part of it. Only the host decides that
func _join(d: Dough) -> void:
	for it in kitchen.items:
		if it is Dough and it != d and it.lies() and it.pull.is_empty() and it.bend.is_empty() \
				and Vector2(it.global_position.x - d.global_position.x, it.global_position.z - d.global_position.z).length() < d.radius + it.radius * 0.45:
			var big: Dough = d if d.amount() > it.amount() else it
			var small: Dough = it if big == d else d
			if _friends():
				_say_join.rpc(big.id, small.id)
			_say_join(big.id, small.id)
			return


## a piece in the hand is pressed into a dough: whoever does it says so
func press_in(small: Dough, big: Dough) -> void:
	if _friends():
		_hear_join.rpc(big.id, small.id)
	_say_join(big.id, small.id)
	done(big)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_join(big: int, small: int) -> void:
	if big != small:
		_say_join(big, small)


@rpc("authority", "reliable", "call_remote", 4)
func _say_join(big: int, small: int) -> void:
	if kitchen.thing(big) is Dough and kitchen.thing(small) is Dough:
		(kitchen.thing(big) as Dough).swallow(kitchen.thing(small))
		Sfx.play("flop", kitchen.thing(big).global_position, 0.4)
		kitchen._vanish(small, false)
