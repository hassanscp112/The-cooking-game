class_name Skyglass
extends SubViewport
## The real sky, kept small for the water to mirror: the clouds one sees are the clouds that lie in it. It only ever sees what is on LAYER, which should be far away.
##   var g := Skyglass.new(land); add_child(g); g.shows(node)       for each cloud sheet; the land's own sky it finds by itself
##   g.feed(material)                                               whose shader includes sheet.gdshaderinc

const LAYER := 1 << 16
const FOV := 104.0
const UP := 34.0                                             # degrees: water mirrors little of what is straight overhead
var land: Land
var _cam := Camera3D.new()
var _fed: Array[ShaderMaterial] = []


func _init(of: Land) -> void:
	land = of
	size = Vector2i(512, 288)
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	process_priority = 60
	_cam.fov = FOV
	_cam.near = 1.0
	_cam.far = 30000.0
	_cam.cull_mask = LAYER
	add_child(_cam)


func _ready() -> void:
	_cam.current = true
	for n: MeshInstance3D in land.find_children("*", "MeshInstance3D", true, false):
		if n.material_override == land.sky:
			shows(n)


func shows(n: VisualInstance3D) -> void:
	n.layers |= LAYER


func feed(m: ShaderMaterial) -> void:
	_fed.append(m)
	m.set_shader_parameter("skyglass", get_texture())


func _process(_dt: float) -> void:
	var c := land.eye()
	if not c:
		return
	var ahead := -c.global_basis.z
	var yaw := atan2(-ahead.x, -ahead.z) if Vector2(ahead.x, ahead.z).length() > 0.05 else _cam.rotation.y
	_cam.global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, deg_to_rad(UP)), c.global_position)
	var t := tan(deg_to_rad(FOV * 0.5))
	for m in _fed:
		m.set_shader_parameter("glass_way", _cam.global_basis)
		m.set_shader_parameter("glass_wide", Vector3(t * float(size.x) / size.y, t, 1.0))
