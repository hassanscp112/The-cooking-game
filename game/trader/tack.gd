class_name Tack
extends MeshInstance3D
## The leather between a horse and the big cart: on each side a strap from the ring of its collar round the shaft, and a broad one over its back that carries both
## shafts. Laid anew in every picture, after the horse has made its step (process_priority), so it always touches both.
## Places on the horse are given in its skeleton at rest, like in travel/harness.gd. The cart's shaft: the line between FRONT and REAR, seen from the cart.

const RING := Vector3(0.273, 1.189, -0.535)                  # the iron ring that is on its collar already
## over its back, half of it from the middle: what the horse measures there, and a hair
const BACK := [Vector3(0, 1.348, 0.05), Vector3(0.062, 1.340, 0.05), Vector3(0.112, 1.318, 0.05), Vector3(0.158, 1.280, 0.05), Vector3(0.194, 1.228, 0.05), Vector3(0.222, 1.160, 0.05)]
const FRONT := Vector3(0.404, 0.988, -2.985)                 # the middle of the right shaft between its two iron bands
const REAR := Vector3(0.407, 0.945, -2.40)                   # and where the strap over the back holds it
const ROUND := 0.037                                         # so thick is a shaft, half of it, and a hair
const FAR := 24.0

var cart: GoodsCart
var horse: Horse
var _st: SurfaceTool


func _init() -> void:
	top_level = true
	process_priority = 100
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = Paint.mat("res://assets/scans/wood.png", 0.0, Color(0.62, 0.40, 0.26))
	custom_aabb = AABB(Vector3(-4, -2, -4), Vector3(8, 6, 8))


func _process(_dt: float) -> void:
	visible = horse.visible and horse.bones != null
	var eyes := get_viewport().get_camera_3d()
	if not visible or eyes and eyes.global_position.distance_to(horse.global_position) > FAR:
		visible = false
		return
	global_position = horse.global_position
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := cart.global_transform
	var along := -c.basis.z
	for k: float in [1.0, -1.0]:
		var ring := _on_collar(RING * Vector3(k, 1, 1))
		_lay(_round(ring + Vector3.DOWN * 0.004, c * (FRONT * Vector3(k, 1, 1)), c.basis, k, true), along, 0.034, 0.006)
	var over := PackedVector3Array()
	for i in range(BACK.size() - 1, -1, -1):
		over.append(_on("body", BACK[i] * Vector3(-1, 1, 1)))
	for i in range(1, BACK.size()):
		over.append(_on("body", BACK[i]))
	var left := _round(over[0], c * (REAR * Vector3(-1, 1, 1)), c.basis, -1.0, false)
	left.reverse()
	left.append_array(over.slice(1, over.size() - 1))
	left.append_array(_round(over[-1], c * REAR, c.basis, 1.0, false))
	_lay(left, along, 0.058, 0.007)
	mesh = _st.commit()


## from there down round the shaft: its outer side, under it, and up on the inner side. `whole`: back to where it began, else tucked in beside itself
func _round(from: Vector3, shaft: Vector3, cart_: Basis, k: float, whole: bool) -> PackedVector3Array:
	var out := cart_.x * k
	var up := cart_.y
	var list := PackedVector3Array([from])
	for a: float in [20.0, -20.0, -60.0, -100.0, -140.0, 180.0, 150.0]:
		var r := deg_to_rad(a)
		list.append(shaft + (out * cos(r) + up * sin(r)) * ROUND)
	list.append(from + (Vector3.ZERO if whole else (shaft - from).normalized() * 0.06 - out * 0.008))
	return list


func _on(bone: String, p: Vector3) -> Vector3:
	return horse.global_transform * horse.bones.carried(bone, p)


func _on_collar(p: Vector3) -> Vector3:
	return _on("neck_a", p).lerp(_on("front", p), 0.28)


## a flat strap along these points, `wide` across
func _lay(list: PackedVector3Array, across: Vector3, wide: float, thick: float) -> void:
	var far := 0.0
	var was := []
	for i in list.size():
		var way := (list[mini(i + 1, list.size() - 1)] - list[maxi(i - 1, 0)]).normalized()
		var x := (across - way * across.dot(way)).normalized() * wide * 0.5
		var n := x.cross(way).normalized()
		var p := list[i] - global_position
		if i:
			far += list[i].distance_to(list[i - 1])
		var row := [p + x + n * thick * 0.5, p - x + n * thick * 0.5, p - x - n * thick * 0.5, p + x - n * thick * 0.5, far, n, x.normalized()]
		if was:
			_face(was[0], was[1], row[0], row[1], was[5], row[5], was[4], row[4], 0.0, wide)
			_face(was[2], was[3], row[2], row[3], -was[5], -row[5], was[4], row[4], 0.0, wide)
			_face(was[3], was[0], row[3], row[0], was[6], row[6], was[4], row[4], 0.0, thick)
			_face(was[1], was[2], row[1], row[2], -was[6], -row[6], was[4], row[4], 0.0, thick)
		was = row


func _face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n0: Vector3, n1: Vector3, t0: float, t1: float, u0: float, u1: float) -> void:
	for v: Array in [[a, n0, u0, t0], [c, n1, u0, t1], [b, n0, u1, t0], [b, n0, u1, t0], [c, n1, u0, t1], [d, n1, u1, t1]]:
		_st.set_normal(v[1])
		_st.set_uv(Vector2(0.2 + v[2] * 1.6, v[3] * 0.38))      # the picture doesn't repeat
		_st.add_vertex(v[0])
