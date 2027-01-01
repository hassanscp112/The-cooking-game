class_name Stock
extends Acts
## What the camp still has. On a journey food runs out, and more comes from a shop, from a trader, from the forest or the pond: see README.md.
## In the endless mode nothing of this happens: every crate, sack and jar is always full.
##
##   Stock.counts            true: nothing comes back by itself. Whoever makes something that fills itself up again has to ask this first
##   Stock.runs_out(it)      the same for one thing: water never does
##   left(it) full(it)       what is in this sack, jar or bowl: grams, or millilitres
##   adds(it, much)          so much more goes in. Whoever does it calls this once, and everybody gets it
##   place("tomato")         where that is kept: a crate of the pantry (pieces), or a thing (grams, millilitres). null: nowhere
##   has("tomato") room("tomato") gets("tomato", 4)      the same by its name, for both
##
## Crates count for themselves, see pantry/pantry.gd. What is strewn is counted here: a bowl has no soup in it that somebody else keeps

const ENOUGH := 0.12                                         # less than this part of a jar: nobody can cook a dish with it any more
const LASTS := 100.0                                         # a bowl one strews out of lasts for so many seconds of it, if its card doesn't say `much`
const TELL := 0.2

static var counts := false
static var empty := {}                                       # number of a sack or a jar -> true: it has just been bought and has nothing in it

var level := {}                                              # number of a bowl -> grams left
var _gone := {}                                              # what my friends haven't heard of yet
var _tell := 0.0


static func at(k: Kitchen) -> Stock:
	return k.get_node("Stock") as Stock


static func runs_out(it: Item) -> bool:
	return counts and (it.card.has("dry") or it.card.has("refills")) and own(it).keys().all(Worth.comes_again)


## what belongs into it, and how much of it when it is full
static func own(it: Item) -> Dictionary:
	return own_of(it.card)


static func own_of(card: Dictionary) -> Dictionary:
	if card.has("grains"):
		return card.grains
	if card.has("filled"):
		return card.filled[0]
	return {card.dry: card.get("much", float(card.pinch) * LASTS)} if card.has("dry") else {}


static func full(it: Item) -> float:
	return own(it).values().reduce(func(a: float, b: float) -> float: return a + b, 0.0)


func left(it: Item) -> float:
	if not runs_out(it):
		return 1.0e6
	if it.card.has("dry"):
		if not level.has(it.id):
			level[it.id] = 0.0 if empty.has(it.id) else full(it)
		return level[it.id]
	var in_it := {}
	if it.card.has("grains"):
		var g := Grains.at(kitchen)
		in_it = g.lot(it).parts if g and g.lot(it) else {}
	elif kitchen.has_node("Liquids"):
		in_it = (kitchen.get_node("Liquids") as Liquids).own_in(it.id)
	return own(it).keys().reduce(func(a: float, k: String) -> float: return a + float(in_it.get(k, 0.0)), 0.0)


func adds(it: Item, much: float) -> void:
	if not runs_out(it) or much <= 0.0:
		return
	if it.card.has("dry"):
		act("more", [it.id, much])
		return
	var what := {}
	for k: String in own(it):
		what[k] = float(own(it)[k]) * much / full(it)
	if it.card.has("grains"):
		Grains.at(kitchen).give(it, Lot.handful(what), Vector2.ZERO, float(Grains.inside(it)[-1][0]) * 1.1)
	else:
		(kitchen.get_node("Liquids") as Liquids).fill(it, what, 18.0)


func _may_more(_who: int, id: int, much: float) -> bool:
	return kitchen.thing(id) != null and kitchen.thing(id).card.has("dry") and is_finite(much) and much > 0.0 and much < 10000.0


func _do_more(_who: int, id: int, much: float) -> void:
	var it := kitchen.thing(id)
	if it:
		level[id] = minf(left(it) + much, full(it) * 1.1)


# ------------------------------------------------------------ strewing

## Strew says so, on the device of whoever holds it
func strewed(it: Item, g: float) -> void:
	if runs_out(it) and it.card.has("dry"):
		level[it.id] = maxf(left(it) - g, 0.0)
		_gone[it.id] = float(_gone.get(it.id, 0.0)) + g


## one sees how much is in a bowl
func _look(it: Item) -> void:
	if it.skin is MeshInstance3D and it.skin.mesh:
		if not it.has_meta("full"):
			it.set_meta("full", it.skin.mesh)
		var m := BowlMesh.at(it.kind, it.get_meta("full"), left(it) / full(it))
		if it.skin.mesh != m:
			it.skin.mesh = m


