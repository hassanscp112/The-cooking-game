class_name Night
extends Node3D
## The light of the whole place, hour by hour: the sky, the mist, the sun or the moon, the lanterns and what the camp fire throws around.
## The hour comes from day/day.gd, the colours for it from look/hours.gd, the shade of the leaves from look/sun.gd.
## The place only says where its lanterns and its fire are, and hands over the materials that are lit here (`lit`) or burn (`burns`).

const CAMP := 0.85                                           # the travelers' fire beside a good one of the cooks'
const FIRE_HEIGHT := 0.6
const EASES := 1.5                                           # seconds from the light of the menu to that of the game
const EVERY := 0.1                                           # the hours move slowly: the colours are only worked out so often, in seconds
const LIGHT_UP := [18.45, 18.62]                             # when each lantern is lit at dusk, and when it goes out in the morning
const PUT_OUT := [6.35, 6.22]
const AWAY := 5.2                                            # so far from the first lantern nobody sees the shades it throws on the table any more

static var out := 0.0                                        # 1: a cook has put the lanterns out, one after the other. evening/evening.gd turns it
static var sunny := 0.0                                      # how strongly the sun, or the moon, falls on small things near your eyes
static var first := 0                                        # which one goes first
static var people := PackedVector4Array()                    # who throws a shade: feet on the ground (x, y, z) and how tall. day/day.gd keeps it
var lanterns: Array = []                                     # where flames hang, the first one lights the table
var fire_at := Vector3.ZERO                                  # on the ground, in the middle of the camp fire
var key := SpotLight3D.new()
var fire := OmniLight3D.new()
var camp_at := Vector3(0, -50, 0)                            # the travelers' own fire. It always burns as well as it can
var camp := OmniLight3D.new()
var _camp := 0.0                                             # how strong that is just now beside the other one
var high := DirectionalLight3D.new()                         # the sun or the moon on hands, food and people. What stands still works it out by itself
var ink: ShaderMaterial                                      # the outlines, so that they drown in the mist like what they are drawn round
var now := {}                                                # this hour's row of look/hours.gd
var _hung: Array[OmniLight3D] = []
var _lit: Array[ShaderMaterial] = []
var _told := PackedVector4Array()                            # the people as these were told of them
var _told_all := 0
var _spots := {}                                             # those of them that stand in another place with its own pictures of the shade: material -> that place
var _burns := []                                             # [material, what, how much, which lantern or -1]
var _air := Environment.new()
var _sky := ShaderMaterial.new()
var _shafts := ShaderMaterial.new()
var _beams := MeshInstance3D.new()
var _map: Texture2D = load("res://assets/place/sun.png")
var _images := {}                                            # that and the trees from above, for asking here; the village has its own of both
var _wait := 0.0
var _slow := 0.0                                             # seconds this phone has been too slow
var _out := 1.0                                              # how much sun there is where the eye is
var _in := 0.0                                               # 1: it is in a house
var _from := {}                                              # the light before the clock jumped,
var _since := INF                                            # and how long ago that was
const FURTHER := Vector2(2.4, 4.6)                           # in open land the haze begins so much later, and is all there so much later
static var open := 0.0                                       # 1: the eye is in open land, 0: in the wood, where the camp lies
var _eye := Vector3.INF                                      # where it was last


## how strong the travelers' fire is just now beside the cooks' one
func share() -> float:
	return _camp


## the air of the camp, for whoever wants to paint something in it elsewhere
func air() -> Environment:
	return _air


## a material that includes look/evening.gdshaderinc: it is lit from here from now on
## `spot`: it stands somewhere else, with pictures of the shade and a sheet of tree crowns of its own (see Village.SPOT)
func lit(m: ShaderMaterial, spot := {}) -> void:
	m.set_shader_parameter("fire_at", fire_at + Vector3(0, FIRE_HEIGHT, 0))
	m.set_shader_parameter("sun_map", _map)
	m.set_shader_parameter("crowns", load("res://assets/place/crowns.png"))
	if spot:
		_spots[m] = spot
		m.set_shader_parameter("sun_middle", Vector4(spot.middle.x, spot.middle.z, spot.reach.x, spot.reach.y))
		if ResourceLoader.exists(spot.map):
			m.set_shader_parameter("sun_map", load(spot.map))
		if ResourceLoader.exists(spot.crowns):
			m.set_shader_parameter("crowns", load(spot.crowns))
			m.set_shader_parameter("crowns_at", spot.crowns_at)
	_lit.append(m)
	if now:
		_dress(m)


