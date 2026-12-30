class_name Glass
extends SubViewport
## What stands behind water or ice, upside down in it: the far land, the far trees and the sky once more from an eye as far under the surface as yours is over it.

var level := 0.0                                             # as the land itself counts it
var place := Vector3.ZERO                                    # where that land lies on a big map
var waters: Array[ShaderMaterial] = []
var part := 0.6                                              # how fine it is beside the picture itself
var eye := Camera3D.new()


func _init() -> void:
	own_world_3d = false
	msaa_3d = Viewport.MSAA_DISABLED
	positional_shadow_atlas_size = 0
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	size = Vector2i(384, 216)
	eye.cull_mask = Mirror.LAYER
	add_child(eye)
	process_priority = 1000


func _process(_dt: float) -> void:
	var over := get_parent().get_viewport()
	var cam := over.get_camera_3d()
	if cam == null:
		return
	cam.cull_mask &= ~Mirror.LAYER
	var want := Vector2i(Vector2(over.get_visible_rect().size) * part)
	if size != want:
		size = want
	var t := cam.get_camera_transform()
	var under := func(v: Vector3) -> Vector3: return Vector3(v.x, -v.y, v.z)
	eye.global_transform = Transform3D(under.call(t.basis.x), -under.call(t.basis.y), under.call(t.basis.z), Vector3(t.origin.x, 2.0 * (level + place.y) - t.origin.y, t.origin.z))
	eye.fov = minf(cam.fov * 1.06, 170.0)
	eye.near = cam.near
	eye.far = cam.far
	for m in waters:
		m.set_shader_parameter("mirror", get_texture())
		m.set_shader_parameter("mirrored", 1.0)
		m.set_shader_parameter("into", eye.get_camera_projection() * Projection(eye.global_transform.affine_inverse() * Transform3D(Basis.IDENTITY, place)))
