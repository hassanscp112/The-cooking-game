class_name Sticks
extends Node
## Small dough that hands roll into balls and ropes, the sticks a rope goes round, and their baking over a fire. A child of the Bakery.
## The jar stands on the flour table. What the hands do is told to friends, everyone works out the shapes and the browning alike,
## and now and then the host says how brown a bread really is.

const MANY := 3                  # sticks in the jar
const MOST := 10                 # no more of them than this in the whole kitchen
const AGAIN := 2.5               # seconds until the next one is in the jar
const BEAT := 0.2                # seconds between two sums about baking
const LEAN := 0.60               # how far a stick by the fire leans over it, radians
const STANDS := 0.80             # so far from the middle of the fire it stands
const DEEP := 0.05               # and so deep in the ground
const APART := 0.13              # from one to the next

var bakery: Bakery
var kitchen: Kitchen
var jar: Pantry.Crate
var winding := {}                # a stick's number -> {rope, much, coil, begins}
var _beat := 0.0
var _tell := {}                  # number -> seconds until friends hear what the host knows
var _white := Wisps.new()
var _smoke := Wisps.new()


func set_up(in_bakery: Bakery, first: int, at: Transform3D) -> void:
	bakery = in_bakery
	kitchen = bakery.kitchen
	name = "Sticks"
	jar = Pantry.Crate.new()
	jar.kitchen = kitchen
	jar.kind = "bread_stick"
	jar.half = Vector3(0.05, 0.075, 0.05)
	jar.collision_layer = 1
	jar.collision_mask = 0
	jar.transform = at
	var m := Paint.part("res://dough/bakery.glb", "Stick_Jar")
	m.material_override = Paint.mat("res://dough/bakery.png")
	jar.add_child(m)
	var c := CollisionShape3D.new()
	c.shape = CylinderShape3D.new()
	c.shape.radius = 0.053
	c.shape.height = 0.147
	c.position.y = 0.0735
	jar.add_child(c)
	add_child(jar)
	for i in MANY:
		jar.places.append(at * _in_jar(i))
		jar.ids.append(first + i)
		jar.gone.append(0.0)
		kitchen.make("bread_stick", first + i, jar.places[i]).shelve(true)
	add_child(_white)
	var s: ShaderMaterial = _smoke.material_override
	s.shader = preload("res://pan/smoke.gdshader")
	s.set_shader_parameter("lamp", Color(0.50, 0.53, 0.58))
	add_child(_smoke)


## tip down, leaning to the rim, each another way
static func _in_jar(i: int) -> Transform3D:
	var a := 0.5 + i * TAU / MANY
	var out := Vector3(cos(a), 0, sin(a))
	var z := (Vector3.UP + out * 0.20).normalized()          # its handle
	var x := z.cross(Vector3(0, 0, 1)).normalized()
	return Transform3D(Basis(z.cross(x).cross(z).normalized(), z.cross(x).normalized(), z).orthonormalized(), out * -0.022 + Vector3.UP * 0.014 - z * BreadStick.POINT)


func _process(dt: float) -> void:
	_beat += dt
	if _beat >= BEAT:
		_bake(_beat)
		_beat = 0.0
	_vapour(dt)
	for i in MANY:
		var it := kitchen.thing(jar.ids[i])
		if it and it.shelved and not (it as BreadStick).stands:
			jar.gone[i] = 0.0
			continue
		jar.gone[i] += dt
		if kitchen.host() and jar.gone[i] > AGAIN:
			jar.gone[i] = 0.0
			if kitchen.of("bread_stick").size() < MOST:
				var id := kitchen.new_id()
				if bakery._friends():
					_say_next.rpc(i, id)
				_say_next(i, id)
	if kitchen.host():
		_put_back()


@rpc("authority", "reliable", "call_remote", 4)
func _say_next(i: int, id: int) -> void:
	if i < 0 or i >= MANY:
		return
	jar.ids[i] = id
	if kitchen.thing(id) == null:
		kitchen.make("bread_stick", id, jar.places[i])
	kitchen.thing(id).shelve(true)


