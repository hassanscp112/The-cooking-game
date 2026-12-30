class_name VillageLife
extends Node3D
## What lives between the houses: six sheep on the hill, one of them with a bell, three ducks asleep on the brook, swifts, butterflies, and glow-worms at night.
## Sheep and ducks follow the clock alone, so all players see them in the same places. Only what feet do to them is added on top: sheep step aside for whoever comes quickly, and the
## bold ones come to look at somebody who stands still. Shapes and homes: tools/art/village/beasts.py. No face: a sheep's head is black with nothing in it, a duck hides its own.

const HENS := preload("res://village/hay/hens.gd")
## wool; a: 1 it wears the bell
const WOOL: Array[Color] = [Color(0.40, 0.36, 0.29, 1.0), Color(0.36, 0.325, 0.265, 0.0), Color(0.42, 0.385, 0.32, 0.0), Color(0.135, 0.105, 0.083, 0.0), Color(0.34, 0.30, 0.24, 0.0), Color(0.265, 0.235, 0.195, 0.0)]
const BIG: Array[float] = [1.06, 1.0, 0.95, 0.98, 0.90, 0.84]
const BOLD: Array[int] = [0, 3]
## where the flock grazes, one place after the other, and where it sleeps
const TOUR: Array[Vector2] = [Vector2(92.0, 1.5), Vector2(86.5, 4.0), Vector2(79.5, 6.5), Vector2(73.0, 10.0), Vector2(80.5, 1.5), Vector2(89.0, -2.0), Vector2(98.0, 2.5), Vector2(105.5, 5.5), Vector2(112.5, 11.0), Vector2(104.0, 7.5)]
const FOLD := Vector2(83.5, 3.0)
const STAYS := 78.0                                          # seconds the flock stays in one place
const SLOT := 13.0                                           # seconds a sheep grazes on one spot
const WALK := 0.75                                           # metres a second
const FEAR := 2.3
const SEEN := 75.0
## feathers; a: how green its head is
const FEATHERS: Array[Color] = [Color(0.40, 0.375, 0.33, 1.0), Color(0.29, 0.215, 0.14, 0.0), Color(0.33, 0.25, 0.165, 0.0)]
const POOL: Array[Vector2] = [Vector2(63.1, 49.2), Vector2(64.6, 60.3), Vector2(65.4, 62.6), Vector2(62.9, 46.8)]      # quiet water beside the roofed bridge
var _wool := ShaderMaterial.new()
var _down := ShaderMaterial.new()
var _small := []                                             # the paints of what only follows the time
var _sheep := MultiMeshInstance3D.new()
var _ducks := MultiMeshInstance3D.new()
var _shades := MultiMeshInstance3D.new()
var _all := []
var _still := {}                                             # number of a person -> [where, how long it has stood there, how fast]
var _idle := 0.0                                             # the day only begins when somebody cooks. Until then they live on for some minutes, and then the same minutes backwards
var _back := 1.0
var _hour := -1.0
var _word := 6.0
var _quack := 9.0


func _ready() -> void:
	name = "Life"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Sfx.learn("res://village/life/sound/")
	var life: Node = (load("res://village/life/life.glb") as PackedScene).instantiate()
	for m: ShaderMaterial in [_wool, _down]:
		m.shader = preload("res://village/life/beast.gdshader")
		m.set_shader_parameter("tiles", load("res://assets/village/tiles.png"))
	_down.set_shader_parameter("swims", true)
	_herd(_sheep, "Sheep", (life.get_node("Sheep") as MeshInstance3D).mesh, _wool, WOOL, SEEN)
	_herd(_ducks, "Ducks", (life.get_node("Duck") as MeshInstance3D).mesh, _down, FEATHERS, 45.0)
	life.free()
	_shade()
	for i in WOOL.size():
		_all.append({at = Vector2.INF, off = Vector2.ZERO, way = i * 1.3, step = 0.0, pose = Color(), scare = 0.0, rang = 0.0})
	var homes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://village/life/homes.json"))
	var fly := PackedVector3Array()
	for p: Array in homes.fly:
		fly.append(Vector3(p[0], p[1], p[2]))
	var glow := PackedVector3Array()
	for p: Array in homes.glow:
		glow.append(Vector3(p[0], p[1], p[2]))
	var sky := PackedVector3Array()
	sky.resize(9)
	sky.fill(Vector3(104.0, 4.0, 46.0))
	_many("Swifts", 0, sky, [Color(0.030, 0.027, 0.028)], _crescent(), 100.0)
	_many("Butterflies", 1, fly, [Color(0.50, 0.47, 0.38), Color(0.52, 0.36, 0.09), Color(0.42, 0.17, 0.06), Color(0.21, 0.26, 0.38)], _wings(), 32.0)
	_many("GlowWorms", 2, glow, [Color(0.55, 0.85, 0.25)], _dot(), 60.0)


