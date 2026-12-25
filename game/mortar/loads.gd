class_name Loads
extends Node3D
## What a spoon or two fingers carry out of a vessel: a lump of paste, a little heap of powder, a few whole pieces.
## And where it goes: into another vessel, into a soup, or as a sprinkle over food, where one sees every speck of it.
##
## Whoever scoops says what came out, so a spoon holds the same for everybody. See mortars.gd for the vessels.

const PLACES := {mixing_spoon = Vector3(0, 0.0065, 0.001), pinch = Vector3(0, 0, 0)}       # where it lies in the thing
const WIDE := {mixing_spoon = 0.0225, pinch = 0.0085}
const SPOON_ML := 34.0                                       # a heaped wooden spoon
const PINCH := 1.6                                           # grams between two fingers
const SPECKS := 22                                           # so many one sees on one piece of food
const DRY := 0.24                                            # drier than this it is a powder, see Mash.wetness()


class Load:
	var kind := ""                                           # of the thing that carries it
	var what := {}                                           # {mix, raw, wets: kind -> grams or ml, colour, mill, split, wet, ml}
	var lump: Crumbs.Grain                                   # what one sees of it
	var pieces: Array[Crumbs.Grain] = []                     # whole ones on top
	var full := 1.0                                          # ml at the start
	var was := Transform3D()

	func dry() -> bool:
		return pieces.is_empty() and not what.is_empty() and float(what.wet) < DRY


var part: Mortars
var kitchen: Kitchen
var crumbs: Crumbs
var loads := {}                                              # number of a thing -> its Load
var specks := {}                                             # number of a food -> what sticks to it, grains
var _was := {}                                               # and where it was then
var _rng := RandomNumberGenerator.new()
var _due := {}                                               # number of a thing -> grams sprinkled since friends heard of it
var _loose := {}                                             # number of a pinch -> seconds nobody holds it


func _init(p: Mortars) -> void:
	part = p
	kitchen = p.kitchen
	crumbs = p.crumbs
	name = "Loads"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func has(it: Item) -> bool:
	return it != null and loads.has(it.id)


func of(it: Item) -> Load:
	return loads.get(it.id) if it else null


func _friends() -> bool:
	return part._friends()


# ---------------------------------------------------------------- taking some out

## the player at this PC dips the spoon in here (in the vessel's own space). False: there was nothing
func scoop(spoon: Item, v: Item, p: Vector2) -> bool:
	var got := _out_of(v, p, SPOON_ML, 9, 0.030)
	if got.is_empty():
		return false
	_put(spoon.id, spoon.kind, got)
	part.worked(v)
	if _friends():
		_hear_scoop.rpc(spoon.id, spoon.kind, v.id, p, got)
	return true


## two fingers take a pinch: a tiny new thing that lies there ready to be picked up
func pinch(v: Item, p: Vector2) -> Item:
	var m := part.bed(v)
	var ml := PINCH / maxf(0.01, m.soft()) * m.volume()
	var y := m.top_at(p.x, p.y)
	var got := _out_of(v, p, ml, 0, 0.0)
	if got.is_empty():
		return null
	var id := kitchen.new_id()
	var at := Transform3D(Basis(), v.global_transform * Vector3(p.x, y + 0.004, p.y))
	_new_pinch(id, at, got)
	part.worked(v)
	if _friends():
		_hear_pinch.rpc(id, v.id, p, at, got)
	return kitchen.thing(id)


func _new_pinch(id: int, at: Transform3D, got: Dictionary) -> void:
	var it := kitchen.make("pinch", id, at)
	it.freeze = true
	it.skin.visible = false                                  # one sees what is in it
	_put(id, "pinch", got)


