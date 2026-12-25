class_name Falafel
extends Food
## One falafel, or a piece of one. It is a food like any other, only that it knows what it was mixed from: that gives its colour,
## its taste, and whether it holds together in hot oil. See Mould, which shapes it.

const KIND := "falafel"
const GRAMS := 25.0
const LIKES := 0.35              # holds less than this: it falls apart in the oil

var mix := {}                    # grams under the larder's names, for this piece as it was made
var tone := Color(0.60, 0.60, 0.34)
var holds := 1.0                 # 0 falls apart .. 1 keeps its shape
var fine := 0.7                  # 0 coarse .. 1 smooth


func _dress() -> void:
	_paint = skin_of(id)
	super._dress()
	_tell()


static func skin_of(seed_: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://pan/falafel.gdshader")
	m.set_meta("plain", true)
	m.set_shader_parameter("paint", preload("res://pan/pan.png"))
	m.set_shader_parameter("seed", fposmod(seed_ * 1.618, 7.0))
	return m


## what it is made of: see Mortars.mix_of. `grams` of it are in here
func made_of(what: Dictionary, grams: float) -> void:
	mix = {}
	var all := 0.0
	for k: String in what.mix:
		all += float(what.mix[k])
	for k: String in what.mix:
		mix[k] = snappedf(float(what.mix[k]) * grams / maxf(all, 0.01), 0.01)
	tone = what.colour
	holds = what.holds
	fine = what.fine
	_tell()


func _tell() -> void:
	_paint.set_shader_parameter("colour", tone)
	_paint.set_shader_parameter("ragged", 1.0 - smoothstep(0.2, 0.7, holds))


func sprout() -> Food:
	var f := Falafel.new()
	f.mix = mix
	f.tone = tone
	f.holds = holds
	f.fine = fine
	return f


func eaten_to(share: float) -> void:
	skin.scale = Vector3.ONE * sqrt(maxf(0.0, 1.0 - share))


func pack() -> PackedByteArray:
	return var_to_bytes([super.pack(), mix, tone, holds, fine])


func unpack(data: PackedByteArray) -> void:
	var w: Variant = bytes_to_var(data)
	if w is Array and w.size() == 5 and w[0] is PackedByteArray and w[1] is Dictionary and w[2] is Color:
		super.unpack(w[0])
		mix = w[1]
		tone = w[2]
		holds = w[3]
		fine = w[4]
		_tell()
