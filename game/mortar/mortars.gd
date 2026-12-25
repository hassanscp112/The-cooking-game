class_name Mortars
extends Node3D
## The mortar and the cold food. Little bowls of whole spices that never run out, a stone mortar to crush them in,
## a bowl to mix in and flat plates. What lies in a vessel is a Mash: single pieces and a soft mass.
##
## Playing together: everybody hears what somebody does (so many grains from here to there, one hit here, rubbed along there) and
## works it out alone. The pieces fly a little differently for each, so whoever did it tells all of it once they pause.
##
## Everything stands on the table "back_left" and hangs on that one place. The whole part may be put in while the game runs.

const FIRST := 300                                           # numbers of its things
const SPOT := "back_left"
const BEDS := ["stone_mortar", "mixing_bowl", "flat_plate"]  # vessels with a Mash in them
const PAUSE := 0.6                                           # seconds without work until the truth is told
const TELL := 3.0                                            # and at least this often while somebody works

## what stands where on its table: x to the right, z towards the cook, seen from the middle; and turned by
const PLACES := [
	["stone_mortar", Vector2(-0.02, 0.13), 0.5], ["stone_pestle", Vector2(0.17, 0.26), 0.0], ["mixing_bowl", Vector2(0.38, 0.15), 0.0], ["mixing_spoon", Vector2(0.27, 0.318), 2.05],
	["flat_plate", Vector2(-0.48, 0.18), 0.0], ["flat_plate", Vector2(-0.48, 0.18), 0.4],
	["spice_bowl", Vector2(-0.655, -0.275), 0.0], ["spice_bowl", Vector2(-0.555, -0.285), 1.0], ["spice_bowl", Vector2(-0.455, -0.275), 2.0], ["spice_bowl", Vector2(-0.355, -0.285), 3.0], ["spice_bowl", Vector2(-0.255, -0.275), 4.0],
	["spice_bowl", Vector2(-0.645, -0.175), 5.0], ["spice_bowl", Vector2(-0.545, -0.185), 6.0], ["spice_bowl", Vector2(-0.445, -0.175), 7.0], ["spice_bowl", Vector2(-0.345, -0.185), 8.0], ["spice_bowl", Vector2(-0.245, -0.175), 9.0],
	["deep_bowl", Vector2(-0.100, -0.235), 0.0], ["deep_bowl", Vector2(0.075, -0.245), 1.0], ["deep_bowl", Vector2(0.250, -0.235), 2.0], ["deep_bowl", Vector2(0.425, -0.245), 3.0], ["deep_bowl", Vector2(0.600, -0.235), 4.0],
	["lemon_jug", Vector2(0.625, -0.090), -0.5], ["tahini_jug", Vector2(0.625, 0.030), -0.6], ["yogurt_jug", Vector2(0.625, 0.150), -0.7], ["oil_cruet", Vector2(0.625, 0.275), -0.8],
]
const HOLDS := {6: "pepper", 7: "cumin", 8: "coriander", 9: "sesame", 10: "saffron", 11: "sumac", 12: "chili", 13: "cardamom", 14: "salt", 15: "lime",
	16: "garlic", 17: "chickpea", 18: "chickpea_raw", 19: "leaf", 20: "walnut"}


## a bowl that never runs out
class Stock:
	var it: Item
	var kind := ""
	var lying: Array[Crumbs.Grain] = []                      # the first one is the heap, the others lie on it
	var full := 1.0
	var due := 0.0                                           # grains that are about to fall
	var quiet := 0.0
	var was := Transform3D()


var kitchen: Kitchen
var crumbs := Crumbs.new()
var loads: Loads
var beds := {}                                               # number of a vessel -> its Mash
var stocks := {}                                             # number of a bowl -> its Stock
var _rng := RandomNumberGenerator.new()
var _poured := {}                                            # [bowl, vessel] -> grains since the last message
var _tell := 0.0
var _worked := {}                                            # number of a vessel -> seconds since I last did something in it, and since I told
var _rubbed := {}                                            # number of a vessel -> [what, places it came through since the last message]


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(crumbs)
	crumbs.lands = _lands
	loads = Loads.new(self)
	add_child(loads)
	kitchen.child_entered_tree.connect(_comes)
	for it in kitchen.items:
		_comes(it)
	lay()


const LAMP := Vector2(-0.655, -0.36)                          # the hook with the lantern, at the back edge

