class_name Mortars
extends Node3D
## The mortar and the cold food. Little bowls of whole spices, a stone mortar to crush them in, a bowl to mix in and flat plates.
## What lies in a vessel is a Mash: single pieces and a soft mass.
## The little bowls never run out, except on a journey: then stock/stock.gd counts what is in them, and a box from the grocery fills all of them ("mortar_box").
##
## Playing together: everybody hears what somebody does (so many grains from here to there, one hit here, rubbed along there) and
## works it out alone. The pieces fly a little differently for each, so whoever did it tells all of it once they pause.
##
## Everything stands on the table "back_left" and hangs on that one place. The whole part may be put in while the game runs.

const FIRST := 300                                           # numbers of its things
const SPOT := "back_left"
const BEDS := ["stone_mortar", "mixing_bowl", "flat_plate", "dinner_plate"]      # vessels with a Mash in them
const FLAT := ["flat_plate", "dinner_plate"]                 # and those of them that are plates
const PAUSE := 0.6                                           # seconds without work until the truth is told
const TELL := 3.0                                            # and at least this often while somebody works

## what stands where on its table: x to the cook's right, z towards the cook, seen from the middle; and turned by.
## The cook stands at the table's own -z and sees the fire over the mortar, so all of it is half a turn round: see _spot()
const PLACES := [
	["stone_mortar", Vector2(-0.02, 0.16), 0.5], ["stone_pestle", Vector2(0.19, 0.30), 0.0], ["mixing_bowl", Vector2(0.50, 0.17), 0.0], ["mixing_spoon", Vector2(0.39, 0.345), 2.05],
	["flat_plate", Vector2(-0.58, 0.19), 0.0], ["flat_plate", Vector2(-0.58, 0.19), 0.4],
	["spice_bowl", Vector2(-0.945, -0.075), 0.0], ["spice_bowl", Vector2(-0.795, -0.080), 1.0], ["spice_bowl", Vector2(-0.645, -0.075), 2.0], ["spice_bowl", Vector2(-0.495, -0.080), 3.0], ["spice_bowl", Vector2(-0.345, -0.075), 4.0],
	["spice_bowl", Vector2(-0.870, -0.225), 5.0], ["spice_bowl", Vector2(-0.720, -0.230), 6.0], ["spice_bowl", Vector2(-0.570, -0.225), 7.0], ["spice_bowl", Vector2(-0.420, -0.230), 8.0], ["spice_bowl", Vector2(-0.270, -0.225), 9.0],
	["deep_bowl", Vector2(-0.080, -0.220), 0.0], ["deep_bowl", Vector2(0.120, -0.225), 1.0], ["deep_bowl", Vector2(0.320, -0.220), 2.0], ["deep_bowl", Vector2(0.520, -0.225), 3.0], ["deep_bowl", Vector2(0.720, -0.220), 4.0],
	["lemon_jug", Vector2(0.800, -0.035), -0.5], ["tahini_jug", Vector2(0.800, 0.125), -0.6], ["yogurt_jug", Vector2(0.800, 0.285), -0.7], ["oil_cruet", Vector2(0.955, 0.045), -0.8],
	["stone_pestle", Vector2(-0.265, 0.20), 1.05],           # for a second cook: two may crush in one mortar
	["deep_bowl", Vector2(0.910, -0.190), 5.0],
]
const HOLDS := {6: "pepper", 7: "cumin", 8: "coriander", 9: "sesame", 10: "saffron", 11: "sumac", 12: "chili", 13: "cardamom", 14: "salt", 15: "lime",
	16: "garlic", 17: "chickpea", 18: "chickpea_raw", 19: "leaf", 20: "walnut", 26: "bulgur"}


## so many grams are in a small and in a deep one on a journey: pepper for many days, and chickpeas for three or four plates of hummus
const GRAMS := {spice_bowl = 60.0, deep_bowl = 320.0}
const LIGHT := {leaf = 60.0, saffron = 4.0}                  # leaves fill a bowl and weigh nothing
const FEW := 0.10                                            # with less than that in it there is no heap any more, only some grains on the floor of the bowl


## a bowl of whole spices
class SpiceBowl:
	var it: Item
	var kind := ""
	var lying: Array[Crumbs.Crumb] = []                      # the first one is the heap, the others lie on it
	var wide := 0.0                                          # so far the heap reaches, and so high it begins
	var edge := 0.0
	var full := 1.0
	var shown := 1.0                                         # and so full it was drawn
	var due := 0.0                                           # grains that are about to fall
	var quiet := 0.0
	var was := Transform3D()


var kitchen: Kitchen
var crumbs := Crumbs.new()
var rows := MortarRows.new()
var loads: Loads
var cinders := Cinders.new()                                 # what lies in the raked embers
var peeling := Peeling.new()                                 # what is just coming out of its burnt skin
var beds := {}                                               # number of a vessel -> its Mash
var stocks := {}                                             # number of a bowl -> its SpiceBowl
var _rng := RandomNumberGenerator.new()
var _poured := {}                                            # [bowl, vessel] -> grains since the last message
var _tell := 0.0
var _told := {}                                              # number of a vessel -> when I last told all that is in it
var _worked := {}                                            # number of a vessel -> seconds since I last did something in it, and since I told
var _rubbed := {}                                            # number of a vessel -> [what, places it came through since the last message]


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(crumbs)
	add_child(rows)
	crumbs.lands = _lands
	loads = Loads.new(self)
	add_child(loads)
	cinders.kitchen = kitchen
	add_child(cinders)
	peeling.kitchen = kitchen
	add_child(peeling)
	kitchen.went.connect(_lost)
	kitchen.child_entered_tree.connect(_comes)
	for it in kitchen.items:
		_comes(it)
	lay()


func _spot(t: Table, p: Vector2) -> Vector2:
	return t.out(-p)



## puts everything on its table
func lay() -> void:
	var t := kitchen.bring_table(SPOT)
	for n in PLACES.size():
		if kitchen.thing(FIRST + n):
			continue
		var p: Array = PLACES[n]
		if not Cards.all.has(p[0]):                          # the oil comes with the pantry
			continue
		var q := _spot(t, p[1])
		var turn := t.turn + PI + float(p[2])
		var at := Transform3D(Basis(Vector3.UP, turn), Vector3(q.x, t.top + 0.002, q.y))
		match p[0]:
			"stone_pestle":                                  # it lies there, its foot away from you
				at = Transform3D(Basis(Vector3.UP, turn - 1.9) * Basis(Vector3.RIGHT, 0.06), at.origin + Vector3.UP * 0.031)
			"mixing_spoon":
				at = Transform3D(Basis(Vector3.UP, turn - 0.5), at.origin + Vector3.UP * 0.004)
			"flat_plate":
				at.origin.y += 0.0145 * (n - 4)
		kitchen.make(p[0], FIRST + n, at)


## a new thing in the kitchen: is it one of ours?
func _comes(n: Node) -> void:
	var it := n as Item
	var ours: bool = it != null and it.card.get("file", "") == "res://mortar/art/mortar.glb"
	if it == null or not ours and it.kind not in BEDS:
		return
	if ours:
		it.skin.material_override = Paint.mat("res://mortar/art/mortar.png")
		rows.add(it)
	if it.kind in BEDS and not beds.has(it.id):
		var m := Mash.new(it, crumbs)
		m.spill = _spill
		it.add_child(m)
		beds[it.id] = m
	elif HOLDS.has(it.id - FIRST) and not stocks.has(it.id):
		var s := SpiceBowl.new()
		s.it = it
		s.kind = HOLDS[it.id - FIRST]
		it.holds_what = Names.spice(s.kind)
		var food := "chickpeas_cooked" if s.kind == "chickpea" else Crush.larder(s.kind)      # out of a bag come only dry ones
		it.card = it.card.merged({stocked = {food: LIGHT.get(s.kind, GRAMS[it.kind])}, box = "mortar_box", dust = Crush.KINDS[s.kind].colour})
		stocks[it.id] = s
		_heap_up(s)


## the Mash in this vessel, or null
func bed(it: Item) -> Mash:
	return beds.get(it.id) if it else null


## FlatHands: pressing over another vessel pours, and nobody throws it
func pours(held: Item) -> bool:
	return stocks.has(held.id)


# ---------------------------------------------------------------- poured in

