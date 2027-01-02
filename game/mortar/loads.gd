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
const SPECKS := 34                                           # so many one sees on one piece of food
const DRY := 0.24                                            # drier than this it is a powder, see Mash.wetness()


class Load:
	var kind := ""                                           # of the thing that carries it
	var what := {}                                           # {mix, raw, wets: kind -> grams or ml, colour, mill, split, wet, ml}
	var lump: Crumbs.Crumb                                   # what one sees of it
	var pieces: Array[Crumbs.Crumb] = []                     # whole ones on top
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
	var near: Array[Crumbs.Crumb] = []
	for g in m.grains:
		if Vector2(g.p.x, g.p.z).distance_to(p) < wide:
			near.append(g)
	near.sort_custom(func(a: Crumbs.Crumb, b: Crumbs.Crumb) -> bool: return a.p.y > b.p.y)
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
		var o := crumbs.make(g[0], Crumbs.SHAPES[g[1] if int(g[1]) in range(Crumbs.SHAPES.size()) and int(g[1]) != Crumbs.HEAP else 0], Vector2(g[3], g[4]), g[5])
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
	var w := sticky(it, v)
	if w:                                                    # it holds together: it stays one lump, on dough, in a pan, in a soup
		Clumps.at(kitchen).drop(w, at + Vector3.UP * 0.035)
		_empty(it.id)
		if _friends():
			_hear_gone.rpc(it.id)
		return
	if v and v.is_vessel() and not part.beds.has(v.id):
		into_soup(v, of(it).what, of(it).pieces)
	_fall(it.id, v, at)
	if v and part.beds.has(v.id):
		part.worked(v)
	if _friends():
		_hear_fall.rpc(it.id, v.id if v else -1, at)


## what is on the spoon as one lump for Clumps, if it stays one over there, or {}. In a liquid only what really sticks does
func sticky(it: Item, v: Item) -> Dictionary:
	var l := of(it)
	var c := Clumps.at(kitchen)
	if l == null or c == null or l.kind != "mixing_spoon" or v and part.beds.has(v.id) or l.what.is_empty():
		return {}
	var w := c.of_load(l)
	if w.is_empty() or w.holds < Clumps.HOLDS:
		return {}
	return w if v == null or not v.is_vessel() or w.holds > 0.7 and w.stick > 0.6 else {}


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_gone(id: int) -> void:
	if loads.has(id):
		_empty(id)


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
func as_lump(what: Dictionary) -> Crumbs.Crumb:
	if float(what.get("ml", 0.0)) <= 0.02:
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
func into_soup(v: Item, what: Dictionary, pieces: Array[Crumbs.Crumb] = []) -> void:
	var l := kitchen.get_node_or_null("Liquids") as Liquids
	if l == null or not l.brews.has(v.id):
		return
	var mix := Crush.as_food(what.mix)
	Flavour.add(mix, Crush.as_food(what.raw))
	var swim := {}
	for g in pieces:
		if g.mix.is_empty() and WHOLE.has(g.kind) and g.shape == Crumbs.SHAPES.find("pea") and l.brews[v.id].liquid() > 60.0:
			Flavour.add(swim, whole(g.kind, g.grams))
		else:
			Flavour.add(mix, Crush.as_food(g.mix if g.mix else {g.kind: g.grams}))
	l.season(v, soup_of(mix, what.wets).merged(swim))


const WHOLE := {chickpea = 1.0, chickpea_raw = 0.0}           # chickpeas that nobody crushed swim in a soup as what they are. How done each kind is

## half of a soaked one is water
static func whole(kind: String, grams: float) -> Dictionary:
	return {"%chickpeas": grams * 0.5, "%chickpeas.d": grams * 0.5 * float(WHOLE[kind]), "%chickpeas.w": grams * 0.5 * float(Grain.ALL.chickpeas.drinks)}


static func soup_of(food: Dictionary, wets := {}) -> Dictionary:
	var out := {}
	for k: String in food:
		if k == "salt":
			out["~salt"] = float(out.get("~salt", 0.0)) + float(food[k])
		elif k == "flour":                                   # of this the liquids hold all, not only its juice
			out[k] = float(out.get(k, 0.0)) + float(food[k]) / Brew.DENSE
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
		g.to = o if o and (o.card.get("food", false) or o.is_vessel() and not part.beds.has(o.id)) else null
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
				if kitchen.host():
					some = m.crusts.strew(o, some)               # flour, sesame, crumbs stay on it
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
		return {at = Vector3(p.x, maxf(surface(v), kitchen.rim_of(v) - 0.12) if surface(v) > -INF else kitchen.rim_of(v) - 0.03, p.z), item = v}
	if hit.is_empty():
		return {at = p + Vector3.DOWN * 0.5}
	return {at = hit.position, item = o} if o else {at = hit.position}


