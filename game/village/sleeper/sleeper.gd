extends Node3D
## What moves in the long low house: somebody sleeps there under all the quilts there are, and goes on sleeping whoever comes in. The quilts go up and down, the toes twitch,
## the lamp and the wool on their strings swing when one walks past, one board creaks, and then the snoring stops for a moment. The straw mats before the windows are half down
## or up by day, lift a little for whoever comes near, and close at night. Village hangs this into the house: zero on the floor in the middle, +z out of the door. The room is made by
## tools/shops/make_sleeper.py. Nobody has to do anything for any of this and nothing is sent: every device looks where people stand (Night.people) and does the same.

const DIR := "res://village/sleeper/"
const WIDE := [1, 2]                                         # the windows whose mats are up: numbers in room.json, lids
const MATS := 55.0                                           # and so near the mats move
const BREATH := 5.4                                          # seconds from one breath to the next
const LOUDEST := 0.34                                        # of the snoring, beside the bed
const BOARD := Vector2(-1.15, 0.55)                          # the board that creaks lies on the way to the bed
const NEAR_BED := 1.5                                        # metres from the feet: so near somebody asleep notices, in a way
const STARTLED := 3.4                                        # seconds until everything goes on as before
const CALM := 26.0                                           # and so long nothing startles them again
## what swings: its number in room.json, how long its string is (metres), how heavy it is against a push
const HUNG := {"cap": [0.42, 0.7], "lamp": [1.5, 1.0], "wool_a": [0.60, 1.0], "wool_b": [0.60, 1.0], "socks": [0.35, 0.8]}

var about := {}                                              # the house's entry in village.json
var room := {}                                               # room.json: places, lamps, parts
var paint := ShaderMaterial.new()
var loose := ShaderMaterial.new()                            # the same paint for what moves
var _inside := Node3D.new()
var _rest: Array[Transform3D] = []                           # where each part is when nothing happens
var _part := {}                                              # name -> its number
var _swing := {}                                             # name -> [how far it hangs aside (x, z), how fast]
var _mats: MultiMeshInstance3D
var _hinges: Array[Transform3D] = []
var _lift: PackedFloat32Array
var _was := {}                                               # where people were a moment ago
var _on_board := false
var _t := 0.0
var _phase := 0.0                                            # of the breath, 0 to 1
var _said := 0                                               # which half of the breath was heard
var _start := 99.0                                           # seconds since something startled them
var _full := 0.0                                             # how full of air


func _init() -> void:
	name = "Sleeper"
	_build()


func _ready() -> void:
	Sfx.learn(DIR + "sound/")
	var v := get_parent() as Village
	if v:
		_mats.material_override = v._paint                    # they hang outside, in the village's light


## daylight, haze and hour for everything of it. Called once
func lit(night: Night) -> void:
	night.lit(paint)
	night.lit(loose)


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _build() -> void:
	room = JSON.parse_string(FileAccess.get_file_as_string(DIR + "room.json"))
	_inside.name = "Inside"
	add_child(_inside)
	for m: ShaderMaterial in [paint, loose]:
		m.shader = preload("res://village/sleeper/room.gdshader")
		m.set_shader_parameter("tiles", load("res://shops/tiles.png"))
	loose.set_shader_parameter("many", true)
	var model: Node = (load(DIR + "room.glb") as PackedScene).instantiate()
	var parts := {}
	for n: String in ["Room", "Moves", "Lid"]:
		parts[n] = Village.shape(model, n)
	model.free()
	_skin(parts.Room, paint, "Room")
	_skin(parts.Moves, loose, "Moves").custom_aabb = AABB(Vector3(-6, 0, -3), Vector3(12, 5, 6))
	for p: Array in room.parts:
		_part[p[0]] = _rest.size()
		var m: Array = p[1]
		_rest.append(Transform3D(Vector3(m[0], m[1], m[2]), Vector3(m[3], m[4], m[5]), Vector3(m[6], m[7], m[8]), Vector3(m[9], m[10], m[11])))
	for n: String in HUNG:
		_swing[n] = [Vector2.ZERO, Vector2.ZERO]
	_fire()
	_hang_mats(parts.Lid)
	_put(_rest)
	for l: Dictionary in room.lamps:
		var o := OmniLight3D.new()                           # only for hands, hoods and what one carries: the room has its own light (see shops.gd)
		o.light_color = Color("ffd9ac") if l.kind == "lamp" else Color("ffad6b")
		o.light_energy = 0.52 * l.power
		o.omni_range = 4.0
		o.omni_attenuation = 1.3
		o.position = _v(l.at)
		o.light_cull_mask = 1
		_inside.add_child(o)
	_stop()


