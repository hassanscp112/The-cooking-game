class_name Ware
## How a traveler eats what it is given. A thing that can be eaten says so on its card (see core/cards.gd and core/plugs.gd):
##
##   eaten = {how = "bite"}       from the hand: bread, a wrap, a skewer. It gets shorter bite by bite
##   eaten = {how = "scoop"}      from a plate that stays in the left hand or on its lap: the right hand brings it up in small bits
##   eaten = {how = "sip"}        drunk: a bowl, a glass. A bowl that holds only pieces and nothing wet is scooped by itself
##
##   eaten = {how = "share"}      a big tray that stays where it stands: up to four gather round it and eat with their fingers, see feast.gd
##
## All other values are optional, the ones below are used instead. Sizes in metres from the thing's own zero point, shares of a full one:
##
## first, sips   how much the first taste takes, and all the others
## pause         how long it waits before each, from .. to, seconds, before Traveler.TEMPO
## sound, loud   what one hears
##   sip         high, wide: the height of the rim, and how far it is from the middle.   tip, tips: how far it is tipped, radians
##               saucer = true: it stands on a saucer that stays in the left hand. The saucer and a spoon on it are nodes in the thing,
##               called "saucer" and "spoon"; without them it is held with both hands
##   bite        from, to: the two ends, the first bite is at `from`. Left out: the ends of its longest side.
##               torn = true: a bread, with a face of crumb and marks of teeth where it is bitten, see torn.gd. Otherwise
##               inside: a place in its picture (UV) with the colour of its inside. A thing with a function eaten_to(share) does its own biting
##   scoop       high, wide: how high the food lies, and how wide the plate is.   lump: the colour of what the fingers bring up. Pieces that
##               lie on it are taken one by one, a large piece of meat gets smaller (Food.by_bites), and a piece with eaten_to(share), like a kebab, stays there and gets smaller: its part's
##               eaten_from(plate, share) shares it out, handful(plate) is the bit in the fingers. A heap, or rolls that aren't things of their own, are the business of the part of the
##               kitchen they belong to. It may have  eats(thing), see cooking/dish.gd: {} means nobody takes an empty plate;
##               eaten_from(thing, share): 0 all is there, 1 all is gone;  handful(thing) -> Node3D: what the fingers bring up,
##               its middle at zero, or null for a small lump. All three also for a bowl with nothing wet in it

const WAYS := {
	"sip": {high = 0.0735, wide = 0.084, first = 0.34, tip = 0.5, sips = [0.24, 0.22, 0.20], tips = [0.65, 0.65, 1.15], pause = Vector2(1.2, 2.2), sound = "slurp", loud = 0.6},
	"bite": {first = 0.18, sips = [0.18, 0.18, 0.18, 0.14, 0.14], pause = Vector2(0.7, 1.4), sound = "bite", loud = 0.8, inside = null},
	"scoop": {high = 0.030, wide = 0.080, first = 0.16, sips = [0.17, 0.17, 0.17, 0.17, 0.16], pause = Vector2(0.5, 1.2), sound = "grab", loud = 0.35, lump = Color(0.80, 0.70, 0.52)},
	"share": {pause = Vector2(0.4, 1.3), lump = Color(0.90, 0.80, 0.62)},
}
## things whose cards don't say it
const KINDS := {
	"bowl": {how = "sip"},
	"glass": {how = "sip", high = 0.095, wide = 0.029, saucer = true, first = 0.18, tip = 0.45, sips = [0.16, 0.16, 0.17, 0.17, 0.22], tips = [0.55, 0.65, 0.75, 0.85, 1.0], pause = Vector2(10.0, 15.0), loud = 0.32},
	"loaf_1": {how = "bite", sound = "crust", inside = Vector2(0.3696, 0.0171), torn = true},
	"loaf_2": {how = "bite", sound = "crust", inside = Vector2(0.3696, 0.0171), torn = true},
}

const MEAT := {how = "bite", sound = "bite", loud = 0.7}

static var _ends := {}
static var _look: ShaderMaterial           # of the inside of a bread


## can it be given to a traveler at all?
static func can(it: Item) -> bool:
	return it.card.has("eaten") or KINDS.has(it.kind) or it is Food and it.served()


## it gets smaller bite by bite, in the hand as well as on a plate: nobody takes it whole. A kebab, an egg, a steak, a leg
static func shrinks(o: Item) -> bool:
	return _knows(o) or _piled(o)


## it does its own biting
static func _knows(o: Item) -> bool:
	return o.has_method("eaten_to") or o is Food and o.by_bites()


