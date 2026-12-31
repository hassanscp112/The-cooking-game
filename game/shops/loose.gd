class_name LooseStraw
extends MeshInstance3D
## The loose stalks of hay and straw in a room (mesh "Loose" in its .glb, made by tools/shops/make.py wherever a room uses household/field.py's hay, litter or sheaf).
## One line in the script of a room, after its own paint is set:   LooseStraw.of(self, mesh, paint)
## Lamps, day and embers follow the room's own paint by themselves.

const FAR := 14.0                                            # beyond that they are less than a dot

var room: ShaderMaterial
var own := ShaderMaterial.new()
var _same: Array[StringName] = []


static func of(where: Node3D, what: Mesh, paint: ShaderMaterial) -> LooseStraw:
	if what == null:
		return null
	var o := LooseStraw.new()
	o.name = "Loose"
	o.mesh = what
	o.room = paint
	o.own.shader = preload("res://shops/loose.gdshader")
	for u: Dictionary in o.own.shader.get_shader_uniform_list():
		o._same.append(StringName(u.name))
	o.follow()
	o.own.render_priority = 101                                 # over the ink, or each stalk gets a black line
	o.material_override = o.own
	o.layers = 2
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.visibility_range_end = FAR
	where.add_child(o)
	return o


func _process(_dt: float) -> void:
	if Engine.get_process_frames() % 4 == 0 and is_visible_in_tree():
		follow()


func follow() -> void:
	for k in _same:
		var v: Variant = room.get_shader_parameter(k)
		if v != null and v != own.get_shader_parameter(k):
			own.set_shader_parameter(k, v)