## {mix, raw, wets, colour, mill, split, wet, ml, pieces = [[kind, shape, step, long, thick, grams, flat]...]}
func _out_of(v: Item, p: Vector2, ml: float, most: int, wide: float) -> Dictionary:
	var m := part.bed(v)
	var some := []
	var near: Array[Crumbs.Grain] = []
	for g in m.grains:
		if Vector2(g.p.x, g.p.z).distance_to(p) < wide:
			near.append(g)
	near.sort_custom(func(a: Crumbs.Grain, b: Crumbs.Grain) -> bool: return a.p.y > b.p.y)
	var room := ml
	for g in near:
		var takes := g.grams * Crush.room(g.kind)
		if some.size() >= most or room < takes:
			break
		room -= takes * 1.4
		some.append([g.kind, g.shape, g.step, g.size.x, g.size.y, g.grams, g.flat])
		m._gone(g)
	var out := m.scoop(maxf(room, 0.0) if some else ml, p)
	if out.is_empty():
		if some.is_empty():
			return {}
		out = {mix = {}, raw = {}, wets = {}, colour = Color.WHITE, mill = 0.0, split = 0.0, wet = 0.0, ml = 0.0}
	out.pieces = some
	return out


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_scoop(id: int, kind: String, v: int, p: Vector2, got: Dictionary) -> void:
	if not part.beds.has(v) or not PLACES.has(kind) or not p.is_finite() or not _fair(got):
		return
	_out_of(kitchen.thing(v), p, float(got.ml), (got.pieces as Array).size(), 0.030)
	_put(id, kind, got)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_pinch(id: int, v: int, p: Vector2, at: Transform3D, got: Dictionary) -> void:
	if part.beds.has(v) and p.is_finite() and at.is_finite() and _fair(got) and kitchen.thing(id) == null:
		_out_of(kitchen.thing(v), p, float(got.ml), 0, 0.0)
		_new_pinch(id, at, got)


static func _fair(got: Dictionary) -> bool:
	for k: String in ["mix", "raw", "wets"]:
		if not got.get(k) is Dictionary:
			return false
	for k: String in ["mix", "raw"]:
		for n: Variant in got[k]:
			if not Crush.has(str(n)) or not is_finite(got[k][n]) or got[k][n] < 0.0 or got[k][n] > 2000.0:
				return false
	return got.get("pieces") is Array and got.get("colour") is Color and is_finite(float(got.get("ml", NAN)))


func _put(id: int, kind: String, got: Dictionary) -> void:
	_empty(id)
	var l := Load.new()
	l.kind = kind
	l.what = got
	l.full = maxf(got.ml, 0.05)
	var c: Vector3 = PLACES[kind]
	if got.ml > 0.02:
		var most := ""
		for k: String in got.mix:
			if most == "" or got.mix[k] > got.mix[most]:
				most = k
		l.lump = crumbs.make(most if most else "salt", "heap", Vector2.ONE * 0.01, 0.0)
		l.lump.colour = got.colour
		l.lump.skin = 7 if got.wet > DRY else 6
		l.lump.wet = smoothstep(0.2, 0.6, got.wet)
		crumbs.paint(l.lump)
	var n := 0
	for g: Array in got.pieces:
		if not Crush.has(g[0]) or n >= 14:
			break
		var o := crumbs.make(g[0], Crumbs.SHAPES[clampi(g[1], 0, Crumbs.HEAP - 1)], Vector2(g[3], g[4]), g[5])
		o.step = g[2]
		o.flat = g[6]
		var a := n * 2.39996
		var d := 0.0145 * sqrt(n / 9.0)
		o.p = c + Vector3(cos(a) * d, 0.004 + g[4] + (0.004 if n < 4 else 0.0), sin(a) * d * 1.2)
		o.b = Basis.from_euler(Vector3(a, a * 1.7, a * 0.6))
		l.pieces.append(o)
		n += 1
	loads[id] = l
	_shape(l)


## how the lump looks with what is left of it
func _shape(l: Load) -> void:
	l.was = Transform3D(Basis(), Vector3.INF)
	if l.lump == null:
		return
	var ml := maxf(0.02, l.what.ml)
	var r: float = WIDE[l.kind] * clampf(pow(ml / (12.0 if l.kind == "mixing_spoon" else 1.5), 0.33), 0.35, 1.0)
	l.lump.size = Vector2(r, clampf(2.0 * ml * 1e-6 / (PI * r * r), 0.0015, r * 0.95))
	l.lump.p = PLACES[l.kind]
	l.lump.b = Basis().scaled(Vector3(1.0, 1.0, 1.35)) if l.kind == "mixing_spoon" else Basis()      # as long as the spoon is