## how high the soup stands in there, in the world. -INF: there is none
func surface(v: Item) -> float:
	var l := kitchen.get_node_or_null("Liquids") as Liquids
	return l.tops[v.id].high if l and l.brews.has(v.id) and l.brews[v.id].amount() > 3.0 and l.tops.has(v.id) and l.tops[v.id].visible else -INF


var _afloat := []                                             # [grain, vessel, seconds left]

## It lies on the soup, drifts about with it, and after a while it is gone: it has gone soft or sunk
func swims(g: Crumbs.Crumb, v: Item) -> void:
	crumbs.flying.erase(g)
	if surface(v) == -INF or g.mix or g.size.y > 0.0045 or _afloat.size() > 160:         # heavy: it goes under at once
		crumbs.drop(g)
		return
	g.p = v.global_transform.affine_inverse() * g.p
	g.v = Vector3(-g.p.z, 0, g.p.x) * _rng.randf_range(0.10, 0.35) + Vector3(_rng.randfn(), 0, _rng.randfn()) * 0.004
	g.to = null
	_afloat.append([g, v, _rng.randf_range(5.0, 10.0), g.size])


func _drift(dt: float) -> void:
	for a: Array in _afloat.duplicate():
		var g: Crumbs.Crumb = a[0]
		var v: Item = a[1] if is_instance_valid(a[1]) else null
		a[2] -= dt
		var top := surface(v) if v and kitchen.thing(v.id) == v else -INF
		if a[2] <= 0.0 or top == -INF or v.global_basis.y.y < 0.95:
			crumbs.drop(g)
			_afloat.erase(a)
			continue
		g.v += Vector3(-g.p.z, 0, g.p.x) * dt * 0.05
		g.v *= 1.0 - minf(1.0, dt * 0.5)
		g.p += g.v * dt
		var far := Vector2(g.p.x, g.p.z).length()
		var most := v.round_part() * 0.84
		if far > most:
			g.p.x *= most / far
			g.p.z *= most / far
		g.size = (a[3] as Vector2) * smoothstep(0.0, 2.0, a[2])
		var at := v.global_transform * g.p
		at.y = top + g.size.y * 0.3
		var b := g.b
		crumbs.place(g, Transform3D(Basis(), at - g.p))
		g.b = b


## Something soft or powdery from a bowl sticks to a piece of food that was turned over in it
func cling(o: Item, colour: Color, ml: float, wet: bool) -> void:
	for k in clampi(int(ml * 16.0), 3, 10):
		var on := _skin_of(o)
		var g := crumbs.make("pepper", "speck", Vector2.ONE * (_rng.randf_range(0.0022, 0.0040) if wet else _rng.randf_range(0.0014, 0.0026)), 0.0)
		g.flat = 0.40 if wet else 0.30
		g.skin = 7 if wet else 6
		g.wet = 0.6 if wet else 0.0
		g.colour = Color.from_hsv(colour.h, minf(1.0, colour.s * 1.2), minf(1.0, colour.v * _rng.randf_range(1.25, 1.75)))      # in the shade of the bowl it is dark enough
		crumbs.paint(g)
		g.b = _upright(on[1]) * Basis(Vector3.UP, _rng.randf() * TAU)
		g.p = on[0] + on[1] * g.size.y * g.flat * 0.4
		_stick(g, o)