## Liquids asks this before it fills something: what is poured on my vessels belongs to their Mash
func takes(v: Item) -> bool:
	return beds.has(v.id)


## every PC works this out for itself, see liquids.gd
func pour_in(v: Item, what: Dictionary, degrees: float, place: Vector3) -> void:
	var m := bed(v)
	m.heats(Brew.amount_of(what), degrees)
	var p := v.global_transform.affine_inverse() * place
	for k: String in what:
		if k[0] == "~":                                      # what was dissolved in it: salt stays salt
			m.season({k.substr(1): float(what[k])})
		elif k[0] == "%":                                    # what swam in it: flour nobody stirred in, lentils, flakes of egg
			var kind := Brew.name_of(k)
			if k == "%" + kind:
				_falls_in(m, kind, float(what[k]), float(what.get(k + ".d", 0.0)) / maxf(float(what[k]), 0.01), p)
		elif not k[0] in "@#":
			m.pour_on(p.x, p.z, k, float(what[k]))
	_worked[v.id] = [0.0, _since(v)]


## Grains says: this heap of rice, flour or lentils fell in there. `h` as Lot.take gives it. Everybody works it out alike
func grains_in(v: Item, h: Dictionary, place: Vector3) -> void:
	var m := bed(v)
	m.heats(Mash._sum(h.parts), h.get("heat", 20.0))
	var p := v.global_transform.affine_inverse() * place
	for k: String in h.parts:
		if k[0] == "~":
			m.season({k.substr(1): float(h.parts[k])})
		else:
			_falls_in(m, k, float(h.parts[k]), float(h.get("done", 0.0)), p)
	for k: String in h.get("with", {}):
		if Brew.KINDS.has(k):
			m.pour_on(p.x, p.z, k, float(h.with[k]))
	_worked[v.id] = [0.0, _since(v)]


func _falls_in(m: Mash, food: String, grams: float, done: float, p: Vector3) -> void:
	var kind: String = {chickpeas = "chickpea" if done > 0.5 else "chickpea_raw", beef = "meat", lump = "flour"}.get(food, food)
	if grams < 0.01:
		return
	if Brew.KINDS.has(kind) and (kind in ["egg_white", "egg_yolk", "cream"] or not Crush.has(kind)):
		m.pour_on(p.x, p.z, kind, grams)
	elif Crush.has(kind):
		if Crush.powder(kind):
			m.powder(p.x, p.z, kind, grams)
		else:
			m.scatter(kind, grams, p, done, ceili(grams / float(Crush.line(kind).one)), int(grams * 7.0) + m.changes)


# ---------------------------------------------------------------- bowls of whole spices

func _heap_up(s: SpiceBowl) -> void:
	var c: Dictionary = Crush.KINDS[s.kind]
	var big := s.it.kind == "deep_bowl"
	var r := 0.064 if big else 0.034
	var tall := 0.020 if big else 0.011
	var h := crumbs.make(s.kind, "heap", Vector2(r, tall), 0.0)
	h.skin = 6
	h.colour = (c.colour as Color).darkened(0.04 if s.kind == "salt" else 0.12)
	h.p = Vector3(0, 0.037 if big else 0.020, 0)
	s.wide = r
	s.edge = h.p.y
	h.b = Basis(Vector3.UP, s.it.id * 1.7)
	crumbs.paint(h)
	s.lying.append(h)
	var body: float = maxf(c.size.x, c.size.y)
	var many := clampi(int(0.62 * r * r / (c.size.x * c.size.y)), 5, 30)
	if s.kind == "salt":                                     # single white dots in the dark would look like little plus signs from afar
		many = 0
	_rng.seed = s.it.id
	for k in many:
		var g := crumbs.make(s.kind, c.shape, c.size * _rng.randf_range(0.9, 1.1), c.one)
		var a := k * 2.39996 + _rng.randf() * 0.4
		var d := (r - body * 0.7) * sqrt((k + 0.4) / many)
		g.p = h.p + Vector3(cos(a) * d, tall * (1.0 - d * d / (r * r)) + c.size.y * 0.35, sin(a) * d)
		g.b = Basis(Vector3(sin(a), 0, -cos(a)), -0.35 * d / r) * Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randfn() * 0.18)
		if c.shape in ["ball", "shard", "nut"]:
			g.b = Basis.from_euler(Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU)
		s.lying.append(g)
	_place_heap(s, 0.0, Vector3.ZERO)


## it slides to the low side when it is tipped, and sinks as it runs out
func _place_heap(s: SpiceBowl, tip: float, low: Vector3) -> void:
	var at := s.it.drawn()
	if counted(s):
		_place_rest(s, at, tip, low)
		return
	var by := Transform3D(Basis(), Vector3.DOWN * (1.0 - s.full) * (0.016 if s.it.kind == "deep_bowl" else 0.010))
	if tip > 0.02 and low != Vector3.ZERO:
		var r := 0.05 if s.it.kind == "deep_bowl" else 0.026
		var lean := minf(tip, 0.9) * 0.55
		by = Transform3D(Basis(low.cross(Vector3.UP).normalized(), lean), by.origin + low * r * lean * 0.35 + Vector3.UP * r * lean * 0.25)
	for g in s.lying:
		crumbs.place(g, at * by)


## On a journey: what is left lies as low and as narrow as the bowl is there, with fewer and fewer grains on it, and the last ones lie on its floor
func _place_rest(s: SpiceBowl, at: Transform3D, tip: float, low: Vector3) -> void:
	var w: Array = s.it.card.solid[0].wall
	var ground := float(s.it.card.solid[0].floor)
	var y := lerpf(ground + 0.0005, s.edge, pow(clampf(s.full, 0.0, 1.0), 0.65))
	var r := float(w[0][0]) * 0.92
	for i in w.size() - 1:
		if y > float(w[i][1]):
			r = lerpf(w[i][0], w[i + 1][0], minf(1.0, (y - float(w[i][1])) / (float(w[i + 1][1]) - float(w[i][1])))) * 0.985
	var k := minf(1.0, r / s.wide)
	var lean := Basis()
	var slid := Vector3.UP * (y - s.edge)
	if tip > 0.02 and low != Vector3.ZERO:
		var a := minf(tip, 0.9) * 0.55
		lean = Basis(low.cross(Vector3.UP).normalized(), a)
		slid += low * r * a * 0.35 + Vector3.UP * r * a * 0.25
	var heap := s.lying[0]
	var tall := clampf(k * k * (0.55 + 0.45 * s.full), 0.2, 1.0)
	var gone := Transform3D(Basis.from_scale(Vector3.ZERO), at.origin)
	crumbs.place(heap, at * Transform3D(lean * Basis.from_scale(Vector3(k, tall, k)), heap.p - lean * (heap.p * Vector3(k, tall, k)) + slid) if s.full > FEW else gone)
	var many := s.lying.size() - 1
	var some := ceili(many * k * k) if s.full > FEW else ceili(mini(many, 9) * s.full / FEW)
	for i in range(1, s.lying.size()):
		var g := s.lying[i]
		if i > some:
			crumbs.place(g, gone)
			continue
		var d := g.p - heap.p                                # where it lies on the full heap
		var out := minf(Vector2(d.x, d.z).length_squared() / (s.wide * s.wide), k * k)
		var to := Vector3(d.x, d.y + heap.size.y * (tall * (1.0 - out / (k * k)) - 1.0 + out), d.z).limit_length(r) if s.full > FEW else Vector3(d.x * k * 1.6, 0.0, d.z * k * 1.6).limit_length(r * 0.8) + Vector3.UP * g.size.y * 0.5
		crumbs.place(g, at * Transform3D(lean, heap.p + slid + lean * to - lean * g.p))


## does this bowl get emptier, and stay so?
func counted(s: SpiceBowl) -> bool:
	return Stock.counts and kitchen.has_node("Stock")