## a bare stick that somebody drops into the jar is one of those in it again
func _put_back() -> void:
	for it: Item in kitchen.of("bread_stick").duplicate():
		if not it.shelved and it.holders.is_empty() and it.carrier == null and (it as BreadStick).bare():
			var q := jar.global_transform.affine_inverse() * (it.global_transform * Vector3(0, 0, BreadStick.POINT * 0.5))
			if Vector2(q.x, q.z).length() < 0.16 and q.y < 0.45:
				kitchen.vanish(it, true)
				return


# ---------------------------------------------------------------- rolling

## Hands begin to roll a small dough: from now on it is a shape with a few numbers. `along`: the way it is going to be long, in the dough's own space
func shape(d: Dough, along: Vector2) -> ShapedDough:
	var probe := ShapedDough.new()
	var at := probe.take(d, along)
	at.origin.y = d.floor_y()
	var data := probe.pack()
	probe.free()
	var id := kitchen.new_id()
	if bakery._friends():
		_hear_shape.rpc(d.id, id, at, data)
	_shape(d.id, id, at, data)
	var s := kitchen.thing(id) as ShapedDough
	kitchen.claim(s)
	return s


func _shape(dough: int, id: int, at: Transform3D, data: PackedByteArray) -> void:
	var s := kitchen.make("shaped_dough", id, at) as ShapedDough
	s.unpack(data)
	s.work(true)
	s.shelve(kitchen.thing(dough).shelved)
	kitchen.remove_item(dough)                               # it lies in the very same place, nobody sees one become the other


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_shape(dough: int, id: int, at: Transform3D, data: PackedByteArray) -> void:
	if kitchen.thing(dough) is Dough and kitchen.thing(id) == null and at.is_finite() and data.size() < 2000:
		_shape(dough, id, at, data)
		_boss_of(id)


## who sent this moves it, until the host has said so himself
func _boss_of(id: int) -> void:
	var it := kitchen.thing(id)
	if it:
		it.set_boss(multiplayer.get_remote_sender_id())


## how it is now, about ten times a second
func say(s: ShapedDough, over := false) -> void:
	if bakery._friends():
		_hear_now.rpc(s.id, s.now(), over)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_now(id: int, w: PackedFloat32Array, over: bool) -> void:
	var s := kitchen.thing(id) as ShapedDough
	if s and w.size() == ShapedDough.GOES.size() and not Array(w).any(func(x: float) -> bool: return not is_finite(x)):
		s.goes_to(PackedFloat32Array([clampf(w[0], 0.01, 0.7), clampf(w[1], 0.0, 1.0), w[2], clampf(w[3], 0.5, 1.0), clampf(w[4], 0.0, 1.0)]))
		s.work(not over)


## A knife has cut these into its skin, see ShapedDough.slits. All of them, each time
func score(s: ShapedDough, slits: PackedVector4Array) -> void:
	s.scored(slits)
	if bakery._friends():
		_hear_score.rpc(s.id, slits)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_score(id: int, slits: PackedVector4Array) -> void:
	var s := kitchen.thing(id) as ShapedDough
	if s and ShapedDough.good_slits(slits):
		s.scored(slits)


## Pressed flat or under the pin it is a dough with a net again
func flat(s: ShapedDough) -> Dough:
	var id := kitchen.new_id()
	say(s)
	if bakery._friends():
		_hear_flat.rpc(s.id, id, s.global_transform)
	_flat(s.id, id, s.global_transform)
	var d := kitchen.thing(id) as Dough
	kitchen.claim(d)
	bakery.done(d)
	return d


