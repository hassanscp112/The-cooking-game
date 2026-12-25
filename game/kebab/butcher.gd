class_name Butcher
extends Node3D
## The butcher's block: a slice of a thick trunk right behind the manqal. Here lamb and white tail fat become kebab meat under the knife,
## onions are squeezed out over the water bowl, and all of it is kneaded in the wide wooden basin.
##
## Whoever does something says it to everybody in one line (chop, knead, wring), and everybody's heap changes the same way. What falls into
## the basin by itself is the host's business. Its place and size: "block" in core/places.gd

const SHELF := 0.94                       # two crates stand on it
const RACK := 3                           # so many skewers lie on the irons in front of the crates
const BASIN := Vector2(0.150, 0.130)      # at your right, close to you; left of it is room to chop
const LAMP := Vector3(-0.285, 1.286, -0.43)      # in the block's own space, see LAMP in tools/art/kebab_block.py
const BITE := 75.0e-6                     # cubic metres: a piece up to this size falls to crumbs under one chop
const BIT := 16.0e-6                      # and so small it belongs to the heap it lies in
const WIDE := 0.060                       # so far beside each other two pieces get salt from the same hand
const REACH := 0.10                       # so far beside a heap what is chopped still goes into it

var kitchen: Kitchen
var _together := Many.new(RACK)
var table: Table
var turn := 0.0                           # you stand at a table's own -z; in here +z is your side, as in the model
var _flame := MeshInstance3D.new()
var _light := OmniLight3D.new()
var _look := 0.0
var _turn := Basis()


func _ready() -> void:
	top_level = true
	table = kitchen.bring_table("block")
	turn = table.turn + PI
	global_transform = table.global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	add_child(_together)
	var m := Paint.part("res://kebab/block.glb", "Block")
	m.material_override = Paint.mat("res://kebab/block.png")
	add_child(m)
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.67, 0.022, 0.29)
	c.shape = box
	c.position = Vector3(0, SHELF - 0.011, -0.49)
	b.add_child(c)
	add_child(b)
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	_flame.mesh = q
	var s := ShaderMaterial.new()
	s.shader = preload("res://look/flame.gdshader")
	s.set_shader_parameter("grit", preload("res://assets/scans/stone.png"))
	s.set_shader_parameter("dots", Vector2(9, 13))
	_flame.material_override = s
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flame.transform = Transform3D(Basis.from_scale(Vector3(0.030, 0.052, 0.030)), LAMP + Vector3(0, 0.017, 0.064))
	add_child(_flame)
	_light.light_color = Color("ffc795")
	_light.omni_range = 2.2
	_light.omni_attenuation = 1.2
	_light.position = LAMP + Vector3(0.12, 0.16, 0.34)          # a little in front, or the crates right under it are burnt out
	add_child(_light)


## a place on the block, seen from its middle: x to the right of who stands at it with their back to the cart, -y away from them
func place(q: Vector2, turned := 0.0, up := 0.0) -> Transform3D:
	var p := out(q)
	return Transform3D(Basis(Vector3.UP, turn + deg_to_rad(turned)), Vector3(p.x, table.top + 0.002 + up, p.y))


## the i-th skewer on the rack, its broad side to the cook, its handle at their right
func rack(i: int) -> Transform3D:
	return global_transform * Transform3D(Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT), Vector3(0.171, 0.971 + 0.034 * i, -0.334))


func out(q: Vector2) -> Vector2:
	return table.out(-q)


func mine(p: Vector2) -> Vector2:
	return -table.mine(p)


func on_block(p: Vector3) -> bool:
	return table.gap(Vector2(p.x, p.z)) < 0.01 and p.y > table.top - 0.03 and p.y < table.top + 0.25


func _friends() -> bool:
	return kitchen.linked() and not kitchen.multiplayer.get_peers().is_empty()


## the nearest heap of mince that lies there, no further than this from its edge
func pile_at(p: Vector3, more: float) -> Mince:
	var best: Mince = null
	for it in kitchen.items:
		if it is Mince and it.holders.is_empty() and it.inside == null and absf(it.global_position.y - p.y) < 0.14:
			var d := Vector2(it.global_position.x - p.x, it.global_position.z - p.z).length() - it.wide()
			if d < more:
				more = d
				best = it
	return best


## may this be chopped to crumbs here?
func choppable(it: Item) -> bool:
	return it is Food and Mix.CHOPS.has(it.kind) and it.holders.is_empty() and it.inside == null and on_block(it.global_position)


