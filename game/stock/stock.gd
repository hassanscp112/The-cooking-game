class_name Stock
extends Acts
## What the camp still has. On a journey food runs out, and more comes from a shop, from a trader, from the forest or the pond: see README.md.
## In the endless mode nothing of this happens: every crate, sack and jar is always full.
##
##   Stock.counts            true: nothing comes back by itself. Whoever makes something that fills itself up again has to ask this first
##   Stock.runs_out(it)      the same for one thing: water never does
##   left(it) full(it)       what is in this sack, jar or bowl: grams, or millilitres
##   adds(it, much)          so much more goes in. Whoever does it calls this once, and everybody gets it
##   belongs_in("tomato")    where one goes that somebody has brought along, in a basket or in the hand: a crate or a jar with room in it. null: nowhere
##   sends_home(basket, "tomato")   a handful of them goes there.  opens(bag)   a bag, a flask or a bowl is poured in: input/jobs/a_stock_unload.gd
##   place("tomato")         where that is kept: a crate of the pantry (pieces), or a thing (grams, millilitres). null: nowhere
##   has("tomato") room("tomato") gets("tomato", 4)      the same by its name, for both
##   pile() piled() gives_out()  what a station hands out piece by piece: leaves, cheese, breads, hens. See there
##
## Crates count for themselves, see pantry/pantry.gd. What is strewn is counted here: a bowl has no soup in it that somebody else keeps

const ENOUGH := 0.12                                         # less than this part of a jar: nobody can cook a dish with it any more
const LASTS := 100.0                                         # a bowl one strews out of lasts for so many seconds of it, if its card doesn't say `much`
const TELL := 0.2

const BAG := "bag_"
const HANDFUL := 5                                           # so many go at once
const HALF := 0.5                                            # a bag is opened only if this part of it has room: nobody loses what was paid
const POURS := 0.60                                          # seconds until it is empty
const STEPS := 4
const SWEEP := 1.5                                           # a box that fills many bowls goes along over all of them in so many seconds

static var counts := false
static var empty := {}                                       # number of a sack or a jar -> true: it has just been bought and has nothing in it

var level := {}                                              # number of a bowl -> grams left
var _gone := {}                                              # what my friends haven't heard of yet
var _tell := 0.0


static func at(k: Kitchen) -> Stock:
	return k.get_node("Stock") as Stock


static func runs_out(it: Item) -> bool:
	return counts and (it.card.has("stocked") or (it.card.has("dry") or it.card.has("refills")) and own(it).keys().all(Worth.comes_again))


## Is it counted here? What is strewn, and the mortar's bowls, which one pours out of: `stocked` in a card says what is in such a bowl, and how many grams
static func by_level(it: Item) -> bool:
	return it.card.has("dry") or it.card.has("stocked")


## what belongs into it, and how much of it when it is full
static func own(it: Item) -> Dictionary:
	return own_of(it.card)


static func own_of(card: Dictionary) -> Dictionary:
	if card.has("stocked"):
		return card.stocked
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
	if by_level(it):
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
	if by_level(it):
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
	return kitchen.thing(id) != null and by_level(kitchen.thing(id)) and is_finite(much) and much > 0.0 and much < 10000.0


func _do_more(_who: int, id: int, much: float) -> void:
	var it := kitchen.thing(id)
	if it:
		level[id] = minf(left(it) + much, full(it) * 1.1)


# ------------------------------------------------------------ strewing

## Strew says so, on the device of whoever holds it. `all`: everybody works that out for themselves, and nobody has to be told
func strewed(it: Item, g: float, all := false) -> void:
	if runs_out(it) and by_level(it):
		level[it.id] = maxf(left(it) - g, 0.0)
		if not all:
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
	_pours(dt)
	for id: int in level.keys():
		var it := kitchen.thing(id)
		if it == null:
			level.erase(id)
		elif not it.card.has("stocked"):                     # that heap is made of single grains: Mortars draws it
			_look(it)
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
		if it and by_level(it) and what[id] is float and is_finite(what[id]) and what[id] > 0.0:
			level[it.id] = maxf(left(it) - what[id], 0.0)


# ------------------------------------------------------------ what a station hands out piece by piece

