class_name BigPotPlace
extends Node3D
## The place of the big pot: a ring of field stones with a wood fire in it, the pot on top, and its long ladle, which always stands in it.
## The liquids fill the pot (liquid/liquids.gd), the fire burns by the one rule for every fire (fire/hearth.gd), the ladle does the stirring (ladle.gd).

const FILE := "res://bigpot/bigpot.glb"
const POT := 39801               # their numbers, the same for everybody; nobody else gives these away
const LADLE := 39802
const STONES := 0.62             # how far they reach from the middle
const FEET := 0.63               # and how near one's feet get

var kitchen: Kitchen
var pot: BigPot
var ladle: BigLadle
var hearth: Hearth
var _shine := OmniLight3D.new()
var _metal: Array[ShaderMaterial] = []
var _night: Night


func _ready() -> void:
	transform = Places.at("big_pot")
	for n in kitchen.get_parent().get_children():
		if n is Clearing:
			_night = n.night
	var stones := ShaderMaterial.new()
	stones.shader = preload("res://look/scan.gdshader")
	for i in 3:
		stones.set_shader_parameter("tile_" + "abc"[i], load("res://assets/scans/%s.png" % ["stone", "burned", "moss"][i]))
	var ring := Paint.part(FILE, "Stones")
	ring.material_override = stones
	ring.layers = 2
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	ShapeMath.add_bodies([{can = 0.0, to_y = 0.27, r = STONES}], body)
	add_child(body)
	kitchen.blocks.append(Vector3(position.x, position.z, FEET))
	pot = _bring("bigpot", POT, global_transform)
	ladle = _bring("bigladle", LADLE, global_transform)
	ladle.stand_in(pot)
	_metal = [_iron(), _iron("res://assets/scans/wood.png")]
	pot.skin.material_override = _metal[0]
	ladle.skin.material_override = _metal[1]
	ladle.skin.layers = 2
	if _night:
		for m: ShaderMaterial in [stones] + _metal:
			_night.lit(m)
	_shine.light_color = Color("ff9a48")                      # what comes out of the mouth: on the ground, the wood and your shins
	_shine.omni_range = 1.5
	_shine.light_cull_mask = 1 | 4                            # not the pot itself, that is too close to it
	_shine.omni_attenuation = 0.9
	_shine.position = Vector3(0, 0.20, 0.52)
	add_child(_shine)
	if kitchen.has_node("Fire"):
		_light()
	else:
		kitchen.ready.connect(_light, CONNECT_ONE_SHOT)       # the fires come after this part


## a cook has moved it, see moves/
func station_moved(station: String, _by: Transform3D) -> void:
	if station == "big_pot":
		for m in _metal:
			m.set_shader_parameter("hearth_at", global_transform * Vector3(0, 0.12, 0.04))
		ladle.calm()


func _bring(kind: String, id: int, at: Transform3D) -> Item:
	return kitchen.thing(id) if kitchen.thing(id) else kitchen.make(kind, id, at)


func _iron(third := "") -> ShaderMaterial:
	var m := Tripod.iron(third)
	m.set_shader_parameter("tile_a", load("res://bigpot/dark.png" if third else "res://bigpot/copper.png"))
	m.set_shader_parameter("tile_b", load("res://tripod/rust.png" if third else "res://bigpot/dark.png"))
	if third == "":
		m.set_shader_parameter("middling", 0.39)
		m.set_shader_parameter("ragged", 1.1)
		m.set_shader_parameter("polish", 0.55)
	m.set_shader_parameter("hearth_at", global_transform * Vector3(0, 0.12, 0.04))
	return m


func _light() -> void:
	hearth = Fire.light(kitchen, "big_pot", self, Transform3D(Basis(), Vector3(0, 0.02, 0.06)), 1.5)


func _process(_dt: float) -> void:
	if hearth == null:
		return
	var t := Time.get_ticks_msec() * 0.001 + 5.0
	var f := (0.90 + 0.07 * sin(t * 2.3) + 0.05 * sin(t * 6.1 + 1.0) + 0.05 * sin(t * 12.0 + 3.0 * sin(t * 1.9))) * (0.25 + 0.75 * hearth.flame)
	_shine.light_energy = 1.5 * f
	for m in _metal:
		m.set_shader_parameter("hearth_light", Vector3(1.0, 0.50, 0.21) * 1.5 * f)


## how hot it is under a vessel, 0 to 1
func heat_under(v: Item) -> float:
	return clampf(0.75 * hearth.flame + 0.35 * hearth.embers, 0.0, 1.0) if v == pot and hearth else 0.0


func tidy() -> void:
	ladle.calm()


func pack() -> Array:
	return ladle.state()


func unpack(w: Array) -> void:
	ladle.take_state(w)
