class_name Village
extends Node3D
## The first village: one street that climbs from a roofed bridge to the gear maker, houses that wear their straw like hoods. Behind the camp's east gate,
## in the same world. Everything stands where tools/art/village/layout.json says; build.py there makes village.glb (shapes) and village.json (numbers).

const GREYS := [0.36, 0.50, 0.34, 0.27, 0.17, 0.38, 0.25, 0.19, 0.13, 0.30, 0.46, 0.60, 0.22, 0.27, 0.42, 0.42, 0.25, 0.25, 0.38, 0.30, 0.50, 0.34, 0.40, 0.22, 0.26, 0.42]      # TILES in tools/art/village/shapes.py
## where its own pictures of the sun's shade lie, see look/sun.gd and tests/bake_sun.gd
static var SPOT := {middle = Vector3(119.0, 0.0, 53.0), reach = Vector2(60.0, 45.0), tall = 17.0, dots = Vector2i(896, 896), map = "res://assets/village/sun.png", crowns = "res://assets/village/crowns.png", crowns_at = Vector4(6.0, -44.0, 200.0, 200.0)}
const FROM := {"Ground": [16.0, 48.0], "Crowns": [15.0, 38.0], "": [18.0, 46.0]}     # metres: from there on a piece wears its plainer shape, and then its plainest (world/fineness.gd)
const FROM_WEAK := {"Ground": [9.0, 30.0], "Crowns": [9.0, 24.0], "Things": [5.0, 15.0], "": [6.0, 21.0]}
const TREES_WEAK := [[6.0, 11.0, 21.0], [6.0, 11.0, 21.0]]      # world/trees.gd: ends
const TREES_INDOORS := [[1.0, 4.0, 11.0], [1.0, 4.0, 11.0]]
static var weak := OS.has_feature("mobile") or OS.has_environment("PHONE")      # a phone: everything sooner in its plainer shape


## the shape called so in a model, or its plainer one NAME_Weak on a weak phone (tools/shops/make.py: add)
static func shape(model: Node, called: String) -> Mesh:
	var n := model.get_node_or_null(called + "_Weak") as MeshInstance3D if weak else null
	return (n if n else model.get_node(called) as MeshInstance3D).mesh


const PAINTS := {"close": [64, 2, 0.17, 4.4, 0.0, 0.85], "": [96, 2, 0.34, 13.0, 0.0, 1.0], "far": [80, 2, 1.05, 34.0, 22.0, 2.0]}      # the grass at one's feet, before the eye and further off: plants along a side, cards of each, metres between them, how far ahead its middle lies, where it begins, how broad
const PAINTS_PHONE := {"": [60, 1, 0.42, 10.5, 0.0, 1.25], "far": [56, 1, 1.35, 32.0, 19.0, 2.4]}
const GREEN := 46.0                                          # metres: further away than this no bush and no climbing rose is drawn
const LENS := 360.0                                          # so far the eye reaches in open land
static var grey := false                                     # GREY=1 in front of a test: only the shapes
var night: Night
var shapes := {}                                             # the camp's trees
var shops := {}                                              # name -> its inside, from game/shops/
var bark: Material                                           # and what they wear
var leaves: Material
var trees := Trees.new()
var doors := VillageDoors.new()
var own := {}                                                # name -> what a building brings itself, from game/village/<name>/<name>.gd
var _paint := ShaderMaterial.new()
var _grass := ShaderMaterial.new()
var _land := ShaderMaterial.new()                            # the ground and the hills
var _crown := ShaderMaterial.new()
var _green := ShaderMaterial.new()                           # what grows on walls and in beds: cards with assets/village/plants.png
var _water := ShaderMaterial.new()                           # the brook runs like the stream in the camp
var _glass := ShaderMaterial.new()                           # all windows
var _lids := {}                                              # name of a shop -> [the lid of its hatch, its ropes, where it hangs, how wide, how long]
var _pieces := []                                            # [a piece, its box, all corners of a hill, no further than this]: what the mist has swallowed is not drawn
var _plugs := {}                                             # name of a shop -> what one sees in its doors while its inside is not drawn
var _carpet := []
var _parts := 0
var _far := 0.0
var _stood := Vector3.INF
var _fine := Fineness.new()
var _folk := []


