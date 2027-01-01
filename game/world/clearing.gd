class_name Clearing
extends Node3D
## The place: a cart that pulled off a forest road for the evening, a camp fire before it, two logs to sit on, and the way through the mist.
## Everything stands where tools/art/place/layout.json says; build.py there turns it into place.glb (shapes) and camp.json (numbers).

## the two lanterns that throw light, and all four that hang there: evening/ lets you put them out
static var LAMPS: Array[Vector3] = _lamps()
static var LANTERNS: Array[Vector3] = LAMPS.slice(0, 2)

const SHOULDER := 0.30                                       # so near a cook gets to a trunk or a log
static var _camp := {}
static var _high: Array[PackedByteArray] = []                # tables: fine heights, fine water, coarse heights, coarse water
static var _near := {}                                       # squares of the land: the solid things in each
static var _may := PackedByteArray()                         # how far feet are from where they must not go
static var _wade := PackedByteArray()                        # the same for cooks, who go through deep water too
static var FIRE := _v(camp().fire)                           # the ground in the middle of the cooks' fire, under the tripod
static var CAMP := _v(camp().camp_fire)                      # and of the travelers' own, before the cart with the logs round it
var water: Water                                             # the stream and its pool, see world/water.gd
var night := Night.new()                                     # all light, see look/night.gd
static var plain := "plain" in OS.get_cmdline_user_args()     # the grey version: shapes and distances only


## the four under the cart's roof; the first two are on opposite corners
static func _lamps() -> Array[Vector3]:
	var f := ThinCart.flames()
	return [f[0], f[3], f[1], f[2]]


# ------------------------------------------------------------ what others may ask

## seats (at, high, face: turn round Y, stand: where one gets up to), path_in (from the road to the fire), road, road_half ... as in camp.json
static func camp() -> Dictionary:
	if _camp.is_empty():
		_camp = (load("res://assets/place/camp.json") as JSON).data
		for t: Dictionary in [_camp.ground, _camp.ground_wide]:
			_high.append(Marshalls.base64_to_raw(t.mm))
			_high.append(Marshalls.base64_to_raw(t.wet))
		_may = Marshalls.base64_to_raw(_camp.walk.d)
		_wade = Marshalls.base64_to_raw(_camp.wade.d)
		_sort_solids()
	return _camp


## what burns in the camp fire: x flames, y embers, both 0 to 1. The wood in it decides, see fire/fire.gd
static var fire := Vector2.ONE


## how strong the fire burns, 0 to 1. The soup takes its heat from here
static func fire_power() -> float:
	return clampf(maxf(fire.x, fire.y * 0.55), 0.3, 1.0) if fire != Vector2.ZERO else 0.0      # on a journey one has to light it first


## and how much light it gives
static func fire_glow() -> float:
	return 0.30 + 0.70 * fire.x if fire != Vector2.ZERO else 0.0


## how high the water stands at x and z, -INF where it is dry. The pool behind the cart and the pond are each the same height all over
static func water_at(p: Vector2) -> float:
	if VillageLand.has(p):                                  # behind the east gate another land begins, with tables of its own
		return VillageLand.water_at(p)
	var c := camp()
	var w: Dictionary = c.water
	if Vector2((p.x - w.pool[0]) / w.pool[2], (p.y - w.pool[1]) / w.pool[3]).length() <= 1.0:
		return w.level
	if _look(p, true) < 0.01:
		return -INF
	if p.x < -16.0 and p.distance_to(Vector2(c.pond.middle[0], c.pond.middle[1])) < 19.0:
		return c.pond.level
	var best := -INF
	var near: float = w.half + 0.3
	for i in w.line.size() - 1:
		var a := Vector2(w.line[i][0], w.line[i][1])
		if absf(a.x - p.x) > 2.0 or absf(a.y - p.y) > 2.0:
			continue
		var b := Vector2(w.line[i + 1][0], w.line[i + 1][1])
		var on := Geometry2D.get_closest_point_to_segment(p, a, b)
		if p.distance_to(on) < near:
			near = p.distance_to(on)
			best = lerpf(w.line[i][2], w.line[i + 1][2], a.distance_to(on) / maxf(a.distance_to(b), 0.001))
	return best


## how high things lie: x and z. On the water it is just under the surface, so what falls in floats
static func high(p: Vector2) -> float:
	if VillageLand.has(p):
		return VillageLand.high(p)
	return _look(p, false)