## puts everything on its table
func lay() -> void:
	var t := kitchen.bring_table(SPOT)
	if not has_node("Lamp"):
		_hang_lamp(t)
	for n in PLACES.size():
		if kitchen.thing(FIRST + n):
			continue
		var p: Array = PLACES[n]
		if not Cards.all.has(p[0]):                          # the oil comes with the pantry
			continue
		var q := t.out(p[1])
		var turn := t.turn + float(p[2])
		var at := Transform3D(Basis(Vector3.UP, turn), Vector3(q.x, t.top + 0.002, q.y))
		match p[0]:
			"stone_pestle":                                  # it lies there, its foot away from you
				at = Transform3D(Basis(Vector3.UP, turn - 1.9) * Basis(Vector3.RIGHT, 0.06), at.origin + Vector3.UP * 0.031)
			"mixing_spoon":
				at = Transform3D(Basis(Vector3.UP, turn - 0.5), at.origin + Vector3.UP * 0.004)
			"flat_plate":
				at.origin.y += 0.0145 * (n - 4)
		kitchen.make(p[0], FIRST + n, at)


## one of the cart's lanterns on an iron hook: under the trees one couldn't tell pepper from cumin
func _hang_lamp(t: Table) -> void:
	var n := Node3D.new()
	n.name = "Lamp"
	var q := t.out(LAMP)
	n.transform = Transform3D(Basis(Vector3.UP, t.turn + 0.35), Vector3(q.x, t.top, q.y))
	add_child(n)
	var hook := Paint.part("res://mortar/art/mortar.glb", "Hook")
	hook.material_override = Paint.mat("res://mortar/art/mortar.png")
	n.add_child(hook)
	var end := Vector3(0, 0.478, 0.126)
	for p: Array in [["Lanterns", Paint.mat(Cards.KIT_PAINT)], ["Lantern_Glow", Paint.mat(Cards.KIT_PAINT, 1.6, Color(1.0, 0.70, 0.34))]]:
		var m := MeshInstance3D.new()
		m.mesh = _one_of(p[0], Vector3(-0.78, 2.412, 0.63))
		m.material_override = p[1]
		m.position = end
		n.add_child(m)
	var l := OmniLight3D.new()
	l.light_color = Color("ffc084")
	l.light_energy = 0.50
	l.omni_range = 2.1
	l.omni_attenuation = 0.9
	l.position = end + Vector3(0.04, 0.0, 0.10)
	n.add_child(l)


## the cart's two lanterns are one model: this is the one that hangs from there
static func _one_of(part: String, at: Vector3) -> ArrayMesh:
	var a := Paint.part("res://assets/cart/cart.glb", part).mesh.surface_get_arrays(0)
	var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix := PackedInt32Array()
	var all: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for t in range(0, all.size(), 3):
		if p[all[t]].x * at.x > 0.0 and p[all[t]].z * at.z > 0.0:
			ix.append_array([all[t], all[t + 1], all[t + 2]])
	for i in p.size():
		p[i] -= at
	a[Mesh.ARRAY_VERTEX] = p
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## a new thing in the kitchen: is it one of ours?
func _comes(n: Node) -> void:
	var it := n as Item
	if it == null or it.card.get("file", "") != "res://mortar/art/mortar.glb":
		return
	it.skin.material_override = Paint.mat("res://mortar/art/mortar.png")
	if it.kind in BEDS and not beds.has(it.id):
		var m := Mash.new(it, crumbs)
		m.spill = _spill
		it.add_child(m)
		beds[it.id] = m
	elif HOLDS.has(it.id - FIRST) and not stocks.has(it.id):
		var s := Stock.new()
		s.it = it
		s.kind = HOLDS[it.id - FIRST]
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
func pour_in(v: Item, what: Dictionary, _degrees: float, place: Vector3) -> void:
	var m := bed(v)
	var p := v.global_transform.affine_inverse() * place
	for k: String in what:
		if k[0] == "~":                                      # what was dissolved in it: salt stays salt
			if k == "~salt":
				m.season({salt = float(what[k])})
		elif not k[0] in "@#":
			m.pour_on(p.x, p.z, k, float(what[k]))
	_worked[v.id] = [0.0, _since(v)]


# ---------------------------------------------------------------- bowls of whole spices

