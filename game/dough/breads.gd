class_name Breads
extends Node
## Everything about flat breads that is more than one bread: the pile on the counter, what friends are told, and what is in one when it is eaten.
## A child of the Bakery, which owns the numbers and what a late friend is sent.

## somebody empties a basket of breads over it
class BreadPile:
	extends Pantry.Crate
	var _pours := 0.0

	func gets_pieces(lip: Vector3, dt: float) -> void:
		_pours += dt
		if _pours > 0.13:
			_pours = 0.0
			Toss.at(kitchen).go(load("res://market/filled.gd").alone("bread"), Transform3D(Basis(Vector3.UP, randf() * TAU), lip), func() -> Variant: return places[0], 0.0, Sfx.play.bind("soft", global_position, 0.3, randf_range(0.9, 1.1)))


static var PILE := Places.on_counter("breads")      # long side along the counter, beside the bread basket and near everything that goes into a bread
const LIES := 5                  # breads in the pile that nobody can take, only the one on top
const THICK := 0.0098            # one of them, as they lie on each other
const FULL := 12                 # on a journey they run out, see Stock.pile(): so many lie there at most, and one sees every one of them
const AT_FIRST := 6
const AGAIN := 1.2               # seconds until the next one lies on top
const NEXT := 0.15               # and on a journey, where it is the one beneath
const BEAT := 0.2                # seconds between two sums about baking
const FLAT := 0.018              # no thicker than this, and a dough on hot iron becomes a bread
const HOT := 0.22                # colder iron than this does nothing to it
const GRID := 5                  # so many places across it are asked how hot it is there

var bakery: Bakery
var kitchen: Kitchen
var pile: Pantry.Crate
var under := LIES                # so many lie beneath the top one
var _heap: MeshInstance3D
var _box := BoxShape3D.new()
var _stock: Stock
var _top := -1                   # the one on top, as long as nobody has taken it
var _beat := 0.0
var _tell := {}                  # number of a bread -> seconds until friends are told how it is baked
var _hot := {}                   # number of a bread that lies on something hot -> {heat, wet, burnt}
var _steam := Wisps.new()
var _smoke := Wisps.new()


func set_up(in_bakery: Bakery, first: int) -> void:
	bakery = in_bakery
	kitchen = bakery.kitchen
	name = "Breads"
	pile = BreadPile.new()
	pile.kitchen = kitchen
	pile.kind = "flatbread"
	pile.half = Vector3(Flatbread.HALF.x, 0.03, Flatbread.HALF.y)
	pile.collision_layer = 1
	pile.collision_mask = 0
	pile.transform = PILE
	pile.places.append(PILE * top())
	pile.ids.append(first)
	pile.gone.append(0.0)
	var c := CollisionShape3D.new()
	c.shape = _box
	pile.add_child(c)
	_lie(LIES)
	add_child(pile)
	kitchen.make("flatbread", first, pile.places[0])
	kitchen.thing(first).shelve(true)
	add_child(_steam)
	var m: ShaderMaterial = _smoke.material_override
	m.shader = preload("res://pan/smoke.gdshader")
	m.set_shader_parameter("lamp", Color(0.50, 0.53, 0.58))
	add_child(_smoke)


## the pile lies there from now on
func lies_at(to: Transform3D) -> void:
	pile.global_transform = to
	pile.places[0] = to * top()


## there lies the one that can be taken
func top() -> Transform3D:
	return Transform3D(Basis(Vector3(0.995004, 0, -0.099833), Vector3.UP, Vector3(0.099833, 0, 0.995004)), Vector3(0.004, under * THICK + 0.012, 0.003))


func high() -> float:
	return maxf(under * THICK, 0.002)


## so many lie beneath the top one from now on
func _lie(n: int) -> void:
	under = n
	if _heap:
		_heap.queue_free()
	_heap = _below(n) if n > 0 else null
	if _heap:
		pile.add_child(_heap)
	_box.size = Vector3(Flatbread.HALF.x * 1.9, high(), Flatbread.HALF.y * 1.9)
	pile.get_child(0).position.y = high() * 0.5
	pile.half.y = maxf(high() * 0.5, 0.012)
	if pile.is_inside_tree():
		pile.places[0] = pile.global_transform * top()
		var it := kitchen.thing(pile.ids[0])
		if it and it.shelved:
			it.global_transform = pile.places[0]
			it.home = pile.places[0]
			it.reset_physics_interpolation()


