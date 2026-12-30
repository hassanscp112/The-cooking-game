class_name LandEye
## The camera as a land knows it: its place counts from the land's own (0, 0, 0), wherever that land lies on a big map. Ask `land.eye()`.

var global_position := Vector3.ZERO
var global_basis := Basis.IDENTITY
var fov := 62.0
var _cam: Camera3D
var _place := Vector3.ZERO


func be(cam: Camera3D, place: Vector3) -> LandEye:
	global_position = cam.global_position - place
	global_basis = cam.global_basis
	fov = cam.fov
	_cam = cam
	_place = place
	return self


func is_position_in_frustum(p: Vector3) -> bool:
	return _cam.is_position_in_frustum(p + _place)


func project_ray_normal(dot: Vector2) -> Vector3:
	return _cam.project_ray_normal(dot)