## how high feet stand: the same, but in the stream and at the pond's shore they go to the bottom
static func bed(p: Vector2) -> float:
	if VillageLand.has(p):
		return VillageLand.bed(p)
	return _look(p, false) - _look(p, true)


## out of the fine table round the camp, or the coarse one of the whole land
static func _look(p: Vector2, wet: bool) -> float:
	var t: Dictionary = camp().ground
	var from := 0
	if p.x < t.x + 0.5 or p.y < t.z + 0.5 or p.x > t.x + t.cell * t.wide - 0.8 or p.y > t.z + t.cell * t.long - 0.8:
		t = camp().ground_wide
		from = 2
	var u := clampf((p.x - t.x) / t.cell, 0.0, t.wide - 1.001)
	var w := clampf((p.y - t.z) / t.cell, 0.0, t.long - 1.001)
	var row := int(t.wide)
	var i := int(w) * row + int(u)
	var b: PackedByteArray = _high[from + int(wet)]
	var fu := fposmod(u, 1.0)
	if wet:
		return lerpf(lerpf(b[i], b[i + 1], fu), lerpf(b[i + row], b[i + row + 1], fu), fposmod(w, 1.0)) * 0.01
	return lerpf(lerpf(b.decode_s16(i * 2), b.decode_s16(i * 2 + 2), fu), lerpf(b.decode_s16((i + row) * 2), b.decode_s16((i + row) * 2 + 2), fu), fposmod(w, 1.0)) * 0.001


## the top of a log under these feet, if they are high enough to stand on it, or -INF
static func log_top(p: Vector2, feet: float) -> float:
	var best := VillageLand.deck(p, feet)                     # or the upper floor of a house
	for b: Variant in VillageLand.things(p, feet) if VillageLand.has(p) else camp().bars:
		if b is Vector4:                                       # a round one: a basin, a tub
			if b.w < INF and p.distance_to(Vector2(b.x, b.y)) < b.z + 0.09 and feet > b.w - STEP:
				best = maxf(best, b.w)
			continue
		var t := _along(b, p)
		var top := lerpf(b.a[1], b.b[1], t.x) + float(b.r)
		if t.y < b.r + 0.09 and feet > top - STEP:
			best = maxf(best, top)
	return best


## how far along a log this place is (0 to 1), and how far from its middle
static func _along(b: Dictionary, p: Vector2) -> Vector2:
	var from := Vector2(b.a[0], b.a[2])
	var way := Vector2(b.b[0], b.b[2]) - from
	var t := clampf((p - from).dot(way) / way.length_squared(), 0.0, 1.0)
	return Vector2(t, p.distance_to(from + way * t))


const STEP := 0.14                                           # so high a foot gets by itself


const CLIMB := 1.05                                          # and so high a cook climbs just by walking: every log, stone and stump. Hassan: "i should walk over anything"
const WAIST := 0.85                                          # no deeper does a cook go in. Hands and what they hold stay above the water
const RISE := 0.24                                           # so far before a log or a stone the way up begins. Nobody could stand nearer before, so nobody who stands at a log is lifted


## how high a cook gets from here by walking. Out of deep water one pulls oneself up
static func _reach(p: Vector2, feet: float) -> float:
	return (maxf(feet, water_at(p) - 0.45) if feet < high(p) - 0.3 else feet) + CLIMB


## how high a cook's feet stand here: on the ground, on the bottom of the water, or on the way over a log, a stone or a stump
static func ground_for(p: Vector2, feet: float) -> float:
	var ground := maxf(bed(p), VillageLand.deck(p, feet))
	var water_ := water_at(p) if ground < high(p) - 0.3 else -INF
	var best := maxf(ground, water_ - WAIST)
	var reach := _reach(p, feet)
	for r: Variant in _things(p, feet):
		var s := _slope(r, p)
		if s.x > 0.0 and s.y < reach:
			best = maxf(best, lerpf(ground, s.y, s.x))
	return best


## how far up one is here on something low (0 before it, 1 on top), and how high its top is
static func _slope(what: Variant, p: Vector2) -> Vector2:
	var d := 0.0
	var r := 0.0
	var top := 0.0
	if what is Vector4:
		r = what.z
		top = what.w
		d = p.distance_to(Vector2(what.x, what.y))
	else:
		var t := _along(what, p)
		r = what.r
		top = lerpf(what.a[1], what.b[1], t.x) + r
		d = t.y
	return Vector2(smoothstep(r + RISE, r * 0.75, d), top)