func _ready() -> void:
	name = "Village"
	_paint.shader = preload("res://village/village.gdshader")
	_grass.shader = preload("res://village/grass.gdshader")
	_land.shader = preload("res://village/land.gdshader")
	_grass.render_priority = 101                             # over the ink
	if grey or OS.has_environment("GREY"):
		var pile := Texture2DArray.new()
		pile.create_from_images(GREYS.map(Clearing._grey))
		_tiles(pile)
	else:
		_tiles(load("res://assets/village/tiles.png"))
	night.lit(_paint, SPOT)
	night.lit(_grass, SPOT)
	_green.shader = preload("res://village/plant.gdshader")
	_green.set_shader_parameter("sheet", load("res://assets/village/plants.png"))
	_green.render_priority = 102
	night.lit(_green, SPOT)
	_crown.shader = _green.shader                            # crowns, hedges, ears of wheat, reeds
	_crown.set_shader_parameter("sheet", load("res://assets/village/crown.png"))
	_crown.render_priority = 102
	night.lit(_crown, SPOT)
	night.lit(_land, SPOT)
	_carpets()
	_water.shader = preload("res://look/stream.gdshader")
	_water.set_shader_parameter("bed", load("res://assets/scans/stone.png"))
	_water.set_shader_parameter("grit", load("res://assets/scans/moss.png"))
	_water.set_shader_parameter("lamps", PackedVector3Array([Vector3(63.6, 4.5, 54.7), Vector3(79.6, 4.0, 56.8)]))      # the bridge's lantern and the first one of the street
	var still := PackedVector4Array()
	still.resize(8)
	_water.set_shader_parameter("rings", still)
	night.lit(_water, SPOT)
	_glass.shader = preload("res://village/glass.gdshader")
	_glass.render_priority = 103                             # over the ink of what stands behind it
	night.lit(_glass, SPOT)
	var place: Node = (load("res://assets/village/village.glb") as PackedScene).instantiate()
	var skin := PackedVector3Array()
	_insides()
	_people()
	var plainer := {}
	var leaves_ := {}
	for n: MeshInstance3D in place.get_children():
		if String(n.name).get_slice("_L", 1).is_valid_int():
			(plainer.get_or_add(String(n.name).get_slice("_L", 0), []) as Array).append(n.mesh)
	var close := {}                                               # a weak phone's own shapes of what stands close by
	for n: MeshInstance3D in place.get_children():
		if String(n.name).ends_with("_Weak"):
			if weak:
				close[String(n.name).trim_suffix("_Weak")] = n.mesh
			place.remove_child(n)
			n.queue_free()
	for n: MeshInstance3D in place.get_children():
		var first := String(n.name).get_slice("_", 0)
		if first == "Floor":                                      # only to stand and lie on
			skin.append_array(n.mesh.get_faces())
			continue
		if String(n.name).get_slice("_L", 1).is_valid_int():
			continue
		var one := MeshInstance3D.new()
		one.name = n.name
		one.mesh = close.get(String(n.name), n.mesh)
		one.material_override = {Tufts = _grass, Plants = _green, Crowns = _crown, Brook = _water, Glass = _glass, Ground = _land, Hills = _land}.get(first, _paint)
		one.layers = 2
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(one)
		if first == "Leaf":                                       # doors.gd hangs them
			leaves_[String(n.name)] = n.mesh
			one.queue_free()
			continue
		if first == "Flap":
			_lid(String(n.name).get_slice("_", 1), one)
			continue
		if first == "Plug":
			_plugs[String(n.name).get_slice("_", 1)] = one
			continue
		_pieces.append([one, one.transform * n.mesh.get_aabb(), n.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] if first == "Hills" else PackedVector3Array(), {Tufts = TALL, Plants = GREEN * Fineness.reach}.get(first, INF)])
		if plainer.has(String(n.name)) and not Clearing.all_near:
			_fine.add(one, plainer[String(n.name)], (FROM_WEAK if weak else FROM).get(first, (FROM_WEAK if weak else FROM)[""]))
		if first not in ["Brook", "Glass", "Hills", "Tufts", "Plants", "Crowns"]:
			skin.append_array(n.mesh.get_faces())
	add_child(_fine)
	_smokes()
	doors.hang(VillageLand.info(), leaves_, _paint)
	add_child(doors)
	_own()
	add_child(preload("res://village/sounds.gd").new())
	life = VillageLife.new()
	add_child(life)
	life.lit(night)
	place.free()
	_solid(skin)
	_trees()
	if not Clearing.all_near:
		get_tree().node_added.connect(_not_from_afar)


