class_name Fineness
extends Node
## The land lies there in squares, and each square in up to four finenesses (tools/art/place/thin.py). What is further away is drawn with fewer corners,
## so few that no dot of the picture is off. Asked is the nearest corner of a square, not its middle: what lies before one's feet is always the finest.
## The ground as it is only carries what lies on it (`_solid` in clearing.gd), its first plainer shape is what one sees.

const FROM := {"Ground": [0.0, 10.0, 24.0], "Land": [11.0, 22.0], "Near": [13.0], "Low": [11.0]}      # metres: from there on the first plainer shape, the second ...
const STEP := 0.3                                            # so far one may walk until it is asked again
static var reach := 1.0 if OS.has_feature("mobile") or OS.has_environment("PHONE") else 2.0      # so many times further everything stays fine, the trees too. A PC has room for it, and its picture is made of finer dots: look/pixel_view.gd

var _all := []                                               # each: [node, its box, its shapes from fine to plain, from where on, which one it wears]
var _from := Vector3.INF
var _reach := 1.0
var haste := 1.0:                                            # so many times further away everything counts: indoors on a weak phone, where walls hide most of it
	set(v):
		if v != haste:
			haste = v
			_from = Vector3.INF


func add(n: MeshInstance3D, plainer: Array, from := []) -> void:
	_all.append([n, n.global_transform * n.get_aabb() if n.is_inside_tree() else n.transform * n.get_aabb(), [n.mesh] + plainer, from if from else FROM[String(n.name).get_slice("_", 0)], 0])


func _enter_tree() -> void:
	RenderingServer.frame_pre_draw.connect(_look)            # after everybody has moved the camera, just before the picture


func _exit_tree() -> void:
	RenderingServer.frame_pre_draw.disconnect(_look)


func _look() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := cam.get_camera_transform().origin
	if at.distance_squared_to(_from) < STEP * STEP and _reach == reach:
		return
	_from = at
	_reach = reach
	var sharp := 0.5 if get_viewport().use_xr else haste / reach       # glasses show finer dots
	for one: Array in _all:
		var box: AABB = one[1]
		var way := maxf(at.distance_to(at.clamp(box.position, box.end)), 3.0 if haste > 1.0 else 0.0) * sharp      # indoors nothing of it stands before one's feet
		var k := 0
		while k < one[3].size() and k + 1 < one[2].size() and way >= one[3][k]:
			k += 1
		if k != one[4]:
			one[4] = k
			(one[0] as MeshInstance3D).mesh = one[2][k]