## only as many as there are
func _counts() -> void:
	if _stock == null:
		_stock = kitchen.get_node_or_null("Stock")
		if _stock == null:
			return
		_stock.pile("flatbread", "flatbread", pile, FULL, AT_FIRST)
	var it := kitchen.thing(pile.ids[0])
	var lies: bool = it != null and it.shelved and it is Flatbread
	if kitchen.host() and _top == pile.ids[0] and not lies:
		_stock.gives_out("flatbread")
	_top = pile.ids[0] if lies else -1
	var n := _stock.piled("flatbread")
	if kitchen.host() and lies and n == 0:                   # somebody has said so: a save
		_top = -1
		kitchen.vanish(it)
	var beneath := LIES if n == Stock.PLENTY else clampi(n - int(lies), 0, FULL - 1)
	if beneath != under:
		_lie(beneath)


## the ones beneath: one still net, so that the whole pile costs one draw
func _below(many: int) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var one := Flatbread.make_net(Flatbread.ready_rim(), 13, 12)
	for i in many:
		st.append_from(one, 0, Transform3D(Basis(Vector3.UP, [0.0, 0.13, -0.09, 0.05, PI + 0.10][i % 5]), Vector3(0.004 * sin(i * 2.3), 0, 0.005 * cos(i * 1.7))))
	var m := MeshInstance3D.new()
	var arr := st.commit().surface_get_arrays(0)
	var n: int = arr[Mesh.ARRAY_VERTEX].size() / many
	var high_ := PackedFloat32Array()
	for i in many * n:
		high_.append(0.0085 + THICK * (i / n))
	arr[Mesh.ARRAY_CUSTOM0] = high_
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_R_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	m.mesh = mesh
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://dough/flatbread.gdshader")
	Flatbread.look_ready(mat, 1)
	m.material_override = mat
	m.custom_aabb = AABB(Vector3(-0.2, 0, -0.2), Vector3(0.4, 0.2, 0.4))
	return m


func _process(dt: float) -> void:
	_beat += dt
	if _beat >= BEAT:
		_bake(_beat)
		_beat = 0.0
	_vapour(dt)
	_counts()
	var it := kitchen.thing(pile.ids[0])
	if it and it.shelved:
		pile.gone[0] = 0.0
		return
	pile.gone[0] += dt
	if kitchen.host() and pile.gone[0] > (NEXT if Stock.counts else AGAIN) and (_stock == null or _stock.piled("flatbread") > 0):
		pile.gone[0] = 0.0
		var id := kitchen.new_id()
		if bakery._friends():
			_say_next.rpc(id)
		_say_next(id)


@rpc("authority", "reliable", "call_remote", 4)
func _say_next(id: int) -> void:
	pile.ids[0] = id
	if kitchen.thing(id) == null:
		kitchen.make("flatbread", id, pile.places[0])
	kitchen.thing(id).shelve(true)


# ---------------------------------------------------------------- baking

func _bake(dt: float) -> void:
	var pans := kitchen.get_node_or_null("Frying")
	var hot := {}
	for it: Item in kitchen.items.duplicate():
		if it is Dough:
			if kitchen.host() and pans and _lies_flat(it) and pans.iron_at(it.global_position) > HOT:
				_dough_to_bread(it)
		elif it is Flatbread and not it.shelved:
			_bake_one(it, pans, hot, dt)
	for id: int in _hot:
		if not hot.has(id):
			var b := kitchen.thing(id) as Flatbread
			if b:                                            # taken off: it sighs and lies flat again
				b.blows = 0.0
				b._awake = 1.0
				b._mat.set_shader_parameter("ground", -100.0)
				if kitchen.host():
					_say_baked(b)
	_hot = hot


## does it lie on something hot, or on its way there?
func on_fire(b: Flatbread) -> bool:
	return _hot.has(b.id) and b.holders.is_empty() and b.how == "flat" and b.global_basis.y.y > 0.9


func _lies_flat(d: Dough) -> bool:
	return d.lies() and not d.taken() and d.tall < FLAT and d.bend.is_empty() and d.linear_velocity.length() < 0.15