# ------------------------------------------------------------ chopping

## The knife comes down at `at`, along `way` (seen from above). `eats`: the numbers of the pieces that fall to crumbs under it
func chop(at: Vector3, way: Vector2, eats: PackedInt32Array) -> void:
	var p := pile_at(at, REACH)
	var id := p.id if p else -1
	var from := p.global_transform if p else Transform3D()
	if p == null:
		if eats.is_empty():
			return
		id = kitchen.new_id()
		var o := kitchen.thing(eats[0]).global_position.lerp(at, 0.5)
		var q := mine(Vector2(o.x, o.z))                # the whole heap has to find room beside the basin
		q = out(q.clamp(Vector2(-0.175, -0.05), Vector2(-0.125, 0.16)))
		from = Transform3D(Basis(Vector3.UP, turn), Vector3(q.x, table.top + 0.0005, q.y))
	var l := from.affine_inverse() * at
	var w := from.basis.inverse() * Vector3(way.x, 0, way.y)
	var a := [id, from, Vector2(l.x, l.z), Vector2(w.x, w.z).normalized(), eats]
	_chop(a[0], a[1], a[2], a[3], a[4])
	if _friends():
		_say_chop.rpc(a[0], a[1], a[2], a[3], a[4])


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_chop(id: int, from: Transform3D, at: Vector2, way: Vector2, eats: PackedInt32Array) -> void:
	if from.is_finite() and at.is_finite() and way.is_finite() and eats.size() < 40 and kitchen.cooks.has(multiplayer.get_remote_sender_id()):
		_chop(id, from, at, way, eats)


func _chop(id: int, from: Transform3D, at: Vector2, way: Vector2, eats: PackedInt32Array) -> void:
	var p := kitchen.thing(id) as Mince
	if p == null:
		if kitchen.thing(id):
			return
		p = kitchen.make("mince", id, from.orthonormalized())
		p.shelve(true)
	for e in eats:
		var other := kitchen.thing(e) as Mince                 # two heaps become one
		if other and other != p:
			var d := from.affine_inverse() * other.global_position
			p.add(other.mix, Vector2(d.x, d.z), other.mound)
			kitchen.remove_item(e)
		var it := kitchen.thing(e) as Food
		if it == null or not Mix.CHOPS.has(it.kind):
			continue
		var c := from.affine_inverse() * (it.global_transform * (it.lump.middle - it.mid))
		p.add(_of(it), Vector2(c.x, c.z))
		kitchen.remove_item(e)
	p.mound.chop(at, way, 0.115, 0.20)
	p.mound.gather(0.22)
	if Vector2(at).length() < p.wide() + 0.03:
		p.mix.fine = p.mound.mean()[1]
		p.mix.mixed = p.mound.mixed()
	p.redraw()
	var here := p.global_transform * Vector3(at.x, 0.01, at.y)
	Sfx.play("chop", here, 0.34, randf_range(0.9, 1.1))
	if not eats.is_empty() or randf() < 0.4:
		Sfx.play("knife_soft", here, 0.35, randf_range(0.9, 1.15))


## what a piece of food is worth in crumbs, with the salt that is on it
func _of(it: Food) -> Mix:
	var m := Mix.of(it.kind, it.volume() * it.density * 1000.0)
	var bits := Morsels.at(kitchen)
	if bits:
		var t: Dictionary = bits.of(it).tastes
		for k: String in t:
			m.parts["~" + k] = t[k]
	return m


# ------------------------------------------------------------ into the basin

func _physics_process(dt: float) -> void:
	_look += dt
	if _look < 0.10 or not kitchen.host():
		return
	_look = 0.0
	for b: Basin in kitchen.every(Basin).duplicate():
		if not b.holders.is_empty() or b.inside or b.global_basis.y.y < 0.9 or b.mix.grams() > Basin.MOST:
			continue
		for it: Item in kitchen.items.duplicate():
			if it.position.distance_squared_to(b.position) > 0.09 or it == b or not it.holders.is_empty() or it.inside and it.inside != b or not (it is Mince or it is Food and it.volume() < BIT and Mix.CHOPS.has(it.kind)):
				continue
			var q: Vector3 = b.to_local(it.global_position)
			if Vector2(q.x, q.z).length() < (0.150 if it is Mince else 0.128) and q.y > -0.01 and q.y < 0.125:
				_into(b.id, it.id, Vector2(q.x, q.z))
				if _friends():
					_say_into.rpc(b.id, it.id, Vector2(q.x, q.z))


