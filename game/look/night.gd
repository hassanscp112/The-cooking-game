class_name Night
extends Node3D
## The light of the whole place: evening air, fog, moon, lanterns and what the camp fire throws around.
## The place only says where its lanterns and its fire are, and hands over the materials the fire lights by itself (`lit`).

## THE dial: 0 is Hassan's first picture (nearly night), 1 is the second one (blue-green evening). Everything below follows it.
const EVENING := 0.5
## what it is at 0 and at 1
const AIR := [Color("262a26"), Color("3e6067")]  # the fog and the sky: far things turn into this
const AMBIENT := [Color("7d8a84"), Color("8fa3a0")]
const AMBIENT_POWER := [0.42, 0.8]
const MOON_POWER := [0.08, 0.2]
const KEY_POWER := [0.72, 0.92]                  # the lantern over the table
const FIRE_POWER := [0.78, 1.0]
const FIRE_HEIGHT := 0.6

var lanterns: Array = []                         # where flames hang, the first one lights the table
var fire_at := Vector3.ZERO                      # on the ground, in the middle of the camp fire
var key := SpotLight3D.new()
var fire := OmniLight3D.new()
var _lit: Array[ShaderMaterial] = []


## a material with `fire_at` and `fire_light` (scan, leaf and ember shaders): the fire lights it from now on
func lit(m: ShaderMaterial) -> void:
	m.set_shader_parameter("fire_at", fire_at + Vector3(0, FIRE_HEIGHT, 0))
	_lit.append(m)


static func dial(ends: Array) -> Variant:
	return lerp(ends[0], ends[1], EVENING)


func _ready() -> void:
	var air: Color = dial(AIR)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = air
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = dial(AMBIENT)
	e.ambient_light_energy = dial(AMBIENT_POWER)
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.fog_enabled = true                                     # a wall one looks into, in the colour of the evening
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = air
	e.fog_depth_begin = 6.0
	e.fog_depth_end = 34.0
	e.fog_depth_curve = 0.8
	e.fog_density = 1.0
	e.fog_sky_affect = 0.0
	we.environment = e
	add_child(we)
	# the first lantern is the key: the shadow under a hand tells you how high it is
	key.light_color = Color("ffb273")
	key.light_energy = dial(KEY_POWER)
	key.spot_range = 5.2
	key.spot_angle = 68.0
	key.spot_angle_attenuation = 0.8
	key.spot_attenuation = 0.75
	key.shadow_enabled = true
	key.shadow_bias = 0.03
	key.shadow_normal_bias = 0.7
	key.shadow_opacity = 0.9
	add_child(key)
	key.look_at_from_position(lanterns[0] + Vector3(0.03, -0.02, -0.03), Vector3(-0.05, 0.9, 0.02), Vector3.RIGHT)
	for i in lanterns.size():
		var l := OmniLight3D.new()
		l.light_color = Color("ff9f52")
		l.light_energy = 0.5 if i else 0.28
		l.omni_range = 3.0
		l.omni_attenuation = 1.5
		l.position = lanterns[i]
		add_child(l)
	var moon := DirectionalLight3D.new()                     # it only parts the shapes from the night
	moon.light_color = Color("8fb6c2")
	moon.light_energy = dial(MOON_POWER)
	add_child(moon)
	moon.look_at_from_position(Vector3(3.0, 4.0, -2.6), Vector3.ZERO)
	fire.light_color = Color("ff9348")
	fire.omni_range = 8.0
	fire.omni_attenuation = 1.3
	fire.light_cull_mask = 1                                 # hands, food and guests; what never moves is on layer 2
	fire.position = fire_at + Vector3(0, FIRE_HEIGHT, 0)
	add_child(fire)


## the fire is never still: two slow swings and a nervous one
func _process(_dt: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	var f := 0.90 + 0.06 * sin(t * 2.1) + 0.04 * sin(t * 5.3 + 1.0) + 0.05 * sin(t * 11.0 + 3.0 * sin(t * 1.7))
	f *= dial(FIRE_POWER) * Clearing.fire_glow()
	fire.light_energy = 2.2 * f
	for m in _lit:
		m.set_shader_parameter("fire_light", Vector3(1.0, 0.50, 0.21) * 6.5 * f)