func _flat(shaped: int, id: int, at: Transform3D) -> void:
	var s := kitchen.thing(shaped) as ShapedDough
	s.arrive()
	var d := kitchen.make("dough", id, at) as Dough
	d.out_of(s)
	kitchen.remove_item(shaped)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_flat(shaped: int, id: int, at: Transform3D) -> void:
	if kitchen.thing(shaped) is ShapedDough and kitchen.thing(id) == null and at.is_finite():
		_flat(shaped, id, at)
		_boss_of(id)


## one that is rolled out already, for tests and pictures
func rope(at: Vector3, grams: float, long: float, degrees := 0.0) -> ShapedDough:
	var s := kitchen.make("shaped_dough", kitchen.new_id(), Transform3D(Basis(Vector3.UP, deg_to_rad(degrees)), at)) as ShapedDough
	s.mix = {flour = grams * 0.61, water = grams * 0.38, "~salt" = grams * 0.01}
	s.long = long
	s.round_ = 1.0
	s.look()
	s.fit()
	return s


## and one that is round a stick already
func wound(stick: BreadStick, grams: float, long: float, puff := 0.0) -> void:
	var s := rope(Vector3(0, -5, 0), grams, long)
	s.puff = puff
	s.fit()
	var w := BreadStick.way_round(long, s.fat(), 1.0)
	stick.put_on(s.for_stick(w[0], Vector2(0, 1)))
	kitchen.remove_item(s.id)


## what the tests of several players compare
func told() -> Dictionary:
	var out := {}
	for it in kitchen.items:
		if it is ShapedDough:
			out["dough %d" % it.id] = [snappedf(it.long, 0.001), snappedf(it.round_, 0.01), snappedf(it.grams(), 0.1), snappedf(it.global_position.x, 0.01), snappedf(it.global_position.z, 0.01)]
		elif it is BreadStick and not it.bare():
			var sum: Vector2 = it.sum_up()
			out["stick %d" % it.id] = [snappedf(it.grams(), 0.1), snappedf(float(it.dough.long), 0.001), snappedf(it.done, 0.01), snappedf(sum.x, 0.01), snappedf(sum.y, 0.01), 1 if it.stands else 0, snappedf(it.hot, 0.01), snappedf(it.spin, 0.01)]
	var all := kitchen.of("dumpling")
	if all:
		out["dumplings"] = [all.size(), snappedf(all.reduce(func(sum: float, o: Dumpling) -> float: return sum + float(o.mix.get("flour", 0.0)), 0.0), 0.1), all.filter(func(o: Dumpling) -> bool: return not o.sinks()).size(), snappedf(all.reduce(func(sum: float, o: Dumpling) -> float: return sum + o.much, 0.0) / all.size(), 0.01)]
	return out


# ---------------------------------------------------------------- round the stick

## can this rope go round this stick?
func winds(stick: BreadStick, s: ShapedDough) -> bool:
	return stick.bare() and s.on == null and s.lies() and s.soft() and s.slits.is_empty() and s.long > 0.15 and s.fat() < 0.0145 and s.round_ > 0.7 \
			and float(BreadStick.way_round(s.long, s.fat(), 1.0)[2]) < BreadStick.ROOM


## The thin rope that the pointer is on, or just beside: nobody has to hit a finger's breadth exactly
func under(hit: Dictionary) -> ShapedDough:
	if hit.is_empty():
		return null
	if hit.collider is ShapedDough:
		return hit.collider
	if hit.collider is Item and not (hit.collider as Item).shelved and (hit.collider as Item).kind != "board":
		return null
	var best: ShapedDough = null
	var far := 0.035
	for it in kitchen.of("shaped_dough"):
		var s := it as ShapedDough
		if s.on or not s.lies() or absf(s.global_position.y - hit.position.y) > 0.05:
			continue
		var p := s.global_transform.affine_inverse() * (hit.position as Vector3)
		p.x -= clampf(p.x, -s.long * 0.5, s.long * 0.5)
		p.z -= clampf(p.z, -s.fat(), s.fat())
		var d := Vector2(p.x, p.z).length()
		if d < far:
			far = d
			best = s
	return best