var life: VillageLife
var _smoke := ShaderMaterial.new()
const PUFFS := 18
## hour: how many hearths burn, straight lines in between. The bread oven never goes out
const COOKING := [[0.0, 0.18], [4.8, 0.10], [6.3, 1.0], [8.5, 0.55], [11.0, 0.45], [12.2, 0.9], [14.0, 0.4], [16.5, 0.6], [18.2, 1.0], [21.0, 0.8], [23.0, 0.3], [24.0, 0.18]]


func _smokes() -> void:
	var all: Array = VillageLand.info().smoke
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = true
	m.mesh = QuadMesh.new()
	m.instance_count = all.size() * PUFFS
	var box := AABB(Vector3(all[0][0], all[0][1], all[0][2]), Vector3.ZERO)
	for i in all.size():
		var at := Vector3(all[i][0], all[i][1], all[i][2])
		box = box.expand(at)
		for k in PUFFS:
			m.set_instance_transform(i * PUFFS + k, Transform3D(Basis(), at))
			m.set_instance_custom_data(i * PUFFS + k, Color(fposmod(float(k) / PUFFS + 0.137 * i, 1.0), all[i][3], float(all[i][3] >= 1.0), 0.0))
	var one := MultiMeshInstance3D.new()
	one.name = "Smoke"
	one.multimesh = m
	_smoke.shader = preload("res://village/smoke.gdshader")
	_smoke.set_shader_parameter("grit", load("res://assets/scans/ash.png"))
	_smoke.render_priority = 119                             # over the ink
	night.lit(_smoke, SPOT)
	one.material_override = _smoke
	one.layers = 2
	one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	one.custom_aabb = box.grow(7.0)
	add_child(one)
	_pieces.append([one, box, PackedVector3Array(), INF])


## The lid of a shop's hatch: pushed up it is a roof for whoever stands at the counter, and two ropes hold it. In the evening it comes down
func _lid(shop: String, lid: MeshInstance3D) -> void:
	var f: Dictionary = VillageLand.info().flaps[shop]
	var at := Transform3D(Basis(Vector3.UP, deg_to_rad(f.turn)), Vector3(f.at[0], f.at[1], f.at[2]))
	var ropes := MeshInstance3D.new()
	var m := ImmediateMesh.new()
	m.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-0.5, 0.5]:
		for i in 3:
			var a := Vector3(side * f.wide + 0.011 * cos(i * TAU / 3.0), 0.011 * sin(i * TAU / 3.0), 0.0)
			var b := Vector3(side * f.wide + 0.011 * cos((i + 1) * TAU / 3.0), 0.011 * sin((i + 1) * TAU / 3.0), 0.0)
			for p: Vector3 in [a, a + Vector3.BACK, b + Vector3.BACK, a, b + Vector3.BACK, b]:
				m.surface_set_color(Color(0.8, 0.0, 0.0, 0.0))
				m.surface_set_normal(Vector3(cos((i + 0.5) * TAU / 3.0), sin((i + 0.5) * TAU / 3.0), 0.0))
				m.surface_set_uv(Vector2(p.x, p.z * 0.4))
				m.surface_set_uv2(Vector2(10.0 * 33.0, 13.0 + 16.0 * 10.0))      # brown cloth, packed as in shapes.py
				m.surface_add_vertex(p)
	m.surface_end()
	ropes.mesh = m
	ropes.material_override = _paint
	ropes.layers = 2
	ropes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ropes)
	_lids[shop] = [lid, ropes, at, f.long]
	var box := AABB(at.origin, Vector3.ZERO).grow(f.long + 0.5)
	_pieces.append([lid, box, PackedVector3Array(), INF])
	_pieces.append([ropes, box, PackedVector3Array(), 30.0])
	_open(shop, 1.0)


const UP := 1.78                                             # radians: so far a lid is pushed up
const HOOK := Vector3(0.0, 0.62, 0.02)                       # from its hinge to where the ropes are tied to the wall