## `how`: another way than the usual one, for a bowl without anything wet in it
static func of(it: Item, how := "") -> Dictionary:
	var own: Dictionary = it.card.get("eaten", KINDS.get(it.kind, MEAT if it is Food else KINDS.bowl))
	var usual: String = own.get("how", "sip")
	var out: Dictionary = WAYS[how if how else usual].duplicate()
	if how in ["", usual]:
		out.merge(own, true)
	else:
		out.how = how
	return out


# ------------------------------------------------------------ a saucer and a spoon

## how far it reaches below its zero point: a glass on its saucer doesn't stand on the table itself
static func below(it: Item) -> float:
	var s := part(it, "saucer") as MeshInstance3D
	return maxf(0.0, -(rest(it, s) * s.get_aabb()).position.y) if s else 0.0


static func part(it: Item, what: String) -> Node3D:
	return it.find_child(what, true, false) as Node3D if of(it).get("saucer", false) else null


## where a part belongs, seen from the thing. Kept from the first time, before any traveler has moved it
static func rest(it: Item, p: Node3D) -> Transform3D:
	if not p.has_meta("rest"):
		p.set_meta("rest", it.global_transform.affine_inverse() * p.global_transform)
	return p.get_meta("rest")


## a spoon's two ends in its own space: [the one that stirs, the one in the hand]
static func ends(spoon: MeshInstance3D) -> Array:
	if not _ends.has(spoon.mesh):
		var box := spoon.mesh.get_aabb()
		var i := box.get_longest_axis_index()
		var wide := [0.0, 0.0]
		var both := [box.get_center(), box.get_center()]
		both[0][i] = box.position[i]
		both[1][i] = box.end[i]
		for v in spoon.mesh.get_faces():
			var off := v - box.get_center()
			var end := int(off[i] > 0.0)
			if absf(off[i]) > box.size[i] * 0.25:
				off[i] = 0.0
				wide[end] = maxf(wide[end], off.length())
		if wide[1] > wide[0]:
			both.reverse()
		_ends[spoon.mesh] = both
	return _ends[spoon.mesh]


# ------------------------------------------------------------ bites

## The food as somebody holds it who eats it: {from: the end at the mouth, to: the end in the hand, up: its flat side, half: half its width}
static func shape(it: Item) -> Dictionary:
	if it.has_meta("shape"):
		return it.get_meta("shape")
	if it is Food and it.by_bites():
		it.set_meta("shape", it.bite_shape())
		return it.get_meta("shape")
	var own := of(it)
	var box := it.skin.transform * it.skin.mesh.get_aabb()
	var i := box.get_longest_axis_index()
	var out := {from = box.get_center(), to = box.get_center()}
	out.from[i] = box.end[i]
	out.to[i] = box.position[i]
	if own.has("from"):
		out.from = own.from
		out.to = own.to
	var along: Vector3 = (out.to - out.from).normalized()
	var up := Vector3.ZERO
	var least := INF
	for a: Vector3 in [Vector3.UP, Vector3.RIGHT, Vector3.BACK]:         # its thinnest side that isn't its length
		if absf(a.dot(along)) < 0.7 and absf(box.size.dot(a)) < least - 0.004:
			least = absf(box.size.dot(a))
			up = a
	out.up = (up - along * up.dot(along)).normalized()
	out.half = absf(box.size.dot(along.cross(out.up).abs())) * 0.5
	it.set_meta("shape", out)
	return out


static func eaten(it: Item) -> float:
	return it.get_meta("eaten", 0.0)


## a bowl, a glass: what is in it gets eaten, never the thing itself, and it can be filled again
static func holds(it: Item) -> bool:
	return of(it).how == "sip"


## nothing in it that the fingers take whole: it is empty, a heap, or things that get smaller by themselves, like a kebab
static func no_pieces(it: Item) -> bool:
	return it.cargo.all(func(o: Variant) -> bool: return not is_instance_valid(o) or shrinks(o))


## the large pieces of meat that lie on it
static func big_ones(it: Item) -> Array[Food]:
	var out: Array[Food] = []
	if it is Food or not it.is_vessel() and not it.card.has("tray"):
		return out
	for o: Variant in it.cargo if it.cargo else it.kitchen.riders(it):
		if is_instance_valid(o) and o is Food and (o.by_bites() or _piled(o)):
			out.append(o)
	return out


## what the fingers bring up from it, if nobody knows it better
static func lump_of(it: Item, otherwise: Color) -> Color:
	for o in big_ones(it):
		if o.skin.visible:
			return Browning.colour(o.colour_out, 0.25)
	return otherwise