func _heap_up(s: Stock) -> void:
	var c: Dictionary = Crush.KINDS[s.kind]
	var big := s.it.kind == "deep_bowl"
	var r := 0.064 if big else 0.034
	var tall := 0.020 if big else 0.011
	var h := crumbs.make(s.kind, "heap", Vector2(r, tall), 0.0)
	h.skin = 6
	h.colour = (c.colour as Color).darkened(0.25)
	h.p = Vector3(0, 0.037 if big else 0.020, 0)
	h.b = Basis(Vector3.UP, s.it.id * 1.7)
	crumbs.paint(h)
	s.lying.append(h)
	var body: float = maxf(c.size.x, c.size.y)
	var many := clampi(int(0.62 * r * r / (c.size.x * c.size.y)), 5, 30)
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
func _place_heap(s: Stock, tip: float, low: Vector3) -> void:
	var at := s.it.drawn()
	var by := Transform3D(Basis(), Vector3.DOWN * (1.0 - s.full) * (0.016 if s.it.kind == "deep_bowl" else 0.010))
	if tip > 0.02 and low != Vector3.ZERO:
		var r := 0.05 if s.it.kind == "deep_bowl" else 0.026
		var lean := minf(tip, 0.9) * 0.55
		by = Transform3D(Basis(low.cross(Vector3.UP).normalized(), lean), by.origin + low * r * lean * 0.35 + Vector3.UP * r * lean * 0.25)
	for g in s.lying:
		crumbs.place(g, at * by)


func _run(s: Stock, dt: float) -> void:
	var it := s.it
	var up := it.drawn().basis.y.normalized()
	var tip := up.angle_to(Vector3.UP)
	var loose := it.holders.is_empty() and it.carrier == null and it.inside == null
	s.quiet = s.quiet + dt if tip < 0.3 and loose else 0.0
	var was := s.full
	if s.quiet > 1.2:
		s.full = minf(1.0, s.full + dt * 1.5)
	if tip > 0.45 and it.mine() and s.full > 0.0:
		var c: Dictionary = Crush.KINDS[s.kind]
		s.due += dt * smoothstep(0.45, 1.5, tip) * clampf(0.16 / pow(c.size.x * c.size.y * c.size.y, 1.0 / 3.0), 7.0, 46.0)
		var n := int(s.due)
		if n > 0:
			s.due -= n
			var to := _under(it)
			var seed_ := _rng.randi() & 0xffff
			_pour(s, to, n, seed_)
			var key := Vector2i(it.id, to.id if to else -1)
			_poured[key] = int(_poured.get(key, 0)) + n
	elif tip < 0.4:
		s.due = 0.6                                          # the first one comes at once
	if it.drawn() != s.was or s.full != was:
		s.was = it.drawn()
		var low := it.drawn().basis.inverse() * Vector3.DOWN
		low.y = 0.0
		_place_heap(s, tip, low.normalized() if low.length() > 0.05 else Vector3.ZERO)


## the vessel its lip is over
func _under(it: Item) -> Item:
	var l := _lip(it)
	return kitchen.vessel_at(l[0], it, 0.05)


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


func _pour(s: Stock, to: Item, n: int, seed_: int) -> void:
	_rng.seed = seed_
	var c: Dictionary = Crush.KINDS[s.kind]
	var l := _lip(s.it)
	s.full = maxf(0.3, s.full - n * 0.010)
	for k in n:
		var g := crumbs.make(s.kind, c.shape, c.size * _rng.randf_range(0.88, 1.12), float(c.one) * _rng.randf_range(0.9, 1.1))
		g.b = Basis.from_euler(Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU)
		g.spin = Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()) * 6.0
		var side: Vector3 = (l[1] as Vector3).cross(Vector3.UP)
		var from: Vector3 = l[0] + side * _rng.randf_range(-0.35, 0.35) * float(s.it.card.solid[0].wall[-1][0]) + Vector3.UP * _rng.randf() * 0.004
		crumbs.fly(g, from, _way(from, to, l[1]), bed(to) if bed(to) else to)
	if _rng.randf() < 0.6:
		Sfx.play("nut" if float(c.size.x) > 0.006 else "shake", l[0], 0.12, 1.6)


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
			Sfx.play("squish" if got.wet > Loads.DRY else "shake", from, 0.25, 1.0)


## from here straight into there
func toward(from: Vector3, at: Vector3) -> Vector3:
	var t := sqrt(2.0 * maxf(0.015, from.y - at.y) / 9.8)
	return Vector3(at.x - from.x, 0, at.z - from.z) / t


# ---------------------------------------------------------------- things in the air

