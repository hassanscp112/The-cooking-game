class_name Mark
extends MeshInstance3D
## Where something will stand: a chalk line round its outline and a shadow in it, pale where it may stand, dull red where not. Under a station or a piece
## of the counter while it is carried, and under whatever else is in your hands and would go down here: see input/laying.gd.

const WIDE := 0.045
const GOOD := Color(0.86, 0.82, 0.70, 0.62)
const BAD := Color(0.80, 0.17, 0.09, 0.72)
const SHADE := Color(0.05, 0.035, 0.03, 0.34)
const SHADE_BAD := Color(0.30, 0.04, 0.02, 0.38)

var hull: PackedVector2Array                 # its outline seen from above
var rings: Array[PackedVector2Array] = []    # or several, and not only round ones: a board with its handle
var wide := WIDE
var out := 0.06                              # so far round it
var over := 0.09:                            # it is seen through things as thick as this, metres: leaves, pebbles
	set(v):
		if v != over:
			over = v
			_tell_over()
var clear := 1.0                             # 0: not there yet, 1: all there
var _mat := ShaderMaterial.new()
var _dark := ShaderMaterial.new()
var _good := 1.0
var _shake := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for m: ShaderMaterial in [_mat, _dark]:
		m.shader = preload("res://moves/mark.gdshader")
		m.render_priority = -10 if m == _mat else -11
	_dark.set_shader_parameter("rough", 0.0)
	_tell_over()
	if hull:
		rings = [hull]
	if rings:
		build()


func _tell_over() -> void:
	_mat.set_shader_parameter("over", over)
	_dark.set_shader_parameter("over", over)


## the picture for these outlines
func build() -> void:
	var line := SurfaceTool.new()
	var shade := SurfaceTool.new()
	line.begin(Mesh.PRIMITIVE_TRIANGLES)
	shade.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	var m := 0
	for ring in rings:
		for inner in Geometry2D.offset_polygon(ring, out, Geometry2D.JOIN_ROUND):
			if inner.size() < 3 or Geometry2D.is_polygon_clockwise(inner):      # a hole in it
				continue
			var k := inner.size()
			for i in k:                                          # each corner once more, a bit further out: square to both sides that meet there
				var a := (inner[i] - inner[posmod(i - 1, k)]).normalized().orthogonal()
				var b := (inner[(i + 1) % k] - inner[i]).normalized().orthogonal()
				var way := (a + b).normalized()
				if way.dot(_outwards(inner, i)) < 0.0:
					way = -way
				var far := wide / maxf(absf(way.dot(a)), 0.5)
				for p: Vector2 in [inner[i], inner[i] + way * far]:
					line.set_normal(Vector3.UP)
					line.set_uv(p)
					line.add_vertex(Vector3(p.x, 0.012, p.y))
				var j := (i + 1) % k
				for c: int in [0, 1, j * 2 - i * 2, 1, j * 2 - i * 2 + 1, j * 2 - i * 2]:
					line.add_index(n + i * 2 + c)
			n += k * 2
			var all := Geometry2D.triangulate_polygon(inner)
			for p in inner:
				shade.set_normal(Vector3.UP)
				shade.set_uv(p)
				shade.add_vertex(Vector3(p.x, 0.008, p.y))
			for i in all:
				shade.add_index(m + i)
			m += k
	var made := line.commit()
	if m:
		shade.commit(made)
	mesh = made
	set_surface_override_material(0, _mat)
	if made.get_surface_count() > 1:
		set_surface_override_material(1, _dark)


## which way is out at this corner of an outline that goes round like the ones Godot makes
static func _outwards(ring: PackedVector2Array, i: int) -> Vector2:
	var along := ring[(i + 1) % ring.size()] - ring[posmod(i - 1, ring.size())]
	return Vector2(along.y, -along.x)


func shows(at: Transform3D, good: bool, dt: float) -> void:
	_good = move_toward(_good, 1.0 if good else 0.0, dt * 6.0)
	_shake = move_toward(_shake, 0.0, dt * 3.0)
	global_transform = at.translated_local(Vector3(sin(_shake * 40.0) * 0.03 * _shake, 0, 0))
	_mat.set_shader_parameter("colour", _faint(BAD.lerp(GOOD, _good)))
	_dark.set_shader_parameter("colour", _faint(SHADE_BAD.lerp(SHADE, _good)))


func _faint(c: Color) -> Color:
	return Color(c, c.a * clear)


func no() -> void:
	_shake = 1.0