## how fast a cook gets on here, 1 is as fast as ever: slower in water, down to about half, and a little slower over logs
static func pace(p: Vector2, feet := -INF) -> float:
	var out := 1.0
	var ground := bed(p)
	if ground < high(p) - 0.02:
		out = lerpf(1.0, 0.52, clampf((water_at(p) - ground) / WAIST, 0.0, 1.0))
	for r: Variant in _things(p, feet):
		var s := _slope(r, p)
		if s.x > 0.0:
			out = minf(out, lerpf(1.0, 0.45, clampf((s.y - ground) / CLIMB, 0.0, 1.0)))
	return out


## how deep a cook stands in water here, 0 on dry ground
static func wet(p: Vector2, feet: float) -> float:
	return maxf(0.0, water_at(p) - feet)


## keeps a pair of feet (x and z) out of trunks, logs, deep water and the fire, and off the rocks. `feet`: how high they are, over a log they may pass.
## `afoot`: a cook, who wades through any water and climbs over whatever is not higher than CLIMB
static func room_for(to: Vector2, feet := -INF, afoot := false) -> Vector2:
	var c := camp()
	var q := _in_bounds(to, _wade if afoot else _may, feet)
	for turn in 2:
		q = _off(q, Vector2(FIRE.x, FIRE.z), ring_at(q) + 0.12)
		q = _off(q, Vector2(CAMP.x, CAMP.z), c.ring + 0.12)
		q = _off(q, Vector2(c.embers[0], c.embers[2]), 0.30)
		var near := _things(q, feet)
		var reach := _reach(q, feet) if afoot and not near.is_empty() else -INF
		for r: Variant in near:
			if r is Vector4:
				if r.w >= reach:
					q = _off(q, Vector2(r.x, r.y), r.z + SHOULDER)
				continue
			var b: Dictionary = r
			if maxf(feet + STEP, reach) > lerpf(b.a[1], b.b[1], _along(b, q).x) + float(b.r):
				continue
			var from := Vector2(b.a[0], b.a[2])
			var on := Geometry2D.get_closest_point_to_segment(q, from, Vector2(b.b[0], b.b[2]))
			q = _off(q, on, b.r + SHOULDER * 0.8)
	return q


## how far out the stones round the cooks' fire lie, on this side of it: towards the cart they are small and close, so that one stands right at the pot
static func ring_at(p: Vector2) -> float:
	var to := (p - Vector2(FIRE.x, FIRE.z)).normalized()
	return lerpf(camp().ring, camp().ring_cook, smoothstep(0.35, 0.75, to.y))


## the solid things near here
static func _things(p: Vector2, feet := -INF) -> Array:
	return VillageLand.things(p, feet) if VillageLand.has(p) else _near.get(Vector2i((p / HASH).floor()), [])


static func _off(q: Vector2, from: Vector2, r: float) -> Vector2:
	var d := q - from
	var l := d.length()
	return q if l >= r else from + (d / l if l > 0.001 else Vector2.UP) * r


const HASH := 3.0                                            # the land in squares: only the trunks of the one you stand in are asked


static func _sort_solids() -> void:
	for r: Array in _camp.circles:
		_file(Vector4(r[0], r[1], r[2], r[3] if r.size() > 3 else INF), Rect2(r[0], r[1], 0, 0).grow(r[2] + SHOULDER + 0.1))
	for b: Dictionary in _camp.bars:
		_file(b, Rect2(b.a[0], b.a[2], 0, 0).expand(Vector2(b.b[0], b.b[2])).grow(b.r + SHOULDER + 0.1))


static func _file(what: Variant, box: Rect2) -> void:
	for x in range(floori(box.position.x / HASH), floori(box.end.x / HASH) + 1):
		for y in range(floori(box.position.y / HASH), floori(box.end.y / HASH) + 1):
			if not _near.has(Vector2i(x, y)):
				_near[Vector2i(x, y)] = []
			_near[Vector2i(x, y)].append(what)


