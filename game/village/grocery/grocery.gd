extends Node3D
## What lives at the grocery: the wind in the crown over its roof, the old trunk that creaks in the room, what one hears who walks into a bunch or a basket, and butterflies over the
## kitchen garden by day. The house: tools/art/village/house_grocery.py, the room: tools/shops/room_grocery.py, what swings in it: Shops.stir().

const CROWN := Vector3(1.7, 8.5, -1.1)
const TRUNK := Vector3(1.7, 2.4, -1.1)
const NEAR := 24.0
## where each flies about, in the house's frame: x, z, how high over the floor, and what it wears
const FLIES := [[-5.2, -6.6, 0.75, Color(0.80, 0.76, 0.62)], [1.0, -6.6, 0.45, Color(0.78, 0.42, 0.12)], [3.6, -7.4, 0.35, Color(0.80, 0.76, 0.62)], [4.6, -6.2, 0.6, Color(0.30, 0.42, 0.62)],
	[-0.6, -7.8, 0.30, Color(0.72, 0.62, 0.22)], [-5.6, -7.4, 0.55, Color(0.78, 0.42, 0.12)]]

## The goods on the stand are part of one picture with the light in it. The topmost piece of each is a real one, and hands and cooks are real too:
## these give them what the picture gets from sky and sun there. In the house's frame: x, y, z and how far
const BRIGHT := [[-4.3, 2.3, 6.3, 3.0], [0.1, 2.1, 6.4, 3.4], [3.5, 2.0, 6.5, 3.6]]
const SKY := 0.38                                            # how strong they are for a sky of 1
const SUN := 0.55                                            # and for a sun of 1
const LAMPS := 0.85                                          # and for the lanterns under the roof

var about := {}
var _night: Night
var _bright: Array[OmniLight3D] = []
var _asked := 0.0
var _burn := 0.0                                             # the lanterns, 0 to 1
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
	_front.set_shader_parameter("outside", true)
	for b: Array in BRIGHT:
		var o := OmniLight3D.new()
		o.position = Vector3(b[0], b[1], b[2])
		o.omni_range = b[3]
		o.omni_attenuation = 0.7
		o.light_cull_mask = 1
		o.light_energy = 0.0
		add_child(o)
		_bright.append(o)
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
	night.lit(_front, Village.SPOT)
	_night = night


func _process(dt: float) -> void:
	_flies.visible = Day.hour > 8.0 and Day.hour < 18.5
	_burn = maxf(smoothstep(16.5, 19.0, Day.hour), smoothstep(8.0, 6.0, Day.hour))
	_front.set_shader_parameter("lamps", _burn)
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
	_brightens(dt)
	_gust -= dt
	if _gust < 0.0:
		_gust = randf_range(4.0, 11.0)
		Sfx.play("crown", to_global(CROWN), 0.55 * randf_range(0.5, 1.0), randf_range(0.9, 1.1))
	_creak -= dt
	if _creak < 0.0:
		_creak = randf_range(12.0, 30.0)
		if ears.distance_to(TRUNK) < 7.0:                     # only who stands in there hears the trunk move
			Sfx.play("timber", to_global(TRUNK), 0.30 * randf_range(0.6, 1.0), 0.8)


## four times a second: how much of the day reaches the stand
func _brightens(dt: float) -> void:
	_asked -= dt
	if _asked > 0.0 or _night == null or not _night.now:
		return
	_asked = 0.25
	for o in _bright:
		var at := o.global_position + Vector3.DOWN * 1.2 - global_basis.z * 1.4
		var sees := (_night.sun_at(at) + _night.sun_at(at + global_basis.x * 0.7) + _night.sun_at(at - global_basis.x * 0.7)) / 3.0
		var day: Vector3 = (_night.now.up * 0.62 + _night.now.down * 0.38) * SKY + _night.now.light * (SUN * sees) + Vector3(1.0, 0.72, 0.44) * (LAMPS * _burn)
		var most := maxf(maxf(day.x, day.y), maxf(day.z, 0.001))
		o.light_color = Color(day.x / most, day.y / most, day.z / most)
		o.light_energy = most


func _brushed(what: String, at: Vector3, force: float) -> void:
	Sfx.play(what, at, 0.5 * force, randf_range(0.9, 1.15))
