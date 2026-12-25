class_name Griddle
extends PanCoals
## The burgers' own fire on the cart: a squat drum of sheet iron with coals in it, as under the pan. The wide plate stands on it, the smashing iron
## waits on the wooden ledge at your right. Its mouth looks at you, and one sees the coals lie in there. Zero is on the counter, -z the cook's side.

const PLACE := Vector3(1.00, Kitchen.TOP, -0.47)      # on the counter, where the manqal once stood
const HIGH := 0.112                                   # so high over the counter the plate stands
const LEDGE := Vector3(-0.281, 0.0965, 0.004)         # where the smashing iron waits
const LIP := [[7, Vector3(-0.034, 0.012, -0.196)], [12, Vector3(0.012, 0.010, -0.212)], [21, Vector3(0.046, 0.012, -0.188)], [30, Vector3(-0.004, 0.014, -0.176)]]      # these lumps have rolled out in front

static var _paint: ShaderMaterial


static func paint() -> ShaderMaterial:
	if _paint == null:
		_paint = Frying.iron().duplicate()
		_paint.set_shader_parameter("paint", preload("res://burger/art/iron.png"))
		_paint.set_meta("aimed", true)
	return _paint


func _body() -> void:
	position = PLACE
	tall = HIGH
	glow = 1.45
	var drum := Paint.part("res://burger/art/iron.glb", "Drum")
	drum.material_override = paint()
	add_child(drum)
	_light.position = Vector3(0, 0.060, -0.150)
	_solid([[Vector3(0, HIGH * 0.5, 0), 0.186, HIGH], [Vector3(0, 0.022, -0.205), Vector3(0.070, 0.022, 0.034)], [Vector3(-0.270, 0.0885, 0), Vector3(0.084, 0.0075, 0.098)]])


func _coals() -> Mesh:
	var a := _bed(0.6).surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	const EACH := 54                                      # corners of one lump, see Embers._heap()
	for i in v.size():
		v[i] = Vector3(v[i].x * 0.97, 0.026 + (v[i].y - 0.021) * 1.15, v[i].z * 0.97)
	for l: Array in LIP:
		var from: int = l[0] * EACH
		var mid := Vector3.ZERO
		for i in EACH:
			mid += v[from + i] / EACH
		for i in EACH:
			v[from + i] = (v[from + i] - mid) * 0.80 + l[1] + Vector3.UP * 0.030
			c[from + i].r *= 0.62                              # air gets at them: they glow brightest
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## where the plate and the smashing iron belong, in the world
func seat_of(what: String) -> Transform3D:
	return global_transform * (Transform3D(Basis(), Vector3.UP * (HIGH + 0.0005)) if what == "iron_plate" else Transform3D(Basis(Vector3.UP, 0.42), LEDGE))
