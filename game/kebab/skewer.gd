class_name Skewer
extends Item
## The Iraqi sheesh: one long, wide, flat strip of iron. Zero is where the hand's end begins, the tip looks to -Z. What is on it: minced meat, see Meat.

const LONG := 0.46               # the iron
const FULL := 360.0              # grams of meat it holds

var meat := Meat.new()
var owed := PackedFloat32Array() # fat that has run together but not dripped yet, for every cooking ring


func _init() -> void:
	owed.resize(Meat.CR)


func _dress() -> void:
	super._dress()
	skin.material_override = Paint.mat(card.paint)
	add_child(meat)


func shapes() -> Array:
	if meat.bare():
		return card.solid
	var s := meat.span()
	var t := meat.thick((s.x + s.y) * 0.5)
	return card.solid + [{box = Vector3(0, 0, -(s.x + s.y) * 0.5), half = Vector3(t.x * 0.9, t.y * 0.9, (s.y - s.x) * 0.5)}]


func room() -> float:
	return FULL - meat.grams()


func pack() -> PackedByteArray:
	return var_to_bytes(meat.pack())


func unpack(data: PackedByteArray) -> void:
	if data.size():
		meat.unpack(bytes_to_var(data))