## Leaves out of a dish, cheese out of a tub, hens on their cart: neither a thing that is weighed nor a crate of the pantry. The station draws how much
## there is, and doesn't put down another one when nothing is left:
##   st.pile("leaf", "dolma_basket", dish, 60)     its name, the ware that fills it, where it stands, so many when it is full. Say it again if it stands on something else
##   st.piled("leaf")     so many are left. Where nothing runs out there is always plenty
##   st.gives_out("leaf")     one less. Who takes it says so, once, on one device. With -1 it is put back
## Where real things lie there, a sheep on its cart or a leg on its peg, nobody says anything: the host counts them again and again and asks what is missing,
##   var n := st.missing("sheep", lie_there)     so many have to come, below 0: to go. And when they have:  st.brought("sheep", n)
class Pile:
	extends RefCounted
	var ware := ""
	var node: Node3D
	var full := 1.0
	var left := 1.0
	var first := 1.0                                         # with so many a new cart begins
	var lay := -1                                            # so many real ones lay there when they were counted last
	var told := false                                        # somebody else has just said how many: a save, or the host. What lies there has to follow

const PLENTY := 1000

var piles := {}
var _later := {}                                             # the same as `left`, of stations that aren't there yet


func pile(what: String, ware: String, node: Node3D, full_: float, at_first := -1.0) -> Pile:
	var p: Pile = piles.get(what)
	if p == null:
		p = Pile.new()
		p.first = at_first if at_first >= 0.0 else full_
		p.left = clampf(_later.get(what, p.first), 0.0, full_)
		p.told = _later.has(what)
		_later.erase(what)
		piles[what] = p
	p.ware = ware
	p.node = node
	p.full = full_
	return p


func piled(what: String) -> int:
	return PLENTY if not counts or not piles.has(what) else floori(piles[what].left + 0.01)


## how full it looks
func share(what: String) -> float:
	return 1.0 if not counts or not piles.has(what) else piles[what].left / piles[what].full


func gives_out(what: String, n := 1.0) -> void:
	if counts and piles.has(what) and n != 0.0:
		act("took", [what, float(n)])


func _may_took(_who: int, what: String, n: float) -> bool:
	return piles.has(what) and is_finite(n) and absf(n) < 100.0


func _do_took(_who: int, what: String, n: float) -> void:
	if piles.has(what):
		piles[what].left = clampf(piles[what].left - n, 0.0, piles[what].full)


func missing(what: String, lie: int) -> int:
	var p: Pile = piles.get(what)
	if p == null or not counts:
		return 0
	if not p.told and p.lay >= 0 and lie != p.lay:
		gives_out(what, p.lay - lie)
	p.told = false
	p.lay = lie
	return floori(p.left + 0.01) - lie


func brought(what: String, n: int) -> void:
	piles[what].lay += n


## everything that this ware fills
func piles_of(id: String) -> Array[Pile]:
	var out: Array[Pile] = []
	for p: Pile in piles.values():
		if p.ware == id and is_instance_valid(p.node) and p.node.is_inside_tree():
			out.append(p)
	return out


## the one of them that has the least, and that nobody carries about
static func _emptiest(all: Array[Pile]) -> Pile:
	var best: Pile = null
	for p in all:
		if (best == null or p.left / p.full < best.left / best.full) and (not p.node is Item or (p.node as Item).holders.is_empty() and (p.node as Item).carrier == null):
			best = p
	return best


# ------------------------------------------------------------ by its name

func pantry() -> Pantry:
	return kitchen.get_node_or_null("Pantry") as Pantry


## a food of the pantry by its name there, or a sack, a jar or a bowl by its card's
func place(id: String) -> Node3D:
	var mine := piles_of(id)
	if mine:
		return mine[0].node
	if is_set(id):
		return vessels(id)[0] if vessels(id) else null
	var p := pantry()
	if p and p.crate(id):
		return p.crate(id)
	var it := p.sack(id) if p else null
	if it == null:
		for o: Item in kitchen.of(id):
			if runs_out(o):
				return o
	if it == null and Worth.vessel(id):                      # no sack for it, but a bowl at the mortar
		for o in kitchen.items:
			if o.card.has("stocked") and own(o).keys() == [id] and runs_out(o):
				return o
	return it if it and runs_out(it) else null


## Everything it is kept in, when that is no crate: the sack in the pantry, the bin at the baking table and the dish on it all have flour
func vessels(id: String) -> Array[Item]:
	var out: Array[Item] = []
	if is_set(id):
		for it in kitchen.items:
			if it.card.get("box", "") == id and it.inside == null and runs_out(it):
				out.append(it)
		return out
	var first := place(id) as Item
	if first:
		out.append(first)
		for it in kitchen.items:
			if it != first and it.inside == null and not it.kind.begins_with("bag_") and not it.kind.begins_with("ware_") and runs_out(it) and own(it).keys() == own(first).keys():
				out.append(it)
	return out