@rpc("authority", "reliable", "call_remote", 4)
func _say_into(b: int, id: int, at: Vector2) -> void:
	_into(b, id, at)


func _into(b: int, id: int, at: Vector2) -> void:
	var basin := kitchen.thing(b) as Basin
	var it := kitchen.thing(id)
	if basin == null or it == null:
		return
	if it is Mince:
		basin.pour_in(it.mix, at, it.mound)
		Sfx.play("splat", basin.global_position, 0.5, 0.8)
	elif it is Food:
		basin.pour_in(_of(it), at)
	kitchen.remove_item(id)


# ------------------------------------------------------------ kneading, squeezing out

## Two hands press here and push it along `way`; they are so far to each side of it. All of it in the meat's own space (Mound.settled)
func knead(b: Basin, at: Vector2, way: Vector2, aside := Vector2.ZERO) -> void:
	_knead(b.id, at, way, aside)
	if _friends():
		_say_knead.rpc(b.id, at, way, aside)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_knead(b: int, at: Vector2, way: Vector2, aside: Vector2) -> void:
	if at.is_finite() and way.is_finite() and aside.is_finite():
		_knead(b, at.limit_length(0.12), way.limit_length(1.0), aside.limit_length(0.08))


func _knead(b: int, at: Vector2, way: Vector2, aside: Vector2) -> void:
	var basin := kitchen.thing(b) as Basin
	if basin == null or basin.mix.grams() < 1.0:
		return
	if aside == Vector2.ZERO:
		basin.mound.press(at, way)
	else:
		basin.mound.press(at + aside, way, 0.62)
		basin.mound.press(at - aside, way, 0.62)
	_work(basin, 0.055)
	basin.redraw()
	Sfx.play("mash", basin.global_position, 0.45, randf_range(0.8, 1.0))


## it becomes this much more even, and stickier
func _work(basin: Basin, much: float) -> void:
	var m := basin.mix
	much *= clampf(700.0 / maxf(m.grams(), 1.0), 0.55, 1.5)
	basin.mound.even(much)
	m.worked = minf(1.0, m.worked + much * smoothstep(0.35, 0.8, m.mixed))
	m.mixed = minf(1.0, m.mixed + much)
	if m.parts.has("onion_water"):                            # some of the juice is worked in, or stays at the hands
		m.parts.onion_water *= 1.0 - much * 0.18
	basin.mound.dome(lerpf(0.10, 0.22, m.worked))


var _over := {}                           # basin -> how far over its edge is, where a friend folds


## the far edge of it is taken, to be laid over
func take_edge(b: Basin, way: Vector2) -> void:
	b.mound.take_edge(way)
	if _friends():
		_say_edge.rpc(b.id, way)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_edge(b: int, way: Vector2) -> void:
	var basin := kitchen.thing(b) as Basin
	if basin and way.is_finite() and way.length() > 0.5:
		basin.mound.take_edge(way)
		_over[b] = 0.0


## and there it lies
func lay_edge(b: Basin) -> void:
	if not b.mound.folding():
		return
	var way: Vector2 = b.mound._bend.way
	var line := snappedf(b.mound._bend.line, 0.0001)
	_lay_edge(b.id, way, line)
	if _friends():
		_say_lay.rpc(b.id, way, line)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_lay(b: int, way: Vector2, line: float) -> void:
	if way.is_finite() and way.length() > 0.5 and is_finite(line):
		_over.erase(b)
		_lay_edge(b, way, line)


func _lay_edge(b: int, way: Vector2, line: float) -> void:
	var basin := kitchen.thing(b) as Basin
	if basin == null or basin.mix.grams() < 1.0:
		return
	_work(basin, 0.10)
	basin.mound.worked = basin.mix.worked
	basin.mound.lay(way, line)
	basin.mound.turn(1.15)
	Sfx.play("splat", basin.global_position, 0.35, randf_range(0.85, 1.0))


## the hands close round a heap: its juice runs out of it, into `into` or on to the ground
func wring(p: Mince, into: Item) -> void:
	var ml: float = p.mix.parts.get("onion_water", 0.0) * 0.45
	_wring(p.id)
	if _friends():
		_say_wring.rpc(p.id)
	var soup := kitchen.get_node_or_null("Liquids") as Liquids
	if soup and into and ml > 0.5 and soup.has_method("fill"):
		soup.call("fill", into, {water = ml}, 20.0)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_wring(id: int) -> void:
	_wring(id)