func _open(shop: String, how: float) -> void:
	var l: Array = _lids[shop]
	var at: Transform3D = l[2]
	(l[0] as Node3D).transform = at * Transform3D(Basis(Vector3.RIGHT, -UP * how), Vector3.ZERO)
	var tip := Basis(Vector3.RIGHT, -UP * how) * Vector3(0.0, -l[3], 0.075)
	var way := HOOK - tip
	(l[1] as Node3D).transform = at * Transform3D(Basis(Vector3.RIGHT, Vector3.RIGHT.cross(-way.normalized()).normalized() * -1.0, way), tip)


func _tiles(pile: TextureLayered) -> void:
	_paint.set_shader_parameter("tiles", pile)
	_grass.set_shader_parameter("tiles", pile)
	_land.set_shader_parameter("tiles", pile)


## the grass, the wheat and the flowers: two meshes of cards that always lie before the eye. What stands where they read from the pictures of tools/art/village/fields.py
func _carpets() -> void:
	const DIR := "res://assets/village/%s.png"
	var info := VillageLand.info()
	var g: Dictionary = info.grows
	var t: Dictionary = info.ground
	var mm: PackedByteArray = Marshalls.base64_to_raw(t.mm)
	var rows := PackedFloat32Array()
	rows.resize(int(t.wide * t.long))
	for i in rows.size():
		rows[i] = mm.decode_s16(i * 2) * 0.001
	var high := Image.create_from_data(t.wide, t.long, false, Image.FORMAT_RF, rows.to_byte_array())
	high.convert(Image.FORMAT_RH)
	var v4 := func(a: Array) -> PackedVector4Array: return PackedVector4Array(a.map(func(q: Array) -> Vector4: return Vector4(q[0], q[1], q[2], q[3])))
	var v3 := func(a: Array) -> PackedVector3Array: return PackedVector3Array(a.map(func(q: Array) -> Vector3: return Vector3(q[0], q[1], q[2])))
	var says := {near_map = load(DIR % "fields"), near_soft = load(DIR % "fields"), far_map = load(DIR % "fields_far"), far_soft = load(DIR % "fields_far"), glow = load(DIR % "glow"), gusts = load(DIR % "gusts"),
			sheet = load(DIR % "stand"), high = ImageTexture.create_from_image(high), near_at = Vector3(t.x, t.z, 1.0 / t.cell), far_at = Vector3(g.far[0], g.far[1], 512.0 / g.far[2]),
			afar = v3.call(g.afar), stand = v4.call(g.stand), looks = v4.call(g.looks), hue = v3.call(g.hue)}
	for k: String in says:
		_land.set_shader_parameter(k, says[k])
	var how: Dictionary = PAINTS_PHONE if weak else PAINTS
	for n: String in how:
		var m := ShaderMaterial.new()
		m.shader = preload("res://village/carpet.gdshader")
		m.render_priority = 101                                  # over the ink
		for k: String in says:
			m.set_shader_parameter(k, says[k])
		var p: Array = how[n]
		for k: Array in [["many", float(p[0])], ["gap", p[2]], ["ahead", p[3]], ["from", p[4]], ["broad", p[5]]]:
			m.set_shader_parameter(k[0], k[1])
		night.lit(m, SPOT)
		var one := MeshInstance3D.new()
		one.name = "Carpet_" + (n if n else "near")
		one.mesh = _cards(p[0], p[1])
		one.material_override = m
		one.layers = 2
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(one)
		_carpet.append(one)


static func _cards(many: int, sheets: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var t := PackedInt32Array()
	for j in many:
		for i in many:
			for s in sheets:
				var k := v.size()
				for c: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 1)]:
					v.append(Vector3(c.x, c.y, s))
					uv.append(Vector2(c.x * 0.5 + 0.5, c.y))
					uv2.append(Vector2(i, j))
				for o: int in [0, 1, 2, 0, 2, 3]:
					t.append(k + o)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.custom_aabb = AABB(Vector3(-2100, -1000, -2100), Vector3(4200, 2200, 4200))
	return m