func lit(night: Node) -> void:
	for m: ShaderMaterial in [_wool, _down] + _small:
		night.lit(m, Village.SPOT)


func _herd(one: MultiMeshInstance3D, called: String, mesh: Mesh, paint: Material, colours: Array[Color], far: float) -> void:
	one.name = called
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.use_custom_data = true
	m.mesh = mesh
	m.instance_count = colours.size()
	for i in colours.size():
		m.set_instance_color(i, colours[i])
	one.multimesh = m
	one.material_override = paint
	one.layers = 2
	one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	one.visibility_range_end = far
	add_child(one)


func _shade() -> void:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = PlaneMesh.new()
	(m.mesh as PlaneMesh).size = Vector2(1.05, 1.75)
	m.instance_count = WOOL.size()
	var s := ShaderMaterial.new()
	s.shader = preload("res://cats/shade.gdshader")
	_shades.name = "Shades"
	_shades.multimesh = m
	_shades.material_override = s
	_shades.layers = 2
	_shades.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shades.visibility_range_end = 40.0
	add_child(_shades)


func _many(called: String, kind: int, homes: PackedVector3Array, colours: Array[Color], mesh: Mesh, far: float) -> void:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.use_custom_data = true
	m.mesh = mesh
	m.instance_count = homes.size()
	var luck := RandomNumberGenerator.new()
	luck.seed = 77 + kind
	for i in homes.size():
		m.set_instance_transform(i, Transform3D(Basis(), homes[i]))
		m.set_instance_color(i, colours[i % colours.size()])
		m.set_instance_custom_data(i, Color(luck.randf(), luck.randf(), luck.randf(), luck.randf()))
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://village/life/small.gdshader")
	paint.set_shader_parameter("kind", kind)
	paint.render_priority = 103                               # over the ink
	_small.append(paint)
	var one := MultiMeshInstance3D.new()
	one.name = called
	one.multimesh = m
	one.material_override = paint
	one.layers = 2
	one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	one.custom_aabb = AABB(Vector3(40, -2, -20), Vector3(150, 40, 130))
	one.set_meta("far", far)
	add_child(one)