## `how`: the numbers of the coil, see ShapedDough.winds. `much`: metres of rope that are on it by now
func wind(stick: BreadStick, s: ShapedDough, much: float, coil: Vector4, begins: Vector2) -> void:
	_wind(stick, s, much, coil, begins)
	if bakery._friends():
		_hear_wind.rpc(stick.id, s.id, much, coil, begins, stick.spin)


func _wind(stick: BreadStick, s: ShapedDough, much: float, coil: Vector4, begins: Vector2) -> void:
	if much <= 0.0:
		s.unwinds()
	else:
		s.winds(stick, much, coil, begins)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_wind(stick: int, rope: int, much: float, coil: Vector4, begins: Vector2, spin: float) -> void:
	var b := kitchen.thing(stick) as BreadStick
	var s := kitchen.thing(rope) as ShapedDough
	if b and s and is_finite(much) and coil.is_finite() and begins.is_finite() and is_finite(spin):
		b.spin_to(spin)
		_wind(b, s, clampf(much, 0.0, 0.8), coil, begins)


## all of it is round the stick: they are one thing now
func on_it(stick: BreadStick, s: ShapedDough, coil: Vector4, begins: Vector2) -> void:
	var what := s.for_stick(coil, begins)
	if bakery._friends():
		_hear_on.rpc(stick.id, s.id, what, stick.spin)
	_on(stick, s.id, what)


func _on(stick: BreadStick, rope: int, what: Dictionary) -> void:
	stick.put_on(what)
	kitchen.remove_item(rope)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_on(stick: int, rope: int, what: Dictionary, spin: float) -> void:
	var b := kitchen.thing(stick) as BreadStick
	if b and kitchen.thing(rope) is ShapedDough and what.has_all(["mix", "kneaded", "floury", "puff", "long", "half", "cap", "coil", "begins", "turned", "crook"]) and is_finite(spin):
		b.spin_to(spin)
		_on(b, rope, what)


# ---------------------------------------------------------------- over the fire

## fingers turn it
func spin(stick: BreadStick, a: float, tell := true) -> void:
	stick.spin_to(a)
	if tell and bakery._friends():
		_hear_spin.rpc(stick.id, a)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_spin(id: int, a: float) -> void:
	var b := kitchen.thing(id) as BreadStick
	if b and is_finite(a):
		b.spin_to(a, true)


## it is put into the ground by the fire
func plant(stick: BreadStick, at: Transform3D) -> void:
	if bakery._friends():
		_hear_plant.rpc(stick.id, at)
	stick.stand(at)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_plant(id: int, at: Transform3D) -> void:
	var b := kitchen.thing(id) as BreadStick
	if b and at.is_finite():
		b.stand(at.orthonormalized())


## How a stick stands there that is put near this place: a free one round the fire, or null. Nothing may stand between it and the fire
func place_by_fire(near: Vector3) -> Variant:
	var d := near - Clearing.FIRE
	var want := rad_to_deg(atan2(d.x, -d.z))
	for k in 13:
		var a := want + (k + 1) / 2 * 9.0 * (1.0 if k % 2 else -1.0)
		if absf(wrapf(a - want, -180.0, 180.0)) < 60.0 and _free(a):
			return stands_at(a)
	return null


## degrees round the fire, as in Places.FIRE
static func stands_at(degrees: float) -> Transform3D:
	var a := deg_to_rad(degrees)
	var out := Vector3(sin(a), 0, -cos(a))
	var p := Vector2(Clearing.FIRE.x, Clearing.FIRE.z) + Vector2(out.x, out.z) * STANDS
	var z := (out * sin(LEAN) - Vector3.UP * cos(LEAN)).normalized()      # its thick end looks down and away
	var x := Vector3.UP.cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z), Vector3(p.x, Clearing.high(p), p.y) - z * (BreadStick.BUTT - DEEP))