## what a building has of its own: things that move, burn or live. game/village/<name>/<name>.gd extends Node3D, its zero is the building's own. `lit(night)` is called
## once if it is there, to give its paints their light; `about` gets the building's entry in village.json if it is there
func _own() -> void:
	var all: Array = VillageLand.info().houses.duplicate()
	var o: Dictionary = VillageLand.info().get("oven_at", {})
	if o:
		all.append(o)
	for n: String in ["bridges"]:                               # these two stand in the world's own frame
		all.append({name = n, at = [0.0, 0.0, 0.0], turn = 0.0})
	for h: Dictionary in all:
		var file := "res://village/%s/%s.gd" % [h.name, h.name]
		if not ResourceLoader.exists(file):
			continue
		var one: Node3D = load(file).new()
		one.name = "Own_" + String(h.name)
		one.transform = VillageLand.house(h)
		if "about" in one:
			one.about = h
		add_child(one)
		if one.has_method("lit"):
			one.lit(night)
		own[h.name] = one


## the insides hang in their houses. Only the ones nearby are there to see: they are small and full
func _insides() -> void:
	const FROM := "res://shops/shops.gd"
	if not ResourceLoader.exists(FROM):
		return
	for h: Dictionary in VillageLand.info().houses:
		if ResourceLoader.exists("res://shops/%s.glb" % h.name):
			var one: Node3D = load(FROM).make(h.name)
			one.transform = VillageLand.house(h)
			add_child(one)
			one.lit(night)
			shops[h.name] = one


## grey figures for size, until the people of game/villagers/ live here
func _people() -> void:
	if ResourceLoader.exists("res://villagers/villagers.gd"):
		return
	var s := StandIns.new()
	s.name = "Grey_People"
	s._grey.shader = preload("res://look/scan.gdshader")
	for t in 3:
		s._grey.set_shader_parameter("tile_" + "abc"[t], ImageTexture.create_from_image(Clearing._grey(0.27)))
	night.lit(s._grey, SPOT)
	add_child(s)
	var v := VillageLand.info()
	for h: Dictionary in v.houses:
		if h.get("shop", false) and not ResourceLoader.exists("res://market/market.gd"):      # there the real keepers stand
			var at := VillageLand.house(h) * Vector3(h.keeper[0], 0, h.keeper[1])
			s._body(at, deg_to_rad(h.turn + h.keeper[2]), 0.0)
	for seat: Dictionary in v.seats:
		s._body(Vector3(seat.at[0], seat.at[1], seat.at[2]), seat.face, seat.high)
	for d: String in ["washer", "bees"]:
		var at: Array = v.doors[d].at
		s._body(Vector3(at[0], at[1], at[2]), v.doors[d].face + PI, 0.0)
	for l: String in v.loops:                                # one on each loop; two of them are children
		var a := Vector3(v.loops[l][2][0], v.loops[l][2][1], v.loops[l][2][2])
		var b := Vector3(v.loops[l][3][0], v.loops[l][3][1], v.loops[l][3][2])
		s._body(a, atan2(b.x - a.x, b.z - a.z), 0.0)
		if l == v.loops.keys()[0]:
			for k in 2:
				s._body(a.lerp(b, 0.35 + 0.25 * k) + Vector3(0.3 * k, 0, 0.4), atan2(b.x - a.x, b.z - a.z), 0.0)
				(s.get_child(-1) as Node3D).scale = Vector3.ONE * 0.62


const TALL := 15.0                                           # metres: so near a square of tall grass is drawn, further away its blades are thinner than a dot
const SEEN := 28.0                                           # metres: so near a shop's inside is there to see
var _look := 0.0


## how the rims of leaves and grass are drawn depends on the picture that was chosen, see rim.gdshaderinc
func _rims() -> void:
	_parts = PixelView.parts
	var paints: Array = [_green, _crown] + _carpet.map(func(one: MeshInstance3D) -> Material: return one.material_override)
	for i in paints.size():
		var m: ShaderMaterial = paints[i]
		m.set_shader_parameter("parts", float(_parts))
		m.set_shader_parameter("rim", Vector2(0.12, 0.62) if _parts > 1 else Vector2(0.35, 0.49))
		m.set_shader_parameter("soft", (0.4 if weak else 1.5 if _parts > 1 else 1.2) * (1.0 if i < 2 else 0.8))      # grass less than leaves