func _run(s: SpiceBowl, dt: float) -> void:
	var it := s.it
	var up := it.drawn().basis.y.normalized()
	var tip := up.angle_to(Vector3.UP)
	var loose := it.holders.is_empty() and it.carrier == null and it.inside == null
	s.quiet = s.quiet + dt if tip < 0.3 and loose else 0.0
	if counted(s):
		s.full = move_toward(s.full, Stock.at(kitchen).left(it) / Stock.full(it), dt * 2.5)      # a new load of it rises while it falls in
	elif s.quiet > 1.2:
		s.full = minf(1.0, s.full + dt * 1.5)
	if tip > 0.45 and it.mine() and s.full > 0.0:
		var c: Dictionary = Crush.KINDS[s.kind]
		s.due += dt * smoothstep(0.45, 1.5, tip) * clampf(0.16 / pow(c.size.x * c.size.y * c.size.y, 1.0 / 3.0), 7.0, 46.0)
		var n := int(s.due)
		if counted(s):
			n = mini(n, ceili(Stock.at(kitchen).left(it) / float(c.one)))      # the last one may be a small one
		if n > 0:
			s.due -= n
			var to := _under(it)
			if to == null:
				to = _food_under(it)
			var seed_ := _rng.randi() & 0xffff
			_pour(s, to, n, seed_)
			var key := Vector2i(it.id, to.id if to else -1)
			_poured[key] = int(_poured.get(key, 0)) + n
	elif tip < 0.4:
		s.due = 0.6                                          # the first one comes at once
	if it.drawn() != s.was or s.full != s.shown:
		s.shown = s.full
		s.was = it.drawn()
		var low := it.drawn().basis.inverse() * Vector3.DOWN
		low.y = 0.0
		_place_heap(s, tip, low.normalized() if low.length() > 0.05 else Vector3.ZERO)


## So many whole ones fell into a soup or on a piece of food. A whole spice gives only a part of its taste, crushed it gives all
func _spice(to: Item, kind: String, n: int) -> void:
	var g := n * float(Crush.KINDS[kind].one) * Crush.gives(kind)
	var soup := kitchen.get_node_or_null("Liquids") as Liquids
	if Loads.WHOLE.has(kind) and soup and soup.brews.has(to.id) and soup.brews[to.id].liquid() > 60.0:
		soup.season(to, Loads.whole(kind, n * float(Crush.KINDS[kind].one)))
	elif to.is_vessel():
		loads.into_soup(to, {mix = {kind: g}, raw = {}, wets = {}})
	elif Morsels.at(kitchen):
		Morsels.at(kitchen).season(to, Loads.tastes_of({kind: g}))


## the vessel its lip is over
func _under(it: Item) -> Item:
	var l := _lip(it)
	return kitchen.vessel_at(l[0], it, 0.05)


## or the food on the table
func _food_under(it: Item) -> Item:
	var o := loads.below(_lip(it)[0] + Vector3.UP * 0.01).get("item") as Item
	return o if o and o != it and o.card.get("food", false) else null


## [where it runs over, which way it goes]
func _lip(it: Item) -> Array:
	var at := it.drawn()
	var low := at.basis.inverse() * Vector3.DOWN
	low.y = 0.0
	low = low.normalized() if low.length() > 0.02 else Vector3.RIGHT
	var rim: Array = it.card.solid[0].wall[-1]
	var out := at.basis.y
	out.y = 0.0
	return [at * (low * float(rim[0]) + Vector3.UP * float(rim[1])), out.normalized() if out.length() > 0.05 else Vector3.RIGHT]


func _pour(s: SpiceBowl, to: Item, n: int, seed_: int) -> void:
	_rng.seed = seed_
	var c: Dictionary = Crush.KINDS[s.kind]
	var l := _lip(s.it)
	if counted(s):
		Stock.at(kitchen).strewed(s.it, n * float(c.one), true)
		s.full = Stock.at(kitchen).left(s.it) / Stock.full(s.it)
	else:
		s.full = maxf(0.3, s.full - n * 0.010)
	for k in n:
		var g := crumbs.make(s.kind, c.shape, c.size * _rng.randf_range(0.88, 1.12), float(c.one) * _rng.randf_range(0.9, 1.1))
		g.b = Basis.from_euler(Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU)
		g.spin = Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()) * 6.0
		var side: Vector3 = (l[1] as Vector3).cross(Vector3.UP)
		var from: Vector3 = l[0] + side * _rng.randf_range(-0.35, 0.35) * float(s.it.card.solid[0].wall[-1][0]) + Vector3.UP * _rng.randf() * 0.004
		if to and not to.is_vessel():                        # food: they stick to it where they fall
			var a := _rng.randf() * TAU
			var on := loads.below(from + Vector3(cos(a), 0, sin(a)) * 0.020 * sqrt(_rng.randf()))
			crumbs.fly(g, from, toward(from, on.at), on.get("item"))
			g.dust = true
			g.low = on.at.y + g.size.y * 0.4
			continue
		crumbs.fly(g, from, _way(from, to, l[1]), bed(to) if bed(to) else to)
	_softly("peas" if float(c.size.x) > 0.006 else "spice", l[0], 0.17, 0.075)


## a cook's aim: what is poured over a vessel lands in it
func _way(from: Vector3, to: Item, out: Vector3) -> Vector3:
	if to == null:
		return out * _rng.randf_range(0.10, 0.22) + Vector3.DOWN * 0.1
	var w: Array = to.card.solid[0].wall
	var y := to.global_position.y + float(to.card.solid[0].floor) + 0.015
	var t := sqrt(2.0 * maxf(0.02, from.y - y) / 9.8)
	var a := _rng.randf() * TAU
	var goal := to.global_position + Vector3(cos(a), 0, sin(a)) * float(w[0][0]) * 0.7 * sqrt(_rng.randf())
	return Vector3(goal.x - from.x, 0, goal.z - from.z) / t


## Something soft slides out over the low lip, so many millilitres. The player at this PC tips it
func slide(v: Item, to: Item, ml: float) -> void:
	var seed_ := _rng.randi() & 0xffff
	_slide(v, to, ml, seed_, true)
	worked(v)
	if to and beds.has(to.id):
		worked(to)
	if _friends():
		_hear_slide.rpc(v.id, to.id if to else -1, ml, seed_)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_slide(from: int, to: int, ml: float, seed_: int) -> void:
	if beds.has(from) and ml > 0.0 and ml < 200.0:
		_slide(kitchen.thing(from), kitchen.thing(to), ml, seed_, false)


func _slide(v: Item, to: Item, ml: float, seed_: int, mine: bool) -> void:
	var m := bed(v)
	var l := _lip(v)
	var inv := v.global_transform.affine_inverse()
	var edge := inv * (l[0] as Vector3)
	var got := m.scoop(ml, Vector2(edge.x, edge.z).limit_length(m.reach * 0.80))
	if got.is_empty():
		return
	_rng.seed = seed_
	var side: Vector3 = (l[1] as Vector3).cross(Vector3.UP)
	var from: Vector3 = l[0] + side * _rng.randf_range(-0.30, 0.30) * m.reach
	if mine and to and not beds.has(to.id):
		loads.into_soup(to, got)
	var g := loads.as_lump(got)
	if g:
		g.b = Basis.from_euler(Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU)
		g.spin = Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()) * 3.0
		crumbs.fly(g, from, _way(from, to, l[1]), bed(to) if bed(to) else to)
		if _rng.randf() < 0.5:
			Sfx.play("paste" if got.wet > Loads.DRY else "spice", from, 0.35)


## from here straight into there
func toward(from: Vector3, at: Vector3) -> Vector3:
	var t := sqrt(2.0 * maxf(0.015, from.y - at.y) / 9.8)
	return Vector3(at.x - from.x, 0, at.z - from.z) / t


# ---------------------------------------------------------------- things in the air