## a flame's glass or glow: `what` of this material is `full` while lantern `which` burns, and 0 when it is out. -1: the cooks' fire's mist, only seen in the dark, -2: that of the travelers' fire, which always burns
func burns(m: ShaderMaterial, what: String, full: float, which: int) -> void:
	_burns.append([m, what, full, which])


## how brightly lantern `i` burns at this hour, 0 to 1: somebody lights one after the other
static func lamp(i: int, hour: float) -> float:
	i = i % LIGHT_UP.size()
	return (1.0 - smoothstep(PUT_OUT[i], PUT_OUT[i] + 0.03, hour) * (1.0 - smoothstep(LIGHT_UP[i], LIGHT_UP[i] + 0.05, hour))) * (1.0 - smoothstep(0.0 if i == first else 0.35, 0.65 if i == first else 1.0, out))


func _ready() -> void:
	for file: String in ["res://assets/place/sun.png", "res://assets/place/crowns.png"]:
		_asked(file)
	var we := WorldEnvironment.new()
	_air.background_mode = Environment.BG_COLOR
	_air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_air.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_air.fog_enabled = true                                  # a wall one looks into, for what moves; what stands still has its own (air_to)
	_air.fog_mode = Environment.FOG_MODE_DEPTH
	_air.fog_depth_begin = 6.0
	_air.fog_depth_curve = 0.8
	_air.fog_density = 1.0
	_air.fog_sky_affect = 0.0
	we.environment = _air
	add_child(we)
	_sky.shader = preload("res://look/sky.gdshader")
	_sky.set_shader_parameter("grit", load("res://assets/scans/moss.png"))
	if ResourceLoader.exists("res://assets/village/horizon.png"):
		_sky.set_shader_parameter("horizon", load("res://assets/village/horizon.png"))
	_sheet(MeshInstance3D.new(), _sky)
	_shafts.shader = preload("res://look/shafts.gdshader")
	_shafts.set_shader_parameter("sun_map", _map)
	_shafts.render_priority = 110                            # over the ink, under what glows
	_sheet(_beams, _shafts)
	# the first lantern is the key: the shadow under a hand tells you how high it is. By day it is the light that falls in under the roof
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
		l.omni_range = 3.0
		l.omni_attenuation = 1.5
		l.position = lanterns[i]
		add_child(l)
		_hung.append(l)
	high.light_cull_mask = 1 | Item.IN_A_POT                 # never hidden, however weak it is: every paint would need a second kind for that
	add_child(high)
	fire.light_color = Color("ff9348")
	fire.omni_range = 8.0
	fire.omni_attenuation = 1.3
	fire.light_cull_mask = 1 | Item.IN_A_POT                 # hands, food and guests; what never moves is on layer 2
	fire.position = fire_at + Vector3(0, FIRE_HEIGHT, 0)
	add_child(fire)
	camp.light_color = fire.light_color
	camp.omni_range = fire.omni_range
	camp.omni_attenuation = fire.omni_attenuation
	camp.light_cull_mask = 1 | Item.IN_A_POT
	camp.position = camp_at + Vector3(0, FIRE_HEIGHT, 0)
	if camp_at.y > -10.0:
		add_child(camp)
	show_hour()


## a sheet over the whole picture
func _sheet(n: MeshInstance3D, m: ShaderMaterial) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	n.mesh = q
	n.material_override = m
	n.extra_cull_margin = 16384.0
	n.layers = 2 | Mirror.LAYER
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(n)


