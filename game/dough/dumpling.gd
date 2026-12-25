class_name Dumpling
extends Food
## A bit of dough, pinched off between thumb and finger into a soup. It sinks, swells, and comes up when it is done.
## A food like any other, only that it knows what its dough was made of. Left in too long it goes soft and falls in two when somebody stirs.

const KIND := "dumpling"
const GRAMS := 14.0
const RISES := 0.52              # done so far it comes up
const CROWD := 32                # more than that in one pot, and nobody finds room for another

var mix := {}                    # grams under the larder's names, for this piece as it was made
var puff := 0.0                  # how much leaven had raised its dough
var much := 0.0                  # how done it looks


func _dress() -> void:
	_paint = skin_of(id)
	super._dress()


static func skin_of(seed_: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://dough/dumpling.gdshader")
	m.set_meta("plain", true)
	m.set_shader_parameter("paint", preload("res://dough/dough.png"))
	m.set_shader_parameter("seed", fposmod(seed_ * 1.618, 7.0))
	return m


## `share` of this dough
func made_of(dough: Item, share: float) -> void:
	mix = {}
	for what: Dictionary in [dough.get("mix"), dough.get("loose")]:
		for k: String in what:
			mix[k] = snappedf(float(mix.get(k, 0.0)) + float(what[k]) * share, 0.001)
	puff = dough.get("puff")
	_tell(dough.get("kneaded"))


func _tell(kneaded: float) -> void:
	_paint.set_shader_parameter("puff", puff)
	_paint.set_shader_parameter("kneaded", kneaded)
	var all := 0.0
	for k: String in mix:
		all += float(mix[k])
	Dough.show_specks(_paint, mix, {}, maxf(all, 1.0))


## raw it is heavier than soup, see Bits
func sinks() -> bool:
	return much < RISES


func rides() -> float:
	return -_half[_half.min_axis_index()] * (0.75 if sinks() else 0.30)


func set_cooked(m: float) -> void:
	var below := sinks()
	much = m
	super.set_cooked(m)
	if below != sinks() and afloat:
		var soup := kitchen.get_node_or_null("Liquids") as Liquids
		if soup:
			soup.bits.refit(self)


func sprout() -> Food:
	var f := Dumpling.new()
	f.mix = mix
	f.puff = puff
	f.much = much
	return f


func eaten_to(share: float) -> void:
	skin.scale = Vector3.ONE * sqrt(maxf(0.0, 1.0 - share))


func pack() -> PackedByteArray:
	return var_to_bytes([super.pack(), mix, puff, float(_paint.get_shader_parameter("kneaded"))])


func unpack(data: PackedByteArray) -> void:
	var w: Variant = bytes_to_var(data)
	if w is Array and w.size() == 4 and w[0] is PackedByteArray and w[1] is Dictionary and w[2] is float and w[3] is float:
		super.unpack(w[0])
		mix = w[1]
		puff = clampf(w[2], 0.0, 1.0)
		_tell(clampf(w[3], 0.0, 1.0))
