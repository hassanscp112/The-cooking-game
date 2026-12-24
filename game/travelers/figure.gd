class_name Figure
## The hooded traveler's body, ready for Traveler.dress(). Made by tools/travelers/traveler.py; the two cloths can have any colour.

const MODEL := preload("res://assets/travelers/traveler.glb")
const FACE_AT := Transform3D(Basis(Vector3(1, 0, 0), 0.10), Vector3(0, 0.140, -0.135))      # just behind the rim of the hood

static var _mats := {}


static func build(cloak := Color.WHITE, tunic := Color.WHITE) -> Skeleton3D:
	var whole := MODEL.instantiate()
	var sk: Skeleton3D = whole if whole is Skeleton3D else whole.find_children("*", "Skeleton3D", true, false)[0]
	if sk.get_parent():
		sk.get_parent().remove_child(sk)
		whole.free()
	sk.owner = null
	var m := _material(cloak, tunic)
	for n: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false):
		n.owner = null
		n.material_override = m
		n.extra_cull_margin = 0.6
	return sk


static func _material(cloak: Color, tunic: Color) -> ShaderMaterial:
	var k := [cloak, tunic]
	if not _mats.has(k):
		var m := ShaderMaterial.new()
		m.shader = preload("res://travelers/traveler.gdshader")
		m.set_shader_parameter("paint", preload("res://assets/travelers/traveler.png"))
		m.set_shader_parameter("cloak", cloak)
		m.set_shader_parameter("tunic", tunic)
		_mats[k] = m
	return _mats[k]


## the glow of the face on the hood around it
static func shine(sk: Skeleton3D, colour: Color, strength: float) -> void:
	for n in sk.get_children():
		if n is MeshInstance3D:
			n.set_instance_shader_parameter("face_light", Vector3(colour.r, colour.g, colour.b) * strength)