func _skin(mesh: Mesh, wears: Material, called: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = called
	m.mesh = mesh
	m.material_override = wears
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.layers = 2
	_inside.add_child(m)
	return m


func _stop() -> void:
	var b := StaticBody3D.new()
	b.name = "Solid"
	for s: Array in room.solid:
		var c := CollisionShape3D.new()
		if s[0] == "box":
			c.shape = BoxShape3D.new()
			c.shape.size = _v(s[2]) * 2.0
			c.rotation.y = s[3]
		else:
			c.shape = CylinderShape3D.new()
			c.shape.radius = s[2]
			c.shape.height = s[3] * 2.0
		c.position = _v(s[1])
		b.add_child(c)
	add_child(b)


## small flames over the embers
func _fire() -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = q
	var e := _v(room.marks.embers[0])
	var all := [[0.0, 0.0, 0.36, 0.27], [-0.10, -0.12, 0.28, 0.21], [0.06, 0.13, 0.28, 0.22]]
	m.instance_count = all.size()
	for i in all.size():
		var t: Array = all[i]
		m.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(t[2], t[3], t[2])), e + Vector3(t[0], -0.04, t[1])))
	var f := ShaderMaterial.new()
	f.shader = preload("res://look/flame.gdshader")
	f.set_shader_parameter("grit", load("res://assets/scans/stone.png"))
	var o := MultiMeshInstance3D.new()
	o.name = "Flames"
	o.multimesh = m
	o.material_override = f
	o.layers = 2
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_inside.add_child(o)


func _hang_mats(mesh: Mesh) -> void:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = mesh
	m.instance_count = room.lids.size()
	for l: Array in room.lids:
		var out := _v(l[1])
		_hinges.append(Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), _v(l[0])))
		_lift.append(_by_day(_lift.size()))
	_mats = MultiMeshInstance3D.new()
	_mats.name = "Mats"
	_mats.multimesh = m
	_mats.layers = 2
	_mats.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mats.visibility_range_end = 60.0
	add_child(_mats)
	_show_mats()


## radians a mat stands off from its window: by day two hang half down, where somebody sleeps, and two are up until late, so that one sees the warm room from outside. All are closed in the night
static func _by_day(i := 0) -> float:
	var up := i in WIDE
	return lerpf(0.10, 1.38 if up else 0.80, smoothstep(6.0, 8.0, Day.hour) * smoothstep(23.0 if up else 21.5, 22.0 if up else 20.0, Day.hour))


func _show_mats() -> void:
	for i in _hinges.size():
		var h := _hinges[i]
		_mats.multimesh.set_instance_transform(i, Transform3D(h.basis * Basis(Vector3.RIGHT, -_lift[i] - 0.012 * sin(_t * 0.9 + i * 2.0)), h.origin))


func _put(all: Array[Transform3D]) -> void:
	var rows := PackedVector4Array()
	rows.resize(24)
	for i in all.size():
		var m := all[i]
		for k in 3:
			rows[i * 3 + k] = Vector4(m.basis.x[k], m.basis.y[k], m.basis.z[k], m.origin[k])
	loose.set_shader_parameter("moves", rows)


# ------------------------------------------------------------ every moment

func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	var way := eye.global_position.distance_to(global_position)
	_t += dt
	_inside.visible = Village.sees_home(about, eye.global_position, _inside.visible)
	_plug(not _inside.visible)
	if way > MATS:
		return
	var here: Array[Vector3] = []                            # who is about, in the house's own frame
	for p: Vector4 in Night.people:
		here.append(to_local(Vector3(p.x, p.y, p.z)))
	_blink(here, dt)
	if not _inside.visible:
		return
	_notice(here)
	_breathe(dt)
	_hang(here, dt)
	_put(_now())
	var flick := 0.90 + 0.07 * sin(_t * 7.3) * sin(_t * 3.1) + 0.04 * sin(_t * 16.0)
	paint.set_shader_parameter("embers", flick)
	loose.set_shader_parameter("embers", flick)
	if way < 9.0:
		Sfx.hold("sleeper_hearth", "fire", to_global(_v(room.marks.embers[0])), 0.24, 1.0)


## what the village shows in the door while the room is not drawn
func _plug(on: bool) -> void:
	var v := get_parent() as Village
	if v and v._plugs.has("sleeper") and v._plugs.sleeper.visible != on:
		v._plugs.sleeper.visible = on


static func indoors(p: Vector3) -> bool:
	return absf(p.x) < 5.9 and absf(p.z) < 3.0 and absf(p.y) < 1.5


## a mat lifts for whoever comes near its window, as if the house opened one eye
func _blink(here: Array[Vector3], dt: float) -> void:
	for i in _hinges.size():
		var goes := _by_day(i)
		for p in here:
			if not indoors(p) and Vector2(p.x - _hinges[i].origin.x, p.z - _hinges[i].origin.z).length() < 3.2:
				goes = minf(goes + 0.38, 1.46)
				break
		_lift[i] += (goes - _lift[i]) * (1.0 - exp(-dt * (2.6 if goes > _lift[i] else 0.9)))
	_show_mats()


