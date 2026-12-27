class_name Village
extends Node3D
## The first village: one street that climbs from a roofed bridge to the gear maker, houses that wear their straw like hoods. Behind the camp's east gate,
## in the same world. Everything stands where tools/art/village/layout.json says; build.py there makes village.glb (shapes) and village.json (numbers).
## This is the grey version: shapes and distances only.

const GREYS := [0.36, 0.50, 0.34, 0.27, 0.17, 0.38, 0.25, 0.19, 0.13, 0.30, 0.46, 0.60, 0.22, 0.27, 0.42, 0.42]      # straw, plaster, field stone, wood, beam, cobble, earth, grass, iron, copper, cloth, glow, bark, moss, pale, stone
## where its own pictures of the sun's shade lie, see look/sun.gd and tests/bake_sun.gd
static var SPOT := {middle = Vector3(107.0, 0.0, 53.0), reach = Vector2(48.0, 36.0), tall = 17.0, dots = Vector2i(768, 768), map = "res://assets/village/sun.png", crowns = "res://assets/village/crowns.png", crowns_at = Vector4(8.0, -32.0, 180.0, 180.0)}
const FROM := {"Ground": [16.0, 48.0], "": [20.0, 62.0]}     # metres: from there on a piece wears its plainer shape, and then its plainest (world/fineness.gd)
const LENS := 360.0                                          # so far the eye reaches in open land
static var grey := true                                      # until Hassan has said yes to the shapes. REAL=1 in front of a test shows the photo tiles already
var night: Night
var shapes := {}                                             # the camp's trees
var shops := {}                                              # name -> its inside, from game/shops/
var bark: Material                                           # and what they wear
var leaves: Material
var trees := Trees.new()
var _paint := ShaderMaterial.new()
var _grass := ShaderMaterial.new()
var _pieces := []                                            # [a piece, its box, and all corners of a hill, tall grass or not]: what the mist has swallowed is not drawn
var _plugs := {}                                             # name of a shop -> what one sees in its doors while its inside is not drawn
var _far := 0.0
var _folk := []


func _ready() -> void:
	name = "Village"
	_paint.shader = preload("res://village/village.gdshader")
	_grass.shader = preload("res://village/grass.gdshader")
	_grass.render_priority = 101                             # over the ink
	if grey and not OS.has_environment("REAL"):
		var pile := Texture2DArray.new()
		pile.create_from_images(GREYS.map(Clearing._grey))
		_tiles(pile)
	else:
		_tiles(load("res://assets/village/tiles.png"))
	night.lit(_paint, SPOT)
	night.lit(_grass, SPOT)
	var place: Node = (load("res://assets/village/village.glb") as PackedScene).instantiate()
	var skin := PackedVector3Array()
	_insides()
	_people()
	var plainer := {}
	var fineness := Fineness.new()
	for n: MeshInstance3D in place.get_children():
		if String(n.name).get_slice("_L", 1).is_valid_int():
			(plainer.get_or_add(String(n.name).get_slice("_L", 0), []) as Array).append(n.mesh)
	for n: MeshInstance3D in place.get_children():
		var first := String(n.name).get_slice("_", 0)
		if first == "Floor":                                      # only to stand and lie on
			skin.append_array(n.mesh.get_faces())
			continue
		if String(n.name).get_slice("_L", 1).is_valid_int():
			continue
		var one := MeshInstance3D.new()
		one.name = n.name
		one.mesh = n.mesh
		one.material_override = _grass if first == "Tufts" else _paint
		one.layers = 2
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(one)
		if first == "Plug":
			_plugs[String(n.name).get_slice("_", 1)] = one
			continue
		_pieces.append([one, one.transform * n.mesh.get_aabb(), n.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] if first == "Hills" else PackedVector3Array(), first == "Tufts"])
		if plainer.has(String(n.name)) and not Clearing.all_near:
			fineness.add(one, plainer[String(n.name)], FROM.get(first, FROM[""]))
		if first not in ["Brook", "Hills", "Tufts"]:
			skin.append_array(n.mesh.get_faces())
	add_child(fineness)
	place.free()
	_solid(skin)
	_trees()
	if not Clearing.all_near:
		get_tree().node_added.connect(_not_from_afar)


func _tiles(pile: TextureLayered) -> void:
	_paint.set_shader_parameter("tiles", pile)
	_grass.set_shader_parameter("tiles", pile)


## the shops' insides hang in their houses. Only the ones nearby are there to see: they are small and full
func _insides() -> void:
	const FROM := "res://shops/shops.gd"
	if not ResourceLoader.exists(FROM):
		return
	for h: Dictionary in VillageLand.info().houses:
		if h.get("shop", false):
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
	_look -= dt
	if _look > 0.0:
		return
	_look = 0.25
	var at := eye.global_position
	for p: Array in _pieces:                                 # asked is the nearest edge
		var box: AABB = p[1]
		(p[0] as Node3D).visible = at.distance_to(at.clamp(box.position, box.end)) < (minf(far, TALL) if p[3] else far + 2.0) and (Night.open > 0.0 or p[2].is_empty() or _nears(p[2], at, far + 2.0))
	for n: String in shops:
		var one: Node3D = shops[n]
		var way := at.distance_to(one.global_position)
		one.visible = way < SEEN + (2.0 if one.visible else 0.0)
		if _plugs.has(n):
			_plugs[n].visible = not one.visible and way < far + 8.0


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