func _lands(g: Crumbs.Crumb) -> void:
	if g.dust:
		if g.p.y <= g.low:
			loads.lands(g)
		return
	if g.to and not is_instance_valid(g.to):
		g.to = null
	var m := g.to as Mash
	if m:
		var inv := m.vessel.drawn().affine_inverse()
		var p := inv * g.p
		var far := Vector2(p.x, p.z).length()
		if far < m.reach * 1.02 and p.y < m._brim + 0.002:
			crumbs.flying.erase(g)
			g.b = inv.basis * g.b
			g.to = null
			m.take_in(g, p, inv.basis * g.v)
			var q := Vector2(g.p.x, g.p.z)
			if g.home == m and (not _loose(m.vessel).is_empty() or m.heap(q) > 0.0):      # it lies on the salad, it doesn't fall through it
				var top := _pile(q, m.vessel) + m.heap(q)
				g.low = top * _rng.randf_range(0.8, 1.04) + 0.003 if top > 0.0 else 0.0
		return
	var it := g.to as Item
	if it:                                                   # a pot, a bowl: it floats for a while, or is gone in there
		var top := loads.surface(it)
		if g.p.y < (top if top > -INF else kitchen.rim_of(it) - 0.03):
			loads.swims(g, it)
		return
	var high := kitchen.top_at(Vector2(g.p.x, g.p.z)) if kitchen.table_gap(Vector2(g.p.x, g.p.z)) <= 0.0 else kitchen.floor_at(Vector2(g.p.x, g.p.z), 0.0)
	if g.p.y < high + g.size.y and g.v.y < 0.0:
		g.p.y = high + g.size.y
		g.v = Vector3(g.v.x * 0.45, -g.v.y * 0.28, g.v.z * 0.45)
		g.spin *= 0.5


## one rolls over the lip of a vessel that is tipped
func _spill(m: Mash, g: Crumbs.Crumb) -> void:
	m.grains.erase(g)
	g.leave()
	var at := m.vessel.drawn()
	var from := at * g.p
	var to := kitchen.vessel_at(from, m.vessel, 0.06)
	g.b = at.basis * g.b
	crumbs.fly(g, from, _way(from, to, (at.basis * g.v).normalized()), bed(to) if to and bed(to) else to)


# ---------------------------------------------------------------- the pestle

## one hit, by the player at this PC. `p`: in the vessel's own space
func strike(v: Item, p: Vector2, force: float) -> void:
	_send_rubs()
	var seed_ := randi() & 0xffff
	_strike(v, p, force, seed_)
	_on_food(v, p, force)
	_worked[v.id] = [0.0, _since(v)]
	if _friends():
		_hear_strike.rpc(v.id, p, force, seed_)


var _again := {}                                             # sound -> when it may be heard again

## many small things at once are one rustle, not a rattle of a hundred
func _softly(what: String, at: Vector3, loud: float, pause: float) -> void:
	if _now >= float(_again.get(what, 0.0)):
		_again[what] = _now + pause * randf_range(0.8, 1.3)
		Sfx.play(what, at, loud * randf_range(0.8, 1.1))


func _strike(v: Item, p: Vector2, force: float, seed_: int) -> void:
	var m := bed(v)
	var heard := m.strike(p.x, p.y, force, seed_)
	_runs_over(v, m, seed_)
	_dirty(v, m, "stone_pestle", p, 0.14)
	var at := v.global_transform * Vector3(p.x, 0.04, p.y)
	Sfx.play("pestle", at, clampf(force * (0.12 + 0.38 * heard.stone), 0.0, 0.6), 1.06 - 0.14 * force)
	if heard.crack > 0.0:
		Sfx.play("pestle_crack", at, clampf(0.12 + heard.crack * 0.16, 0.0, 0.42), 1.0)
	if heard.soft > 0.05:
		Sfx.play("paste", at, clampf(0.12 + heard.soft * 0.30, 0.0, 0.42))


## what sticks to the tool that was in there: to the nearest one, on every PC alike
func _dirty(v: Item, m: Mash, kind: String, p: Vector2, much: float) -> void:
	var it: Item = null
	var d := 0.30
	for o in kitchen.items:
		if o.kind == kind:
			var far := o.global_position.distance_to(v.global_transform * Vector3(p.x, 0.05, p.y))
			if far < d:
				d = far
				it = o
	if it == null or m.soft() < 1.0:
		return
	var goal := clampf(m.volume() / 25.0, 0.0, 1.0) * lerpf(0.30, 1.0, smoothstep(0.12, 0.30, m.wetness())) * (1.0 - 0.6 * smoothstep(0.7, 1.0, m.wetness()))
	PestleCoat.of(it).dirty(m.colour(), goal, much)


var _sore := {}                                               # number of a food -> how much it has been hit

## cut vegetables, meat, a whole clove from the board: under the pestle they burst into lumps, and those get crushed like all the rest
func _on_food(v: Item, p: Vector2, force: float) -> void:
	for o in kitchen.riders(v):
		if not _crushable(o):
			continue
		var q := v.global_transform.affine_inverse() * o.global_position
		var big := o.wide() if o is Food else 0.03
		if Vector2(q.x, q.z).distance_to(p) > Mash.FOOT + minf(big, 0.03):
			continue
		var g := o.mass * 1000.0
		_sore[o.id] = float(_sore.get(o.id, 0.0)) + force / (0.45 + g / 22.0) * float(Crush.line(Crush.of_item(o.kind)).get("tender", 1.0))
		if _sore[o.id] < 1.0:
			if o.mine():
				o.linear_velocity += Vector3(_rng.randfn() * 0.1, 0.35, _rng.randfn() * 0.1)
			continue
		_falls_apart(o, v, Vector3(q.x, clampf(q.y, 0.03, 0.09), q.z), 0)


## a whole pomegranate, bones, peel and stones only hop
func _crushable(o: Item) -> bool:
	if not o.card.get("food", false) or not Crush.has(Crush.of_item(o.kind)):
		return false
	var food := o as Food
	return food == null or food.seeds or not (food.traits.has("knock") or food.traits.get("never", false) or food.traits.get("husk", false))


## Whoever sees to this food says it: from now on it is lumps under the pestle, or `loose` single leaves and seeds
func _falls_apart(o: Item, v: Item, at: Vector3, loose: int) -> void:
	_sore.erase(o.id)
	var all := Morsels.at(kitchen)
	var was: Dictionary = all.bite(o) if all else {done = 0.0, tastes = {}, soaked = {}}
	var said := [v.id, o.id, Crush.of_item(o.kind), o.mass * 1000.0, at, was.done, was.tastes, was.soaked, loose, _rng.randi() & 0xffff]
	_burst.callv(said)
	if _friends():
		_hear_burst.rpc.callv(said)


## Chopped herbs and the seeds of a pomegranate that were put into a bowl or on a plate don't stay one heap: they lie all over the food
func _scatter() -> void:
	for id: int in beds:
		var v := kitchen.thing(id)
		if v == null or v.global_basis.y.y < 0.9:
			continue
		for o in kitchen.riders(v):
			var food := o as Food
			if food == null or not food.bunch() or not (food.seeds or food.dice) or not o.mine() or o.linear_velocity.length() > 0.12 or not Crush.scatters(Crush.of_item(o.kind)) \
					or kitchen.vessel_at(o.global_position, o) != v:                # plates in a stack: only the upper one
				continue
			var many := food.dice.chips.size() if food.dice else roundi(o.mass * 1000.0 / float(Crush.KINDS[Crush.of_item(o.kind)].one))
			_falls_apart(o, v, v.global_transform.affine_inverse() * o.global_position, clampi(many, 8, 46))


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_burst(v: int, id: int, kind: String, grams: float, at: Vector3, done: float, tastes: Dictionary, soaked: Dictionary, loose: int, seed_: int) -> void:
	if beds.has(v) and kitchen.thing(id) and kitchen.thing(id).card.get("food", false) and Crush.has(kind) and at.is_finite() and grams > 0.0 and grams < 3000.0:
		_burst(v, id, kind, grams, at, done, tastes, soaked, clampi(loose, 0, 60), seed_)


func _burst(v: int, id: int, kind: String, grams: float, at: Vector3, done: float, tastes: Dictionary, soaked: Dictionary, loose: int, seed_: int) -> void:
	var shell := kitchen.thing(id).kind == "walnut"
	if Morsels.at(kitchen):
		beds[v].heats(grams, Morsels.at(kitchen).of(kitchen.thing(id)).heat(Morsels.at(kitchen).now))
	kitchen.remove_item(id)
	if shell:
		_crack(v, grams, at, seed_)
		return
	if loose and Crush.KINDS[kind].has("coats"):
		beds[v].unfold(kind, grams, at, done, loose, seed_)
	elif loose:
		beds[v].scatter(kind, grams, at, done, loose, seed_)
	else:
		beds[v].burst(kind, grams, at, done, seed_)
	beds[v].season(tastes)
	for k: String in soaked:
		if Brew.KINDS.has(k):
			var to: Dictionary = beds[v].fine if k in Crush.PASTES else beds[v].wets
			to[k] = float(to.get(k, 0.0)) + float(soaked[k])
	_softly("toss" if loose else "paste", kitchen.thing(v).global_transform * at, 0.2 if loose else 0.6, 0.05)


