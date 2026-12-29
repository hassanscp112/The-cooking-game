class_name TravelWedge
extends TravelGear
## The wooden wedge with its handle: under a back wheel it holds the cart, on the road it hangs on a peg at the back corner.
## Zero is on the ground in its middle; thin towards +x, where the wheel is.

const NUMBER := 39821
const SIZE := Vector3(0.268, 0.187, 0.15)
const HANDLE := [Vector3(-0.10, 0.09, 0), Vector3(-0.300, 0.150, 0)]


func _dress() -> void:
	card = Cards.all[kind].duplicate(true)
	skin = MeshInstance3D.new()
	skin.mesh = shape()
	skin.material_override = Planks.new(_night()).paint(1.05)
	skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(skin)
	var c := CollisionShape3D.new()
	var h := ConvexPolygonShape3D.new()
	var x := SIZE.x * 0.5
	var z := SIZE.z * 0.5
	h.points = PackedVector3Array([Vector3(x, 0, z), Vector3(x, 0, -z), Vector3(-x, 0, z), Vector3(-x, 0, -z), Vector3(-x, SIZE.y, z), Vector3(-x, SIZE.y, -z)])
	c.shape = h
	add_child(c)
	var r := CollisionShape3D.new()
	r.shape = CapsuleShape3D.new()
	r.shape.radius = 0.02
	r.shape.height = HANDLE[0].distance_to(HANDLE[1])
	r.transform = Transform3D(Basis(Quaternion(Vector3.UP, (HANDLE[1] - HANDLE[0]).normalized())), (HANDLE[0] + HANDLE[1]) * 0.5)
	add_child(r)
	_wide = 0.14


func _night() -> Night:
	for n in kitchen.get_parent().get_children():
		if n is Clearing:
			return n.night
	return null


static var _mesh: ArrayMesh

static func shape() -> ArrayMesh:
	if _mesh == null:
		var p := PrismMesh.new()
		p.size = SIZE
		p.left_to_right = 0.0
		var r := CylinderMesh.new()
		r.top_radius = 0.0125
		r.bottom_radius = 0.016
		r.height = HANDLE[0].distance_to(HANDLE[1])
		r.radial_segments = 8
		r.rings = 1
		_mesh = Pieces.joined([[p, Transform3D(Basis(), Vector3(0, SIZE.y * 0.5, 0))],
			[r, Transform3D(Basis(Quaternion(Vector3.UP, (HANDLE[1] - HANDLE[0]).normalized())), (HANDLE[0] + HANDLE[1]) * 0.5)]])
	return _mesh
