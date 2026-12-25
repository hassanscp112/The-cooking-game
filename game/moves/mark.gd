class_name Mark
extends MeshInstance3D
## The line on the ground round a station that is carried: pale like chalk where it may stand, dull red where not.

const WIDE := 0.045
const GOOD := Color(0.86, 0.82, 0.70, 0.62)
const BAD := Color(0.80, 0.17, 0.09, 0.72)

var hull: PackedVector2Array
var wide := WIDE
var out := 0.06                              # so far round it
var over := 0.09                             # it is seen through things as thick as this, metres: leaves, pebbles
var _mat := ShaderMaterial.new()
var _good := 1.0
var _shake := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat.shader = preload("res://moves/mark.gdshader")
	_mat.render_priority = -10
	_mat.set_shader_parameter("over", over)
	material_override = _mat
	var inner := Geometry2D.offset_polygon(hull, out, Geometry2D.JOIN_ROUND)[0]
	var outer := Geometry2D.offset_polygon(hull, out + wide, Geometry2D.JOIN_ROUND)[0]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: PackedVector2Array in [inner, outer]:
		for p in ring:
			st.set_normal(Vector3.UP)
			st.set_uv(p)
			st.add_vertex(Vector3(p.x, 0.012, p.y))
	# a band between the two outlines: every corner of the outer one goes to the nearest of the inner one, and the other way round
	var n := inner.size()
	var m := outer.size()
	for i in m:
		var a := _nearest(inner, outer[i])
		var b := _nearest(inner, outer[(i + 1) % m])
		for k: int in [a, n + i, n + (i + 1) % m]:
			st.add_index(k)
		var k := a
		while k != b:
			var next := (k + 1) % n if posmod(b - a, n) <= posmod(a - b, n) else posmod(k - 1, n)
			for j: int in [k, n + (i + 1) % m, next]:
				st.add_index(j)
			k = next
	mesh = st.commit()


static func _nearest(ring: PackedVector2Array, p: Vector2) -> int:
	var best := 0
	for i in ring.size():
		if ring[i].distance_squared_to(p) < ring[best].distance_squared_to(p):
			best = i
	return best


func shows(at: Transform3D, good: bool, dt: float) -> void:
	_good = move_toward(_good, 1.0 if good else 0.0, dt * 6.0)
	_shake = move_toward(_shake, 0.0, dt * 3.0)
	global_transform = at.translated_local(Vector3(sin(_shake * 40.0) * 0.03 * _shake, 0, 0))
	_mat.set_shader_parameter("colour", BAD.lerp(GOOD, _good))


func no() -> void:
	_shake = 1.0