## A walnut in its shell: both halves of the nut stay, and the shell hops out over the rim
func _crack(v: int, grams: float, at: Vector3, seed_: int) -> void:
	beds[v].burst("walnut", grams * 0.45, at, 1.0, seed_, "nut", 2)
	_rng.seed = seed_
	var here := kitchen.thing(v).global_transform
	var turn := _rng.randf() * TAU
	for k in 5:
		var g := crumbs.make("walnut", "shell", Vector2(0.0125, 0.0100) * _rng.randf_range(0.8, 1.15), 0.0)
		g.colour = Color("6e4028").darkened(_rng.randf() * 0.25)
		g.inside = Color("c09a68")
		g.lasts = 6.0 + _rng.randf()
		g.b = Basis.from_euler(Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU)
		g.spin = Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()) * 9.0
		crumbs.paint(g)
		var a := turn + TAU * (k + _rng.randf_range(-0.3, 0.3)) / 5.0
		var high: float = beds[v]._brim + 0.012
		crumbs.fly(g, here * Vector3(at.x + cos(a) * 0.012, maxf(at.y, high), at.z + sin(a) * 0.012), Vector3(cos(a), 0, sin(a)) * _rng.randf_range(0.42, 0.62) + Vector3.UP * _rng.randf_range(1.3, 1.8), null)
	Sfx.play("pestle_crack", here * at, 0.45, 0.8)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_strike(id: int, p: Vector2, force: float, seed_: int) -> void:
	if beds.has(id) and p.is_finite():
		_strike(kitchen.thing(id), p.limit_length(beds[id].reach), clampf(force, 0.0, 2.0), seed_)


enum { RUB, FOLD, SPREAD }                                   # what goes through it: the pestle, the spoon, the back of the spoon

## the foot is pulled along the bottom
func rub(v: Item, from: Vector2, to: Vector2, force: float) -> void:
	draw(v, from, to, RUB, force)


## Something is pulled through it by the player at this PC, in the vessel's own space
func draw(v: Item, from: Vector2, to: Vector2, how: int, force := 1.0) -> void:
	_draw(v, from, to, how, force)
	if how == RUB:
		if from.distance_to(to) > 0.002:
			_on_food(v, to, 0.10 * force)
	worked(v)
	if _friends():
		if _rubbed.has(v.id) and _rubbed[v.id][0] != how:
			_send_rubs()
		if not _rubbed.has(v.id):
			_rubbed[v.id] = [how, PackedVector2Array([from])]
		_rubbed[v.id][1].append(to)


func _draw(v: Item, from: Vector2, to: Vector2, how: int, force: float) -> void:
	var m := bed(v)
	if not _hum.has(v.id):
		_hum[v.id] = [0.0, 0.0, how]
	_hum[v.id][0] += from.distance_to(to)
	_hum[v.id][2] = how
	_dirty(v, m, "stone_pestle" if how == RUB else "mixing_spoon", to, 0.02 if how == RUB else 0.05)
	match how:
		SPREAD:
			m.spread(from, to, 0.62)
		FOLD:
			var crunch: float = m.fold(from, to, 7).crack
			if crunch > 0.9:
				_softly("crust", v.global_transform * Vector3(to.x, 0.05, to.y), 0.30, 0.09)
			elif crunch > 0.1:
				_softly("crust", v.global_transform * Vector3(to.x, 0.05, to.y), 0.10, 0.12)
			_toss(v, m, from, to)
		_:
			var heard := m.rub(from, to, force, 7)
			if m.too_much() > 15.0:
				_runs_over(v, m, int(to.x * 1e5) & 0xffff)
			if heard.crack > 0.3:
				Sfx.play("pestle_crack", v.global_transform * Vector3(to.x, 0.04, to.y), 0.12, 1.25)


var _hum := {}                                                # number of a vessel -> [metres rubbed just now, metres a second, how]

## stone on stone, or thick paste being pushed about: as loud as the hand is fast, for the friends' hands too
func _sing(dt: float) -> void:
	for id: int in _hum.keys():
		var h: Array = _hum[id]
		var v := kitchen.thing(id)
		h[1] = lerpf(h[1], h[0] / maxf(dt, 0.001), 1.0 - exp(-dt * 9.0))
		h[0] = 0.0
		if v == null or h[1] < 0.004:
			_hum.erase(id)
			continue
		var m := bed(v)
		var at := v.global_position + Vector3.UP * 0.05
		var thick := smoothstep(0.08, 0.35, m.wetness()) * clampf(m.volume() / 30.0, 0.0, 1.0)
		if h[2] == RUB:
			Sfx.hold("rub%d" % id, "pestle_rub", at, clampf(h[1] * 1.3, 0.0, 0.55) * (1.0 - 0.8 * thick))
		if thick > 0.05:
			Sfx.hold("mash%d" % id, "pestle_mash", at, clampf(h[1] * 1.4, 0.0, 0.5) * thick)


var _in := {}                                                 # number of a vessel -> [frame, the food that lies in it]
var _coat := {}                                               # number of a food -> millilitres of dressing on it
var _dressed := {}                                            # and since when, seconds

## what lies loose in this vessel, looked up a few times a second
func _loose(v: Item) -> Array:
	var now := Engine.get_process_frames()
	if not _in.has(v.id) or now - int(_in[v.id][0]) > 12:
		_in[v.id] = [now, kitchen.riders(v).filter(func(o: Item) -> bool: return o.card.get("food", false))]
	return _in[v.id][1]


## The spoon goes under a salad and turns it over: everything in its way leaps a little, and takes along what lies below, oil, lemon, salt, sumac
func _toss(v: Item, m: Mash, from: Vector2, to: Vector2) -> void:
	var inv := v.global_transform.affine_inverse()
	var way := (to - from).normalized()
	var far := from.distance_to(to)
	var some := 0
	var heap := _loose(v).filter(func(o: Variant) -> bool: return is_instance_valid(o) and not o.is_queued_for_deletion() and kitchen.thing(o.id) == o)
	var grams := 0.0
	var wet := m.volume() + Mash._sum(m.over)
	for o: Item in heap:
		grams += o.mass * 1000.0
		wet += float(_coat.get(o.id, 0.0))
	for o: Variant in heap:
		if not is_instance_valid(o) or o.is_queued_for_deletion() or kitchen.thing(o.id) != o:
			continue
		var p: Vector3 = inv * o.global_position
		var q := Vector2(p.x, p.z)
		if q.distance_to(Geometry2D.get_closest_point_to_segment(q, from, to)) > Mash.SPOON + minf(o.wide() * 0.5, 0.02):
			continue
		some += 1
		if o is Food and o.cuts > 0 and o.mine() and Crush.has(Crush.of_item(o.kind)) and Crush.line(Crush.of_item(o.kind)).has("coats") and m.grains.size() < Mash.MOST - 10:
			_falls_apart(o, v, Vector3(p.x, p.y + 0.01, p.z), clampi(roundi(o.mass * 1000.0 / float(Crush.line(o.kind).coats.one)), 2, 12))
			continue
		if o.mine() and not o.freeze and o.linear_velocity.y < 0.25:
			var up := _rng.randf_range(0.45, 0.85) * lerpf(1.0, 0.6, smoothstep(0.5, 0.9, p.y / m._brim))
			var air := up / 4.9                               # seconds until it is back at this height: by then it is over the middle again, never over the rim
			var go := ((q + way * 0.22 * air).limit_length(m.reach * 0.5) - q) / air
			go = go.limit_length(0.55)
			o.sleeping = false
			o.quiet = 0.0
			o._clack = _rng.randf_range(0.3, 1.2)            # most of them land without a sound: a dozen at once are a din
			o.linear_velocity = v.global_basis * Vector3(go.x, up, go.y)
			o.angular_velocity = Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()) * 7.0
		_dress(o, m, far, wet / maxf(grams, 1.0))
	if some:
		m.among(to, Mash.SPOON * 1.8, _pile.bind(v))
	if some:
		_softly("toss", v.global_position, 0.17, 0.16)


