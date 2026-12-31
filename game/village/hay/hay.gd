extends Node3D
## What lives in the hay barn: whoever sleeps in the hay (two boots, and a hill that goes up and down), seven hens (hens.gd), and the hay itself, which rustles under one's feet.
## village.gd puts it where the barn stands. Shapes: tools/art/village/house_hay.py and hay_life.py.

const BED := Vector3(3.75, 0.0, -1.55)
const LANTERN := Vector3(1.35, 3.32, 3.75)
const NEAR := 17.0                                           # metres from the middle of the barn: from there on its things are plainer
const MID := 46.0                                            # and from there on they are part of the far barn in village.glb (village.gd, FROM)
const MID_WEAK := 26.0
const BREATHS := 4.4                                         # seconds from one to the next
var about := {}
var hens := preload("res://village/hay/hens.gd").new()
var _hen := ShaderMaterial.new()
var _hay := ShaderMaterial.new()
var _near := ShaderMaterial.new()                             # carts, tools, nests ... (near.gdshader)
var _loose := ShaderMaterial.new()                            # stalks thinner than two dots
var _sleeper := MeshInstance3D.new()
var _chaff := CPUParticles3D.new()
var _stirred := 0.0                                          # somebody has stepped on the sleeper: seconds until the next breath is a quiet one
var _breath := 0.0
var _idle := 0.0                                            # the day only begins when somebody cooks. Until then the hens live on for some minutes, and then the same minutes backwards
var _back := 1.0
var _hour := -1.0
var _feet := {}                                              # number of a person -> [place, metres since the last rustle, how fast it falls]


func _ready() -> void:
	Sfx.learn("res://village/hay/sound/")
	var life: Node = (load("res://village/hay/life.glb") as PackedScene).instantiate()
	_hen.shader = preload("res://village/hay/hen.gdshader")
	_hay.shader = preload("res://village/hay/sleeper.gdshader")
	for m: ShaderMaterial in [_hen, _hay]:
		m.set_shader_parameter("tiles", load("res://assets/village/tiles.png"))
		m.set_shader_parameter("lantern", global_transform * LANTERN)
	_hen.set_shader_parameter("around", global_position)
	_sleeper.name = "Sleeper"
	_sleeper.mesh = (life.get_node("Sleeper") as MeshInstance3D).mesh
	_sleeper.material_override = _hay
	_sleeper.position = BED
	_sleeper.layers = 2
	_sleeper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sleeper.visibility_range_end = 45.0
	add_child(_sleeper)
	hens.set_up((life.get_node("Hen_Weak" if Village.weak else "Hen") as MeshInstance3D).mesh, _hen)
	add_child(hens)
	life.free()
	_stalks()
	_things("res://village/hay/near.glb")


## Everything one gets close to: tools/art/village/hay_near.py. The barn itself is in village.glb and gets plainer at the same distances
func _things(from: String) -> void:
	_near.shader = preload("res://village/hay/near.gdshader")
	_near.set_shader_parameter("tiles", preload("res://shops/tiles.png"))
	_loose.shader = preload("res://village/grass.gdshader")
	_loose.set_shader_parameter("tiles", load("res://assets/village/tiles.png"))
	_loose.render_priority = 101                             # over the ink
	var all: Node = (load(from) as PackedScene).instantiate()
	hang_up(all)
	all.free()


func hang_up(all: Node) -> void:
	for k in ["Near", "Mid", "Loose"]:
		if has_node(k):
			get_node(k).free()
	var ends := MID_WEAK if Village.weak else MID
	if not Village.weak:
		_hang("Near", all.find_child("Near", true, false), _near, 0.0, NEAR)
	_hang("Mid", all.find_child("Mid", true, false), _near, 0.0 if Village.weak else NEAR, ends)
	_hang("Loose", all.find_child("Loose_Weak" if Village.weak else "Loose", true, false), _loose, 0.0, 9.0 if Village.weak else 15.0)


func _hang(n: String, what: MeshInstance3D, paint: Material, from: float, to: float) -> void:
	var one := MeshInstance3D.new()
	one.name = n
	one.mesh = what.mesh
	one.material_override = paint
	one.layers = 2
	one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	one.visibility_range_begin = from
	one.visibility_range_end = to
	add_child(one)


func lit(night: Node) -> void:
	night.lit(_hen, Village.SPOT)
	night.lit(_hay, Village.SPOT)
	night.lit(_near, Village.SPOT)
	night.lit(_loose, Village.SPOT)