func _process(dt: float) -> void:
	for id: int in level.keys():
		var it := kitchen.thing(id)
		if it:
			_look(it)
		else:
			level.erase(id)
	_tell += dt
	if _tell < TELL:
		return
	_tell = 0.0
	if _gone and kitchen.linked() and multiplayer.get_peers():
		_less.rpc(_gone)
	_gone = {}


@rpc("any_peer", "reliable")
func _less(what: Dictionary) -> void:
	for id: Variant in what:
		var it := kitchen.thing(int(id))
		if it and it.card.has("dry") and what[id] is float and is_finite(what[id]) and what[id] > 0.0:
			level[it.id] = maxf(left(it) - what[id], 0.0)


# ------------------------------------------------------------ by its name

func pantry() -> Pantry:
	return kitchen.get_node_or_null("Pantry") as Pantry


## a food of the pantry by its name there, or a sack, a jar or a bowl by its card's
func place(id: String) -> Node3D:
	var p := pantry()
	if p and p.crate(id):
		return p.crate(id)
	var it := p.sack(id) if p else null
	if it == null:
		for o: Item in kitchen.of(id):
			if runs_out(o):
				return o
	return it if it and runs_out(it) else null


## Everything it is kept in, when that is no crate: the sack in the pantry, the bin at the baking table and the dish on it all have flour
func vessels(id: String) -> Array[Item]:
	var first := place(id) as Item
	var out: Array[Item] = []
	if first:
		out.append(first)
		for it in kitchen.items:
			if it != first and it.inside == null and not it.kind.begins_with("bag_") and not it.kind.begins_with("ware_") and runs_out(it) and own(it).keys() == own(first).keys():
				out.append(it)
	return out


func has(id: String) -> float:
	var at_ := place(id)
	if at_ is Pantry.Crate:
		return at_.left if at_.counted else 1000.0
	return vessels(id).reduce(func(a: float, it: Item) -> float: return a + left(it), 0.0)


func most(id: String) -> float:
	var at_ := place(id)
	if at_ is Pantry.Crate:
		return at_.left + at_.room()
	return vessels(id).reduce(func(a: float, it: Item) -> float: return a + full(it), 0.0)


func room(id: String) -> float:
	return maxf(most(id) - has(id), 0.0)


## So many more of it. Only the host is asked. First into what has the least, for its size; what is too much stays in the last one
func gets(id: String, n: float) -> void:
	var at_ := place(id)
	if at_ is Pantry.Crate:
		pantry().gets(id, int(n))
		return
	var all := vessels(id)
	all.sort_custom(func(a: Item, b: Item) -> bool: return left(a) / full(a) < left(b) / full(b))
	for i in all.size():
		var much := n if i == all.size() - 1 else minf(n, maxf(full(all[i]) - left(all[i]), 0.0))
		adds(all[i], much)
		n -= much


## is there enough of it that somebody may wish for a dish with it?
func enough(id: String) -> bool:
	return not counts or has(id) > (0.0 if place(id) is Pantry.Crate else most(id) * ENOUGH)


# ------------------------------------------------------------ the save, and friends who come later. Soups and sacks tell friends about themselves

func keep() -> Dictionary:
	if not counts:
		return {}
	var out := {}
	for it in kitchen.items:
		if runs_out(it) and not it.kind.begins_with("ware_"):
			out["%s %d" % [it.kind, it.id]] = snappedf(left(it), 0.1)
	return {left = out}


func kept(w: Dictionary) -> void:
	if not counts:
		return
	for k: String in w.get("left", {}):
		var it := kitchen.thing(int(k.get_slice(" ", 1)))
		if it and it.kind == k.get_slice(" ", 0) and runs_out(it):
			_sets(it, clampf(float(w.left[k]), 0.0, full(it) * 1.1))


func _sets(it: Item, much: float) -> void:
	var share := much / full(it)
	if it.card.has("dry"):
		level[it.id] = much
	elif it.card.has("grains"):
		var l := Grains.at(kitchen).lot(it)
		if l:
			l.clear()
			if share > 0.0:
				empty.erase(it.id)
				var what := {}
				for k: String in own(it):
					what[k] = float(own(it)[k]) * share
				Grains.at(kitchen).give(it, Lot.handful(what), Vector2.ZERO, float(Grains.inside(it)[-1][0]) * 1.1)
	elif kitchen.has_node("Liquids"):
		var b: Brew = (kitchen.get_node("Liquids") as Liquids).brews.get(it.id)
		for k: String in own(it) if b else {}:
			b.parts[k] = float(own(it)[k]) * share


func pack() -> Dictionary:
	return {level = level.duplicate(), empty = empty.duplicate()}


func unpack(w: Dictionary) -> void:
	level = w.get("level", {}).duplicate()
	empty = w.get("empty", {}).duplicate()