## how much of the sun or the moon reaches a place now, 0 to 1
func sun_at(p: Vector3) -> float:
	var spot := _spot_of(p)
	var mid: Vector3 = spot.get("middle", Sun.MIDDLE)
	var reach: Vector2 = spot.get("reach", Sun.REACH)
	var off := smoothstep(0.853, 0.988, maxf(absf(p.x - mid.x) / reach.x, absf(p.z - mid.z) / reach.y))
	return lerpf(_near_sun(p, spot) if off < 1.0 else 0.0, _far_sun(p, spot) if off > 0.0 else 0.0, off)


## behind the east gate the village's own pictures say it, those with its roofs in them
func _spot_of(p: Vector3) -> Dictionary:
	return Village.SPOT if VillageLand.has(Vector2(p.x, p.z)) and ResourceLoader.exists(Village.SPOT.map) else {}


func _asked(file: String) -> Image:
	if not _images.has(file):
		var i: Image = load(file).get_image()
		if i.is_compressed():
			i.decompress()
		_images[file] = i
	return _images[file]


## out in the forest, the same as sun_sees() in look/evening.gdshaderinc does it
func _far_sun(p: Vector3, spot := {}) -> float:
	var crowns := _asked(spot.get("crowns", "res://assets/place/crowns.png"))
	var at: Vector4 = spot.get("crowns_at", Vector4(-62.0, -46.0, 104.0, 104.0))
	var to: Vector3 = now.to
	var q := Vector2(p.x, p.z) + Vector2(to.x, to.z) / maxf(to.y, 0.20) * maxf(6.5 - p.y, 0.0)
	var i := Vector2i((q - Vector2(at.x, at.y)) / at.z * crowns.get_width())
	if i.x < 0 or i.y < 0 or i.x >= crowns.get_width() or i.y >= crowns.get_height():
		return 1.0
	return smoothstep(0.44, 0.56, crowns.get_pixelv(i).r)


func _near_sun(p: Vector3, spot := {}) -> float:
	var seen := _asked(spot.get("map", "res://assets/place/sun.png"))
	var b := Sun.between(Hours.way(Day.hour))
	var out := 0.0
	for k in 2:
		var q := Sun.into(int(b[k]), spot) * p
		if q.x < 0.0 or q.x >= 1.0 or q.y < 0.0 or q.y >= 1.0:
			return 0.3
		var c := (Sun.cell(int(b[k])) + Vector2(q.x, 1.0 - q.y)) * float(seen.get_width()) / Sun.SIDE
		out += (1.0 if seen.get_pixelv(Vector2i(c)).r <= q.z else 0.0) * (b.z if k else 1.0 - b.z)
	return out


## The clock is about to jump, for the menu has an hour of its own: the light goes over to the new one while you get up from the pot
func eases() -> void:
	_from = now.duplicate()
	_since = 0.0


