class_name SauceTool
extends Item
## The herb brush and the wooden spoon: they carry some sauce from a bowl to the fish, and one sees it on them. See sauces.gd

var ml := 0.0                            # how much of it is left on it
var of := {}                             # what it was when it was dipped in: kind -> millilitres, ~salt -> grams
var from_ml := 1.0                       # and how much that was together
var hue := Color.BLACK
var pulpy := 0.0
var degrees := 20.0
var _paint: ShaderMaterial


func _dress() -> void:
	super()
	_paint = ShaderMaterial.new()
	_paint.shader = preload("res://seafood/sauce_tool.gdshader")
	_paint.set_shader_parameter("paint", preload("res://seafood/art/gear.png"))
	_paint.set_shader_parameter("pulp", preload("res://seafood/art/pulp.png"))
	_paint.set_shader_parameter("ends", card.get("wets", -0.03))
	_paint.set_shader_parameter("scoops", 1.0 if card.get("scoops", false) else 0.0)
	skin.material_override = _paint


func holds() -> float:
	return card.loads


func take(what: Dictionary, some: float, c: Color, how_pulpy: float, warm: float) -> void:
	of = what
	ml = some
	from_ml = maxf(some, 0.001)
	hue = c
	pulpy = how_pulpy
	degrees = warm
	show_it()


## that much goes off it. What that was: kind -> millilitres
func give(some: float) -> Dictionary:
	some = minf(some, ml)
	var out := {}
	for k: String in of:
		out[k] = float(of[k]) * some / from_ml
	ml -= some
	show_it()
	return out


func show_it() -> void:
	_paint.set_shader_parameter("sauce", hue)
	_paint.set_shader_parameter("load_", clampf(ml / holds(), 0.0, 1.0))
	_paint.set_shader_parameter("pulpy", pulpy)


func pack() -> PackedByteArray:
	return var_to_bytes([ml, of, from_ml, hue, pulpy, degrees])


func unpack(data: PackedByteArray) -> void:
	var a: Variant = bytes_to_var(data) if data else null
	if a is Array and a.size() == 6 and a[1] is Dictionary and a[3] is Color:
		ml = clampf(a[0], 0.0, holds())
		of = a[1]
		from_ml = maxf(a[2], 0.001)
		hue = a[3]
		pulpy = a[4]
		degrees = a[5]
		show_it()