func has(id: String) -> float:
	var mine := piles_of(id)
	if mine and is_set(id):
		return mine.reduce(func(a: float, p: Pile) -> float: return minf(a, p.left / p.full), 1.0)
	if mine:
		return mine.reduce(func(a: float, p: Pile) -> float: return a + p.left, 0.0)
	if is_set(id):
		return vessels(id).reduce(func(a: float, it: Item) -> float: return minf(a, left(it) / full(it)), 1.0)
	var at_ := place(id)
	if at_ is Pantry.Crate:
		return at_.left if at_.counted else 1000.0
	return vessels(id).reduce(func(a: float, it: Item) -> float: return a + left(it), 0.0)


func most(id: String) -> float:
	if is_set(id):
		return 1.0
	var mine := piles_of(id)
	if mine:
		return mine.reduce(func(a: float, p: Pile) -> float: return a + p.full, 0.0)
	var at_ := place(id)
	if at_ is Pantry.Crate:
		return at_.left + at_.room()
	return vessels(id).reduce(func(a: float, it: Item) -> float: return a + full(it), 0.0)


func room(id: String) -> float:
	return maxf(most(id) - has(id), 0.0)


## So many more of it. Only the host is asked. First into what has the least, for its size; what is too much stays in the last one
func gets(id: String, n: float) -> void:
	var mine := piles_of(id)
	for p in mine:
		var more := p.full * n if is_set(id) else minf(n, p.full - p.left)
		if more > 0.0:
			gives_out(piles.find_key(p), -more)
		n -= 0.0 if is_set(id) else more
	if mine:
		return
	if is_set(id):
		for it in vessels(id):
			adds(it, minf(n * full(it), full(it) - left(it)))
		return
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


## A box with a little of everything in it: it has no jar of its own, but fills every vessel that has its name in its card under `box`, each to the rim.
## What it still `has` is what the emptiest of them has: 0.0 to 1.0
static func is_set(id: String) -> bool:
	return Worth.ware(id).has("brings")


## and is it led along over a row of bowls? Else it is emptied like any bag
func sweeps(id: String) -> bool:
	return is_set(id) and piles_of(id).is_empty()


## is there enough of it that somebody may wish for a dish with it?
func enough(id: String) -> bool:
	return not counts or has(id) > (0.0 if place(id) is Pantry.Crate else most(id) * ENOUGH)


# ------------------------------------------------------------ what one brought along goes where it belongs

var _way := {}                                               # a food -> so many are in the air towards their crate
var _over := {}                                              # number of a box that is being emptied -> {number of a bowl it has passed: so many seconds}
var _open := {}                                              # number of a bag that is being emptied -> [seconds left, what is in it, the jar]
var _runs := {}                                              # and its stream, if it is something that flows


## how much one of these is: a tomato is one, a bag of lentils 500 grams
static func much(kind: String) -> float:
	return float(Worth.ware(kind.trim_prefix(BAG)).get("lot", 1)) if kind.begins_with(BAG) else 1.0


func belongs_in(kind: String) -> Node3D:
	if not counts or kind.begins_with("ware_"):
		return null
	var mine := piles_of(kind.trim_prefix(BAG))
	if mine:
		var p := _emptiest(mine) if kind.begins_with(BAG) or not Worth.vessel(kind) else null
		return p.node if p and room(kind.trim_prefix(BAG)) - _way.get(kind, 0) >= (much(kind) * HALF if kind.begins_with(BAG) else 1.0) else null
	if not kind.begins_with(BAG):
		var c := pantry().crate(kind) if pantry() else null
		return c if c and c.room() > int(_way.get(kind, 0)) else null
	var id := kind.trim_prefix(BAG)
	if place(id) is Pantry.Crate:                            # a pot of butter, into the one beside the pan
		return place(id) if room(id) >= much(kind) * HALF else null
	var best: Item = null
	for it in vessels(id):
		if it.holders.is_empty() and it.carrier == null and (best == null or left(it) / full(it) < left(best) / full(best)):
			best = it
	return best if best and room(id) >= much(kind) * HALF else null


