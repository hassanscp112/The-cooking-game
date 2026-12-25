class_name Many
extends MultiMeshInstance3D
## Things of one sort that lie side by side, like the irons on the manqal, drawn in one go: a phone counts how often it has to draw, not how much.
## One that is taken or lit up draws itself again.

var _mine := {}                  # Item -> its place among them


func _init(most: int) -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.instance_count = most
	multimesh.visible_instance_count = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## every frame: these lie there now. Their places are the world's
func show_these(all: Array[Item]) -> void:
	var now := {}
	var back := global_transform.affine_inverse()
	for it in all:
		if it.skin.material_overlay != null or now.size() >= multimesh.instance_count:
			continue
		if multimesh.mesh == null:
			multimesh.mesh = it.skin.mesh
			material_override = it.skin.material_override
		elif multimesh.mesh != it.skin.mesh:                   # another sort
			continue
		multimesh.set_instance_transform(now.size(), back * it.global_transform * it.skin.transform)
		it.skin.visible = false
		now[it] = now.size()
	for it: Variant in _mine:
		if is_instance_valid(it) and not now.has(it):
			it.skin.visible = true
	_mine = now
	multimesh.visible_instance_count = now.size()


func _exit_tree() -> void:
	for it: Variant in _mine:
		if is_instance_valid(it):
			it.skin.visible = true
	_mine.clear()
