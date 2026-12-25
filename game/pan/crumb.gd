class_name FalafelCrumb
extends Curd
## What is left of a falafel that didn't hold together.

var mixed := {}
var tone := Color(0.60, 0.60, 0.34)


func _dress() -> void:
	super._dress()
	skin.material_override = Falafel.skin_of(id)
	skin.scale = Vector3.ONE * size()
	_tell()


func size() -> float:
	return 0.55 + 0.35 * fposmod(id * 0.618, 1.0)


func made_of(o: Falafel, grams: float) -> void:
	mass = grams * 0.001
	tone = o.tone
	mixed = o.mix
	_tell()


func _tell() -> void:
	var m: ShaderMaterial = skin.material_override
	m.set_shader_parameter("colour", tone)
	m.set_shader_parameter("ragged", 1.0)


func larder() -> String:
	return "falafel"


func mix() -> Dictionary:
	return mixed


func look(done: float, brown: PackedFloat32Array) -> void:
	var m: ShaderMaterial = skin.material_override
	m.set_shader_parameter("cooked", clampf(done, 0.0, 1.0))
	m.set_shader_parameter("over", clampf(done - 1.0, 0.0, 1.0))
	m.set_shader_parameter("seared", true)
	m.set_shader_parameter("brown_to", Vector3(brown[0], brown[1], brown[2]))
	m.set_shader_parameter("brown_from", Vector3(brown[3], brown[4], brown[5]))


func pack() -> PackedByteArray:
	return var_to_bytes([tone, mixed, mass])


func unpack(data: PackedByteArray) -> void:
	var w: Variant = bytes_to_var(data)
	if w is Array and w.size() == 3 and w[0] is Color and w[1] is Dictionary and w[2] is float:
		tone = w[0]
		mixed = w[1]
		mass = clampf(w[2], 0.001, 0.05)
		_tell()