func _process(dt: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if Clearing.all_near or eye == null:
		return
	eye.far = lerpf(70.0, LENS, Night.open)
	var far: float = night.now.get("far", Clearing.MIST) * (1.0 + Night.FURTHER.y * Night.open) + 1.0
	if absf(far - _far) > 0.5:
		_far = far
		trees.far = far + 2.0
		for g: Variant in _folk:                             # what belongs to the people of the village: from inside the wood nobody sees it
			if is_instance_valid(g):
				g.visibility_range_end = 100.0 if Night.open > 0.0 else Clearing.MIST + 2.0
	if _parts != PixelView.parts:
		_rims()
	_look -= dt
	var at := eye.global_position
	if _look > 0.0 and at.distance_squared_to(_stood) < 0.25:
		return
	_look = 0.25
	_stood = at
	_hours()
	if weak:
		var home := VillageLand.indoors(at)
		_fine.haste = 2.6 if home else 1.0
		trees.ends = TREES_INDOORS if home else TREES_WEAK
	for c: Node3D in _carpet:
		c.visible = at.x > 4.0
	var gaps := _gaps(at)
	for p: Array in _pieces:                                 # asked is the nearest edge
		var box: AABB = p[1]
		if gaps and not gaps.any(func(g: Array) -> bool: return g.all(func(side: Plane) -> bool: return not side.is_point_over(box.get_support(-side.normal)))):
			(p[0] as Node3D).visible = false                 # there is a wall before it
			continue
		(p[0] as Node3D).visible = at.distance_to(at.clamp(box.position, box.end)) < minf(far + 2.0, p[3]) and (Night.open > 0.0 or p[2].is_empty() or _nears(p[2], at, far + 2.0))
	for n: String in shops:
		var one: Node3D = shops[n]
		var way := at.distance_to(one.global_position)
		one.visible = way < (SEEN * 0.46 if weak else SEEN) + (2.0 if one.visible else 0.0) and sees_into(VillageLand.about(n), at)
		if _plugs.has(n):
			_plugs[n].visible = not one.visible and way < far + 8.0


## What somebody inside a shop sees of the village: for each opening the four sides of what lies behind it, seen from this eye. Empty: everything counts,
## because the eye is outside, or stands in an opening, or in a home, where windows are not written down
func _gaps(eye: Vector3) -> Array:
	for n: String in shops:
		var h := VillageLand.about(n)
		var there := VillageLand.house(h)
		var q := there.affine_inverse() * eye
		var half := Vector2(h.inside[0], h.inside[1]) * 0.5
		if absf(q.x) > half.x or absf(q.z) > half.y or q.y < 0.0 or q.y > 5.5:
			continue
		var all := []
		for o: Dictionary in h.openings:
			var front: bool = o.side in ["front", "back"]
			var turn := 1.0 if o.side in ["front", "right"] else -1.0
			var wall: float = ((half.y if front else half.x) + h.wall * 0.5) * turn
			if absf(wall - (q.z if front else q.x)) < 1.3 and (q.x if front else q.z) > o.from - 1.5 and (q.x if front else q.z) < o.to + 1.5:
				return []
			var ends := []                                   # wider than the hole by as much as one walks until somebody asks again
			for c: Vector2 in [Vector2(o.from - 0.7, o.low - 0.7), Vector2(o.to + 0.7, o.low - 0.7), Vector2(o.to + 0.7, o.high + 0.7), Vector2(o.from - 0.7, o.high + 0.7)]:
				ends.append(there * (Vector3(c.x, c.y, wall) if front else Vector3(wall, c.y, c.x)))
			var middle: Vector3 = (ends[0] + ends[2]) * 0.5
			var sides := []
			for i in 4:
				var side := Plane(eye, ends[i], ends[(i + 1) % 4])
				sides.append(-side if side.is_point_over(middle) else side)
			all.append(sides)
		return all
	return []


## whether somebody whose eye is there can look into this house: through one of its openings, or from inside. Behind it, its whole inside need not be drawn
static func sees_into(h: Dictionary, eye: Vector3) -> bool:
	var q := VillageLand.house(h).affine_inverse() * eye
	var wall: float = h.wall
	var half := Vector2(h.inside[0], h.inside[1]) * 0.5
	if absf(q.x) < half.x + wall and absf(q.z) < half.y + wall and q.y > -1.5:
		return true
	for o: Dictionary in h.openings:
		var out: float = {front = q.z - half.y, back = -q.z - half.y, right = q.x - half.x, left = -q.x - half.x}[o.side]
		var along: float = q.x if o.side in ["front", "back"] else q.z
		var beside := maxf(0.0, maxf(o.from - along, along - o.to))      # a thick wall lets nobody look in from the side
		if out > 0.0 and beside * wall < (out + 0.3) * (o.to - o.from) * 1.2:
			return true
	return false


## A home keeps its door shut until somebody comes, so its inside is only there for who stands before it. `there`: it is to see already
static func sees_home(h: Dictionary, eye: Vector3, there := false) -> bool:
	if h.is_empty():                                         # alone, in its own test
		return eye.length() < 26.0
	var q := VillageLand.house(h).affine_inverse() * eye
	var off := Vector2(maxf(absf(q.x) - h.inside[0] * 0.5 - h.wall, 0.0), maxf(absf(q.z) - h.inside[1] * 0.5 - h.wall, 0.0)).length()
	return off < (6.0 if weak else 9.0) + (1.5 if there else 0.0)


## what the hour does: the lids of the shops go up and down, and late at night people blow out their light
var _was_open := {}


func _hours() -> void:
	var h := Day.hour
	for shop: String in _lids:
		var how := Market.hours_at(h)
		if not is_equal_approx(how, _was_open.get(shop, 1.0)):
			var was: float = _was_open.get(shop, 1.0)
			_was_open[shop] = how
			_open(shop, how)
			if (was < 0.02) != (how < 0.02):                 # it begins to open, or it has just come down
				Sfx.play("creak" if how > was else "wood", (_lids[shop][2] as Transform3D).origin, 0.6)
	for i in COOKING.size() - 1:
		if h >= COOKING[i][0] and h <= COOKING[i + 1][0]:
			_smoke.set_shader_parameter("hearths", remap(h, COOKING[i][0], COOKING[i + 1][0], COOKING[i][1], COOKING[i + 1][1]))
	_paint.set_shader_parameter("rooms", maxf(smoothstep(23.6, 23.2, h) * float(h > 12.0), smoothstep(4.6, 5.0, h) * float(h < 12.0)))
	_glass.set_shader_parameter("rooms", maxf(smoothstep(23.6, 23.2, h) * float(h > 12.0), smoothstep(4.6, 5.0, h) * float(h < 12.0)))


## a square of the hills is so wide that its box reaches over the cart: in the wood, where one doesn't see far, its corners are asked
const HALF := 15.0                                           # metres: no point of it is further from its nearest corner than this


func _nears(corners: PackedVector3Array, at: Vector3, far: float) -> bool:
	for p in corners:
		if p.distance_squared_to(at) < far * far + HALF * HALF:
			return true
	return false


## From out here one sees far, but nobody needs to draw the kitchen for it: the wood stands before it. What comes into the game later than the land
## is small, and is only drawn from nearby; the people of the village a little further
func _not_from_afar(n: Node) -> void:
	var g := n as GeometryInstance3D
	if g and g.visibility_range_end == 0.0 and g.get_viewport() == get_viewport() and g.extra_cull_margin < 100.0 and not is_ancestor_of(g):
		g.visibility_range_end = Clearing.MIST + 2.0
		if String(g.get_path()).contains("/Villagers/"):
			_folk.append(g)
			_far = 0.0


func _solid(skin: PackedVector3Array) -> void:
	var b := StaticBody3D.new()
	b.name = "Solid_Village"
	b.collision_layer = 1
	b.collision_mask = 0
	var s := ConcavePolygonShape3D.new()
	s.set_faces(skin)
	s.backface_collision = true                                # the shops' walls have their inner side from game/shops/
	var c := CollisionShape3D.new()
	c.shape = s
	b.add_child(c)
	add_child(b)


func _trees() -> void:
	var all := []
	for t: Array in VillageLand.info().trees:
		all.append([int(t[0]), Clearing._stands(t), 0, 0.0])
	trees.name = "Trees"
	add_child(trees)
	trees.plant(all, shapes, bark, leaves, 2)
	if Clearing.all_near:
		trees.show_all()
		return
	trees.eye = func() -> Camera3D: return get_viewport().get_camera_3d()