func _process(dt: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null or eye.global_position.distance_squared_to(global_position) > 2300.0:
		return
	if Day.hour == _hour:
		_idle += dt * _back
		if _idle > 240.0 or _idle < 0.0:
			_back = -signf(_idle)
	elif absf(Day.hour - _hour) > 0.2:                           # the clock was put on
		_idle = 0.0
		_back = 1.0
	else:
		_idle = move_toward(_idle, 0.0, dt * 0.3)
	_hour = Day.hour
	hens.clock = hens._seconds(Day.hour) + _idle
	_walks(dt)
	_breathes(dt, eye.global_position)


## in for a third of the time, a snore with it, out for the rest
func _breathes(dt: float, ears: Vector3) -> void:
	_stirred = maxf(_stirred - dt, 0.0)
	var t := fposmod(hens.clock, BREATHS) / BREATHS
	var goal := smoothstep(0.0, 0.36, t) * smoothstep(1.0, 0.46, t)
	if _stirred > 1.4:
		goal = 0.25                                              # holds its breath
	elif t < 0.2 and _breath < 0.12 and goal > 0.02 and not has_meta("snores"):
		set_meta("snores", true)
		if ears.distance_to(global_transform * BED) < 14.0:
			Sfx.play("snore", global_transform * (BED + Vector3(0, 0.5, -0.8)), 0.42)
	if t > 0.6 and has_meta("snores"):
		remove_meta("snores")
	_breath = lerpf(_breath, goal, 1.0 - exp(-8.0 * dt))
	hens.stirs["high"] = 0.075 * _breath
	_hay.set_shader_parameter("breath", _breath)
	_hay.set_shader_parameter("toes", smoothstep(0.0, 0.5, _stirred) * (0.55 + 0.45 * sin(_stirred * 11.0)))


## every step in the hay is heard, and whoever lands in it makes the stalks fly
func _walks(dt: float) -> void:
	var back := global_transform.affine_inverse()
	for n in Night.people.size():
		var w: Vector4 = Night.people[n]
		var p := back * Vector3(w.x, w.y, w.z)
		if absf(p.x) > 7.0 or absf(p.z) > 5.0:
			_feet.erase(n)
			continue
		var was: Array = _feet.get(n, [p, 0.0, 0.0])
		var falls: float = (was[0].y - p.y) / maxf(dt, 0.001)
		var far: float = was[1] + Vector2(p.x - was[0].x, p.z - was[0].z).length() + absf(p.y - was[0].y) * 0.5
		var on := p.y > 0.22 and p.y < 3.2 and (p.x < -2.2 or p.x > 2.0)
		if was[2] > 2.2 and falls < 0.6 and _near_hay(p):          # it has just landed
			Sfx.play("hay_fall", global_transform * p, clampf(was[2] * 0.22, 0.5, 1.2))
			_chaff.position = p + Vector3.UP * 0.1
			_chaff.restart()
			far = 0.0
		elif on and far > 0.62:
			Sfx.play("hay_step", global_transform * p, 0.62)
			far = 0.0
		if Vector2(p.x - BED.x, p.z - BED.z - 0.1).length() < 0.95 and (on or far > 0.45) and _stirred < 0.5:
			_stirred = 3.4
			Sfx.play("rustle", global_transform * (BED + Vector3(0, 0.4, 0.4)), 0.6)
		_feet[n] = [p, minf(far, 1.0), lerpf(was[2], falls, 0.5)]


static func _near_hay(p: Vector3) -> bool:
	return p.x < -0.9 or p.x > 1.2 and p.z < 0.5


## a handful of stalks that fly up and sink. One more thing to draw, for a second and a half
func _stalks() -> void:
	var m := ArrayMesh.new()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.004, -0.06, 0), Vector3(0.004, 0.0, 0.012), Vector3(0.0, 0.07, 0), Vector3(0.0, 0.07, 0), Vector3(0.004, 0.0, 0.012), Vector3(-0.004, -0.06, 0)])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0.1, 0.1), Vector2(0.12, 0.12), Vector2(0.1, 0.15), Vector2(0.1, 0.15), Vector2(0.12, 0.12), Vector2(0.1, 0.1)])
	a[Mesh.ARRAY_TEX_UV2] = PackedVector2Array([Vector2(25, 0), Vector2(25, 0), Vector2(25, 0), Vector2(25, 0), Vector2(25, 0), Vector2(25, 0)])      # the tile of hay, TILES in shapes.py
	a[Mesh.ARRAY_COLOR] = PackedColorArray([Color(1, 0.01, 0), Color(1, 0.01, 0), Color(1, 0.01, 0), Color(1, 0.01, 0), Color(1, 0.01, 0), Color(1, 0.01, 0)])
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_chaff.name = "Chaff"
	_chaff.mesh = m
	_chaff.material_override = _hay
	_chaff.layers = 2
	_chaff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_chaff.emitting = false
	_chaff.one_shot = true
	_chaff.amount = 26
	_chaff.lifetime = 1.5
	_chaff.explosiveness = 0.95
	_chaff.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_chaff.emission_sphere_radius = 0.35
	_chaff.direction = Vector3.UP
	_chaff.spread = 60.0
	_chaff.initial_velocity_min = 0.8
	_chaff.initial_velocity_max = 2.1
	_chaff.gravity = Vector3(0, -3.0, 0)
	_chaff.damping_min = 0.8
	_chaff.damping_max = 1.6
	_chaff.angle_min = -180.0
	_chaff.angle_max = 180.0
	_chaff.particle_flag_rotate_y = true
	_chaff.scale_amount_curve = null
	add_child(_chaff)
