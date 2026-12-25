class_name BowlGreens
extends Node3D
## Spring onions, sesame and green leaves strewn over a bowl of noodles stay where they fell, on the noodles, on a slice or afloat on the broth.
## strew/strew.gd says what fell where (by way of Noodles.strewn). Everybody works out the same places from the same number.

## a gram looks like so many, how wide one is, is it a ring, its colours
const LOOKS := {
	scallion = [6.5, 0.0054, true, [Color("dfe6b8"), Color("aac868"), Color("74a844"), Color("5c8c38")]],
	parsley = [5.0, 0.0050, false, [Color("67983c"), Color("4d7a30")]],
	mint = [4.0, 0.0056, false, [Color("62985a"), Color("4a7c48")]],
	dill = [6.0, 0.0040, false, [Color("7ea04a"), Color("62863e")]],
	sesame = [16.0, 0.0024, false, [Color("d9c48e"), Color("bd9c5c")]],
}
const MOST := 120                # of them to be seen in one bowl
const WIDE := 0.024              # so far from the place where they were aimed at


class Bed:
	var grams := {}
	var bits := []               # [place in the bowl without its height, height over the crest of the noodles, afloat, basis, size, ring, colour]
	var told := []               # what has been strewn, for a friend who comes late: [kind, grams, x, z, seed]
	var rings := MultiMeshInstance3D.new()
	var flakes := MultiMeshInstance3D.new()
	var crest := -1.0
	var level := -1.0

var kitchen: Kitchen
var noodles: Noodles
var beds := {}                   # number of the bowl -> Bed
static var _ring: ArrayMesh
static var _flake: BoxMesh


static func shows(kind: String) -> bool:
	return LOOKS.has(kind)


## a slice of a hollow stalk, one metre across
static func ring_mesh() -> ArrayMesh:
	if _ring:
		return _ring
	const K := 6
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := [[0.5, -0.30], [0.5, 0.30], [0.27, 0.30], [0.27, -0.30]]
	for j in 3:
		for k in K:
			var q := []
			for w: Array in [[j, k], [j, k + 1], [j + 1, k + 1], [j + 1, k]]:
				var a: float = TAU * w[1] / K
				q.append(Vector3(cos(a) * rows[w[0]][0], rows[w[0]][1], sin(a) * rows[w[0]][0]))
			var n: Vector3 = (q[2] - q[0]).cross(q[1] - q[0]).normalized()
			var mid := Vector3((q[0].x + q[1].x) * 0.5, 0, (q[0].z + q[1].z) * 0.5).normalized()
			var want: Vector3 = [mid, Vector3.UP, -mid][j]
			var way := [0, 1, 2, 0, 2, 3] if n.dot(want) > 0.0 else [0, 2, 1, 0, 3, 2]
			for i: int in way:
				st.set_normal(want)
				st.add_vertex(q[i])
	_ring = st.commit()
	return _ring


func _bed(v: Item) -> Bed:
	if beds.has(v.id):
		return beds[v.id]
	var b := Bed.new()
	if _flake == null:
		_flake = BoxMesh.new()
	for m: MultiMeshInstance3D in [b.rings, b.flakes]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = ring_mesh() if m == b.rings else _flake
		m.multimesh = mm
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://strew/grain.gdshader")
		mat.render_priority = 111
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		m.custom_aabb = AABB(Vector3(-0.15, -0.02, -0.15), Vector3(0.3, 0.2, 0.3))
		add_child(m)
	beds[v.id] = b
	return b