## Out of the basket on your arm. The host says how many have room
func sends_home(t: Trug, kind: String) -> void:
	if kitchen.host():
		_sends(kitchen.me(), t.id, kind)
	elif kitchen.linked():
		_ask_sends.rpc_id(1, t.id, kind)


@rpc("any_peer", "reliable")
func _ask_sends(id: int, kind: String) -> void:
	if kitchen.host() and kitchen.cooks.has(multiplayer.get_remote_sender_id()):
		_sends(multiplayer.get_remote_sender_id(), id, kind)


func _sends(who: int, id: int, kind: String) -> void:
	var t := kitchen.thing(id) as Trug
	if t == null or t.worn != who or belongs_in(kind) == null:
		return
	var n := mini(mini(HANDFUL, int(room(kind)) - int(_way.get(kind, 0))), t.things.filter(func(e: Dictionary) -> bool: return e.kind == kind).size())
	if n > 0:
		act("homewards", [id, kind, n])


func _may_homewards(_who: int, _id: int, _kind: String, _n: int) -> bool:
	return false                                             # friends ask with _ask_sends


func _do_homewards(_who: int, id: int, kind: String, n: int) -> void:
	var t := kitchen.thing(id) as Trug
	var c := pantry().crate(kind)
	for i in n if t and place(kind) else 0:
		var e := t.pop(kind)
		if e.is_empty():
			return
		var k: int = c.left + int(_way.get(kind, 0)) if c and c.counted else i
		_way[kind] = int(_way.get(kind, 0)) + 1
		Toss.at(kitchen).go(kind, t.global_transform * t.place(e), _lies_at.bind(kind, k), i * 0.045, _is_home.bind(kind))


## the place it has in its crate, as long as there is one
func _lies_at(kind: String, k: int) -> Variant:
	var c := pantry().crate(kind) if pantry() else null
	if c == null:
		return place(kind).global_transform if place(kind) else null
	return c.global_transform * c.heap.at[clampi(k, 0, c.heap.size() - 1)] if c.heap else c.places[posmod(k, c.places.size())]


func _is_home(kind: String) -> void:
	_way[kind] = int(_way[kind]) - 1
	if _way[kind] <= 0:
		_way.erase(kind)
	if place(kind):
		Sfx.play(Cards.all[kind].get("sound", "soft"), place(kind).global_position, 0.3, randf_range(0.9, 1.1))
		if kitchen.host():
			gets(kind, 1)


## paid, and between a basket and its crate just now: kind -> how many. For the save, see Market.keep()
func under_way() -> Dictionary:
	var out := _way.duplicate()
	for id: int in _open:
		if kitchen.thing(id) and _open[id][0] > 0.0:
			out[kitchen.thing(id).kind] = int(out.get(kitchen.thing(id).kind, 0)) + 1
	return out


## The bag in your hand is over its jar, mouth down: what is in it runs out, and it is gone afterwards
func opens(it: Item) -> void:
	act("opens", [it.id])


static func is_open(it: Item) -> bool:
	return it.has_meta("open")


func _may_opens(_who: int, id: int) -> bool:
	return kitchen.thing(id) != null and kitchen.thing(id).kind.begins_with(BAG) and not is_open(kitchen.thing(id))


func _do_opens(_who: int, id: int) -> void:
	var it := kitchen.thing(id)
	if it == null or not it.kind.begins_with(BAG) or is_open(it):
		return
	it.set_meta("open", true)
	if it.has_method("runs_empty"):
		it.call("runs_empty")
	_open[id] = [SWEEP if sweeps(it.kind.trim_prefix(BAG)) else POURS, it.kind.trim_prefix(BAG), belongs_in(it.kind), 0]
	_over[id] = {}


## empty: it is gone, folded into the basket
func _do_folds(_who: int, id: int) -> void:
	if kitchen.thing(id) and is_open(kitchen.thing(id)):
		kitchen.remove_item(id)


func _may_folds(_who: int, id: int) -> bool:
	return kitchen.thing(id) != null and is_open(kitchen.thing(id))


## where it comes out of a bag that is held like this: the lowest place of its mouth
static func mouth(it: Item) -> Vector3:
	var b: AABB = Gather.model(it.kind).mesh.get_aabb()
	var down := it.global_basis.inverse() * Vector3.DOWN
	down.y = 0.0
	return Vector3(b.get_center().x, b.end.y, b.get_center().z) + down.limit_length(1.0) * minf(b.size.x, b.size.z) * 0.22