## works out the light of this hour and hands it to everybody
func show_hour() -> void:
	var h := Day.hour
	now = Hours.at(h)
	var way := Hours.way(h)
	var to := Sun.to(way)
	var free := Hours.unclouded(h) if Hours.day(h) else 1.0
	var b := Sun.between(way)
	now.to = to
	now.light = now.sun * free
	now.glow *= free
	now.steps = Vector2i(int(b.x), int(b.y))
	now.maps = [Sun.into(now.steps.x), Sun.into(now.steps.y)]
	now.cells = Vector4(Sun.cell(int(b.x)).x, Sun.cell(int(b.x)).y, Sun.cell(int(b.y)).x, Sun.cell(int(b.y)).y)
	now.mix = b.z
	now.thin = Vector3(now.air.r, now.air.g, now.air.b)
	if _since < EASES:
		for k: String in _from:
			if k not in ["at", "to", "mix"] and (now[k] is float or now[k] is Color or now[k] is Vector3):
				now[k] = lerp(_from[k], now[k], smoothstep(0.0, EASES, _since))
	for m in _lit:
		_dress(m)
	_air.background_color = now.air
	_air.fog_light_color = now.air
	_air.fog_depth_begin = 6.0 * (1.0 + FURTHER.x * open)
	_air.fog_depth_end = now.far * (1.0 + FURTHER.y * open)
	_air.ambient_light_color = now.near
	_air.ambient_light_energy = now.near_power
	var day := Hours.day(h)
	for s: ShaderMaterial in [_sky, _shafts]:
		s.set_shader_parameter("sun_to", to)
	_sky.set_shader_parameter("air", now.thin)
	_sky.set_shader_parameter("air_glow", now.glow)
	_sky.set_shader_parameter("open", open)
	_sky.set_shader_parameter("sun_light", now.light)
	_sky.set_shader_parameter("lamp_power", lamp(0, h))
	_sky.set_shader_parameter("top", now.top)
	_sky.set_shader_parameter("cloud", now.cloud)
	_sky.set_shader_parameter("disc", Vector3(1.0, 0.86, 0.62) * minf(now.sun.length(), 1.4) if day else Vector3(0.80, 0.86, 0.84) * smoothstep(0.0, 0.3, now.sun.length()))
	_sky.set_shader_parameter("moon", 0.0 if day else 1.0)
	_sky.set_shader_parameter("stars", now.stars)
	_sky.set_shader_parameter("turned", h / 24.0 * TAU)
	_sky.set_shader_parameter("drift", (Day.number * 24.0 + h) * 0.021)
	var beams: Vector3 = now.sun * now.beams * 0.11 * free * free
	_beams.visible = beams.length() > 0.004 and _slow < 6.0
	_shafts.set_shader_parameter("sun_a", now.maps[0])
	_shafts.set_shader_parameter("sun_b", now.maps[1])
	_shafts.set_shader_parameter("sun_cells", now.cells)
	_shafts.set_shader_parameter("sun_mix", now.mix)
	_shafts.set_shader_parameter("beams", beams)
	if ink:
		ink.set_shader_parameter("fade_start", lerpf(8.0, 3.0, now.mist) * (1.0 + open))
		ink.set_shader_parameter("fade_end", lerpf(13.0, 6.0, now.mist) * (1.0 + 1.5 * open))
	key.light_color = now.key
	key.light_energy = now.key_power * (1.0 - 0.75 * out * (1.0 - smoothstep(4.6, 6.0, h) * (1.0 - smoothstep(17.5, 18.5, h))))
	for i in _hung.size():
		_hung[i].light_energy = (0.5 if i else 0.28) * lamp(i, h)
		if _hung[i].light_energy < 0.01:                      # never hidden: without it every paint would have to be prepared once more, see core/warm.gd
			_hung[i].light_energy = 0.0
	for f: Array in _burns:
		f[0].set_shader_parameter(f[1], f[2] * (lamp(f[3], h) if f[3] >= 0 else clampf((now.fire - 0.42) / 0.44, 0.0, 1.0) * (Clearing.fire_glow() if f[3] == -1 else 1.0)))
	var warm: Vector3 = now.light
	var strong := maxf(maxf(warm.x, warm.y), maxf(warm.z, 0.001))
	high.light_color = Color(warm.x / strong, warm.y / strong, warm.z / strong)
	high.set_meta("full", strong * 0.36)
	high.look_at_from_position(to * 5.0, Vector3.ZERO, Vector3.UP)


