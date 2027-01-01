class_name Strew
extends Node3D
## Whatever is dry trickles out when somebody tips the thing it is in: salt, sugar, tea leaves, ground spices. It doesn't matter
## whether a mouse, a finger or a real hand tips it (the motion for a flat screen is input/jobs/sprinkle.gd).
##
## A thing one can strew out of says so on its card:
##   dry     what it is, a line in cooking/larder.gd: "salt", "sugar", "tea" ...
##   grain   how it looks: "crystal", "powder", "leaf", "pod" or "sliver"
##   pinch   grams a second. A whole pot of soup gets up to four times that out of a bowl that never
##           empties: nobody wants to stand there salting for half a minute
##   dust    its colour, if it isn't white
## A vessel whose content changes (a mortar) says it by its part of the kitchen instead:
##   strews(held) -> {} or {dry = "cumin" or {cumin = 3.0, salt = 1.0}, grain = .., pinch = .., dust = .., left = grams}
##   strewed(held, grams)          so much of it has gone
##
## Where a bit lands, the parts of the kitchen are asked first:
##   strewn(thing, what, grams, place) -> bool     true: it is mine, I took it. With 0 grams: would you take it?
##   It is called on the device of whoever strews; telling the friends is up to the part
##   keeps(thing, what) -> bool                    optional, true: the part draws it itself where it lies, the falling bits vanish there
## What nobody wants goes into the soup (Liquids.season) or onto the food (Morsels.season). On the table it only lies there.
## Everybody sees the grains by himself, from how the thing is held. Only the one who holds it says where they went.

const MANY := 240                # grains to be seen at once
const FROM := 0.80               # tipped so far, radians, the first ones slip
const ALL := 1.12                # and from here on they run
const TELL := 0.12               # seconds between two bundles
const LIES := 7.0                # so long they are seen lying about
## size of one, how many a gram looks like, how much they tumble, how far they fly apart
const LOOKS := {
	crystal = [Vector3(0.0024, 0.0020, 0.0022), 46.0, 6.0, 0.055],
	powder = [Vector3(0.0019, 0.0014, 0.0019), 70.0, 2.0, 0.075],
	leaf = [Vector3(0.0062, 0.0011, 0.0017), 26.0, 9.0, 0.085],
	pod = [Vector3(0.0072, 0.0042, 0.0044), 9.0, 8.0, 0.050],
	sliver = [Vector3(0.0300, 0.0050, 0.0050), 1.3, 5.0, 0.060],            # sliced onion, pickles
}

var kitchen: Kitchen
var falls := {}                  # item id -> seconds since something fell out of it, for the ear
var _over := {}                  # item id -> seconds since it was over a bowl or pot
var _grains := []                # [place, speed, basis, size, colour, end, item, age, spin]
var _due := {}                   # item id -> parts of a grain that are still to come
var _bag := {}                   # Vector2i(held, target) -> [what, grams, place]
var _tell := 0.0
var _mm := MultiMesh.new()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var box := BoxMesh.new()
	var m := ShaderMaterial.new()
	m.shader = preload("res://strew/grain.gdshader")
	m.render_priority = 111                                  # after the ink, like the drops
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = box
	_mm.instance_count = MANY
	_mm.visible_instance_count = 0
	var i := MultiMeshInstance3D.new()
	i.multimesh = _mm
	i.material_override = m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.custom_aabb = AABB(Vector3(-6, -0.2, -6), Vector3(12, 4, 12))
	add_child(i)


## what one can strew out of this: the lines of its card, or what a part of the kitchen says. {}: nothing
static func of(k: Kitchen, it: Item) -> Dictionary:
	if it == null:
		return {}
	if it.card.has("dry"):
		return it.card
	for p in k.parts:
		if p.has_method("strews"):
			var said: Dictionary = p.strews(it)
			if said:
				return said
	return {}


