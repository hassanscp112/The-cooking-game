class_name Mirror
extends SubViewport
## What stands round the pond, upside down in its water: a second, small picture from an eye as far under the surface as yours is above it.
## Only taken while one can see the pond, and on phones only every second frame. It shows what is on LAYER:
## a few plain trees of its own, the shore, the reeds, the jetty and the sky. Whoever wants to be seen in the water calls Mirror.shows(node).

const LAYER := 1 << 10
const SEEN := 15.0                                           # from so many metres before the shore; further off the mist lies between and the water only shows the air
const WIDER := 1.08                                          # a little more than the eye sees, for the waves that throw it about
var eye := Camera3D.new()
var level := 0.0
var water: ShaderMaterial                                    # look/pond.gdshader
var weak := OS.has_feature("mobile") or "weak" in OS.get_cmdline_user_args()      # the word is for looking at it on a PC
var _rim := PackedVector3Array()
var _yard := PackedVector2Array()
var _turn := 0
var _going := false                                          # the last picture is of just now
var taken := false                                           # one is taken in this frame


func _init() -> void:
	name = "Mirror"
	own_world_3d = false
	msaa_3d = Viewport.MSAA_DISABLED
	positional_shadow_atlas_size = 0
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	size = Vector2i(320, 180)
	eye.cull_mask = LAYER
	eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	eye.far = 90.0
	add_child(eye)
	process_priority = 1000                                  # after everybody has moved the camera


## everything drawn under this node is mirrored from now on
static func shows(n: Node) -> void:
	if n is GeometryInstance3D:
		n.layers |= LAYER
	for c in n.get_children():
		shows(c)


## a shape that stands in the water, without what is under it: from below that part would stand in the way
static func above(mesh: Mesh, y: float) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for i in v.size():
			v[i].y = maxf(v[i].y, y)
		a[Mesh.ARRAY_VERTEX] = v
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out


func hang(pond: Dictionary, m: ShaderMaterial) -> void:
	level = pond.level
	water = m
	for p: Array in pond.outline:
		_rim.append(Vector3(p[0], level, p[1]))
		_yard.append(Vector2(p[0], p[1]))
	water.set_shader_parameter("mirror", get_texture())


func _in_view(cam: Camera3D) -> bool:
	var from := cam.global_position
	var sides := cam.get_frustum()
	for s in 6:                                              # all of the pond on the wrong side of one of the picture's edges
		var out := true
		for p in _rim:
			if not sides[s].is_point_over(p):
				out = false
				break
		if out:
			return false
	var near := INF
	for p in _rim:
		near = minf(near, Vector2(p.x - from.x, p.z - from.z).length())
	if Geometry2D.is_point_in_polygon(Vector2(from.x, from.z), _yard):
		near = 0.0
	water.set_shader_parameter("clear", 1.0 - smoothstep(SEEN - 4.0, SEEN, near))
	return near < SEEN and from.y > level + 0.05


func _process(_dt: float) -> void:
	taken = false
	var over := get_parent().get_viewport()
	var cam := over.get_camera_3d()
	if cam == null or cam == eye:
		return
	cam.cull_mask &= ~LAYER                                  # the plain trees are only for the water
	if not _in_view(cam):
		_going = false
		return
	_turn += 1
	if weak and _going and _turn % 2:
		return
	_going = true
	var full: Vector2i = over.get_visible_rect().size
	var want := full / 2 if weak else full * 2 / 3
	if size != want:
		size = want
	var t := cam.get_camera_transform()
	var under := func(v: Vector3) -> Vector3: return Vector3(v.x, -v.y, v.z)
	# upside down, and its picture turned over once more, so left stays left
	eye.global_transform = Transform3D(under.call(t.basis.x), -under.call(t.basis.y), under.call(t.basis.z), Vector3(t.origin.x, 2.0 * level - t.origin.y, t.origin.z))
	eye.keep_aspect = cam.keep_aspect
	eye.fov = minf(cam.fov * WIDER, 170.0)
	eye.near = cam.near
	water.set_shader_parameter("into", eye.get_camera_projection() * Projection(eye.global_transform.affine_inverse()))
	taken = true
	render_target_update_mode = SubViewport.UPDATE_ONCE