func _bake_one(b: Flatbread, pans: Node, hot: Dictionary, dt: float) -> void:
	var c := b.global_position
	var lies := b.holders.is_empty() and b.how == "flat"
	var iron: float = pans.iron_at(c) if pans else 0.0
	var below := iron if iron > 0.0 else Heat.at(kitchen, c, Vector3.DOWN)
	var above := 0.0 if iron > 0.0 else Heat.at(kitchen, c, Vector3.UP)
	if maxf(below, above) < 0.05 or b.turning > 0.15:
		return
	b._mat.set_shader_parameter("ground", _iron_top(pans, c) if iron > 0.0 and lies else -100.0)
	var o := b.own_baking()
	var under := PackedFloat32Array()
	for j in GRID:                                           # the fire is not everywhere the same
		for i in GRID:
			var p := b.global_transform * Vector3((i / (GRID - 1.0) - 0.5) * 0.36, -b.thick, (j / (GRID - 1.0) - 0.5) * 0.36)
			var h: float = pans.iron_at(p) if iron > 0.0 else Heat.at(kitchen, p, Vector3.DOWN)
			under.append(h)
	var heats := PackedFloat32Array()
	var tops := PackedFloat32Array()
	heats.resize(Baking.CELLS)
	tops.resize(Baking.CELLS)
	var lifted := b.blow * 0.12                              # blown up, its rim still touches, its middle less
	for i in Baking.CELLS:
		var g := (Baking.middle(i) / 0.36 + Vector2(0.5, 0.5)) * (GRID - 1.0)
		g = g.clampf(0.0, GRID - 1.001)
		var k := int(g.y) * GRID + int(g.x)
		var u := g.x - int(g.x)
		var h := lerpf(lerpf(under[k], under[k + 1], u), lerpf(under[k + GRID], under[k + GRID + 1], u), g.y - int(g.y))
		heats[i] = h * (1.0 + 0.16 * sin(i * 2.4) * sin(i * 0.7 + 1.0)) * (1.0 - lifted)
		tops[i] = above
	if b.how == "wrap":                                      # only its outside sees the fire
		o.step(1, heats, dt * 0.6)
	else:
		o.step(1, heats, dt)
		if above > 0.05:
			o.step(0, tops, dt)
	b.show_baking()
	var set_ := minf(o.mean(o.done, 0), o.mean(o.done, 1))
	if lies and not b.mix.is_empty():
		b.blows = smoothstep(0.46, 0.68, set_) * smoothstep(0.40, 0.65, below) * smoothstep(0.011, 0.006, b.thick)
		b._awake = maxf(b._awake, 0.5)
	elif b.blows > 0.0:
		b.blows = 0.0
		b._awake = 1.0
	var sum := o.sum_up()
	hot[b.id] = {heat = maxf(below, above), wet = o.mean(o.wet, 1), burnt = sum.z, dark = o.mean(o.spot, 1)}
	if kitchen.host():
		Morsels.at(kitchen).tell(b, _known(b, sum, lerpf(60.0, 170.0, maxf(below, above))))
		_tell[b.id] = float(_tell.get(b.id, 0.0)) + dt
		if _tell[b.id] > 5.0:
			_say_baked(b)


func _iron_top(pans: Node, c: Vector3) -> float:
	for id: int in pans.pans:
		var pan := kitchen.thing(id)
		if pan and Vector2(pan.global_position.x - c.x, pan.global_position.z - c.z).length() < 0.2:
			for s: Dictionary in pan.card.solid:
				if s.has("floor"):
					return (pan.drawn() * Vector3(0, float(s.floor) + 0.0012, 0)).y
	return -100.0


func _known(b: Flatbread, sum: Vector3, degrees: float) -> Dictionary:
	var out := {done = sum.x if b.mix else maxf(sum.x, 1.0), brown = sum.y, black = sum.z, how = b.baked_in, heat = degrees}
	if b.mix:
		out.mix = Dough.known(b.mix)
	return out


func _say_baked(b: Flatbread) -> void:
	_tell[b.id] = 0.0
	if bakery._friends() and b.baking:
		_hear_baked.rpc(b.id, b.turned, b.baking.pack().compress(FileAccess.COMPRESSION_ZSTD))


@rpc("authority", "reliable", "call_remote", 4)
func _hear_baked(id: int, turned: float, data: PackedByteArray) -> void:
	var b := kitchen.thing(id) as Flatbread
	if b and b.turned == turned and b.turning == 0.0 and data.size() < 4000:
		b.own_baking().unpack(data.decompress(Baking.CELLS * 8, FileAccess.COMPRESSION_ZSTD))
		b.show_baking()


## The host sees a flat dough on hot iron: from now on it is a bread, with its outline, its thickness and all that was kneaded into it
func _dough_to_bread(d: Dough) -> void:
	var was := as_bread(d)
	var at := d.global_transform.orthonormalized()
	at.origin.y = d.floor_y() + was.thick + 0.0005
	var id := kitchen.new_id()
	if bakery._friends():
		_say_bread.rpc(d.id, id, at, was)
	_say_bread(d.id, id, at, was)