func _empty(id: int) -> void:
	var l: Load = loads.get(id)
	if l == null:
		return
	if l.lump:
		crumbs.drop(l.lump)
	for g in l.pieces:
		crumbs.drop(g)
	loads.erase(id)


# ---------------------------------------------------------------- letting it go

## all of it falls off the spoon, over this vessel, or null
func let_go(it: Item, v: Item, at: Vector3) -> void:
	if not has(it):
		return
	if v and not part.beds.has(v.id):
		into_soup(v, of(it).what, of(it).pieces)
	_fall(it.id, v, at)
	if v and part.beds.has(v.id):
		part.worked(v)
	if _friends():
		_hear_fall.rpc(it.id, v.id if v else -1, at)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_fall(id: int, v: int, at: Vector3) -> void:
	if loads.has(id) and at.is_finite():
		_fall(id, kitchen.thing(v), at)


func _fall(id: int, v: Item, at: Vector3) -> void:
	var l: Load = loads[id]
	var it := kitchen.thing(id)
	var from := it.drawn() if it else Transform3D(Basis(), at)
	var to: Object = part.bed(v) if part.bed(v) else v
	var lump := as_lump(l.what)
	if lump:
		crumbs.fly(lump, from * (PLACES[l.kind] as Vector3), part.toward(from.origin, at), to)
	for g in l.pieces:
		var o := crumbs.make(g.kind, Crumbs.SHAPES[g.shape], g.size, g.grams)
		o.step = g.step
		o.flat = g.flat
		o.b = from.basis * g.b
		crumbs.fly(o, from * g.p, part.toward(from * g.p, at + (from.basis * g.p) * Vector3(1, 0, 1)), to)
	_empty(id)


## a lump of soft mass that can fly through the air and lands in a Mash
func as_lump(what: Dictionary) -> Crumbs.Grain:
	if float(what.ml) <= 0.02:
		return null
	var most := "salt"
	var all := 0.0
	for k: String in what.mix:
		all += what.mix[k]
		if what.mix[k] > what.mix.get(most, 0.0):
			most = k
	var r := pow(float(what.ml) * 1e-6 * 0.24, 1.0 / 3.0)
	var g := crumbs.make(most, "lump", Vector2(r * 1.15, r * 0.9), all)
	g.mix = what.mix
	g.lumps = what.raw
	g.wets = what.wets
	g.split = what.split
	g.mill = what.mill
	g.colour = what.colour
	g.inside = what.colour
	g.skin = 7 if what.wet > DRY else 6
	g.wet = smoothstep(0.2, 0.6, what.wet)
	crumbs.paint(g)
	return g


## Whatever falls into a soup dissolves in it, under the names the larder and the liquids know. Only whoever drops it calls this
func into_soup(v: Item, what: Dictionary, pieces: Array[Crumbs.Grain] = []) -> void:
	var l := kitchen.get_node_or_null("Liquids") as Liquids
	if l == null or not l.brews.has(v.id):
		return
	var mix := Crush.as_food(what.mix)
	Flavour.add(mix, Crush.as_food(what.raw))
	for g in pieces:
		Flavour.add(mix, Crush.as_food(g.mix if g.mix else {g.kind: g.grams}))
	l.season(v, soup_of(mix, what.wets))


static func soup_of(food: Dictionary, wets := {}) -> Dictionary:
	var out := {}
	for k: String in food:
		if k == "salt":
			out["~salt"] = float(out.get("~salt", 0.0)) + float(food[k])
		elif Brew.KINDS.has(k):
			out[k] = float(out.get(k, 0.0)) + float(food[k]) / maxf(Larder.grams_in(k), 0.01)
		else:                                                # the liquids don't know it: only its taste
			var t := Flavour.of(k, food[k])
			for n: String in t:
				if n != "fat" and t[n] > 0.0:
					out["~" + n] = float(out.get("~" + n, 0.0)) + float(t[n])
	for k: String in wets:
		if Brew.KINDS.has(k):
			out[k] = float(out.get(k, 0.0)) + float(wets[k])
	return out


