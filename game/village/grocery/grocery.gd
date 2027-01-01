extends Node3D
## What lives at the grocery: the wind in the crown over its roof, the old trunk that creaks in the room, what one hears who walks into a bunch or a basket, and butterflies over the
## kitchen garden by day. The house: tools/art/village/house_grocery.py, the room: tools/shops/room_grocery.py, what swings in it: Shops.stir().

const CROWN := Vector3(1.7, 8.5, -1.1)
const TRUNK := Vector3(1.7, 2.4, -1.1)
const NEAR := 24.0
## where each flies about, in the house's frame: x, z, how high over the floor, and what it wears
const FLIES := [[-5.2, -6.6, 0.75, Color(0.80, 0.76, 0.62)], [1.0, -6.6, 0.45, Color(0.78, 0.42, 0.12)], [3.6, -7.4, 0.35, Color(0.80, 0.76, 0.62)], [4.6, -6.2, 0.6, Color(0.30, 0.42, 0.62)],
	[-0.6, -7.8, 0.30, Color(0.72, 0.62, 0.22)], [-5.6, -7.4, 0.55, Color(0.78, 0.42, 0.12)]]

var about := {}
var _flies := MultiMeshInstance3D.new()
var _gust := 4.0
var _creak := 9.0
var _shop: Node
var _front := ShaderMaterial.new()                          # what stands before the house, see tools/shops/porch_grocery.py


func _ready() -> void:
	Sfx.learn("res://village/grocery/sound/")
	_front.shader = preload("res://shops/room.gdshader")
	_front.set_shader_parameter("tiles", preload("res://shops/tiles.png"))
	_front.set_shader_parameter("gleam", 1.0)
	var all: Node = (preload("res://village/grocery/front.glb") as PackedScene).instantiate()
	var goods := MeshInstance3D.new()
	goods.name = "Front"
	goods.mesh = Village.shape(all, "Front")
	goods.material_override = _front
	goods.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	goods.layers = 2
	goods.visibility_range_end = 20.0
	add_child(goods)
	all.free()
	var wings := ArrayMesh.new()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 0, -0.02), Vector3(0.05, 0, 0.035), Vector3(0.038, 0, -0.04), Vector3(0, 0, -0.02), Vector3(-0.038, 0, -0.04), Vector3(-0.05, 0, 0.035)])
	wings.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.use_custom_data = true
	m.mesh = wings
	m.instance_count = FLIES.size()
	for i in FLIES.size():
		var f: Array = FLIES[i]
		m.set_instance_transform(i, Transform3D())
		m.set_instance_color(i, f[3])
		m.set_instance_custom_data(i, Color(f[0], f[1], f[2], i))
	_flies.multimesh = m
	_flies.name = "Butterflies"
	_flies.custom_aabb = AABB(Vector3(-9, -1.5, -11), Vector3(18, 5, 8))
	_flies.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flies.visibility_range_end = NEAR
	add_child(_flies)


func lit(night: Night) -> void:
	var p := ShaderMaterial.new()
	p.shader = preload("butterfly.gdshader")
	_flies.material_override = p
	night.lit(p)
	night.lit(_front)


func _process(dt: float) -> void:
	_flies.visible = Day.hour > 8.0 and Day.hour < 18.5
	_front.set_shader_parameter("lamps", maxf(smoothstep(16.5, 19.0, Day.hour), smoothstep(8.0, 6.0, Day.hour)))
	if _shop == null and get_parent() and "shops" in get_parent() and get_parent().shops.has("grocery"):
		_shop = get_parent().shops.grocery
		_shop.brushed.connect(_brushed)
		_shop.also(_front)
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	var ears := to_local(eye.global_position)
	if ears.distance_to(TRUNK) > NEAR:
		return
	_gust -= dt
	if _gust < 0.0:
		_gust = randf_range(4.0, 11.0)
		Sfx.play("crown", to_global(CROWN), 0.55 * randf_range(0.5, 1.0), randf_range(0.9, 1.1))
	_creak -= dt
	if _creak < 0.0:
		_creak = randf_range(12.0, 30.0)
		if ears.distance_to(TRUNK) < 7.0:                     # only who stands in there hears the trunk move
			Sfx.play("timber", to_global(TRUNK), 0.30 * randf_range(0.6, 1.0), 0.8)


func _brushed(what: String, at: Vector3, force: float) -> void:
	Sfx.play(what, at, 0.5 * force, randf_range(0.9, 1.15))
