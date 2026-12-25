class_name Crumble
## What is soft and boils far too long falls to pieces: it breaks in two, those break again, and the last crumbs melt into the soup and
## make it thick. So a pumpkin that boils for long becomes a cream soup, and a potato is gone if nobody looks after it. Stirring helps it along.
## How soft a food is stands in Larder as `soft`. Only the host decides, the friends hear of a cut and of a thing that is gone.

const FROM := 1.35               # done: until here it holds together
const PACE := 0.11               # how often one of them breaks in a second at most, for `soft` 1
const STIRRED := 3.0             # so much faster while somebody stirs
const CRUMB := 5.0e-6            # cubic metres: smaller than this it doesn't break any more, it melts
const MANY := 36                 # pieces in one pot: from here on they only melt, for the weak phone's sake


static func step(all: Morsels, soups: Liquids, dt: float) -> void:
	var k := all.kitchen
	var cuts := k.get_node_or_null("Cuts")
	var count := {}
	var soft: Array[Food] = []
	for it in k.items:
		if it.afloat and it.inside and it is Food:
			count[it.inside.id] = int(count.get(it.inside.id, 0)) + 1
			if all.of(it).done > FROM and it.holders.is_empty() and Larder.line(it.kind).soft > 0.0:
				soft.append(it)
	for it in soft:
		var b: Brew = soups.brews.get(it.inside.id)
		if b == null or it.inside.card.has("pool"):
			continue
		var stirred := all.now - float(all._stirred.get(it.inside.id, -99.0)) < 1.5
		var often := PACE * float(Larder.line(it.kind).soft) * smoothstep(FROM, 2.0, all.of(it).done) * Larder.boils(b.heat) * (STIRRED if stirred else 1.0)
		if randf() >= often * dt:
			continue
		if it.volume() > CRUMB and cuts and count[it.inside.id] < MANY and not it.ops:
			_break(it, cuts, soups)
		elif it.volume() < CRUMB * (1.0 if count[it.inside.id] < MANY else 4.0) or it.ops:
			melt(it, all, soups)
		return                                               # one at a time, a cut is work


static func _break(it: Food, cuts: Node, soups: Liquids) -> void:
	var home := it.inside.id
	var way: Vector3 = it.global_basis.orthonormalized() * Basis(it.box()[1])[(it.box()[0] as Vector3).max_axis_index()]
	way = (way + Vector3(randfn(0, 0.35), randfn(0, 0.35), randfn(0, 0.35))).normalized()      # across its longest side, more or less
	var piece: Food = cuts.part(it, way, it.global_transform * it.heart() + way * randfn(0, 0.12) * it.reach())
	if piece:
		soups.swims_too(piece, home)


## it is gone, all that was still in it is in the soup now
static func melt(it: Food, all: Morsels, soups: Liquids) -> void:
	var m := all.of(it)
	var v := it.inside
	var l := Larder.line(it.kind)
	var what: Dictionary = m.soaked.duplicate()
	for t: String in m.tastes:
		Flavour.add(what, {"~" + t: m.tastes[t]})
	var kind := Stew.name_of(it)
	if Brew.KINDS.has(kind) and l.gives > 0.0:
		Flavour.add(what, {kind: it.mass * Liquids.JUICE * maxf(0.0, 1.0 - m.gave) / float(l.gives)})
	# the rest of its weight is water, so nothing gets stronger or weaker by melting
	Flavour.add(what, {water = it.mass * maxf(0.0, 1000.0 - Liquids.JUICE - float(Stew.MUSH.get(kind, 0.0)))})
	soups.fill(v, what, soups.brews[v.id].heat)
	all.kitchen.vanish(it)