func _free(degrees: float) -> bool:
	for k: String in Places.FIRE:
		if absf(wrapf(degrees - float(Places.FIRE[k][0]), -180.0, 180.0)) < (13.0 if k != "roast" else 24.0) and kitchen.get_node_or_null("Seafood" if k != "roast" else "Roasting"):
			return false
	if kitchen.get_node_or_null("Tripod"):
		for t: float in Tripod.TURN:
			if absf(wrapf(degrees - t, -180.0, 180.0)) < 9.0:
				return false
	var raked := rad_to_deg(atan2(Fire.PATCH.x - Clearing.FIRE.x, Clearing.FIRE.z - Fire.PATCH.z))
	if absf(wrapf(degrees - raked, -180.0, 180.0)) < 17.0:   # there the embers are raked out
		return false
	var at := stands_at(degrees)
	for it in kitchen.of("bread_stick"):
		if (it as BreadStick).stands and it.global_position.distance_to(at.origin) < APART:
			return false
	return true


func _bake(dt: float) -> void:
	for it in kitchen.of("bread_stick"):
		var b := it as BreadStick
		if b.bare():
			continue
		b.bake(dt)
		if not kitchen.host() or b.hot < 0.05:
			continue
		var sum := b.sum_up()
		Morsels.at(kitchen).tell(b, {done = minf(b.done / BreadStick.RAW, 1.0), brown = sum.x, black = sum.y, how = "fire", heat = lerpf(60.0, 170.0, b.hot), mix = Dough.known(b.dough.mix)})
		_tell[b.id] = float(_tell.get(b.id, 0.0)) + dt
		if _tell[b.id] > 4.0:
			_tell[b.id] = 0.0
			if bakery._friends():
				_hear_baked.rpc(b.id, b.brown, b.wet, b.done)


@rpc("authority", "reliable", "call_remote", 4)
func _hear_baked(id: int, brown: PackedFloat32Array, wet: PackedFloat32Array, done: float) -> void:
	var b := kitchen.thing(id) as BreadStick
	if b and not b.bare() and brown.size() == b.brown.size() and wet.size() == b.wet.size():
		b.brown = brown
		b.wet = wet
		b.done = done
		b.show_baking()


func _vapour(dt: float) -> void:
	var white := []
	var blue := []
	for it in kitchen.of("bread_stick"):
		var b := it as BreadStick
		if b.bare() or b.hot < 0.12:
			continue
		var s := b.span()
		var at := b.drawn() * Vector3(0, 0, (s.x + s.y) * 0.5) + Vector3.UP * 0.02
		var w := 0.0
		for x in b.wet:
			w += x / b.wet.size()
		white.append([at, 0.05, smoothstep(0.1, 0.7, b.hot) * (0.10 + 0.9 * w) * 0.55, 4])
		var burnt := b.sum_up().y
		if burnt > 0.05:
			blue.append([at, 0.05, smoothstep(0.03, 0.4, burnt), 5])
	_white.frame(white, dt)
	_smoke.frame(blue, dt)


# ---------------------------------------------------------------- when it is eaten

## what is in it, for whoever judges it, see cooking/dish.gd
func eats(it: Item) -> Dictionary:
	var b := it as BreadStick
	if b == null or b.bare():
		return {}
	var all := Morsels.at(kitchen)
	if all == null:
		return {}
	return {what = "bread", how = "fire", bites = [all.of(b).bite("flatbread", b.grams(), 0.01, all.now)]}


func pack() -> Array:
	return [jar.ids]


func unpack(w: Variant) -> void:
	if w is Array and w.size() == 1 and w[0] is Array and w[0].size() == MANY:
		for i in MANY:
			jar.ids[i] = w[0][i]
			var it := kitchen.thing(jar.ids[i])
			if it is BreadStick and not it.stands and it.holders.is_empty() and it.global_position.distance_to(jar.places[i].origin) < 0.02:
				it.shelve(true)