# ---------------------------------------------------------------- sprinkling

## The player at this PC lets so many grams fall, over this place in the world. What is below: food, a vessel, or only the table
func sprinkle(it: Item, at: Vector3, grams: float) -> void:
	if not has(it) or grams <= 0.0:
		return
	var l := of(it)
	var all := _sum(l.what.mix) + _sum(l.what.raw)
	var part_ := minf(1.0, grams / maxf(all, 0.001))
	if all * (1.0 - part_) < 0.03:
		part_ = 1.0
	var seed_ := _rng.randi() & 0xffff
	_sprinkle(it.id, at, part_, seed_, true)
	if _friends():
		_hear_sprinkle.rpc(it.id, at, part_, seed_)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_sprinkle(id: int, at: Vector3, part_: float, seed_: int) -> void:
	if loads.has(id) and at.is_finite():
		_sprinkle(id, at, clampf(part_, 0.0, 1.0), seed_, false)


func _sprinkle(id: int, at: Vector3, part_: float, seed_: int, mine: bool) -> void:
	var l: Load = loads[id]
	var it := kitchen.thing(id)
	var mix := {}
	for d: Dictionary in [l.what.mix, l.what.raw]:
		for k: String in d.keys():
			mix[k] = float(mix.get(k, 0.0)) + float(d[k]) * part_
			d[k] = float(d[k]) * (1.0 - part_)
	l.what.ml = float(l.what.ml) * (1.0 - part_)
	var from := it.global_transform * (PLACES[l.kind] as Vector3) if it else at + Vector3.UP * 0.12
	rain(mix, l.what.colour, l.what.mill, from, at, seed_, mine)
	if part_ >= 1.0:
		_empty(id)
		if l.kind == "pinch" and mine and it:
			_done.call_deferred(id)
	else:
		_shape(l)


func _done(id: int) -> void:
	var it := kitchen.thing(id)
	if it:
		kitchen.vanish(it)


## Powder falls from here over there. `mine`: I also see to what it does; everybody sees it fall
func rain(mix: Dictionary, colour: Color, mill: float, from: Vector3, at: Vector3, seed_: int, mine: bool, wide := 0.022) -> void:
	_rng.seed = seed_
	var grams := _sum(mix)
	var n := clampi(int(grams * 22.0), 3, 16)
	var hit := {}                                            # number of a thing -> how many of them fell on it
	for k in n:
		var a := _rng.randf() * TAU
		var p := at + Vector3(cos(a), 0, sin(a)) * wide * sqrt(_rng.randf())
		var on := below(p + Vector3.UP * 0.10)
		var o: Item = on.get("item")
		if o:
			hit[o.id] = int(hit.get(o.id, 0)) + 1
		var g := crumbs.make("pepper", "speck", Vector2.ONE * _rng.randf_range(0.0009, 0.0016), 0.0)
		g.dust = true
		g.skin = 6
		g.colour = colour.lightened(_rng.randf() * 0.12) if _rng.randf() < 0.7 else colour.darkened(_rng.randf() * 0.35)
		g.b = Basis.from_euler(Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU)
		crumbs.paint(g)
		crumbs.fly(g, from + Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()) * 0.004, part.toward(from, on.at), null)
		g.low = on.at.y
		g.to = o if o and o.card.get("food", false) else null
	for id: int in hit:
		var o := kitchen.thing(id)
		var some := {}
		Flavour.add(some, mix, float(hit[id]) / n)
		if part.beds.has(id):
			var q := o.global_transform.affine_inverse() * at
			part.bed(o).dust(q.x, q.z, some, colour, mill, seed_)
			if mine:
				part.worked(o)
		elif mine and o.card.get("food", false):
			var m := Morsels.at(kitchen)
			if m:
				m.season(o, tastes_of(some))
		elif mine and o.is_vessel():
			into_soup(o, {mix = some, raw = {}, wets = {}})