## how high the food stands here over the bottom of the vessel
func _pile(q: Vector2, v: Item) -> float:
	var top := 0.0
	var inv := v.global_transform.affine_inverse()
	for o: Variant in _loose(v):
		if is_instance_valid(o) and not o.is_queued_for_deletion() and o.linear_velocity.length_squared() < 0.06:      # not what is just flying up
			var p: Vector3 = inv * o.global_position
			if Vector2(p.x, p.z).distance_to(q) < o.wide() * 0.55:
				top = maxf(top, p.y + (o.thin() * 0.5 if o is Food else 0.01))
	return maxf(0.0, top - beds[v.id].floor_at(q.x, q.y))


## A little of what lies in the bowl sticks to it from now on. Everybody sees that, and the host keeps the numbers
## `each`: millilitres there are for every gram of food in the bowl. What gets wet first leaves something for the rest
func _dress(o: Item, m: Mash, far: float, each: float) -> void:
	var g := o.mass * 1000.0
	var room := g * minf(0.16, each * 1.5) - float(_coat.get(o.id, 0.0))
	if room <= 0.02:
		return
	var there := m.volume() + Mash._sum(m.over)
	if there < 0.05:
		return
	var got := m.scoop(minf(room, there * minf(0.5, far * 9.0)))
	if got.is_empty():
		return
	_coat[o.id] = float(_coat.get(o.id, 0.0)) + float(got.ml)
	if not _dressed.has(o.id):
		_dressed[o.id] = _now
	var wet: Dictionary = (got.wets as Dictionary).duplicate()
	var dry := {}
	for k: String in got.mix:
		if k in Crush.PASTES:
			wet[k] = float(got.mix[k])
		else:
			dry[k] = float(got.mix[k]) + float(got.raw.get(k, 0.0))
	if o is Food and Mash._sum(wet) > 0.0:
		o.set_wet(true)
	if Mash._sum(got.mix) > 0.01:
		loads.cling(o, got.colour, float(got.ml), got.wet > Loads.DRY)
	var all := Morsels.at(kitchen)
	if all and kitchen.host():
		all.soak(o, wet)
		all.season(o, Loads.tastes_of(dry))


# ---------------------------------------------------------------- bread

const BITS := 3.4                                             # grams of one torn piece

## Over this vessel this bread is torn to pieces: over a salad, or an empty bowl. Into a paste or a sauce it is dipped instead
func tears(b: Item, v: Item) -> bool:
	var m := bed(v)
	if m == null or v.holders or b == null or not (b.kind == "flatbread" or Crush.of_item(b.kind) == "bread") or not b.cargo.is_empty():
		return false
	if b is Flatbread and (not b.filling.is_empty() or b.how == "wrap"):
		return false
	var loose := _loose(v).size()
	if m.volume() > 25.0 or loose < 3 and Mash._sum(m.over) >= 4.0:
		return false
	return loose >= 3 or v.kind not in FLAT


static func whole(b: Item) -> float:
	return b.grams if b is Flatbread else float(b.card.mass) * 1000.0


## where it is torn right now, and which way it goes on from there, in the world
static func torn_at(b: Item) -> Transform3D:
	if b is Flatbread:
		return b.drawn() * (b as Flatbread).over_it(Vector3(0, 0, minf(b.edge() + 0.010, b.half.y)))
	var s := Ware.shape(b)
	var z: Vector3 = (s.to - s.from).normalized()
	return b.drawn() * Transform3D(Basis((s.up as Vector3).cross(z), s.up, z), (s.from as Vector3).lerp(s.to, Ware.eaten(b)))


## Two hands take it at both ends
func stretch(b: Item) -> void:
	_hear_stretch(b.id)
	if _friends():
		_hear_stretch.rpc(b.id)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_stretch(id: int) -> void:
	var b := kitchen.thing(id) as Flatbread
	if b and b.holders:
		b.taut = 1.0


## The player at this PC tore some of it off: so much of it is gone now
func tear(b: Item, v: Item, share: float) -> void:
	var said := [b.id, v.id, clampf(share, Ware.eaten(b), 1.0), torn_at(b).origin, _rng.randi() & 0xffff]
	_tear.callv(said)
	worked(v)
	if _friends():
		_hear_tear.rpc.callv(said)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_tear(id: int, v: int, share: float, from: Vector3, seed_: int) -> void:
	var b := kitchen.thing(id)
	if b and beds.has(v) and from.is_finite() and tears(b, kitchen.thing(v)):
		_tear(id, v, clampf(share, 0.0, 1.0), from, seed_)


func _tear(id: int, v: int, share: float, from: Vector3, seed_: int) -> void:
	var b := kitchen.thing(id)
	var m: Mash = beds[v]
	var kind := "flatbread" if b is Flatbread else "bread"
	var grams := whole(b) * (share - Ware.eaten(b))
	if grams <= 0.01:
		return
	var crisp := 0.0
	var done := 1.0
	if b is Flatbread and b.baking:
		var sum: Vector3 = b.baking.sum_up()
		crisp = smoothstep(0.36, 0.58, sum.y)              # one out of the pile, not toasted, has 0.33
		done = sum.x
	m.bread(kind, grams, done, crisp)
	_rng.seed = seed_
	var here := kitchen.thing(v)
	var n := clampi(roundi(grams / BITS), 1, 12)
	var c: Dictionary = Crush.KINDS[kind]
	for k in n:
		var g := crumbs.make(kind, c.shape, (c.size as Vector2) * _rng.randf_range(0.82, 1.18), grams / n)
		g.colour = (c.colour as Color).darkened(_rng.randf() * 0.30).lerp(c.inside, _rng.randf() * 0.25)
		g.b = Basis.from_euler(Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU)
		g.spin = Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()) * 6.0
		crumbs.paint(g)
		var a := _rng.randf() * TAU
		var at := here.global_transform * (Vector3(cos(a), 0, sin(a)) * m.reach * 0.55 * sqrt(_rng.randf()) + Vector3.UP * 0.03)
		var off := from + Vector3(_rng.randfn(), _rng.randf(), _rng.randfn()) * 0.014
		crumbs.fly(g, off, toward(off, at), m)
	b.mass = maxf(0.01, whole(b) * (1.0 - share) * 0.001)
	Ware.bite_off(b, share)
	Sfx.play("dough_tear", from, 0.35, 1.25)
	if crisp > 0.2:
		Sfx.play("crust", from, 0.45 * crisp, 1.15)
	if share > 0.985:
		kitchen.remove_item(id)


## The player at this PC dips a piece of food in here
func dip(o: Item, v: Item, at: Vector2) -> void:
	_dip(o, v, at)
	worked(v)
	if _friends():
		_hear_dip.rpc(o.id, v.id, at)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_dip(id: int, v: int, at: Vector2) -> void:
	if kitchen.thing(id) and beds.has(v) and at.is_finite():
		_dip(kitchen.thing(id), kitchen.thing(v), at)


func _dip(o: Item, v: Item, at: Vector2) -> void:
	var m := bed(v)
	var got := m.scoop(clampf(o.mass * 1000.0 * 0.25, 3.0, 12.0), at)
	if got.is_empty():
		return
	Sfx.play("paste", v.global_transform * Vector3(at.x, 0.03, at.y), 0.35)
	var inv := o.drawn().affine_inverse()
	loads.dab(o, inv * (v.global_transform * Vector3(at.x, m.top_at(at.x, at.y), at.y)), inv.basis * Vector3.DOWN, got)
	if o is Food:
		o.set_wet(true)
	var all := Morsels.at(kitchen)
	if all and kitchen.host():
		var wet: Dictionary = (got.wets as Dictionary).duplicate()
		var dry := {}
		for k: String in got.mix:
			if k in Crush.PASTES:
				wet[k] = float(got.mix[k])
			else:
				dry[k] = float(got.mix[k])
		all.soak(o, wet)
		all.season(o, Loads.tastes_of(dry))


## 0 crisp .. 1 limp: leaves and wet vegetables that were dressed too early
func limp(o: Item) -> float:
	return smoothstep(100.0, 260.0, _now - float(_dressed[o.id])) * (1.0 if o.kind in ["spinach", "parsley", "mint", "dill", "cucumber", "tomato"] else 0.35) if _dressed.has(o.id) else 0.0


# ---------------------------------------------------------------- eaten by travelers

var _full := {}                                               # number of a plate -> [how much of it is eaten, ml in it when I last looked]

