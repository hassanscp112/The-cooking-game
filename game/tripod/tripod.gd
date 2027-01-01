class_name Tripod
extends Node3D
## The cooks' big pot: three poles lashed together over their fire, a chain, the pot and its ladle. It starts empty.
## The place owns the fire (world/clearing.gd), the liquids fill the pot (liquid/liquids.gd); this is what stands and hangs there.
## The travelers have one of their own before the cart, with soup in it: camp_tripod.gd.

const MODEL := "res://tripod/tripod.glb"
const POT := 39803               # its number, the same for everybody; nobody else gives it away
const PIVOT := 1.93              # the same numbers as in tools/art/tripod.py
const CROSS := 2.0
const FOOT := 1.05
const TURNED := 160.0            # the wide gap between two of the poles looks to the cart: there the cook stands
const TURN := [250.0, 348.0, 110.0]
const PASS := 0.060

var kitchen: Kitchen
var place := Clearing.FIRE       # over which fire it stands,
var number := POT                # the number of its pot,
var turned := TURNED             # and how it is turned
var pot := Hung.new()
var _shine := OmniLight3D.new()
var _fire: OmniLight3D


## Every ladle looks like this, whenever it is made: with any other picture on it, its handle is all patches
static func spoon() -> ShaderMaterial:
	if _spoon == null:
		_spoon = iron("res://assets/scans/wood.png")
	return _spoon


static var _spoon: ShaderMaterial


static func iron(third := "") -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://tripod/iron.gdshader")
	m.set_shader_parameter("tile_a", preload("res://tripod/iron.png"))
	m.set_shader_parameter("tile_b", preload("res://tripod/rust.png"))
	m.set_shader_parameter("tile_c", load(third if third else "res://assets/scans/ash.png"))
	m.set_shader_parameter("soot", third == "")
	return m


func _ready() -> void:
	position = place
	var night: Night = null
	for n in kitchen.get_parent().get_children():
		if n is Clearing:
			night = n.night
	for part in [["Poles", ["wood", "burned", "bark"], Color(1.0, 0.73, 0.52)], ["Pole_Ends", ["log_end", "burned", "moss"], Color.WHITE], ["Heaps", ["earth", "leaves", "moss"], Color.WHITE]]:
		var m := ShaderMaterial.new()
		m.shader = preload("res://look/scan.gdshader")
		for i in 3:
			m.set_shader_parameter("tile_" + "abc"[i], load("res://assets/scans/%s.png" % part[1][i]))
		m.set_shader_parameter("tint", part[2])
		_still(part[0], m, night).rotation_degrees.y = turned
	var rope := ShaderMaterial.new()
	rope.shader = preload("res://look/scan.gdshader")
	for t in ["tile_a", "tile_b", "tile_c"]:
		rope.set_shader_parameter(t, preload("res://tripod/rope.png"))
	_still("Lashing", rope, night).rotation_degrees.y = turned
	_shine.light_color = Color("ffa050")                      # what the flames round the belly throw into the soup, on the ladle and the hands
	_shine.omni_range = 1.1
	_shine.omni_attenuation = 0.8
	_shine.light_cull_mask = 1 | 4
	_shine.position = Vector3(0.0, 1.35, 0.0)
	add_child(_shine)
	_fire = night.fire if night else null
	_solid()
	pot.top = position + Vector3(0, PIVOT, 0)
	pot.legs = legs()
	pot.setup("cauldron", number, pot.hanging(Vector2.ZERO), kitchen)
	kitchen.add_item(pot)
	var metal := iron()
	pot.skin.material_override = metal
	pot.chain = _still("Chain", metal, null)
	pot.chain.position = Vector3(0, PIVOT, 0)
	pot.chain.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for m: ShaderMaterial in [metal] + ([spoon()] if number == POT else []):
		if night:
			night.lit(m)
		m.set_shader_parameter("fire_at", position + Vector3(0, 0.30, 0))
	_ladle()


## it leans in the pot from the start
func _ladle() -> void:
	for it in kitchen.items:
		if it.kind == "ladle" and not it.has_meta("on_table") and it.id < 1000:      # the cart's own: the bakers have another one
			it.set_meta("on_table", it.home)                 # its place on the cart, for the tests
			it.home = pot.global_transform * pot.leaning(it, pot.waits())
			it.global_transform = it.home


func _still(part: String, m: ShaderMaterial, night: Night) -> MeshInstance3D:
	var n := Paint.part(MODEL, part)
	n.material_override = m
	n.layers = 2
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	if night:
		night.lit(m)
	return n


## where its three feet stand, degrees round the fire: 0 is towards the forest, 90 to the east
func legs() -> Array:
	return TURN.map(func(d: float) -> float: return fposmod(d + turned - TURNED, 360.0))


## the poles stop hands and falling things
func _solid() -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	b.set_meta("poles", true)                                # a hand with a ladle looks past them, see input/flat_hands.gd
	for i in 3:
		var a := deg_to_rad(legs()[i])
		var foot := Vector3(sin(a), 0, -cos(a)) * FOOT
		var up := (Vector3(0, CROSS, 0) + Vector3(cos(a), 0, sin(a)) * PASS - foot).normalized()
		ShapeMath.add_bodies([{bar = foot, to = foot + up * 2.4, r = 0.050}], b)
	add_child(b)
	for i in 3:                                              # the place keeps people out of the fire, this only off the feet
		var a := deg_to_rad(legs()[i])
		kitchen.blocks.append(Vector3(position.x + sin(a) * FOOT, position.z - cos(a) * FOOT, 0.27))
		kitchen.blocks.append(Vector3(position.x + sin(a) * FOOT * 0.76, position.z - cos(a) * FOOT * 0.76, 0.22))      # they lean inwards: at your belly's height the pole is here


func _process(_dt: float) -> void:
	if not is_instance_valid(pot):                           # nobody takes it away, but if it ever is gone the rest goes on
		return
	_shine.light_energy = (_fire.light_energy if _fire else 2.0) * (0.55 + 0.5 * Hung.heat(pot.lift))
	_shine.position.y = 1.35 + pot.lift


## how hot it is under a vessel, 0 to 1
func heat_under(v: Item) -> float:
	var p := v.global_position - position
	if is_instance_valid(pot) and v == pot and pot.where == "chain":
		return Clearing.fire_power() * Hung.heat(pot.lift) if pot.top.distance_to(position) < 3.0 else 0.0      # on a journey it may hang somewhere else
	return Clearing.fire_power() * smoothstep(1.3, 0.7, p.y) if Vector2(p.x, p.z).length() < 0.45 else 0.0


func tidy() -> void:
	if is_instance_valid(pot):
		pot.calm()