## metres to the next place where no one may walk (rock, bank, deep water, a gate), minus if it is one
static func room_at(p: Vector2, table := _may, feet := -INF) -> float:
	if VillageLand.has(p):
		return VillageLand.room_at(p, feet)
	var t: Dictionary = camp().walk
	var u := clampf((p.x - t.x) / t.cell, 0.0, t.wide - 1.001)
	var w := clampf((p.y - t.z) / t.cell, 0.0, t.long - 1.001)
	var row := int(t.wide)
	var i := int(w) * row + int(u)
	var fu := fposmod(u, 1.0)
	return lerpf(lerpf(table.decode_s8(i), table.decode_s8(i + 1), fu), lerpf(table.decode_s8(i + row), table.decode_s8(i + row + 1), fu), fposmod(w, 1.0)) * float(t.unit)


static func _in_bounds(p: Vector2, table: PackedByteArray, feet := -INF) -> Vector2:
	var q := p
	for turn in 6:
		var d := room_at(q, table, feet)
		if d >= 0.0:
			break
		var e := 0.2
		var up := Vector2(room_at(q + Vector2(e, 0), table, feet) - room_at(q - Vector2(e, 0), table, feet), room_at(q + Vector2(0, e), table, feet) - room_at(q - Vector2(0, e), table, feet))
		q += (up.normalized() if up.length() > 0.001 else (Vector2(0, 2) - q).normalized()) * (0.004 - d)
	return q


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


# ------------------------------------------------------------ building it

func _ready() -> void:
	_light()
	_cart()
	_forest()
	_fire()
	_solid()
	if VillageLand.there():
		var v := Village.new()
		v.night = night
		v.shapes = _shapes
		v.bark = _worn(Village.SPOT)
		v.leaves = _leafy("Leaves", Village.SPOT)
		add_child(v)
	if plain:
		StandIns.add(self, night)


func _light() -> void:
	night.lanterns = LANTERNS
	night.fire_at = FIRE
	night.camp_at = CAMP
	add_child(night)


func _cart() -> void:
	if plain:                                                # the grey version has a grey one, see stand_ins.gd
		return
	for m in ThinCart.look():                                # the wide one waits in assets/cart/cart.glb. Its shade is painted on the ground
		_seen_from(m, 0.0, MIST + 2.0)
		add_child(m)
		if m.name == "Lantern_Glow":
			night.burns(m.material_override, "glow", 1.6, 0)


## the four grounds and the forest's stony paths, see look/ground.gdshader. Everything else wears the pile of tiles, see look/land.gdshader
const GROUND := ["earth", "leaves", "moss", "mud", "path"]
const GREYS := {"path": 0.27, "earth": 0.24, "leaves": 0.21, "moss": 0.21, "mud": 0.40}
const GREY_PILE := [0.30, 0.42, 0.36, 0.25, 0.40, 0.10, 0.46, 0.38, 0.2]      # the grey version's bark, pale, stone, moss, mud, burned, log_end, wood, iron


static func _grey(how: float) -> Image:
	var i := Image.create(4, 4, false, Image.FORMAT_RGB8)
	i.fill(Color(how, how, how))
	return i


func _earth() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://look/ground.gdshader")
	for i in GROUND.size():
		m.set_shader_parameter("tile_" + "abcde"[i], ImageTexture.create_from_image(_grey(GREYS[GROUND[i]])) if plain else load("res://assets/scans/%s.png" % GROUND[i]))
	for t: Array in [["map", "map_at", camp().map], ["map_wide", "wide_at", camp().map_wide]]:
		m.set_shader_parameter(t[0], load("res://assets/place/%s.png" % t[0]))
		m.set_shader_parameter(t[1], Vector4(t[2][0], t[2][1], t[2][2], t[2][2]))
	if not plain:
		m.set_shader_parameter("wet", load("res://assets/place/wet.png"))
	night.lit(m)
	return m