func _pours(dt: float) -> void:
	for id: int in _runs.keys():                             # the last of it still falls
		_runs[id].frame(dt)
		if not _open.has(id) and not _runs[id].busy:
			_runs[id].queue_free()
			_runs.erase(id)
	for id: int in _open.keys():
		var o: Array = _open[id]
		var it := kitchen.thing(id)
		o[0] -= dt
		if sweeps(o[1]):
			_sweeps(it, id, o, dt)
		elif kitchen.host():                                   # a part of it at a time: one sees it rise
			while o[3] < STEPS and (o[0] <= POURS * (1.0 - (o[3] + 1.0) / STEPS) or it == null):
				o[3] += 1
				var all := much(BAG + o[1])
				gets(o[1], all / STEPS if not o[2] is Pantry.Crate else floorf(all * o[3] / STEPS) - floorf(all * (o[3] - 1) / STEPS))
		if it == null or o[0] < -1.5:
			if it and kitchen.host():                        # whoever had it let go of it: nobody needs an empty bag
				kitchen.vanish(it, true)
			if it == null or o[0] < -4.0:
				_open.erase(id)
				_over.erase(id)
		elif sweeps(o[1]):
			pass
		elif o[0] > 0.0 and is_instance_valid(o[2]) and piles_of(o[1]):       # the station knows best how that looks
			o[2].call("gets_pieces", it.global_transform * mouth(it), dt)
		elif o[0] > 0.0 and is_instance_valid(o[2]) and o[2] is Item:
			_trickles(it, o[2], o[1], dt)
		elif o[0] > 0.0 and is_instance_valid(o[2]) and floori(o[0] / POURS * STEPS) != floori((o[0] + dt) / POURS * STEPS):
			_slides(it, o[1], o[2])


## A box with many little bags goes along over the bowls, and each gets its own when it is under it. What it didn't pass gets its share at the end
func _sweeps(it: Item, id: int, o: Array, dt: float) -> void:
	var done: Dictionary = _over[id]
	var inv := it.global_transform.affine_inverse() if it else Transform3D()
	for v in vessels(o[1]) if it and o[0] > 0.0 else []:
		var at_ := inv * v.global_position
		var lip := it.global_transform * Vector3(clampf(at_.x, -0.13, 0.13), 0.050, 0.046 * (-1.0 if it.global_basis.z.y > 0.0 else 1.0))
		if absf(at_.x) > 0.15 or Vector2(lip.x - v.global_position.x, lip.z - v.global_position.z).length() > 0.17:
			continue
		if not done.has(v.id):
			done[v.id] = 0.0
			if left(v) > full(v) * 0.97:                     # it needs nothing
				done[v.id] = 9.0
			elif kitchen.host():
				adds(v, full(v) - left(v))
		if done[v.id] < 0.30:
			done[v.id] += dt
			_falls_in(lip, v, it.global_basis.x, dt)
	if kitchen.host() and o[3] == 0 and (it == null or o[0] <= 0.0):
		o[3] = STEPS
		gets(o[1], 1.0)


## a little of what belongs in this bowl
func _falls_in(lip: Vector3, v: Item, along: Vector3, dt: float) -> void:
	var fall := maxf(0.02, lip.y - v.global_position.y - 0.03)
	var way := (v.global_position - lip) * Vector3(1, 0, 1) / sqrt(2.0 * fall / 9.8)
	var what: String = own(v).keys()[0]
	if v.card.has("filled"):
		if not _runs.has(v.id):
			_runs[v.id] = _stream(what, v)
		_runs[v.id].pour(lip, way, 60.0, 0.005, along, dt)
		(kitchen.get_node("Liquids") as Liquids).sounds.keep("pour", v.id, lip, 0.5, 1.2)
		return
	var g := Grains.at(kitchen)
	if g:
		var c := (v.card.get("dust", Color(0.90, 0.88, 0.82)) as Color).srgb_to_linear()
		var big := what.begins_with("chickpeas")
		g.falls_as(Lot.handful({chickpeas = 100.0}) if big else {parts = {}}).pour(dt * 60.0, lip, way, Vector3(0.008, 0.004, 0.008), fall, [c, c.lerp(c.linear_to_srgb(), 0.3)], 0.0, false)
		Sfx.hold("box", "grain_pour", lip + Vector3.DOWN * fall, 0.5)