## what a flat dough is as a bread, for Flatbread.becomes()
static func as_bread(d: Dough) -> Dictionary:
	var rim := PackedByteArray()
	var area := 0.0
	for i in 72:
		var l := clampf(d.edge_at(Vector2.from_angle(TAU * i / 72.0)), 0.012, 0.196)
		rim.append(int(l / 0.20 * 255.0))
		area += 0.5 * l * l * TAU / 72.0
	return {rim = rim, thick = clampf(d.amount() / area * 1.08, 0.002, 0.018), grams = d.grams(), mix = d.mix.duplicate(), kneaded = d.kneaded, floury = clampf(d.floury + 0.15, 0.0, 1.0)}


@rpc("authority", "reliable", "call_remote", 4)
func _say_bread(dough: int, id: int, at: Transform3D, was: Dictionary) -> void:
	if kitchen.thing(id) or not at.is_finite() or (was.get("rim") as PackedByteArray).size() != 72:
		return
	if kitchen.thing(dough):                                 # a friend may have heard already that it is gone
		kitchen.vanish(kitchen.thing(dough))
	var b := kitchen.make("flatbread", id, at) as Flatbread
	b.becomes(was)
	Sfx.play("sear", at.origin, 0.25, 1.2)


## steam from what is still wet, smoke from what burns, and a soft hiss
func _vapour(dt: float) -> void:
	var white := []
	var blue := []
	for id: int in _hot:
		var b := kitchen.thing(id)
		if b == null:
			continue
		var h: Dictionary = _hot[id]
		var at := b.global_position + Vector3.UP * 0.02
		var wet: float = smoothstep(0.1, 0.8, h.heat) * (0.22 + 0.88 * h.wet)
		if wet > 0.12:
			white.append([at, 0.11, wet, 7])
			Sfx.hold("bread %d" % id, "sizzle", at, 0.08 + 0.14 * wet)
		var smokes := smoothstep(0.80, 1.15, float(h.dark))
		if smokes > 0.03:
			blue.append([at, 0.09, smokes, 7])
	_steam.frame(white, dt)
	_smoke.frame(blue, dt)


# ---------------------------------------------------------------- turned over

## how far somebody's hand has brought its edge over. `goes`: 0 it is held, 1 it goes on by itself, -1 it falls back
func tell_turn(b: Flatbread, along: Vector2, to: float, goes: int) -> void:
	if bakery._friends():
		_hear_turn.rpc(b.id, along, to, goes)
	_hear_turn(b.id, along, to, goes)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_turn(id: int, along: Vector2, to: float, goes: int) -> void:
	var b := kitchen.thing(id) as Flatbread
	if b == null or not along.is_finite() or along.length() < 0.1 or not is_finite(to) or b.how != "flat" or b.holders:
		return
	b.blows = 0.0
	if goes == 0:
		b.turn_by(along, to)
	else:
		b.turn_over(along, goes > 0)


# ---------------------------------------------------------------- what friends are told

func put_in(b: Flatbread, entry: Dictionary) -> void:
	if bakery._friends():
		_hear_fill.rpc(b.id, entry)
	b.take_in(entry)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_fill(id: int, entry: Dictionary) -> void:
	var b := kitchen.thing(id) as Flatbread
	if b and b.filling.size() < 60 and entry.get("place") is Vector3 and var_to_bytes(entry).size() < 6000:
		b.take_in(entry)


# ---------------------------------------------------------------- what is eaten

## the bread itself and everything that was put into it
func eats(it: Item) -> Dictionary:
	var b := it as Flatbread
	var all := Morsels.at(kitchen)
	if b == null or all == null:
		return {}
	var m: Dictionary = all.of(b).bite("flatbread", b.grams, 0.01, all.now)
	if b.mix.is_empty():                                     # out of the pile it is baked already
		m.done = maxf(m.done, 1.0)
		m.brown = maxf(m.brown, 0.3)
	var bites := [m]
	var is_ := ["wrap" if b.shut() else "bread", b.baked_in]
	for e in b.filling:
		bites.append_array(e.get("bites", []))
		is_ = e.get("dish", is_)                             # a filling may say what the bread becomes with it: [what, how], see cooking/dish.gd
	return {what = is_[0], how = is_[1], bites = bites}


func pack() -> int:
	var it := kitchen.thing(pile.ids[0])
	return it.id if it and it.shelved else 0


func unpack(id: int) -> void:
	pile.ids[0] = id
	pile.gone[0] = 0.0
	if kitchen.thing(id):
		kitchen.thing(id).shelve(true)
