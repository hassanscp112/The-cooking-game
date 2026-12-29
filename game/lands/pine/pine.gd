extends Node3D
## What only the pine forest has: mist that comes with the hour, light that falls between the trunks, pollen in the air, and fish that touch the water from below.
##   land.own.misty = 1.0; land.show_hour(8.0)      how misty a day it is: 0 clear, 0.5 as it mostly is, 1 so thick that the far shore goes

const MOTES := 420
var land: Land
var misty := 0.5
var _shafts: MultiMeshInstance3D
var _rings: MultiMeshInstance3D
var _motes := MeshInstance3D.new()


func _init(of: Land) -> void:
	land = of
	name = "own"


func _ready() -> void:
	var told: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(land.path("places.json")))
	var g := RandomNumberGenerator.new()
	g.seed = 7
	var at: Array[Vector3] = []
	var luck: Array[Color] = []
	for s: Array in told.shafts:
		at.append(Vector3(s[0], s[1], s[2]))
		luck.append(Color(s[4], clampf((s[3] - 0.7) / 1.2, 0.0, 1.0), 0.0, 0.0))
	_shafts = _sheets("shaft", at, luck)
	at.clear()
	luck.clear()
	for p: Vector2 in [Vector2(-6, -62), Vector2(24, -58), Vector2(58, -52), Vector2(-60, -74), Vector2(2, -112), Vector2(92, -88)]:
		at.append(Vector3(p.x, 0.025, p.y))
		luck.append(Color(g.randf(), g.randf(), g.randf(), 0.0))
	_rings = _sheets("ring", at, luck)
	_dots(g)


func _sheets(paint: String, at: Array[Vector3], luck: Array[Color]) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, at[i]))
		mm.set_instance_custom_data(i, luck[i])
	mm.custom_aabb = AABB(Vector3(-300, -20, -300), Vector3(600, 120, 600))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = land.mat(paint)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.layers = 2
	n.sorting_offset = 60.0
	add_child(n)
	return n


func _dots(g: RandomNumberGenerator) -> void:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var luck := PackedVector2Array()
	for i in MOTES:
		var p := Vector3(g.randf(), g.randf(), g.randf())
		var l := Vector2(g.randf(), float(i) / MOTES)
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			v.append(p)
			uv.append(c)
			luck.append(l)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = luck
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.custom_aabb = AABB(Vector3(-2100, -400, -2100), Vector3(4200, 1600, 4200))
	_motes.mesh = m
	_motes.material_override = land.mat("mote")
	_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_motes.layers = 2
	_motes.sorting_offset = 70.0
	add_child(_motes)


## before the hour goes to the paints: what the weather makes of it
func before(now: Dictionary) -> void:
	now.mist *= misty * 2.0 if misty < 0.5 else lerpf(1.0, 1.7, misty * 2.0 - 1.0)
	now.mist = minf(now.mist, 0.95)
	now.far *= lerpf(1.25, 0.75, misty) if misty < 0.9 else 0.5


## veils: how thick the mist lies on the lake; beams: how clearly one sees the light in the air. Both stand in the look's row of hours
func hour(now: Dictionary) -> void:
	land.mat("veil").set_shader_parameter("thick", 0.9 * now.veils * lerpf(0.4, 1.6, misty))
	var beams: float = now.beams * lerpf(0.5, 1.5, misty) * smoothstep(0.02, 0.10, (now.to as Vector3).y)
	land.mat("shaft").set_shader_parameter("much", beams)
	_shafts.visible = beams > 0.01
	land.mat("mote").set_shader_parameter("much", clampf(beams, 0.0, 1.0))
	_motes.visible = beams > 0.01