## a good dab of paste on it, near this place in its own space
func dab(o: Item, p: Vector3, down: Vector3, got: Dictionary) -> void:
	var on := _skin_of(o, p + down * 0.02)
	var r := pow(float(got.ml) * 1e-6 * 0.24, 1.0 / 3.0)
	for k in 4:
		var g := crumbs.make("tahini", "lump", Vector2(1.15, 1.05) * r * (_rng.randf_range(0.70, 0.90) if k else 1.0), 0.0)
		g.flat = _rng.randf_range(0.60, 0.85)
		g.wet = 0.5
		g.colour = (got.colour as Color).lightened(_rng.randf() * 0.06)
		g.inside = g.colour
		crumbs.paint(g)
		var a := k * 2.4
		var side := _upright(on[1]) * Vector3(cos(a), 0, sin(a)) * r * (0.50 if k else 0.0)
		g.b = _upright(on[1]) * Basis(Vector3.UP, a)
		g.p = on[0] + side - (on[1] as Vector3) * r * (0.40 if k else 0.10)
		_stick(g, o)


static func _upright(n: Vector3) -> Basis:
	return Basis(Quaternion(Vector3.UP, n)) if n.y > -0.98 else Basis(Vector3.RIGHT, PI)


var _faces := {}                                              # number of a thing -> [its mesh, its corners, three for each face]

## A place on its outside and which way that looks, in its own space. Anywhere, or the one that is nearest to `to`
func _skin_of(o: Item, to := Vector3.INF) -> Array:
	var mesh := o.skin.mesh
	if not _faces.has(o.id) or _faces[o.id][0] != mesh:
		_faces[o.id] = [mesh, mesh.get_faces() if mesh else PackedVector3Array()]
	var f: PackedVector3Array = _faces[o.id][1]
	if f.size() < 3:
		return [Vector3.ZERO, Vector3.UP]
	var many := f.size() / 3
	var best := 0
	var good := -INF
	for k in 6 if to == Vector3.INF else mini(many, 400):
		var i := (_rng.randi() % many if to == Vector3.INF or many > 400 else k) * 3
		var is_ := (f[i + 1] - f[i]).cross(f[i + 2] - f[i]).length()      # big faces come up more often
		if to != Vector3.INF:
			is_ = -(o.skin.transform * ((f[i] + f[i + 1] + f[i + 2]) / 3.0)).distance_squared_to(to)
		if is_ > good:
			good = is_
			best = i
	var u := _rng.randf()
	var w := _rng.randf()
	if u + w > 1.0:
		u = 1.0 - u
		w = 1.0 - w
	var p := f[best] + (f[best + 1] - f[best]) * u + (f[best + 2] - f[best]) * w
	var n := (f[best + 2] - f[best]).cross(f[best + 1] - f[best])
	return [o.skin.transform * p, (o.skin.transform.basis * n).normalized() if n.length_squared() > 0.0 else Vector3.UP]


func _stick(g: Crumbs.Crumb, o: Item) -> void:
	if not specks.has(o.id):
		specks[o.id] = []
	var all: Array = specks[o.id]
	if all.size() >= SPECKS:                                 # enough to see it: the oldest makes room
		crumbs.drop(all.pop_front())
	g.to = null
	all.append(g)
	crumbs.place(g, o.drawn())


## a speck has come down
func lands(g: Crumbs.Crumb) -> void:
	crumbs.flying.erase(g)
	var o := g.to as Item if is_instance_valid(g.to) else null
	if o == null:
		crumbs.drop(g)
		return
	if o.is_vessel():
		swims(g, o)
		return
	var at := o.drawn()
	g.p = at.affine_inverse() * Vector3(g.p.x, g.low, g.p.z)
	g.b = at.basis.inverse() * g.b
	_stick(g, o)


# ---------------------------------------------------------------- every frame

static func _sum(d: Dictionary) -> float:
	return Mash._sum(d)


func _process(dt: float) -> void:
	_drift(dt)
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
			for g: Crumbs.Crumb in specks[id]:
				crumbs.drop(g)
			specks.erase(id)
			_was.erase(id)
			_faces.erase(id)
			continue
		var at := it.drawn()
		if _was.get(id) != at:
			_was[id] = at
			for g: Crumbs.Crumb in specks[id]:
				crumbs.place(g, at)


func pack() -> Dictionary:
	var out := {}
	for id: int in loads:
		var l: Load = loads[id]
		var w := l.what.duplicate(true)
		w.pieces = l.pieces.map(func(g: Crumbs.Crumb) -> Array: return [g.kind, g.shape, g.step, g.size.x, g.size.y, g.grams, g.flat])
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
		for g: Crumbs.Crumb in specks[id]:
			crumbs.drop(g)
	specks.clear()
	_was.clear()
	for a: Array in _afloat:
		crumbs.drop(a[0])
	_afloat.clear()
