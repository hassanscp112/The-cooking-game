class_name Bakery
extends Node
## Flour, dough, bread and noodles: what they need besides the things themselves. Lays its tools on the table, lets a pin roll out what
## is under it, and tells friends what was done to a dough. Only what the hands do travels, never shapes: everyone's dough does the same with it.

const PIN := 39000               # numbers of what lies here at the start: under Pantry.FIRST, over those of the players
const THICK := 0.021             # the pin
const CUP := 0.04                # so wide water and flour spread where they land

var kitchen: Kitchen
var table: Table
var batches := {}                # trough id -> what lies loose in it
var _rolls := {}                 # pin id -> where it was, for its turning
var _tell := {}                  # dough id -> seconds until the host's shape counts


func _ready() -> void:
	table = kitchen.bring_table("end_left")
	# numbers follow the order here: only add at the end
	var plan := [
		["pin", on(0.30, 0.305, 0, 0.0205)],
		["dough", on(0.30, -0.06)],
		["trough", on(-0.29, -0.11, 12)],
		["flour_sack", on(-0.545, 0.175, 30)],
		["scoop", on(-0.545, 0.175, 150, 0.262)],
		["water_jug", on(-0.235, 0.205, 35)],
		["leaven_jar", on(-0.075, 0.27)],
	]
	for i in plan.size():
		kitchen.make(plan[i][0], PIN + i, plan[i][1])
	_light_up(on(0.62, 0.25, 160))


## an oil lamp: at night it is dark over here
func _light_up(at: Transform3D) -> void:
	var lamp := Paint.part("res://dough/bakery.glb", "Lamp")
	lamp.material_override = Paint.mat("res://dough/bakery.png")
	lamp.transform = at
	lamp.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(lamp)
	var flame := MeshInstance3D.new()
	flame.mesh = QuadMesh.new()
	var m := ShaderMaterial.new()
	m.shader = preload("res://look/flame.gdshader")
	m.set_shader_parameter("grit", preload("res://assets/scans/stone.png"))
	m.set_shader_parameter("dots", Vector2(9, 12))
	flame.material_override = m
	flame.position = Vector3(0.056, 0.074, 0)
	flame.scale = Vector3(0.022, 0.042, 0.022)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.add_child(flame)
	_glow.light_color = Color("ffab62")
	_glow.omni_range = 2.2
	_glow.omni_attenuation = 1.1
	_glow.position = Vector3(0.05, 0.26, 0)
	lamp.add_child(_glow)


var _glow := OmniLight3D.new()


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
	var out := {}
	for id: int in batches:
		out[id] = batches[id].pack()
	return out


func unpack(w: Dictionary) -> void:
	for id: int in w:
		if kitchen.thing(id) and takes(kitchen.thing(id)):
			batch(kitchen.thing(id)).unpack(w[id])


## everything from the start. Only the host is asked
func tidy() -> void:
	for it: Item in kitchen.items.duplicate():
		if it is Dough and it.id != PIN + 1 and it.holders.is_empty():
			kitchen.vanish(it)
	_wipe()
	if _friends():
		_wipe.rpc()


@rpc("authority", "reliable", "call_remote", 4)
func _wipe() -> void:
	for b: Batch in batches.values():
		b.clear()


# ---------------------------------------------------------------- pin and dough

func _physics_process(_dt: float) -> void:
	if Engine.get_physics_frames() % 2:
		return
	for it in kitchen.items:
		if it.kind == "pin" and it.holders and it.mine():
			for d in kitchen.items:
				if d is Dough and d.lies():
					d.pinned(it.global_transform * Vector3(-0.23, 0, 0), it.global_transform * Vector3(0.23, 0, 0), THICK)


func _process(dt: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	_glow.light_energy = 1.15 + 0.05 * sin(t * 7.3) + 0.04 * sin(t * 13.1 + sin(t * 3.0))
	for id: int in _tell.keys():
		_tell[id] -= dt
		if _tell[id] <= 0.0:
			_tell.erase(id)
			if kitchen.thing(id) is Dough:
				kitchen.press_end(kitchen.thing(id))
			elif batches.has(id) and kitchen.host() and _friends():
				_say_batch.rpc(id, batches[id].pack())
	_look_at_batches()
	for it in kitchen.items:                                 # a pin that goes over the table turns, whoever holds it
		if it.kind == "pin" and it.holders:
			var p := it.global_position
			var was: Vector3 = _rolls.get(it.id, p)
			_rolls[it.id] = p
			var way := it.global_basis.x.cross(Vector3.UP).normalized()
			if p.y < kitchen.top_at(Vector2(p.x, p.z)) + 0.09 and absf(it.global_basis.x.y) < 0.2:
				it.skin.rotation.x -= (p - was).dot(way) / THICK


## something is done to a dough, here and at everybody's table
##   roll  [ax, az, bx, bz, low, move x, move z, thick]
##   edge  [way x, way z]      by  [metres]      let  [metres, and then turned by]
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


const NEEDS := {roll = 8, edge = 2, by = 1, let = 2, bit = 3, out = 3, off = 0}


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
				_join.call_deferred(d)
		"bit":
			d.take_bit(Vector2(w[0], w[1]), clampf(w[2], 0.015, 0.06))
		"out":
			d.pull_to(Vector3(w[0], w[1], w[2]), far)
		"off":
			d.let_bit()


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


@rpc("authority", "reliable", "call_remote", 4)
func _say_join(big: int, small: int) -> void:
	if kitchen.thing(big) is Dough and kitchen.thing(small) is Dough:
		(kitchen.thing(big) as Dough).swallow(kitchen.thing(small))
		kitchen._vanish(small, false)