## can something be strewn on this?
static func welcome(k: Kitchen, on: Item, what: Dictionary) -> bool:
	if on.card.get("food", false) or on.is_vessel() and Hollow.of(on) and not on.has_meta("shut"):
		return true
	var kind: String = what.dry if what.dry is String else what.dry.keys()[0]
	return k.parts.any(func(p: Node) -> bool: return p.has_method("strewn") and p.strewn(on, kind, 0.0, on.global_position))


## how far its rim is from its middle, and how high. A bunch of leaves has none: they fall from its underside
static func rim(it: Item) -> Vector2:
	var s: Dictionary = it.card.solid[0]
	if s.has("wall"):
		return Vector2(s.wall[-1][0], s.wall[-1][1])
	return Vector2(s.r, s.to_y) if s.has("to_y") else Vector2(0.03, 0.02)


## where it runs out when it is tipped: the lowest place of its rim
static func lip_of(it: Item) -> Vector3:
	var r := rim(it).x
	var y := rim(it).y
	var down := it.global_basis.inverse() * Vector3.DOWN
	var out := Vector3(down.x, 0, down.z)
	return it.global_transform * (out.normalized() * r * 0.92 + Vector3.UP * y) if out.length() > 0.05 else it.global_transform * Vector3(0, y, 0)


## grams a second, just now
static func rate(it: Item, what: Dictionary) -> float:
	return float(what.get("pinch", 2.0)) * smoothstep(FROM, ALL, acos(clampf(it.global_basis.y.normalized().y, -1.0, 1.0)))


const JUST := 0.6                # so long after it was taken it may still be turning into the hand: nothing falls, seconds
var _in_hand := {}               # id -> how long it has been in a hand


func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	var now := {}
	for it in kitchen.in_hands():
		now[it.id] = float(_in_hand.get(it.id, 0.0)) + dt
		if it.global_basis.y.y < 0.72 and now[it.id] > JUST:
			var what := of(kitchen, it)
			if what:
				_trickle(it, what, dt)
	_in_hand = now
	for id: int in falls.keys():
		falls[id] += dt
		if falls[id] > 1.0:
			falls.erase(id)
	for id: int in _over.keys():
		_over[id] += dt
		if _over[id] > 0.4:
			_over.erase(id)
	_tell += dt
	if _tell >= TELL:
		_tell = 0.0
		_say()
	_fly(dt)


