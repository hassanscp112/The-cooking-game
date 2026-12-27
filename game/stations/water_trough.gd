class_name WaterTrough
extends StaticBody3D
## A hollowed trunk full of water beside the tripod: since the stream lies far behind the kitchen, the pots are filled here. It never runs dry.
## In the group "water", so whatever can be dipped into the stream can be dipped in here: see water_at() in liquid/liquids.gd.
## Its place: "trough" in core/places.gd. Its shape: basin() in tools/stations/kitchen.py.

const HALF := Vector2(0.460, 0.225)          # the water, at its surface
const TOP := 0.465                           # and how high it stands over the ground
const FLOOR := 0.28
var kitchen: Kitchen
var _m := ShaderMaterial.new()
var _rings: Array[Vector4] = []              # x, z, age, strength: like world/water.gd
var _next := 0


func _ready() -> void:
	name = "WaterTrough"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	transform = Places.at("trough")
	collision_layer = 1
	collision_mask = 0
	add_to_group("water")
	add_child(Stations._skin("Basin"))
	for b: Array in [[Vector3(0, 0.20, 0), Vector3(0.53, 0.08, 0.20)], [Vector3(0, 0.38, 0.255), Vector3(0.55, 0.14, 0.025)], [Vector3(0, 0.38, -0.255), Vector3(0.55, 0.14, 0.025)],
			[Vector3(0.507, 0.38, 0), Vector3(0.043, 0.14, 0.25)], [Vector3(-0.507, 0.38, 0), Vector3(0.043, 0.14, 0.25)], [Vector3(-0.33, 0.07, 0), Vector3(0.14, 0.09, 0.14)], [Vector3(0.35, 0.07, 0), Vector3(0.15, 0.09, 0.15)]]:
		Stations._shape(self, Stations._box(b[1]), b[0])
	for x: float in [-0.30, 0.30]:
		var p := transform * Vector3(x, 0, 0)
		kitchen.blocks.append(Vector3(p.x, p.z, 0.32))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		st.set_color(Color(0.92, 0.62, 0.0, 1.0))                  # shade, depth, foam, seen by the fire: look/stream.gdshader
		st.set_normal(Vector3.UP)
		st.set_uv(c * HALF)
		st.add_vertex(Vector3(c.x * HALF.x, TOP, c.y * HALF.y))
	for i in Water.RINGS:
		_rings.append(Vector4(0, 0, Water.LASTS, 0))
	_m.shader = preload("res://look/stream.gdshader")
	_m.set_shader_parameter("bed", load("res://assets/scans/bark.png"))
	_m.set_shader_parameter("grit", load("res://assets/scans/moss.png"))
	_m.set_shader_parameter("lamps", PackedVector3Array(Clearing.LANTERNS))
	_m.set_shader_parameter("rings", PackedVector4Array(_rings))
	var s := MeshInstance3D.new()
	s.name = "Surface"
	s.mesh = st.commit()
	s.material_override = _m
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(s)
	for n in kitchen.get_parent().get_children():
		if n is Clearing:
			n.night.lit(_m)
	set_process(false)


func water_at(p: Vector3) -> float:
	var q := to_local(p)
	return global_position.y + TOP if absf(q.x) < HALF.x and absf(q.z) < HALF.y and q.y > FLOOR - 0.05 and q.y < 1.6 else -INF


func touched(p: Vector3, strength: float) -> void:
	_rings[_next] = Vector4(p.x, p.z, 0.0, clampf(strength, 0.0, 1.0))
	_next = (_next + 1) % Water.RINGS
	set_process(true)


func _process(dt: float) -> void:
	var going := false
	for i in Water.RINGS:
		_rings[i].z = minf(_rings[i].z + dt, Water.LASTS)
		going = going or _rings[i].z < Water.LASTS
	_m.set_shader_parameter("rings", PackedVector4Array(_rings))
	set_process(going)