func _wring(id: int) -> void:
	var p := kitchen.thing(id) as Mince
	if p == null:
		return
	var w: float = p.mix.parts.get("onion_water", 0.0)
	p.mix.parts.onion_water = w * 0.55
	if p.mix.parts.onion_water < 1.0:
		p.mix.parts.erase("onion_water")
	p.redraw()
	var soup := kitchen.get_node_or_null("Liquids") as Liquids
	if soup and w > 2.0:
		for k in 3:
			soup.drops.splash(p.global_position + Vector3(randf_range(-0.02, 0.02), -0.03, randf_range(-0.02, 0.02)), Color(0.86, 0.84, 0.72), 0.12, 0.012)
	Sfx.play("squish", p.global_position, 0.5, 1.25)
	if w > 4.0:
		Sfx.play("drip", p.global_position, 0.5)


# ------------------------------------------------------------ salt and spices

## something was strewn over this: is it mine to keep?
func strew(thing: Item, what: String, grams: float, place := Vector3.ZERO) -> bool:
	if thing is Food and (thing.inside == null or Wraps.is_bread(thing.inside)):        # it lies on the board, on a plate or in a bread: one sees what was strewn on it
		if grams > 0.0:
			var near := _around(thing, place)
			var all := 0.0
			for it in near:
				all += near[it]
			for it: Food in near:
				var g: float = grams * near[it] / all
				Morsels.at(kitchen).season(it, {salt = g} if what == "salt" else Flavour.of(what, g))
				_dust(it, what, g)
		return true
	if not (thing is Basin or thing is Mince or thing is Kebab or thing is Skewer and not (thing as Skewer).meat.bare()):
		return false
	if grams <= 0.0:                                         # only asked
		return true
	_strew(thing.id, what, grams)
	if _friends():
		_say_strew.rpc(thing.id, what, grams)
	if thing is Kebab or thing is Skewer:
		_dust(thing, what, grams)
	return true


## it falls over a few centimetres: the pieces that lie close by get some of it, too. {piece: how much of it}
func _around(thing: Food, place: Vector3) -> Dictionary:
	var out := {thing: 1.0}
	if place == Vector3.ZERO:
		return out
	for it in kitchen.items:
		if out.size() < 7 and it is Food and it != thing and it.inside == thing.inside and it.holders.is_empty() and not it.shelved and it.carrier == thing.carrier:
			var d := it.global_transform * (it as Food).heart() - place
			var far := maxf(0.0, Vector2(d.x, d.z).length() - it.wide() * 0.5)
			if far < WIDE and absf(d.y) < 0.05:
				out[it] = lerpf(0.9, 0.35, far / WIDE)
	return out


func _dust(it: Item, what: String, grams: float) -> void:
	(get_parent() as Manqal).dusting.put(it, what, grams)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_strew(id: int, what: String, grams: float) -> void:
	if is_finite(grams) and grams > 0.0 and grams < 500.0 and what.length() < 30:
		_strew(id, what, grams)


func _strew(id: int, what: String, grams: float) -> void:
	var it := kitchen.thing(id)
	var m: Mix = it.mix if it is Basin or it is Mince else it.meat.mix if it is Skewer or it is Kebab else null
	if m == null:
		return
	var t := {salt = grams} if what == "salt" else Flavour.of(what, grams)
	for k: String in t:
		m.parts["~" + k] = m.parts.get("~" + k, 0.0) + float(t[k])


func _process(dt: float) -> void:
	for b: int in _over.keys():                                # a friend's hands do it, about so fast
		var basin := kitchen.thing(b) as Basin
		if basin == null or not basin.mound.folding():
			_over.erase(b)
			continue
		_over[b] = minf(1.0, _over[b] + dt / 0.45)
		basin.mound.fold_to(_over[b])
	var t := Time.get_ticks_msec() * 0.001
	_light.light_energy = 0.30 * (0.94 + 0.04 * sin(t * 7.3) + 0.03 * sin(t * 12.7 + 2.0 * sin(t * 1.9)))
	var lie: Array[Item] = []
	for i in Manqal.SKEWERS:
		var it := kitchen.thing(Manqal.iron(i))
		if it and it.shelved and it.holders.is_empty() and it.global_position.distance_squared_to(rack(1).origin) < 0.01:
			lie.append(it)
	_together.show_these(lie)


func tidy() -> void:
	for it in kitchen.items.duplicate():
		if it is Mince and it.holders.is_empty():
			kitchen.remove_item(it.id)