func _lands(g: Crumbs.Grain) -> void:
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
		return
	var it := g.to as Item
	if it:                                                   # a pot, a bowl: it is gone in there
		if g.p.y < kitchen.rim_of(it) - 0.03:
			crumbs.drop(g)
		return
	var high := kitchen.top_at(Vector2(g.p.x, g.p.z)) if kitchen.table_gap(Vector2(g.p.x, g.p.z)) <= 0.0 else kitchen.floor_at(Vector2(g.p.x, g.p.z), 0.0)
	if g.p.y < high + g.size.y and g.v.y < 0.0:
		g.p.y = high + g.size.y
		g.v = Vector3(g.v.x * 0.45, -g.v.y * 0.28, g.v.z * 0.45)
		g.spin *= 0.5


## one rolls over the lip of a vessel that is tipped
func _spill(m: Mash, g: Crumbs.Grain) -> void:
	m.grains.erase(g)
	for o in g.close:
		o.close.erase(g)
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
	_worked[v.id] = [0.0, _since(v)]
	if _friends():
		_hear_strike.rpc(v.id, p, force, seed_)


func _strike(v: Item, p: Vector2, force: float, seed_: int) -> void:
	var m := bed(v)
	var heard := m.strike(p.x, p.y, force, seed_)
	var at := v.global_transform * Vector3(p.x, 0.04, p.y)
	Sfx.play("stone", at, clampf(force * (0.12 + 0.38 * heard.stone), 0.0, 0.8), 1.15)
	if heard.crack > 0.0:
		Sfx.play("nut", at, clampf(0.25 + heard.crack * 0.25, 0.0, 0.8), 1.25)
	if heard.soft > 0.05:
		Sfx.play("squish", at, clampf(0.15 + heard.soft * 0.4, 0.0, 0.6), 1.1)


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
	worked(v)
	if _friends():
		if _rubbed.has(v.id) and _rubbed[v.id][0] != how:
			_send_rubs()
		if not _rubbed.has(v.id):
			_rubbed[v.id] = [how, PackedVector2Array([from])]
		_rubbed[v.id][1].append(to)


func _draw(v: Item, from: Vector2, to: Vector2, how: int, force: float) -> void:
	var m := bed(v)
	match how:
		SPREAD:
			m.spread(from, to, 0.62)
		FOLD:
			m.fold(from, to, 7)
		_:
			var heard := m.rub(from, to, force, 7)
			if heard.crack > 0.3:
				Sfx.play("nut", v.global_transform * Vector3(to.x, 0.04, to.y), 0.15, 1.5)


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


func _process(dt: float) -> void:
	for m: Dictionary in [beds, stocks]:
		for id: int in m.keys():
			if kitchen.thing(id) == null:
				if m == stocks:
					for g: Crumbs.Grain in m[id].lying:
						crumbs.drop(g)
				m.erase(id)
	for id: int in stocks:
		_run(stocks[id], dt)
	_tell += dt
	if _tell > 0.1:
		_tell = 0.0
		_send_rubs()
		for k: Vector2i in _poured:
			if _friends():
				_hear_pour.rpc(k.x, k.y, _poured[k], _rng.randi() & 0xffff)
			if k.y >= 0 and beds.has(k.y):
				_worked[k.y] = [0.0, _since(kitchen.thing(k.y))]
		_poured.clear()
	for id: int in _worked.keys():
		_worked[id][0] += dt
		_worked[id][1] += dt
		if _worked[id][0] > PAUSE or _worked[id][1] > TELL:
			if _friends() and beds.has(id):
				_hear_all.rpc(id, beds[id].pack())
			if _worked[id][0] > PAUSE:
				_worked.erase(id)
			else:
				_worked[id][1] = 0.0


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_pour(from: int, to: int, n: int, seed_: int) -> void:
	if stocks.has(from) and n > 0 and n < 40:
		_pour(stocks[from], kitchen.thing(to), n, seed_)


## all that is in a vessel, from whoever worked in it last. While I work in it myself, mine counts
@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_all(id: int, w: Dictionary) -> void:
	if beds.has(id) and not _worked.has(id):
		beds[id].unpack(w)


# ---------------------------------------------------------------- friends who come later, and starting over

func pack() -> Dictionary:
	var out := {}
	for id: int in beds:
		if not beds[id].empty():
			out[id] = beds[id].pack()
	out.loads = loads.pack()
	return out


func unpack(w: Dictionary) -> void:
	loads.unpack(w.get("loads", {}))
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
	loads.wipe()