## one walks out of the wood, and the land opens
func _looks_out(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := cam.global_position
	var want := VillageLand.open_at(Vector2(p.x, p.z))
	var was := open
	open = want if p.distance_to(_eye) > 4.0 else lerpf(open, want, 1.0 - exp(-3.0 * dt))
	if absf(open - want) < 0.002:
		open = want
	if p.distance_to(_eye) > 4.0 and open != was:
		_wait = 0.0
	_eye = p


## noon for good and no mist at all, for a look from high above
func clear_air() -> void:
	set_process(false)
	Day.hour = 13.0
	show_hour()
	_air.fog_enabled = false
	for m in _lit:
		m.set_shader_parameter("haze", Vector4(900.0, 1000.0, 1.0, 0.0))


func _dress(m: ShaderMaterial) -> void:
	m.set_shader_parameter("sky_up", now.up)
	m.set_shader_parameter("sky_down", now.down)
	m.set_shader_parameter("sun_to", now.to)
	m.set_shader_parameter("sun_light", now.light)
	var maps: Array = now.maps
	if _spots.has(m):
		maps = [Sun.into(now.steps.x, _spots[m]), Sun.into(now.steps.y, _spots[m])]
	m.set_shader_parameter("sun_a", maps[0])
	m.set_shader_parameter("sun_b", maps[1])
	m.set_shader_parameter("sun_cells", now.cells)
	m.set_shader_parameter("sun_mix", now.mix)
	m.set_shader_parameter("air", now.thin)
	m.set_shader_parameter("air_glow", now.glow)
	m.set_shader_parameter("haze", Vector4(6.0, now.far, _air.fog_depth_curve, now.mist))
	m.set_shader_parameter("open_land", Vector4(FURTHER.x * open, FURTHER.y * open, VillageLand.OPENS.x, VillageLand.OPENS.y))
	m.set_shader_parameter("lamp_power", lamp(0, Day.hour))


func _process(dt: float) -> void:
	_looks_out(dt)
	_wait -= dt
	if _since < EASES:
		_since += dt
		_wait = 0.0
	if _wait <= 0.0:
		_wait = EVERY
		show_hour()
	if _beams.visible and OS.has_feature("mobile"):          # the beams are the first thing a weak phone does without
		_slow = maxf(_slow + (dt if dt > 1.0 / 27.0 else -dt), 0.0)
	# the fire is never still: two slow swings and a nervous one
	var t := Time.get_ticks_msec() * 0.001
	var f := 0.90 + 0.06 * sin(t * 2.1) + 0.04 * sin(t * 5.3 + 1.0) + 0.05 * sin(t * 11.0 + 3.0 * sin(t * 1.7))
	f = maxf(f * now.fire * Clearing.fire_glow(), 0.01)      # never quite nothing: the strength of the other one is told beside it
	fire.light_energy = 2.2 * f if f > 0.01 else 0.0
	var g: float = now.fire * CAMP * (0.90 + 0.07 * sin(t * 1.9 + 2.0) + 0.04 * sin(t * 4.7) + 0.05 * sin(t * 10.3 + 3.0 * sin(t * 1.5 + 1.0))) if camp_at.y > -10.0 else 0.0
	camp.light_energy = 2.2 * g
	_camp = g / f
	var all := people.duplicate()
	all.resize(12)
	var where := Vector4(camp_at.x, camp_at.y + FIRE_HEIGHT, camp_at.z, _camp)
	var same := all == _told and _told_all == _lit.size()     # who stands still throws the same shade as before
	_told = all
	_told_all = _lit.size()
	for m in _lit:
		m.set_shader_parameter("fire_light", Vector3(1.0, 0.50, 0.21) * 6.5 * f)
		m.set_shader_parameter("camp_at", where)
		if not same:
			m.set_shader_parameter("people", all)
			m.set_shader_parameter("people_n", mini(people.size(), 12))
	# whoever steps out of the shade gets the sun on the hands
	var eye := get_viewport().get_camera_3d()
	if eye:
		var p := eye.global_position
		_shades(p.distance_to(key.global_position))
		var ahead := -eye.global_basis.z
		var want := (sun_at(p) + sun_at(p + ahead * 0.5 + Vector3.DOWN * 0.4) + sun_at(p + ahead * 1.2 + Vector3.DOWN * 0.7)) / 3.0
		_out = lerpf(_out, want, 1.0 - exp(-4.0 * dt))
		_in = lerpf(_in, 1.0 if VillageLand.indoors(p) else 0.0, 1.0 - exp(-4.0 * dt))
	high.light_energy = high.get_meta("full", 0.0) * lerpf(lerpf(0.30, 0.05, _in), 1.0, _out)
	if high.light_energy < 0.01:
		high.light_energy = 0.0
	sunny = high.light_energy


## The first lantern draws everything in its light a second time, for its shades: sixty things and more, as soon as one of them stirs, and the kitten
## always does. From further away it throws none. It stays a light with shades, so the graphics card needs no other paint for it
func _shades(far: float) -> void:
	var none := far > (AWAY - 0.5 if key.shadow_caster_mask == 0 else AWAY)
	if none != (key.shadow_caster_mask == 0):
		key.shadow_caster_mask = 0 if none else 0xFFFFFFFF
