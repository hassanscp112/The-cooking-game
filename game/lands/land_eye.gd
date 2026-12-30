class_name LandEye
## The camera as a land knows it: its place counts from the land's own (0, 0, 0), wherever that land lies on a big map. Ask `land.eye()`.

var global_position := Vector3.ZERO
var global_basis := Basis.IDENTITY
var fov := 62.0


func be(cam: Camera3D, place: Vector3) -> LandEye:
	global_position = cam.global_position - place
	global_basis = cam.global_basis
	fov = cam.fov
	return self