## p: in the bowl's own space, seen from above
func add(v: Item, kind: String, grams: float, p: Vector2, seed_: int) -> void:
	var b := _bed(v)
	b.grams[kind] = float(b.grams.get(kind, 0.0)) + grams
	b.told.append([kind, grams, p.x, p.y, seed_])
	var look: Array = LOOKS[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var many := grams * float(look[0])
	var n := int(many) + int(rng.randf() < fmod(many, 1.0))
	var bundle := noodles.in_it(v)
	var crest := bundle.crest(0.0) if bundle else 0.0
	var h := Hollow.of(v)
	for i in n:
		var q := p + Vector2(rng.randfn(), rng.randfn()) * WIDE * 0.55
		var colours: Array = look[3]
		var c := rng.randf() * (colours.size() - 1)
		var colour: Color = (colours[int(c)] as Color).lerp(colours[int(c) + 1], fmod(c, 1.0))
		var turn := Basis(Vector3(rng.randfn(), 0.001, rng.randfn()).normalized(), rng.randf() * 0.55) * Basis(Vector3.UP, rng.randf() * TAU)
		var size := float(look[1]) * rng.randf_range(0.80, 1.25)
		if b.bits.size() >= MOST:
			continue
		q = q.limit_length((h.brim.x if h else v.round_part()) - 0.010)
		var y := noodles.toppings.top(v, q)
		var level := _level(v)
		b.bits.append([q, maxf(y, level) - crest if y > level else 0.0, y <= level, turn, size, look[2], colour])
	b.crest = -1.0


## the top of the broth in the bowl's own space, or far down
func _level(v: Item) -> float:
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	return soups.tops[v.id].high - v.drawn().origin.y if soups and soups.wet(v) and soups.tops.has(v.id) else -INF


## so much of it stays, the rest is eaten. Everybody keeps the same ones
func less(v: Item, keep: float) -> void:
	if beds.has(v.id):
		var b: Bed = beds[v.id]
		b.bits.resize(roundi(b.bits.size() * keep))
		for kind: String in b.grams:
			b.grams[kind] *= keep
		for t: Array in b.told:
			t[1] *= keep
		b.crest = -1.0


func clear(id: int) -> void:
	if beds.has(id):
		beds[id].rings.queue_free()
		beds[id].flakes.queue_free()
		beds.erase(id)


func _process(_dt: float) -> void:
	for id: int in beds.keys():
		var v := kitchen.thing(id)
		var b: Bed = beds[id]
		var under := noodles.in_it(v) if v else null
		if under == null or v.drawn().basis.y.y < 0.35:
			clear(id)
			continue
		b.rings.global_transform = v.drawn()
		b.flakes.global_transform = b.rings.global_transform
		var crest := under.crest(0.0)
		var level := _level(v)
		if absf(crest - b.crest) < 0.0003 and (absf(level - b.level) < 0.0003 or level == b.level):
			continue
		b.crest = crest
		b.level = level
		_draw(b)


func _draw(b: Bed) -> void:
	for m: MultiMeshInstance3D in [b.rings, b.flakes]:
		var mine := b.bits.filter(func(w: Array) -> bool: return w[5] == (m == b.rings))
		m.multimesh.instance_count = mine.size()
		m.visible = not mine.is_empty()
		for i in mine.size():
			var w: Array = mine[i]
			var y: float = b.level + 0.0008 if w[2] and b.level > 0.0 else b.crest + w[1]
			var s: float = w[4]
			var size := Vector3.ONE * s if w[5] else Vector3(s, 0.0009, s * 0.55)
			m.multimesh.set_instance_transform(i, Transform3D((w[3] as Basis) * Basis.from_scale(size), Vector3(w[0].x, y + 0.0012, w[0].y)))
			m.multimesh.set_instance_color(i, w[6])


## what it tastes like, for whoever judges the bowl
func bites(v: Item, now: float) -> Array:
	var out := []
	if v and beds.has(v.id):
		for kind: String in beds[v.id].grams:
			var m := Morsel.new()
			m.done = 1.0
			out.append(m.bite(kind, beds[v.id].grams[kind], 0.004, now))
	return out


func pack() -> Dictionary:
	var out := {}
	for id: int in beds:
		out[id] = beds[id].told
	return out


func unpack(w: Dictionary) -> void:
	_late = w.duplicate()


var _late := {}


## for a friend who comes late: once the noodles are in their bowl there, too
func catch_up() -> void:
	for id: int in _late.keys():
		var v := kitchen.thing(id)
		if v and noodles.in_it(v):
			for t: Array in _late[id]:
				if t.size() == 5 and t[0] is String and LOOKS.has(t[0]):
					add(v, t[0], float(t[1]), Vector2(t[2], t[3]), int(t[4]))
			_late.erase(id)
