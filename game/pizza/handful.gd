class_name Handful
extends Item
## A handful of what is strewn: torn cheese, olives, corn ... It is one thing with so many millilitres in it, and gets smaller while you strew it.

const STEPS := 8                 # sizes it is drawn in

var left := 0.0
var bits: LooseBits = null       # the same once nobody holds it: every piece for itself
var _seen := -1
var ran := 0.0                   # millilitres that have run out of it and that nobody has taken yet
var _had := -1.0                 # millilitres, before the fire got at it


## nothing was done to it yet, it can go back among the others
func fresh() -> bool:
	return _had < 0.0 and _tan == null


func full() -> float:
	return Strewn.KINDS[kind].full


func _dress() -> void:
	card = Cards.all[kind]
	ShapeMath.add_bodies(card.solid, self)
	skin = MeshInstance3D.new()
	skin.material_override = Strewn.paint(kind)
	add_child(skin)
	_wide = 0.036
	left = full()
	show_left()


func _process(dt: float) -> void:
	var loose := holders.is_empty() and carrier == null and not shelved and not on_the_road
	if loose and bits == null and is_inside_tree():
		bits = LooseBits.new(self)
		add_child(bits)
	if bits == null:
		return
	if not loose:
		bits.queue_free()
		bits = null
		skin.layers = 1
		return
	skin.layers = 0                                          # it only says how big it is, and that somebody points at it
	bits.frame(dt)
	bits.material_overlay = skin.material_overlay if skin.material_overlay else _tan


var _tan: ShaderMaterial


## flies through the air, by itself or tossed
func falls() -> bool:
	if afloat and inside:
		return tumbles
	return not freeze and linear_velocity.length() > 0.45


var tumbles := false             # the pan says so, see pan/frying.gd


## for the pan: loose it is a thin layer
func in_pan_box() -> Array:
	var far := bits.far if bits else 0.045
	var high := float(Strewn.KINDS[kind].high) * 0.5 + 0.0006
	return [Vector3(far * 0.8, high, far * 0.8), Transform3D(Basis(), Vector3(0, high, 0))]


## what the fire or the water has done to it: Nature.tan says so. They roll about, so no side of them stays on the iron
func coat(brown: float, boiled: float) -> void:
	brown *= 1.35
	if _tan == null:
		if brown < 0.05 and boiled < 0.05:
			return
		_tan = ShaderMaterial.new()
		_tan.shader = Nature.TAN
		if Strewn.KINDS[kind].soft.x > 0.0 if Strewn.KINDS[kind].has("soft") else false:      # a leaf goes dark
			_tan.set_shader_parameter("boiled_is", Vector3(0.42, 0.50, 0.26))
	_tan.set_shader_parameter("brown", brown)
	_tan.set_shader_parameter("boiled", minf(boiled, 1.0))


## true: it looks smaller now
func show_left() -> bool:
	var n := clampi(ceili(left / full() * STEPS) - 1, 0, STEPS - 1)
	if n == _seen:
		return false
	_seen = n
	if bits:
		bits.count()
	skin.mesh = Strewn.in_hand(kind, n, STEPS)
	return true


## something else in the hand, or more or less of it
func become(what: String, ml: float) -> void:
	if what != kind:
		kind = what
		card = Cards.all[kind]
		skin.material_override = Strewn.paint(kind)
		_seen = -1
	left = clampf(ml, 0.0, full())
	show_left()


## Cheese runs: the heap sinks down, and what has run is no handful any more but lies in the pan or swims in the soup. Who cooks it says so, see cooking/nature.gd
func wear(done: float, gone: float, melted: float, _wet := false) -> void:
	if Nature.of(kind).runs <= 0.0:                          # a leaf goes limp, corn and olives swell a little and then wrinkle
		var d := minf(done, 1.0)
		var leaf: bool = Strewn.KINDS[kind].soft.x > 0.0
		skin.scale = Vector3(1.0 - 0.15 * d, 1.0 - 0.55 * d, 1.0 - 0.15 * d) if leaf else Vector3.ONE * (1.0 + 0.05 * d - 0.16 * gone)
		if bits:
			bits.size = skin.scale.x
			bits.flat = 0.35 + 0.65 * (1.0 - d) if leaf else 1.0
			bits._dirty = true
		return
	if melted <= 0.0:
		return
	if _had < 0.0:
		_had = left
	ran += maxf(0.0, left - _had * (1.0 - melted))
	left = _had * (1.0 - melted)
	show_left()
	skin.scale = Vector3(1.0 + 0.5 * melted, 1.0 - 0.6 * melted, 1.0 + 0.5 * melted)


## in the oven it lies on top of a dish and the heat comes from above: there it doesn't run away underneath, every strand sinks into a flat drop, and they
## are one soft layer that browns
func slump(melted: float) -> void:
	skin.scale = Vector3(1.0 + 0.35 * melted, 1.0 - 0.6 * melted, 1.0 + 0.35 * melted)
	if bits:
		bits.melts(melted)


func pack() -> PackedByteArray:
	return PackedFloat32Array([left]).to_byte_array()


func unpack(data: PackedByteArray) -> void:
	if data.size() == 4:
		left = clampf(data.decode_float(0), 0.0, full())
		show_left()