func _worn(spot := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://look/land.gdshader")
	if plain:
		var pile := Texture2DArray.new()
		pile.create_from_images(GREY_PILE.map(_grey))
		m.set_shader_parameter("tiles", pile)
	else:
		m.set_shader_parameter("tiles", load("res://assets/place/tiles.png"))
	m.set_shader_parameter("worn", Color(1.55, 1.50, 1.42))      # by wheels and feet: the palest thing on the ground, so the road shows from the cart
	night.lit(m, spot)
	return m


func _leafy(kind: String, spot := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://look/leaf.gdshader")
	m.set_shader_parameter("tile_a", load("res://assets/place/%s.png" % ("reeds" if kind == "Reeds" else "leaves")))
	m.set_shader_parameter("sway", {"Leaves": 0.045, "Green": 0.02, "Reeds": 0.05}[kind])
	night.lit(m, spot)
	return m


var _shapes := {}                                            # the trees' shapes, the village behind the gate wears the same


## the land as tools/art/place/build.py joined it: Ground, Land, Near and Low in big squares (Near and Low are small things, only seen from nearby),
## the camp itself (Logs), and what moves or is wet on its own. NAME_L1, NAME_L2 ...: the same with fewer corners, for further away
func _forest() -> void:
	var place: Node = (load("res://assets/place/place.glb") as PackedScene).instantiate()
	var land := _worn()
	var earth := _earth()
	var low := _leafy("Green")
	var reeds := _leafy("Reeds")
	var shapes := _shapes
	var plainer := {}
	for n: Node3D in place.get_children():
		if String(n.name).get_slice("_L", 1).is_valid_int():
			(plainer.get_or_add(String(n.name).get_slice("_L", 0), []) as Array).append((n as MeshInstance3D).mesh)
	var fineness := Fineness.new()
	for n: Node3D in place.get_children():
		var kind := String(n.name)
		var first := kind.get_slice("_", 0)
		var mesh: Mesh = (n as MeshInstance3D).mesh
		if first in ["Tree", "Leaves", "Lamp"]:
			shapes[kind] = mesh
			continue
		if kind.get_slice("_L", 1).is_valid_int() or mesh.get_surface_count() == 0:
			continue
		if plain and first in ["Low", "Reeds"]:
			continue
		if kind == "Water" or kind == "Pond":
			if water == null:
				water = Water.new()
				water.dress(night, plain)
				_still(water)
			if kind == "Water":
				water.mesh = mesh
				continue
		var one := MeshInstance3D.new()
		one.mesh = mesh
		one.name = kind
		_still(one)
		var size := mesh.get_aabb().size
		var half := Vector2(size.x, size.z).length() * 0.5
		match first:
			"Pond":
				one.material_override = water.pond
				if not plain:
					for m: MeshInstance3D in water.mist(night, mesh):
						_still(m)
			"Ground":
				one.material_override = earth
				one.add_to_group("ground")
				_seen_from(one, 0.0, MIST + half)
			"Near", "Low":
				one.material_override = land if first == "Near" else low
				_seen_from(one, 0.0, (17.0 if first == "Near" else 20.0) + half)
			"Reeds":
				one.material_override = reeds
				_seen_from(one, 0.0, MIST + 12.0)
			_:                                               # gone in the mist too, once one stands at a gate
				one.material_override = land
				_seen_from(one, 0.0, MIST + half)
		if first == "Gate":
			_gate(one)
		if kind == "Jetty":
			var dry := MeshInstance3D.new()
			dry.mesh = Mirror.above(mesh, camp().pond.level)
			dry.material_override = one.material_override
			_still(dry)
			dry.layers = Mirror.LAYER
		elif _by_the_pond(kind, mesh):
			Mirror.shows(one)
		if plainer.has(kind) and not all_near:
			fineness.add(one, plainer[kind])
	place.free()
	add_child(fineness)
	_trees(shapes, land, null if plain else _leafy("Leaves"))
	for g: Dictionary in camp().gates:
		for l: Array in g.lamps:
			_lamp(shapes["Lamp_Glow"], _v(l), g.lamps.find(l))


var gates := {}                                              # "West" and "East": where the road leaves the land, see world/gate.gd


func _gate(n: MeshInstance3D) -> void:
	var parts := String(n.name).split("_")                          # Gate_West_L: the left leaf of the gate in the west. The posts are part of the land
	if not gates.has(parts[1]):
		gates[parts[1]] = Gate.new()
		gates[parts[1]].name = "Way_" + parts[1]
		gates[parts[1]].for_cooks = parts[1] == "East" and VillageLand.there()
		add_child(gates[parts[1]])
	var g: Dictionary = camp().gates.filter(func(d: Dictionary) -> bool: return d.name == parts[1])[0]
	remove_child(n)
	(gates[parts[1]] as Gate).hang(n, _v(g.hinges["LR".find(parts[2])]), _v(g.at), _v(g.out))


## the light in a gate's lantern, its iron is part of the land
func _lamp(glow: Mesh, at: Vector3, which: int) -> void:
	var n := MeshInstance3D.new()
	n.mesh = glow
	n.position = at
	var m := ShaderMaterial.new()
	m.shader = preload("res://look/lamp.gdshader")
	n.material_override = m
	night.burns(m, "glow", 1.0, which)
	night.lit(m)
	_still(n)
	_seen_from(n, 0.0, MIST)
	var gm := _halo(at + Vector3(0, -0.26, 0), 2.2, 0.20)
	gm.set_shader_parameter("gone", 32.0)
	night.burns(gm, "power", 0.20, which)
	_seen_from(get_child(-1), 0.0, 33.0)


const MIST := 40.0                                           # on the clearest day the air has closed here (`far` in look/hours.gd): what is further away is not drawn
static var all_near := false                                 # everything there at once and in its finest shape: for baking shadows


## `n` is only drawn while its middle is between so many metres from the eye
static func _seen_from(n: GeometryInstance3D, from: float, to: float) -> void:
	if all_near:
		return
	n.visibility_range_begin = from
	n.visibility_range_end = to
	if to >= MIST:
		n.set_meta("past", to - MIST)
		n.add_to_group("in_the_mist")


## what the mist of this hour has swallowed is not drawn: on a grey morning the forest ends sooner than at noon
var _far := MIST
var _pond := Rect2()                                         # where the pond is, and its shore
var trees := Trees.new()


func _process(_dt: float) -> void:
	if water:
		water.clear_up(float(night.now.get("mist", 0.0)))
	var far := minf(ceilf(float(night.now.get("far", MIST))), MIST)
	var eye := get_viewport().get_camera_3d()
	if eye and _pond.size == Vector2.ZERO:
		var rim: Array = camp().pond.outline
		_pond = Rect2(Vector2(rim[0][0], rim[0][1]), Vector2.ZERO)
		for p: Array in rim:
			_pond = _pond.expand(Vector2(p[0], p[1]))
		_pond = _pond.grow(8.0)
	trees.far = far + (9.0 if eye and _pond.has_point(Vector2(eye.global_position.x, eye.global_position.z)) else 2.0)      # over the pond one sees the sky, and trees that are nothing but mist still stand out against it
	if far == _far:
		return
	_far = far
	for n: GeometryInstance3D in get_tree().get_nodes_in_group("in_the_mist"):
		n.visibility_range_end = far + float(n.get_meta("past"))


static func _stands(t: Array) -> Transform3D:
	var lean: float = t[7] if t.size() > 7 else 0.0
	return Transform3D(Basis(Vector3.RIGHT, lean) * Basis(Vector3.UP, t[4]).scaled(Vector3.ONE * float(t[5])), Vector3(t[1], t[2] - 0.5 * sin(lean), t[3]))


## trees: [shape, x, y, z, turn, size, 1 if it is one of the camp's own and 2 if its bark is pale, how far it leans]
func _trees(shapes: Dictionary, bark: Material, leaves: Material) -> void:
	var all := []
	var rim: Array = camp().pond.outline
	var shore := []                                          # those one sees upside down in the pond: once more, in their plainest shape and only for the mirror
	for t: Array in camp().trees:
		all.append([int(t[0]), _stands(t), int(t[6] == 1), float(t[6] == 2)])
		if rim.any(func(p: Array) -> bool: return Vector2(t[1] - p[0], t[3] - p[1]).length() < 12.0):
			shore.append([clampi(int(t[0]), 0, 2), _stands(t), 0, 0.0])
	trees.name = "Trees"
	trees.far = MIST + 2.0
	trees.plant(all, shapes, bark, leaves, 2)
	add_child(trees)
	if all_near:
		trees.show_all()
		return
	trees.eye = func() -> Camera3D: return get_viewport().get_camera_3d()
	var below := Trees.new()
	below.name = "Trees_In_The_Pond"
	below.ends = [[0.0, 0.0, 0.0]]
	below.plant(shore, shapes, bark, leaves, Mirror.LAYER, "Far")
	below.eye = func() -> Camera3D: return water.mirror.eye if water and water.mirror.taken else null
	add_child(below)


## which pieces of the land one can see upside down in the pond
func _by_the_pond(kind: String, mesh: Mesh) -> bool:
	if not kind.get_slice("_", 0) in ["Ground", "Land", "Reeds"]:
		return false
	var box := mesh.get_aabb()
	var land := Rect2(box.position.x, box.position.z, box.size.x, box.size.z).grow(1.5)
	return (camp().pond.outline as Array).any(func(p: Array) -> bool: return land.has_point(Vector2(p[0], p[1])))


## things that never move: the fire lights them in their own shader, its lamp is only for hands, food and guests
func _still(n: GeometryInstance3D) -> void:
	n.layers = 2
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)


## the same thing many times
func _many(mesh: Mesh, m: Material, at: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = m
	_still(n)


func _fire() -> void:
	_flames(FIRE, "Fire")                                    # fire/ takes this one away and puts in what really burns
	_flames(CAMP, "Camp")
	# the second one is the mist round the whole camp: from the road it is a warm spot in a blue wood, but it never lies like a veil over the cooking
	for l in [[CAMP + Vector3(0, 0.55, 0), 4.6, 0.16], [FIRE + Vector3(0, 0.55, 0), 4.0, 0.12], [CAMP + Vector3(0, 1.3, 0), 15.0, 0.30, Vector2(6, 14)]] + LANTERNS.map(func(x: Vector3) -> Array: return [x, 1.3, 0.22]):
		var gm := _halo(l[0], l[1], l[2])
		if l.size() > 3:
			gm.set_shader_parameter("far", l[3])
		night.burns(gm, "power", l[2], -2 if Vector2(l[0].x - CAMP.x, l[0].z - CAMP.z).length() < 0.1 else LANTERNS.find(l[0]))


func _flames(at: Vector3, title: String) -> void:
	var bed := PlaneMesh.new()
	bed.size = Vector2(1.02, 1.02)
	var em := ShaderMaterial.new()
	em.shader = preload("res://look/ember.gdshader")
	em.set_shader_parameter("tile_a", load("res://assets/scans/ash.png"))
	var b := MeshInstance3D.new()
	b.mesh = bed
	b.material_override = em
	b.position = at + Vector3(0, 0.035, 0)
	b.name = title + "_Bed"
	_still(b)
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var fm := ShaderMaterial.new()
	fm.shader = preload("res://look/flame.gdshader")
	fm.set_shader_parameter("grit", load("res://assets/scans/stone.png"))
	# cards: place, width, height. A pot hangs 0.56 m up: the middle stays low, the ones round it lick up its sides
	var tongues := []
	for t in [[0.0, 0.0, 0.84, 0.52], [0.20, 0.13, 0.62, 0.66], [-0.21, 0.10, 0.60, 0.60], [0.04, -0.23, 0.64, 0.62]]:
		tongues.append(Transform3D(Basis.from_scale(Vector3(t[2], t[3], t[2])), at + Vector3(t[0], 0.05, t[1])))
	_many(q, fm, tongues)
	get_child(-1).name = title + "_Tongues"
	var sq := QuadMesh.new()
	sq.size = Vector2(0.018, 0.018)
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://look/spark.gdshader")
	sm.render_priority = 121
	var sparks := []
	for i in 14:
		sparks.append(Transform3D(Basis(), at + Vector3(0, 0.45, 0)))
	_many(sq, sm, sparks)
	get_child(-1).name = title + "_Sparks"
	(get_child(-1) as GeometryInstance3D).custom_aabb = AABB(at - Vector3(1.5, 0, 1.5), Vector3(3, 4, 3))
	night.lit(em)


## light in the damp air round a flame
func _halo(at: Vector3, wide: float, power: float) -> ShaderMaterial:
	var g := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	g.mesh = q
	var gm := ShaderMaterial.new()
	gm.shader = preload("res://look/glow.gdshader")
	gm.set_shader_parameter("power", power)
	gm.render_priority = 122
	g.material_override = gm
	g.scale = Vector3.ONE * wide
	g.position = at
	_still(g)
	return gm


# ------------------------------------------------------------ solid things: what is put down or dropped stays on them

func _solid() -> void:
	var pm := PhysicsMaterial.new()
	pm.friction = 0.8
	var bodies: Array[StaticBody3D] = []
	for n: String in ["Solid_Cart", "Solid", "Solid_Forest"]:      # the counter on its own: food lying on it only has a few boxes to do with
		var b := StaticBody3D.new()
		b.name = n
		b.collision_layer = 1
		b.collision_mask = 0
		b.physics_material_override = pm
		bodies.append(b)
	var put := func(s: Shape3D, at: Transform3D, to: StaticBody3D = bodies[1]) -> void:
		var c := CollisionShape3D.new()
		c.shape = s
		c.transform = at
		to.add_child(c)
	var box := func(at: Vector3, size: Vector3, to: StaticBody3D = bodies[0]) -> void:
		var s := BoxShape3D.new()
		s.size = size
		s.margin = 0.004
		put.call(s, Transform3D(Basis(), at), to)
	if Kitchen.TABLE.y < 0.72:
		ThinCart.solid(bodies[0], bodies[1])
	else:                                                    # only for checks written for the wide cart, see tests/on_table.gd
		box.call(Vector3(0, 0.94, 0), Vector3(3.44, 0.12, 1.476))
		box.call(Vector3(0, 0.6, 0), Vector3(3.0, 0.56, 1.0))
		for x in [-1.52, 1.52]:
			for z in [-0.63, 0.63]:
				box.call(Vector3(x, 1.7, z), Vector3(0.118, 1.4, 0.118))
	box.call(Vector3(-8, -3.0, 2), Vector3(110, 1.0, 90), bodies[1])         # nothing falls out of the world
	# the ground itself, wherever one can walk and a little further
	var skin := PackedVector3Array()
	for g: MeshInstance3D in get_tree().get_nodes_in_group("ground"):
		var a := g.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in range(0, ix.size(), 3):
			var mid := (v[ix[i]] + v[ix[i + 1]] + v[ix[i + 2]]) / 3.0
			if room_at(Vector2(mid.x, mid.z)) > -2.6:
				for k in 3:                                  # the tops of the paving stones and the water carry, not the earth under them
					var c := v[ix[i + k]]
					skin.append(Vector3(c.x, maxf(c.y, high(Vector2(c.x, c.z))), c.z))
	var earth := ConcavePolygonShape3D.new()
	earth.set_faces(skin)
	put.call(earth, Transform3D())
	for r: Array in camp().circles:
		var s := CylinderShape3D.new()
		s.radius = r[2]
		s.height = 6.0 if r[2] > 0.5 else 1.1
		put.call(s, Transform3D(Basis(), Vector3(r[0], high(Vector2(r[0], r[1])) + (2.6 if r[2] > 0.5 else 0.2), r[1])), bodies[1] if Vector2(r[0], r[1] - 4.0).length() < 14.0 else bodies[2])
	for l: Dictionary in camp().bars:
		var from := _v(l.a)
		var to := _v(l.b)
		var s := CylinderShape3D.new()
		s.radius = l.r
		s.height = from.distance_to(to)
		put.call(s, Transform3D(Basis(Quaternion(Vector3.UP, (to - from).normalized())), (from + to) * 0.5))
	var j: Dictionary = camp().jetty
	var foot := Vector2(j.from[0], j.from[1])
	var tip := Vector2(j.to[0], j.to[1])
	var deck := BoxShape3D.new()
	deck.size = Vector3(foot.distance_to(tip), 0.10, j.width)
	put.call(deck, Transform3D(Basis(Vector3.UP, -(tip - foot).angle()), Vector3((foot.x + tip.x) / 2, j.top - 0.05, (foot.y + tip.y) / 2)), bodies[2])
	var ring := CylinderShape3D.new()
	ring.radius = float(camp().ring) - 0.05
	ring.height = 0.34
	put.call(ring, Transform3D(Basis(), CAMP))
	var close := CylinderShape3D.new()                       # the cooks' is smaller on one side: a round one, and what stands out further behind it
	close.radius = float(camp().ring_cook) - 0.03
	close.height = 0.30
	put.call(close, Transform3D(Basis(), FIRE))
	var far := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	for i in 13:
		var a := lerpf(-0.42, PI + 0.42, i / 12.0)
		for y: float in [-0.1, 0.17]:
			pts.append(Vector3(cos(a), 0, -sin(a)) * ring.radius + Vector3.UP * y)
	far.points = pts
	put.call(far, Transform3D(Basis(), FIRE))
	for b in bodies:
		add_child(b)