static func _mesh(corners: PackedVector3Array, uv: PackedVector2Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = corners
	a[Mesh.ARRAY_TEX_UV] = uv
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## a swift is a crescent and nothing else: its short body lies hidden in the bow of its wings
static func _crescent() -> ArrayMesh:
	var v := PackedVector3Array()
	for k: float in [-1.0, 1.0]:
		var p: Array[Vector3] = [Vector3(0, 0, 0.10), Vector3(0, 0, -0.07), Vector3(k * 0.15, 0, 0.085), Vector3(k * 0.17, 0, 0.005), Vector3(k * 0.33, 0, -0.13)]
		v.append_array([p[0], p[1], p[2], p[2], p[1], p[3], p[2], p[3], p[4]])
	var uv := PackedVector2Array()
	uv.resize(v.size())
	return _mesh(v, uv)


static func _wings() -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	for k: float in [-1.0, 1.0]:                             # a big wing in front, a small one behind it, each side
		v.append_array([Vector3(0, 0, 0.012), Vector3(k * 0.050, 0, 0.042), Vector3(k * 0.042, 0, -0.004), Vector3(0, 0, 0.004), Vector3(k * 0.038, 0, -0.008), Vector3(k * 0.022, 0, -0.036)])
		uv.append_array([Vector2.ZERO, Vector2.ONE, Vector2(0.6, 0.6), Vector2.ZERO, Vector2(0.6, 0.6), Vector2(0.6, 0.3)])
	return _mesh(v, uv)


static func _dot() -> ArrayMesh:
	var q: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	for p in q:
		v.append(Vector3(p.x, p.y, 0))
		uv.append(p * 0.5 + Vector2(0.5, 0.5))
	return _mesh(v, uv)


static func _luck(i: int, k: int, what: int) -> float:
	return (hash(Vector4i(i, k, what, 311)) % 10007) / 10007.0


func _process(dt: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	var at := eye.global_position
	var h := Day.hour
	var day := smoothstep(5.2, 6.4, h) * smoothstep(20.3, 19.3, h)
	var out := at.x > 36.0
	for n: Node in get_children():
		if n.has_meta("far"):
			(n as Node3D).visible = out and (h < 6.4 or h > 19.3 if n.name == &"GlowWorms" else day > 0.12)
	for m: ShaderMaterial in _small:
		m.set_shader_parameter("day", day)
	_sheep.visible = out
	_ducks.visible = out
	_shades.visible = out
	if not out:
		return
	if h == _hour:
		_idle += dt * _back
		if _idle > 240.0 or _idle < 0.0:
			_back = -signf(_idle)
	elif absf(h - _hour) > 0.2:                                  # the clock was put on
		_idle = 0.0
		_back = 1.0
	else:
		_idle = move_toward(_idle, 0.0, dt * 0.3)
	_hour = h
	var t: float = HENS._seconds(h) + _idle
	var feet := _who(dt)
	for i in _all.size():
		_one(i, t, dt, feet)
	_swim(t)
	_talk(dt, at)


## everybody about: [where, how fast, how long it has stood still]
func _who(dt: float) -> Array:
	var out := []
	for n in Night.people.size():
		var w: Vector4 = Night.people[n]
		var p := Vector2(w.x, w.z)
		var was: Array = _still.get(n, [p, 0.0, 0.0])
		var fast := lerpf(was[2], minf(p.distance_to(was[0]) / maxf(dt, 0.001), 6.0), 1.0 - exp(-10.0 * dt))
		_still[n] = [p, was[1] + dt if fast < 0.15 else 0.0, fast]
		out.append([p, fast, _still[n][1]])
	return out


## the k-th spot where it grazes
func _spot(i: int, k: int) -> Vector2:
	var t := k * SLOT + _luck(i, 0, 5) * SLOT
	var flock := TOUR[posmod(int(t / STAYS), TOUR.size())]
	var a := _luck(i, k, 1) * 1.1 + i * TAU / WOOL.size()
	return _free(flock + Vector2(cos(a), sin(a)) * (1.5 + 2.1 * _luck(i, k, 2)))


static func _free(p: Vector2) -> Vector2:
	for c: Variant in 3:
		var room := VillageLand.room_at(p)
		if room > 0.15:
			break
		var e := 0.4
		var g := Vector2(VillageLand.room_at(p + Vector2(e, 0)) - VillageLand.room_at(p - Vector2(e, 0)), VillageLand.room_at(p + Vector2(0, e)) - VillageLand.room_at(p - Vector2(0, e)))
		if g.length() < 0.01:
			break
		p += g.normalized() * (0.3 - room)
	return p


## where it is, and what it does: [place, "goes", "eats", "looks" or "lies", how long already]
func _does(i: int, t: float) -> Array:
	var h := Day.hour
	var own := i * 0.06
	if h < 5.7 + own or h > 20.0 - own:                         # at night they lie close to each other
		var a := i * TAU / WOOL.size() + 0.4
		return [FOLD + Vector2(cos(a), sin(a)) * (1.15 + 0.25 * _luck(i, 0, 3)), "lies", 9.0]
	var k := int(t / SLOT)
	var u := t - k * SLOT
	var noon := h > 12.6 + own and h < 14.4 + own
	if noon and i != 4:                                          # they chew it all once more. One of them never has enough
		k = int(HENS._seconds(12.6 + own) / SLOT)
		return [_spot(i, k), "lies", 9.0]
	var a := _spot(i, k - 1)
	var b := _spot(i, k)
	var took := minf(a.distance_to(b) / WALK, SLOT * 0.7)
	if u < took:
		return [a.lerp(b, u / took), "goes", u]
	return [b, "looks" if _luck(i, k, 4) < 0.16 else "eats", u - took]


func _one(i: int, t: float, dt: float, feet: Array) -> void:
	var s: Dictionary = _all[i]
	var d := _does(i, t)
	var base: Vector2 = d[0]
	var what: String = d[1]
	var here: Vector2 = s.at if s.at != Vector2.INF else base
	var want := Vector2.ZERO
	var flees := Vector2.ZERO
	var sees := Vector2.INF
	for f: Array in feet:
		var away: Vector2 = here - f[0]
		var far := away.length()
		if far < 0.95 or far < FEAR * clampf(f[1] / 3.0, 0.0, 1.0):
			flees += (away / far if far > 0.01 else Vector2.RIGHT) * (0.6 + 0.35 * f[1])
		elif far < 9.0:
			if i in BOLD and f[2] > 3.0 and far < 8.0 and what != "lies":      # who is that? Is there salt?
				want = f[0] + (here - f[0]).normalized() * 1.12 - base
			if f[2] < 0.5 and far < 5.0 or i in BOLD and far < 1.6 or fmod(t + i * 3.0, 11.0) < 3.0:
				sees = f[0]
	if flees != Vector2.ZERO:
		if s.scare < 0.05 and randf() < 0.4:
			Sfx.play("bleat", _up(here, 0.7), 0.5, 1.18 - 0.20 * BIG[i] + randf_range(-0.03, 0.03))
		s.scare = minf(s.scare + dt * 4.0, 1.0)
		s.off += flees.limit_length(1.7) * 1.5 * dt
	else:
		s.scare = maxf(s.scare - dt * 0.6, 0.0)
		if s.scare < 0.3:
			s.off = (s.off as Vector2).move_toward(want, 0.7 * dt)
	s.off = (s.off as Vector2).limit_length(9.0)
	var p: Vector2 = base + s.off
	for k in _all.size():
		if k != i and _all[k].at != Vector2.INF:
			var gap: Vector2 = p - _all[k].at
			if gap.length_squared() < 0.81:
				p += (gap.normalized() if gap.length() > 0.02 else Vector2.from_angle(i * 1.7)) * (0.9 - gap.length()) * (0.75 if i > k else 0.35)
	p = _free(p)
	if s.at == Vector2.INF or here.distance_to(p) > 6.0:        # nobody has looked yet, or the clock was put on
		here = p
	var next := here.move_toward(here.lerp(p, 1.0 - exp(-7.0 * dt)), 2.8 * dt)
	var step := next - here
	var fast := step.length() / maxf(dt, 0.001)
	s.at = next
	s.step += step.length() / 0.62 * TAU
	var face: float = s.way
	if fast > 0.12:
		face = atan2(step.x, step.y)
	s.way = lerp_angle(s.way, face, 1.0 - exp(-4.0 * dt))
	var aside := clampf(angle_difference(s.way, atan2(sees.x - next.x, sees.y - next.y)), -1.15, 1.15) if sees != Vector2.INF else 0.0
	var pose := Color(0, 0, 0, 0)
	if fast > 0.12:
		pose = Color(sin(s.step) * clampf(fast, 0.4, 1.0), 0.10 - 0.25 * s.scare, aside * 0.6, 0.0)
	elif what == "lies" and s.scare < 0.2 and (s.off as Vector2).length() < 0.3:
		pose = Color(0.0, 0.10 + 0.02 * sin(t * 2.1 + i), aside * 0.7, 1.0)
	elif sees != Vector2.INF or what == "looks":
		pose = Color(0.0, 0.05 if sees == Vector2.INF or next.distance_to(sees) > 1.6 else 0.22, aside if sees != Vector2.INF else 0.5 * sin(t * 0.4 + i * 2.0), 0.0)
	else:                                                      # it tears at the grass, and moves its head a little further
		pose = Color(0.0, 0.93 + 0.07 * absf(sin(t * 2.6 + i)), 0.45 * sin(t * 0.55 + i * 2.0), 0.0)
	var was: Color = s.pose
	var quick := 1.0 - exp(-5.0 * dt)
	s.pose = Color(pose.r if fast > 0.12 else lerpf(was.r, pose.r, quick), lerpf(was.g, pose.g, quick), lerpf(was.b, pose.b, quick), move_toward(was.a, pose.a, dt * 0.9))
	if i == 0:                                                 # its bell: at every other step, and now and then while it eats
		var beat := floorf(s.step / PI) if fast > 0.12 else floorf(t / 2.7) + 0.5 * floorf(t / 4.1)
		if beat != s.rang:
			s.rang = beat
			Sfx.play("sheep_bell", _up(next, 0.5), 0.22 + 0.25 * minf(fast, 1.0), randf_range(0.97, 1.03))
	var g := VillageLand.high(next)
	var tilt := Vector3(VillageLand.high(next - Vector2(0.4, 0)) - VillageLand.high(next + Vector2(0.4, 0)), 0.8, VillageLand.high(next - Vector2(0, 0.4)) - VillageLand.high(next + Vector2(0, 0.4))).normalized()
	var side := Vector3(cos(s.way), 0, -sin(s.way))
	var up := Vector3.UP.lerp(tilt, 0.75).normalized()           # four feet on a slope
	side = (side - up * side.dot(up)).normalized()
	_sheep.multimesh.set_instance_transform(i, Transform3D(Basis(side, up, side.cross(up)).scaled_local(Vector3.ONE * BIG[i]), Vector3(next.x, g, next.y)))
	_sheep.multimesh.set_instance_custom_data(i, s.pose)
	side = (side - tilt * side.dot(tilt)).normalized()
	_shades.multimesh.set_instance_transform(i, Transform3D(Basis(side, tilt, side.cross(tilt)).scaled_local(Vector3.ONE * BIG[i]), Vector3(next.x, g, next.y) + tilt * 0.03))


static func _up(p: Vector2, high: float) -> Vector3:
	return Vector3(p.x, VillageLand.high(p) + high, p.y)


## they drift on one leg's push, turn a little, and by day now and then one stands on its head
func _swim(t: float) -> void:
	for i in FEATHERS.size():
		var k := i * 2.1
		var m: Vector2 = POOL[i]
		var p := m + Vector2(0.55 * sin(t * 0.071 + k), 0.75 * sin(t * 0.053 + 2.0 * k))
		var lap := fposmod(t + i * 17.0, 43.0)
		var tips := smoothstep(0.0, 0.8, lap - 30.0) * smoothstep(6.5, 5.9, lap - 30.0) if Day.hour > 6.5 and Day.hour < 19.5 else 0.0
		var y := float(VillageLand.info().level) + 0.008 * sin(t * 1.4 + k)
		var turn := Basis(Vector3.UP, 0.9 * sin(t * 0.043 + k) + k) * Basis(Vector3.FORWARD, 0.05 * sin(t * 1.1 + k))
		_ducks.multimesh.set_instance_transform(i, Transform3D(turn.scaled(Vector3.ONE * (1.25 if i == 0 else 1.12)), Vector3(p.x, y, p.y)))
		_ducks.multimesh.set_instance_custom_data(i, Color(tips, 0.5 * sin(t * 0.21 + k), sin(t * 9.0 + k), 0.0))


func _talk(dt: float, ears: Vector3) -> void:
	if Day.hour < 5.6 or Day.hour > 20.2:
		return
	_word -= dt
	if _word < 0.0:
		_word = randf_range(9.0, 26.0)
		var i := randi() % _all.size()
		var at := _up(_all[i].at, 0.7)
		if ears.distance_to(at) < 45.0:
			Sfx.play("bleat", at, randf_range(0.35, 0.6), 1.18 - 0.20 * BIG[i] + randf_range(-0.04, 0.04))
	_quack -= dt
	if _quack < 0.0:
		_quack = randf_range(12.0, 40.0)
		var at := _ducks.multimesh.get_instance_transform(randi() % FEATHERS.size()).origin
		if ears.distance_to(at) < 26.0:
			for k in randi_range(1, 4):
				get_tree().create_timer(0.62 * k).timeout.connect(Sfx.play.bind("duck", at, 0.4 - 0.06 * k, 1.0))