func _notice(here: Array[Vector3]) -> void:
	var feet := _rest[_part.foot_l].origin
	var on := false
	for p in here:
		if not indoors(p):
			continue
		var q := Vector2(p.x, p.z)
		on = on or q.distance_to(BOARD) < 0.40
		if q.distance_to(Vector2(feet.x, feet.z)) < NEAR_BED:
			_startle()
	if on and not _on_board:
		Sfx.play("floorboard", to_global(Vector3(BOARD.x, 0.0, BOARD.y)), 0.5, randf_range(0.92, 1.06))
		_startle()
	_on_board = on


## a snort, no breath for a moment, and then all is well again
func _startle() -> void:
	if _start < CALM:
		return
	_start = 0.0
	Sfx.play("snort", _mouth(), LOUDEST * 1.25)


func _mouth() -> Vector3:
	return to_global(_rest[_part.cap].origin)


func _breathe(dt: float) -> void:
	_start += dt
	if _start < STARTLED:                                    # a gasp, held, and let go
		var k := _start / STARTLED
		var goes := 1.25 if k < 0.55 else 0.0
		_full += (goes - _full) * (1.0 - exp(-dt * (9.0 if k < 0.55 else 1.7)))
		_phase = 0.62
		_said = 2
		return
	_phase += dt / BREATH
	if _phase >= 1.0:
		_phase -= 1.0
		_said = 0
	if _said == 0:
		_said = 1
		Sfx.play("snore", _mouth(), LOUDEST * randf_range(0.8, 1.0), randf_range(0.96, 1.03))
	elif _said == 1 and _phase > 0.36:
		_said = 2
		Sfx.play("puff", _mouth(), LOUDEST * 0.7)
	_full = smoothstep(0.0, 0.30, _phase) * (1.0 - smoothstep(0.36, 0.72, _phase))


## strings and pendulums. Whoever walks past takes the air along
func _hang(here: Array[Vector3], dt: float) -> void:
	for i in here.size():
		var p := here[i]
		if _was.has(i):
			var v: Vector3 = (p - _was[i]) / maxf(dt, 0.001)
			if v.length() < 12.0:
				for n: String in _swing:
					var o := _rest[_part[n]].origin
					var d := Vector2(p.x - o.x, p.z - o.z).length()
					if d < 1.3 and absf(p.y) < 1.5:
						_swing[n][1] += Vector2(v.x, v.z) * dt * 0.85 * (1.3 - d) / float(HUNG[n][1])
		_was[i] = p
	for n: String in _swing:
		var s: Array = _swing[n]
		s[1] += (-s[0] * 9.8 / float(HUNG[n][0]) - s[1] * 0.8) * dt
		s[0] = (s[0] + s[1] * dt).limit_length(0.32)


func _now() -> Array[Transform3D]:
	var all: Array[Transform3D] = _rest.duplicate()
	for n: String in _swing:
		var a: Vector2 = _swing[n][0]
		var i: int = _part[n]
		var o := _rest[i]
		var turn := Basis(Vector3.RIGHT, -a.y + 0.010 * sin(_t * 1.1 + i)) * Basis(Vector3.BACK, a.x + 0.010 * sin(_t * 0.83 + i * 2.0))
		var from := o.origin + Vector3.UP * (float(HUNG[n][0]) * 0.8 if n == "lamp" else 0.0)      # the lamp's zero is the lamp itself, its string begins far above
		all[i] = Transform3D(turn * o.basis, from + turn * (o.origin - from))
	var q: int = _part.quilts
	all[q].basis = all[q].basis * Basis.from_scale(Vector3(1.0, 1.0 + 0.065 * _full, 1.0 + 0.006 * _full))
	all[_part.cap].origin += Vector3(0.0, 0.014, 0.004) * _full
	var curl := smoothstep(0.0, 0.12, _start) * (1.0 - smoothstep(1.6, 2.6, _start))
	for side: String in ["foot_l", "foot_r"]:
		var i: int = _part[side]
		var way := 1.0 if side == "foot_l" else -1.0
		var itch := maxf(0.0, sin(_t * 0.37 + way) - 0.86) * 7.0 * sin(_t * 9.0)      # now and then one of them scratches the air
		all[i].basis = all[i].basis * Basis(Vector3.UP, 0.05 * way * sin(_t * 0.5)) * Basis(Vector3.BACK, 0.34 * curl - 0.05 * _full + 0.10 * itch)
	return all


## for pictures and tests: everything is there, whoever looks. seconds: how much time has gone by
func stand_in(seconds := 1.4, paint_of_mats: Material = null) -> void:
	set_process(false)
	_inside.show()
	_plug(false)
	if paint_of_mats:
		_mats.material_override = paint_of_mats
	for i in ceili(seconds / 0.04):
		_t += 0.04
		_breathe(0.04)
		_hang([], 0.04)
	for i in _lift.size():
		_lift[i] = _by_day(i)
	_show_mats()
	_put(_now())