## Something soft comes in lumps
func _slides(it: Item, food: String, to: Pantry.Crate) -> void:
	var at_ := Transform3D(Basis.from_euler(Vector3(randf(), randf() * TAU, randf())), it.global_transform * mouth(it))
	Toss.at(kitchen).go(food, at_, func() -> Variant: return to.places[0] if is_instance_valid(to) else null, 0.0, Sfx.play.bind("wet", to.global_position, 0.35, randf_range(0.9, 1.1)))


## Everybody sees and hears it, as it falls anywhere else in the kitchen
func _trickles(it: Item, jar: Item, food: String, dt: float) -> void:
	var lip := it.global_transform * mouth(it)
	if jar.has_method("gets_some"):                          # it knows best how that looks
		jar.call("gets_some", lip, dt)
		return
	var what: String = own(jar).keys()[0]
	var grams := much(BAG + food) / POURS * dt
	var fall := maxf(0.02, lip.y - jar.global_position.y - 0.03)
	var g := Grains.at(kitchen)
	if jar.card.has("filled") and kitchen.has_node("Liquids"):
		if not _runs.has(it.id):
			_runs[it.id] = _stream(what, jar)
		_runs[it.id].pour(lip, Vector3.ZERO, 130.0, 0.007, it.kitchen.my_cook().facing().x, dt)
		(kitchen.get_node("Liquids") as Liquids).sounds.keep("pour", it.id, lip, 0.6, 1.1)
	elif g:
		var fine: bool = jar.card.has("dry") or Grain.line(what).look == 2
		var all: Array = Grains.colours(Lot.handful({what: 100.0})) if jar.card.has("grains") else [(jar.card.get("dust", Color(0.90, 0.88, 0.82)) as Color).srgb_to_linear()]
		all = all.map(func(x: Color) -> Color: return x.lerp(x.linear_to_srgb(), 0.38))      # so many at once catch the light like the heap they become
		g.falls_as(Lot.handful({what: 100.0}) if jar.card.has("grains") else {parts = {}}).pour(minf(grams * 1.2, 12.0), lip, Vector3.ZERO, Vector3(0.007, 0.004, 0.007), fall, all, 0.0, fine)
		Sfx.hold("bag %d" % it.id, "sugar_fall" if jar.card.has("dry") else "grain_pour", lip + Vector3.DOWN * fall, 0.7)


func _stream(what: String, jar: Item) -> Stream:
	var b := Brew.new({what: 100.0}, 18.0)
	var s := Stream.new()
	s.floor_y = func(_p: Vector3) -> float: return jar.global_position.y + 0.03 if is_instance_valid(jar) else 0.0
	add_child(s)
	s.folds = b.folds() * 0.5
	s.dye(b.thin(), b.cloud())
	return s


# ------------------------------------------------------------ the save, and friends who come later. Soups and sacks tell friends about themselves

func keep() -> Dictionary:
	if not counts:
		return {}
	var out := {}
	for it in kitchen.items:
		if runs_out(it) and not it.kind.begins_with("ware_"):
			out["%s %d" % [it.kind, it.id]] = snappedf(left(it), 0.1)
	return {left = out, piles = _piles_now()}


func _piles_now() -> Dictionary:
	var out := _later.duplicate()
	for what: String in piles:
		out[what] = snappedf(piles[what].left, 0.01)
	return out


func _piles_are(w: Dictionary) -> void:
	for what: String in w:
		if piles.has(what):
			piles[what].left = clampf(float(w[what]), 0.0, piles[what].full)
			piles[what].told = true
		else:
			_later[what] = float(w[what])


func kept(w: Dictionary) -> void:
	if not counts:
		return
	_piles_are(w.get("piles", {}))
	for k: String in w.get("left", {}):
		var it := kitchen.thing(int(k.get_slice(" ", 1)))
		if it and it.kind == k.get_slice(" ", 0) and runs_out(it):
			_sets(it, clampf(float(w.left[k]), 0.0, full(it) * 1.1))


func _sets(it: Item, much: float) -> void:
	var share := much / full(it)
	if by_level(it):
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
	return {level = level.duplicate(), empty = empty.duplicate(), piles = _piles_now()}


func unpack(w: Dictionary) -> void:
	level = w.get("level", {}).duplicate()
	empty = w.get("empty", {}).duplicate()
	_later.clear()
	for what: String in piles:                               # a new cart, and nobody has said anything about this one
		piles[what].left = piles[what].first
		piles[what].told = true
	_piles_are(w.get("piles", {}))