## fingers were in it, again and again, until so much of it is gone. Everybody hears the same shares, so the holes are the same
func eaten_from(v: Item, share: float) -> void:
	var m := bed(v)
	if m == null:
		return
	var was: float = _full.get(v.id, [0.0, 0.0])[0]
	if share <= was + 0.001:
		return
	var part := 1.0 if share > 0.985 else clampf((share - was) / (1.0 - was), 0.0, 1.0)
	m.scoop(1e6 if part >= 1.0 else (m.volume() + Mash._sum(m.over)) * part, Vector2.from_angle(2.4 + 2.39996 * roundf(share * 12.0)) * m.reach * 0.42)
	for k in ceili(m.grains.size() * part):
		m._gone(m.grains[-1])
	_full[v.id] = [share, m.volume()]


## Travelers look for what can be eaten and hasn't been touched: the mark "eaten" is 1 on an empty plate and 0 again as soon as there is new food on it
func _mark(v: Item, m: Mash) -> void:
	if not v.card.has("eaten") or v.boss == 0:                # 0: a traveler has it
		return
	var ml := m.volume() + Mash._sum(m.over) + m.grains.size() * 0.2
	var f: Array = _full.get_or_add(v.id, [1.0, 0.0])
	if ml < 1.0:
		f[0] = 1.0
	elif ml > f[1] + 4.0:
		f[0] = 0.0
	f[1] = ml
	if ml < 1.0 and not Dish.of(kitchen, v).is_empty():       # rice, noodles, a fried egg: that is for their own parts to say
		if Ware.eaten(v) == 1.0 and v.boss != 0:
			v.remove_meta("eaten")
		return
	v.set_meta("eaten", f[0] if ml >= 1.0 else 1.0)
	if v.card.eaten == Cards.all[v.kind].eaten:               # what the fingers bring up has the colour of this plate's food
		v.card = v.card.duplicate(true)
	v.card.eaten.lump = m.colour().darkened(0.12)


# ---------------------------------------------------------------- what others ask

## Dish.of() asks every part for its own things, see cooking/dish.gd: a plate of hummus, a bowl of salad, whatever is in the mortar
func eats(thing: Item) -> Dictionary:
	var m := bed(thing)
	if m == null or m.empty():
		return {}
	var out := m.bites()
	var thin := m.soft() - float(m.fine.get("salt", 0.0)) < 0.5 and Mash._sum(m.over) + Mash._sum(m.wets) > 1.0      # a sauce under something else, or alone
	if thin:
		out = out.filter(func(b: Dictionary) -> bool: return b.kind != "salt")
		for b: Dictionary in out:
			b.soaked = {}
	var all := Morsels.at(kitchen)
	var lies := 0.0
	var soft_ := 0.0
	for o in kitchen.riders(thing):
		if o.card.get("food", false) and all:
			out.append(all.bite(o))
			lies += limp(o) * o.mass
			soft_ += o.mass
	var pours_ := Brew.new()
	if thin:
		pours_.add(m.over.merged({}), m.heat())
		pours_.add(m.wets.merged({}), m.heat())
		for k: String in m.tastes:
			pours_.add({"~" + k: m.tastes[k]}, m.heat())
		if m.fine.has("salt"):
			pours_.add({"~salt": m.fine.salt}, m.heat())
	if out.is_empty() and pours_.empty():
		return {}
	if not pours_.empty():
		return {what = "cold" if m.heat() < 45.0 else "", how = "none", cool = m.heat() < 45.0, bites = out, brew = pours_}
	var cold := m.heat() < 45.0
	return {what = "cold" if cold else "", how = "none", cool = cold, bites = out, colour = m.colour(), smooth = m.fineness(), runny = smoothstep(0.55, 0.85, m.runs()) if m.soft() > 0.0 else 0.0,
		split = m.split, stiff = m.seized(), bruised = m.bruised(), limp = lies / soft_ if soft_ > 0.0 else 0.0}


## What the soft mass in here would be as falafel, or anything else that is shaped by hand: {} or
##   mix     {chickpeas = grams, garlic = ...} under the larder's names, salt too
##   grams, salt (grams), done {the larder's name = 0 to 1}, tastes (see Flavour)
##   fine    0 coarse to 1 smooth.  wet: liquid in a gram of it.  colour
##   holds   0 falls apart (too coarse, too dry, too wet or a cream) to 1 keeps its shape in hot oil
func mix_of(v: Item) -> Dictionary:
	var m := bed(v)
	if m == null or m.soft() < 1.0:
		return {}
	return _mixed({mix = m.fine, raw = m.raw, wets = m.wets, colour = m.colour(), mill = m.mill, wet = m.wetness()}, m)


## A handful of it, for whoever shapes it: the same dictionary for so many grams, and they are gone from the vessel for everybody.
## Only the player who takes it calls this. `at`: where the hand goes in, in the vessel's own space
func take(v: Item, grams: float, at := Vector2.ZERO) -> Dictionary:
	var m := bed(v)
	if m == null or m.soft() < 1.0 or grams <= 0.0:
		return {}
	var got := m.scoop(grams / (m.soft() + Mash._sum(m.wets)) * m.volume(), at)
	worked(v)
	return _mixed(got, m) if got else {}


func _mixed(w: Dictionary, m: Mash) -> Dictionary:
	var mix := Crush.as_food(w.mix)
	Flavour.add(mix, Crush.as_food(w.raw))
	for k: String in w.wets:
		if Larder.has(k):
			mix[k] = float(mix.get(k, 0.0)) + float(w.wets[k])
	var done := {}
	for k: String in w.mix:
		done[Crush.larder(k)] = float(m.cooked.get(k, Crush.DONE.get(k, 0.0)))
	var all := Mash._sum(w.mix) + Mash._sum(w.raw)
	var whole := 0.0
	for g in m.grains:
		whole += g.grams
	var soft_ := m.soft()
	var fine: float = lerpf(0.4, 1.0, w.mill) * Mash._sum(w.mix) / maxf(all, 0.01) * (1.0 - whole / maxf(whole + soft_ + all, 0.01))
	var bind := 0.0                                          # raw soaked chickpeas hold by themselves, cooked ones hardly
	for k: String in w.mix:
		bind += float(w.mix[k]) if k in ["chickpea_raw", "flour", "bulgur", "bread", "meat", "egg"] else float(w.mix[k]) * Clumps.sticks(Crush.larder(k), float(m.cooked.get(k, 0.0)), 0.0, fine) if k != "chickpea" else 0.0
	for k: String in w.wets:
		bind += float(w.wets[k]) * (1.5 if k in ["egg_white", "egg_yolk"] else 0.0)
	var wet: float = w.wet
	return {mix = mix, grams = Mash._sum(mix), salt = float(mix.get("salt", 0.0)), done = done, tastes = {}, fine = fine, wet = wet, colour = w.colour,
		holds = smoothstep(0.30, 0.55, fine) * smoothstep(0.10, 0.22, wet) * (1.0 - smoothstep(0.46, 0.62, wet)) * lerpf(0.25, 1.0, smoothstep(0.25, 0.7, bind / maxf(all, 0.01)))}


func _send_rubs() -> void:
	for id: int in _rubbed:
		if _friends():
			_hear_rub.rpc(id, _rubbed[id][0], _rubbed[id][1])
	_rubbed.clear()


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_rub(id: int, how: int, way: PackedVector2Array) -> void:
	if not beds.has(id) or way.size() > 64:
		return
	for k in way.size() - 1:
		if way[k].is_finite() and way[k + 1].is_finite():
			_draw(kitchen.thing(id), way[k].limit_length(beds[id].reach), way[k + 1].limit_length(beds[id].reach), how, 1.0)


# ---------------------------------------------------------------- every frame

## I did something in this vessel: all of it is told as soon as I pause
func worked(v: Item) -> void:
	_worked[v.id] = [0.0, _since(v)]


func _friends() -> bool:
	return kitchen.linked() and not multiplayer.get_peers().is_empty()


func _since(v: Item) -> float:
	return _worked[v.id][1] if _worked.has(v.id) else 0.0


var _now := 0.0
var _look := 0.0