func _trickle(it: Item, what: Dictionary, dt: float) -> void:
	var g := rate(it, what) * dt
	var stock := Stock.at(kitchen)
	if g <= 0.0 or stock.left(it) <= 0.0:                    # on a journey a bowl gets empty
		return
	var lip := lip_of(it)
	var out := it.global_basis.y
	out = Vector3(out.x, 0, out.z).normalized() * 0.10
	var land := _under(lip + out * 0.12, it)
	var ring := _ring(land.item, lip + out * 0.12)
	if ring.z > 0.0:
		_over[it.id] = 0.0
	elif _over.has(it.id):                                   # the hand is on its way back from a bowl and not quite upright yet: nothing falls beside it
		return
	falls[it.id] = 0.0
	var leafy: bool = what.get("grain", "crystal") in ["leaf", "pod"]
	Sfx.hold("strew %d" % it.id, "leaf_fall" if leafy else "sugar_fall", lip, clampf(0.25 + g / dt * 0.05, 0.0, 0.7), 1.0)
	var into := _washed(land.item)
	g = minf(g, float(what.left)) if "left" in what else minf(g * _handful(into), stock.left(it))      # a bunch of mint is soon gone as it is
	var grain: String = what.get("grain", "crystal")
	var look: Array = LOOKS[grain]
	var n: float = float(_due.get(it.id, _rng.randf())) + g * look[1]
	var colour: Color = what.get("dust", Color(0.90, 0.88, 0.82))
	if land.item and what.dry is String and kitchen.parts.any(func(p: Node) -> bool: return p.has_method("keeps") and p.keeps(land.item, what.dry)):
		land.gone = true
	while n >= 1.0:
		n -= 1.0
		var side := Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)) * float(look[3])
		var shade := _rng.randf_range(0.78, 1.10)
		var from := lip + Vector3(_rng.randf_range(-1, 1), _rng.randf(), _rng.randf_range(-1, 1)) * 0.006
		_grains.append([from, _inside(from, out + side, land.y, ring), Basis.from_euler(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, 0)),
			(look[0] as Vector3) * _rng.randf_range(0.75, 1.2), Color(colour.r * shade, colour.g * shade, colour.b * shade), land.y, land.item, 0.0, Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * float(look[2]), land.gone])
	_due[it.id] = n
	if _grains.size() > MANY:
		_grains = _grains.slice(_grains.size() - MANY)
	if not it.mine():
		return
	for p in kitchen.parts:
		if p.has_method("strewed"):
			p.strewed(it, g)
	var all := 0.0
	var mix: Dictionary = {what.dry: 1.0} if what.dry is String else what.dry
	for kind: String in mix:
		all += float(mix[kind])
	for kind: String in mix:
		var on := into
		if on == null:
			continue
		var k := "%d %s" % [on.id, kind]
		if not _bag.has(k):
			_bag[k] = [on.id, kind, 0.0, Vector3.ZERO]
		_bag[k][2] += g * float(mix[kind]) / maxf(all, 0.001)
		_bag[k][3] = Vector3(lip.x + out.x * 0.12, land.y, lip.z + out.z * 0.12)


## the vessel it falls into: its middle in the world and how far from there a grain may land. Vector3(x, z, how far), 0: anywhere
func _ring(on: Item, land: Vector3) -> Vector3:
	var v := on.inside if on and on.inside else on
	var h := Hollow.of(v) if v and v.is_vessel() else null
	if h == null:
		return Vector3.ZERO
	var c := v.drawn().origin
	var r := h.brim.x - 0.010
	return Vector3(c.x, c.z, r) if Vector2(land.x - c.x, land.z - c.z).length() < r else Vector3.ZERO


## so fast it starts that it lands within that ring: nothing you strew over the middle of a bowl ends up beside it
static func _inside(from: Vector3, speed: Vector3, down: float, ring: Vector3) -> Vector3:
	if ring.z <= 0.0 or from.y <= down:
		return speed
	var t := sqrt(2.0 * (from.y - down) / 9.8)
	var goal := Vector2(from.x + speed.x * t - ring.x, from.z + speed.z * t - ring.y)
	if goal.length() > ring.z:
		goal = goal.normalized() * ring.z * _rng_share(goal)
		return Vector3((goal.x + ring.x - from.x) / t, speed.y, (goal.y + ring.y - from.z) / t)
	return speed


## not all on one line along the rim
static func _rng_share(goal: Vector2) -> float:
	return 0.80 + 0.20 * absf(sin(goal.x * 9137.0 + goal.y * 5431.0))


## what falls on a piece that swims in the soup is washed off it at once: the soup gets it, or a big bone would keep the salt of the whole pot
func _washed(on: Item) -> Item:
	return on.inside if on and on.afloat and on.inside and not on.inside.card.has("pool") else on


func _handful(on: Item) -> float:
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	return clampf(soups.brews[on.id].amount() / 1200.0, 1.0, 4.0) if on and soups and soups.brews.has(on.id) else 1.0


## A ladle or a spoon that leans in the pot: nothing stays on its handle, or the salt for the whole soup is lost on it
func _runs_off(it: Item) -> bool:
	return not it.is_vessel() and it.card.solid.any(func(q: Dictionary) -> bool: return q.has("bar")) and not welcome(kitchen, it, {dry = "salt"})