## Salt and spices as the tastes they bring, all of them at once because they are crushed
static func tastes_of(mix: Dictionary) -> Dictionary:
	var out := {}
	var t := Flavour.of_mix(Crush.as_food(mix))
	for k: String in t:
		if k in Flavour.ALL and t[k] > 0.0:
			out[k] = t[k]
	return out


## what something small falls on from here: {at, item}. A vessel with something soft or liquid in it counts as a whole
func below(p: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 1.4, 1 | Item.LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var v := kitchen.vessel_at(p, null)
	var o := hit.get("collider") as Item if hit else null
	if v and (o == v or o == null):
		var m := part.bed(v)
		if m:
			var l := v.global_transform.affine_inverse() * p
			return {at = v.global_transform * Vector3(l.x, m.top_at(l.x, l.z), l.z), item = v}
		return {at = Vector3(p.x, kitchen.rim_of(v) - 0.03, p.z), item = v}
	if hit.is_empty():
		return {at = p + Vector3.DOWN * 0.5}
	return {at = hit.position, item = o} if o else {at = hit.position}


## a speck has come down
func lands(g: Crumbs.Grain) -> void:
	crumbs.flying.erase(g)
	var o := g.to as Item if is_instance_valid(g.to) else null
	if o == null:
		crumbs.drop(g)
		return
	if not specks.has(o.id):
		specks[o.id] = []
	var all: Array = specks[o.id]
	if all.size() >= SPECKS:                                 # enough to see it: the oldest makes room
		crumbs.drop(all.pop_front())
	var at := o.drawn()
	g.p = at.affine_inverse() * Vector3(g.p.x, g.low, g.p.z)
	g.b = at.basis.inverse() * g.b
	g.to = null
	all.append(g)
	crumbs.place(g, at)


# ---------------------------------------------------------------- every frame

static func _sum(d: Dictionary) -> float:
	return Mash._sum(d)


func _process(dt: float) -> void:
	for id: int in loads.keys():
		var it := kitchen.thing(id)
		if it == null:
			_empty(id)
			continue
		var l: Load = loads[id]
		var at := it.drawn()
		if at != l.was:
			l.was = at
			if l.lump:
				crumbs.place(l.lump, at)
			for g in l.pieces:
				crumbs.place(g, at)
		if l.kind == "pinch":                                # nobody holds it any more: it is gone
			var alone := it.holders.is_empty()
			_loose[id] = float(_loose.get(id, 0.0)) + dt if alone else 0.0
			if _loose[id] > 1.0 and it.mine():
				_loose.erase(id)
				kitchen.vanish(it)
	for id: int in specks.keys():
		var it := kitchen.thing(id)
		if it == null:
			for g: Crumbs.Grain in specks[id]:
				crumbs.drop(g)
			specks.erase(id)
			_was.erase(id)
			continue
		var at := it.drawn()
		if _was.get(id) != at:
			_was[id] = at
			for g: Crumbs.Grain in specks[id]:
				crumbs.place(g, at)


func pack() -> Dictionary:
	var out := {}
	for id: int in loads:
		var l: Load = loads[id]
		var w := l.what.duplicate(true)
		w.pieces = l.pieces.map(func(g: Crumbs.Grain) -> Array: return [g.kind, g.shape, g.step, g.size.x, g.size.y, g.grams, g.flat])
		out[id] = [l.kind, w]
	return out


func unpack(w: Dictionary) -> void:
	wipe()
	for id: int in w:
		if PLACES.has(w[id][0]) and _fair(w[id][1]):
			_put(id, w[id][0], w[id][1])


func wipe() -> void:
	for id: int in loads.keys():
		_empty(id)
	for id: int in specks:
		for g: Crumbs.Grain in specks[id]:
			crumbs.drop(g)
	specks.clear()
	_was.clear()