## what fell into a salad lies on top of it, and what is left when the food is gone falls to the bottom
func _tend(v: Item, m: Mash) -> void:
	if m.grains.is_empty():
		return
	m.heap_up()
	if _loose(v).is_empty():
		for g in m.grains:
			var high := m.heap(Vector2(g.p.x, g.p.z))
			if g.low > high + 0.003:
				g.low = high * _rng.randf()
				g.still = 0
	else:
		for g in m.grains:                                   # the food it lay on has moved away: down with it
			if g.low == 0.0:
				continue
			var high := _pile(Vector2(g.p.x, g.p.z), v) + m.heap(Vector2(g.p.x, g.p.z))
			if g.low > high * 1.05 + 0.003 or high == 0.0:
				g.low = 0.0
				g.still = 0
		m.among(Vector2.ZERO, m.reach, _pile.bind(v), false)


## a dirty pestle or spoon held into water comes out clean
func _rinse() -> void:
	var l := kitchen.get_node_or_null("Liquids") as Liquids
	if l == null:
		return
	for it in kitchen.items:
		if PestleCoat.ENDS.has(it.kind) and it.skin.has_node("PestleCoat") and PestleCoat.of(it).is_dirty():
			if l.water_at(it.global_position) > it.global_position.y:
				PestleCoat.of(it).rinse()


## More than fits runs over the rim, a lump at every hit
func _runs_over(v: Item, m: Mash, seed_: int) -> void:
	var more := m.too_much()
	if more <= 0.0:
		return
	_rng.seed = seed_
	var a := _rng.randf() * TAU
	var way := Vector3(cos(a), 0, sin(a))
	var got := m.scoop(minf(more, 25.0), Vector2(way.x, way.z) * m.reach * 0.8)
	var g := loads.as_lump(got) if got else null
	if g:
		crumbs.fly(g, v.global_transform * (way * m.reach * 1.05 + Vector3.UP * (m._brim + 0.01)), way * 0.35 + Vector3.UP * 0.5, null)


## a vessel or a bowl of spices is gone. Before a new one with the same number comes: _comes() gives that one its own
func _lost(id: int) -> void:
	beds.erase(id)
	if stocks.has(id):
		for g: Crumbs.Crumb in stocks[id].lying:
			crumbs.drop(g)
		stocks.erase(id)


## a vessel that is gone took its mash along
func _only_whats_there() -> void:
	for id: int in beds.keys():
		if not is_instance_valid(beds[id]):
			beds.erase(id)


var _swims := {}                                              # number of a food that floats -> how high the sauce stood when it came to rest

## Cucumber in yogurt, anything in a deep sauce: it floats, most of it below and a little above
func _physics_process(dt: float) -> void:
	_only_whats_there()
	for id: int in beds:
		var m: Mash = beds[id]
		if m.runs() < 0.36 or m.volume() < 30.0:
			continue
		var v := m.vessel
		if not v.holders.is_empty() or v.inside or v.global_basis.y.y < 0.95:
			continue
		var inv := v.global_transform.affine_inverse()
		for o: Variant in _loose(v):
			if not is_instance_valid(o) or o.is_queued_for_deletion() or not o.mine() or o.freeze or not o.holders.is_empty():
				continue
			var p: Vector3 = inv * (o.global_transform * (o.heart() if o is Food else Vector3.ZERO))
			var top := m.top_at(p.x, p.z)
			if o.sleeping and absf(top - float(_swims.get(o.id, -1.0))) < 0.0012:
				continue
			_swims[o.id] = top
			var half := maxf(o.thin() * 0.5 if o is Food else 0.012, 0.004)
			var lift := clampf((top - p.y + half) / (half * 2.0), 0.0, 1.0) * 1.22
			if lift <= 0.0 or top - m.floor_at(p.x, p.z) < 0.004:
				continue
			o.sleeping = false
			o.linear_velocity += Vector3.UP * 9.8 * lift * dt
			o.linear_velocity *= 1.0 - minf(0.5, 7.0 * dt)
			o.angular_velocity *= 1.0 - minf(0.5, 5.0 * dt)


var _turns := []                                               # numbers of the vessels that are still to be looked at this time


func _process(dt: float) -> void:
	_now += dt
	_sing(dt)
	for m: Dictionary in [_coat, _dressed, _sore, _in, _swims]:
		for id: int in m.keys():
			if kitchen.thing(id) == null:
				m.erase(id)
	for id: int in stocks:
		_run(stocks[id], dt)
	_look += dt
	if fmod(_look, 0.1) < dt:
		_scatter()
	if _look > 0.4:
		_look = 0.0
		_turns = beds.keys()                                     # one of them in each picture, all at once is a hitch on a weak phone
		_rinse()
	elif _turns:
		var id: int = _turns.pop_back()
		if beds.has(id) and kitchen.thing(id):
			_tend(kitchen.thing(id), beds[id])
			_mark(kitchen.thing(id), beds[id])
	_tell += dt
	if _tell > 0.1:
		_tell = 0.0
		_send_rubs()
		for k: Vector2i in _poured:
			if _friends():
				_hear_pour.rpc(k.x, k.y, _poured[k], _rng.randi() & 0xffff)
			if k.y >= 0 and beds.has(k.y):
				_worked[k.y] = [0.0, _since(kitchen.thing(k.y))]
			elif kitchen.thing(k.y) and stocks.has(k.x):
				_spice(kitchen.thing(k.y), stocks[k.x].kind, _poured[k])
		_poured.clear()
	for id: int in _worked.keys():
		_worked[id][0] += dt
		_worked[id][1] += dt
		if _worked[id][0] > PAUSE or _worked[id][1] > TELL:
			if _friends() and beds.has(id):
				_hear_all.rpc(id, beds[id].pack())
				_told[id] = _now
			if _worked[id][0] > PAUSE:
				_worked.erase(id)
			else:
				_worked[id][1] = 0.0


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_pour(from: int, to: int, n: int, seed_: int) -> void:
	if stocks.has(from) and n > 0 and n < 40:
		_pour(stocks[from], kitchen.thing(to), n, seed_)


## All that is in a vessel, from whoever worked in it last. While I work in it myself, mine counts.
## Two who pause at the same moment both tell: then the one with the lower number is right for everybody
@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_all(id: int, w: Dictionary) -> void:
	var who := multiplayer.get_remote_sender_id()
	if not beds.has(id) or _worked.has(id):
		return
	var just: Array = _heard.get(id, [_told.get(id, -9.0), multiplayer.get_unique_id()])
	if float(_told.get(id, -9.0)) > float(just[0]):
		just = [_told[id], multiplayer.get_unique_id()]
	if _now - float(just[0]) < 0.5 and int(just[1]) < who:
		return
	_heard[id] = [_now, who]
	beds[id].unpack(w)


var _heard := {}                                              # number of a vessel -> [when, from whom] all of it came last


# ---------------------------------------------------------------- friends who come later, and starting over

func pack() -> Dictionary:
	var out := {}
	for id: int in beds:
		if not beds[id].empty():
			out[id] = beds[id].pack()
	out.loads = loads.pack()
	out.cinders = cinders.pack()
	out.peeling = peeling.pack()
	out.coats = {}
	for it in kitchen.items:
		if PestleCoat.ENDS.has(it.kind) and it.skin.has_node("PestleCoat"):
			out.coats[it.id] = PestleCoat.of(it).pack()
	return out


func unpack(w: Dictionary) -> void:
	loads.unpack(w.get("loads", {}))
	cinders.unpack(w.get("cinders", []))
	peeling.unpack(w.get("peeling", {}))
	for id: int in w.get("coats", {}):
		if kitchen.thing(id) and PestleCoat.ENDS.has(kitchen.thing(id).kind):
			PestleCoat.of(kitchen.thing(id)).unpack(w.coats[id])
	for id: int in beds:
		beds[id].wipe()
		if w.has(id):
			beds[id].unpack(w[id])


func tidy() -> void:
	_wipe()
	if _friends():
		_wipe.rpc()


@rpc("authority", "reliable", "call_remote", 4)
func _wipe() -> void:
	for id: int in beds:
		beds[id].wipe()
	for it in kitchen.items:
		if it.skin.has_node("PestleCoat"):
			PestleCoat.of(it).rinse()
	loads.wipe()
	cinders.wipe()
	peeling.wipe()
	for m: Dictionary in [_coat, _dressed, _sore, _in]:
		m.clear()