## A heap on a plate gets smaller. What it looks like then is the thing's own to know, eaten_to(share), or that of the part of the
## kitchen the food belongs to, eaten_from(thing, share): on every device
static func less(it: Item, share: float) -> void:
	it.set_meta("eaten", share)
	if it.has_method("eaten_to"):
		it.call("eaten_to", share)
	elif it is Food and it.by_bites():
		it.bitten_to(share)
	var big := big_ones(it)                                  # a steak on a plate: first the one, then the next
	for i in big.size():
		var s := clampf(share * big.size() - i, 0.0, 1.0)
		if not _piled(big[i]):
			big[i].bitten_to(s)
		elif s > 0.0 or big[i].has_meta("eaten"):            # a burger on a plate: bite by bite through all of it
			bite_off(big[i], minf(s, 0.96))
			if s > 0.97:
				less(big[i], 1.0)
				big[i].skin.visible = false
	for p in it.kitchen.parts:
		if p.has_method("eaten_from"):
			p.eaten_from(it, share)


## So much of it is gone, seen from the end at the mouth. What was beyond the bite is pushed back onto it: no new corners are needed,
## and it looks the same on every device
static func bite_off(it: Item, share: float) -> void:
	less(it, share)
	if _knows(it) or of(it).how != "bite":
		return
	if not it.has_meta("whole"):
		it.set_meta("whole", it.skin.mesh)
	var whole: Mesh = it.get_meta("whole")
	var face := it.skin.get_node_or_null("Face") as MeshInstance3D
	if share <= 0.0:
		it.skin.mesh = whole
		if face:
			face.mesh = null
		return
	if of(it).has("torn") and not _piled(it):
		_tear(it, whole, face, share)
		return
	var s := shape(it)
	var to_skin := it.skin.transform.affine_inverse()
	var from: Vector3 = to_skin * (s.from as Vector3)
	var along: Vector3 = (to_skin * (s.to as Vector3)) - from
	var long := along.length()
	along /= long
	var side: Vector3 = (to_skin.basis * along.cross(s.up)).normalized()
	var inside: Variant = of(it, "bite").inside
	var out := ArrayMesh.new()
	for k in whole.get_surface_count():
		var a := whole.surface_get_arrays(k)
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))
		var was: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var was_n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var was_uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var goes := PackedFloat32Array()                     # how far each corner is pushed back, 0: it is still there
		goes.resize(was.size())
		for i in was.size():
			var p := was[i] - from
			var deep := long * share + 0.014 * absf(sin(p.dot(side) * 58.0 + share * 9.0)) - 0.007         # the marks of teeth
			goes[i] = maxf(0.0, deep - p.dot(along))
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var uvs := PackedVector2Array()
		for t in range(0, ix.size(), 3):                     # every triangle by itself: its corners are all inside, or it keeps its own piece of the picture
			var gone := goes[ix[t]] > 0.0 and goes[ix[t + 1]] > 0.0 and goes[ix[t + 2]] > 0.0
			for j in 3:
				var i := ix[t + j]
				points.append(was[i] + along * goes[i])
				normals.append(-along if gone else was_n[i])
				uvs.append((inside as Vector2) + (was_uv[i] - (inside as Vector2)) * 0.002 if gone and inside != null else was_uv[i])
		a = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = points
		a[Mesh.ARRAY_NORMAL] = normals
		a[Mesh.ARRAY_TEX_UV] = uvs
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(k, whole.surface_get_material(k))
	it.skin.mesh = out


## it is the lowest of a pile: one bite goes through all of it, along the same line (burger/burgers.gd, eaten_from)
static func _piled(it: Item) -> bool:
	var b := it.kitchen.get_node_or_null("Burger") if it.kitchen else null
	return b != null and b.towers.all.has(it.id)


static func _tear(it: Item, whole: Mesh, face: MeshInstance3D, share: float) -> void:
	var s := shape(it)
	var i := it.skin.transform.affine_inverse()
	var t := Torn.new()
	t.from = i * (s.from as Vector3)
	var along: Vector3 = i * (s.to as Vector3) - t.from
	t.way = along.normalized()
	t.side = (i.basis * t.way.cross(s.up)).normalized()
	t.up = t.side.cross(t.way).normalized()
	t.deep = along.length() * share
	t.turn = fposmod(share * 2.7, 1.0)
	var box := whole.get_aabb()
	t.high = absf(box.size.dot(t.up.abs())) * 0.5
	t.middle = (box.get_center() - t.from).dot(t.up)
	var two := t.meshes(whole)
	it.skin.mesh = two[0]
	if face == null:
		face = MeshInstance3D.new()
		face.name = "Face"
		face.material_override = _crumb()
		it.skin.add_child(face)
	face.mesh = two[1]


static func _crumb() -> ShaderMaterial:
	if _look == null:
		_look = ShaderMaterial.new()
		_look.shader = preload("res://travelers/crumb.gdshader")
	return _look