## what is under this place: {y, item: a thing or null, gone: it sinks in there and isn't seen any more}
func _under(p: Vector3, but: Item) -> Dictionary:
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	var q := PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 2.5, 1 | Item.LAYER | Item.CARRIED)      # also on what another hand holds
	q.exclude = [but.get_rid()]
	var hit := kitchen.get_world_3d().direct_space_state.intersect_ray(q)
	var it: Item = hit.collider as Item if hit else null
	if soups:
		var u := soups.under(p, but)
		# the soup counts, unless something sticks out of it or lies over it
		if u.has("item") and (it == null or it == u.item or hit.position.y < u.y + 0.004 or _runs_off(it)):
			return {y = u.y, item = u.item, gone = u.has("surface") or Hollow.of(u.item).brim.x < 0.06}
		if u.has("pool") and (hit.is_empty() or hit.position.y < u.y):
			return {y = u.y, item = null, gone = true}
	return {y = hit.position.y if hit else 0.0, item = it, gone = false}


func _say() -> void:
	for k: String in _bag:
		var b: Array = _bag[k]
		var on := kitchen.thing(b[0])
		if on:
			_lands(on, b[1], b[2], b[3])
	_bag.clear()


const COLOURS := ["turmeric"]                                # what colours a soup too, and isn't only tasted


func _lands(on: Item, what: String, grams: float, place: Vector3) -> void:
	for p in kitchen.parts:
		if p.has_method("strewn") and p.strewn(on, what, grams, place):
			return
	if on.is_vessel() and Hollow.of(on):
		var soups := kitchen.get_node_or_null("Liquids") as Liquids
		if soups and COLOURS.has(what) and soups.brews.has(on.id) and soups.brews[on.id].liquid() > 20.0:
			soups.season(on, {what: grams})                           # it brings its taste along, see Flavour.of_liquid
		elif soups:
			var tastes := Flavour.of(what, grams)
			var melts := {}
			for t: String in tastes:
				if tastes[t] > 0.0:
					melts["~" + t] = tastes[t]
			soups.season(on, melts)
	elif on is Food and not on.afloat and Morsels.at(kitchen):
		Morsels.at(kitchen).strew(on as Food, what, grams, place)
	elif on.card.get("food", false) and Morsels.at(kitchen):
		Morsels.at(kitchen).rub(on, what, grams)


## [place, speed, basis, size, colour, end, item, age, spin, sinks]
func _fly(dt: float) -> void:
	var left := []
	for g: Array in _grains:
		g[7] += dt
		if g[8] != Vector3.ZERO:                                  # in the air
			g[1] += Vector3.DOWN * 9.8 * dt
			g[0] += g[1] * dt
			g[2] = Basis.from_euler(g[8] * dt * 2.0) * g[2]
			if g[0].y < g[5]:
				if g[9]:
					continue
				g[0].y = g[5] + g[3].y * 0.4
				g[8] = Vector3.ZERO
				g[7] = _rng.randf() * 2.0
				g[2] = Basis(Vector3.UP, _rng.randf() * TAU)
				if g[6] and is_instance_valid(g[6]):              # it goes along with what it fell on
					var inv: Transform3D = g[6].global_transform.affine_inverse()
					g[0] = inv * g[0]
					g[2] = inv.basis * g[2]
				else:
					g[6] = null
		elif g[7] > LIES or g[6] != null and not is_instance_valid(g[6]):
			continue
		left.append(g)
	_grains = left
	_mm.visible_instance_count = _grains.size()
	for i in _grains.size():
		var g: Array = _grains[i]
		var t := Transform3D(g[2], g[0])
		if g[8] == Vector3.ZERO and g[6] != null:
			t = g[6].global_transform * t
		t.basis = t.basis * Basis.from_scale(g[3] * (1.0 if g[8] != Vector3.ZERO else smoothstep(LIES, LIES - 1.0, g[7])))
		_mm.set_instance_transform(i, t)
		_mm.set_instance_color(i, g[4])
