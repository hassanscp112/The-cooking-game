class_name Hearth
extends Node3D
## One wood fire: the pieces that lie in it, how they burn, and how that looks. Its zero is the ground in its middle.
## The one rule for every wood fire in the game: thin wood gives high flames and is gone soon, thick wood burns long and leaves many embers.
## It never goes out and never falls under LOW, so nobody is ever punished for not looking.
##
##   Hearth.camp()                 the camp fire
##   flame, embers                 0..1: flames heat what is beside and above, embers what is close over them
##   takes(timber), add(timber)    wood. Players do that by themselves, see input/jobs/wood_feed.gd
##   heat_at(place, facing)        only for small ones; the camp fire is in cooking/heat.gd
##
## A small one for an oven: Fire.light(self, "oven", place): pieces lie side by side and point inwards (-Z), it moves with its parent.
## `wide` 1 fits an oven; 1.5 is broad enough for a big pot: the wood stays as big as it is, there is only room for more and longer pieces.

const LOW := 0.30
const MANY := 10                             # pieces it has room for
const AT_ONCE := 5                           # so many burn at the same time, the others wait their turn on top
const LONG := 420.0                          # seconds a piece as thick as a quarter log burns
const QUARTER := 0.085                       # and how thick that is
const STAY := 300.0                          # after this long only a third of the embers still glows
const COALS := 84

class Burning:
	var t: Timber
	var slot := 0
	var burnt := 0.0                         # 0..1
	var lit := 0.0                           # how well it has caught, 0..1
	var secs := 420.0                        # how long it lasts
	var bright := 0.2                        # what it adds to the flames
	var leaves := 0.2                        # and in the end to the embers
	var fall := 0.0                          # it is falling apart
	var late := false                        # still in the air
	var at := Transform3D()
	var arrays := []

var title := "camp"
var small := false
var wide := 1.0                              # only a small one: so much broader and deeper
var well := 0.0                              # it burns at the bottom of something so deep, metres: whoever looks in there means it
var housed := false                          # it burns inside something that says itself how hot it is there, like an oven: its heat doesn't go through the walls
var means := Callable()                      # means.call(place): whoever points there means this fire too
var mouth := Vector3.ZERO                    # wood flies in through here, in its own space
var air := 1.0                               # 0..1: behind a shut door the flames sink and the wood hardly burns. The embers go on glowing
var number := 0
var lick := Vector3.ZERO                      # a small one: so much nearer to whoever looks in the flames come up, or the arch of an oven hides them
var cold := false                            # nobody has lit it yet: it has neither flames nor embers. Only on a journey, see journey/campfire.gd
var wet := 0.0                               # 0..1: rain falls into it. The flames duck, and never go out
var closed := false                          # and as long as there is no ring of stones nobody lays wood here
var flame := 1.0
var embers := 1.0
var wood: Array[Burning] = []
var seats := {}                              # number of a log -> where somebody has laid it by hand, see journey/campfire.gd. All others find their place by themselves
var _mesh := MeshInstance3D.new()
var _mat := ShaderMaterial.new()
var _flames := MultiMeshInstance3D.new()
var _coals := MultiMeshInstance3D.new()
var _sparks := MultiMeshInstance3D.new()
var _spark_mat := ShaderMaterial.new()
var _smoke: MultiMeshInstance3D
var _smoke_mat := ShaderMaterial.new()
var _shown := Vector2.ONE
var _card := PackedFloat32Array([1, 1, 1, 1, 1, 1])
var _since := 99.0
var _fresh := 0.0
var _show := 0.0
var _spots := PackedVector3Array()
var _count := 0

static var _camp: Hearth


static func camp() -> Hearth:
	return _camp if is_instance_valid(_camp) else null


# ---------------------------------------------------------------- wood

func takes(t: Timber) -> bool:
	if closed or wood.size() >= room():
		return false
	return not small or t.half <= minf(0.17 * wide, 0.21) and t.slim() <= 0.10 * minf(wide, 1.25)


func room() -> int:
	return (4 if wide < 1.3 else 6) if small else MANY


## how long a piece burns, how bright, and what it leaves
static func worth(t: Timber) -> Vector3:
	var thick := t.slim() / QUARTER
	var whole := 0.6 if t.how.count(0) == t.how.size() and not t.twig else 1.0      # a whole log only smoulders: bark all round
	return Vector3(clampf(LONG * pow(thick, 1.2), 60.0, 1100.0), clampf(0.21 * pow(thick, -0.45), 0.12, 0.34) * whole, clampf(0.26 * pow(thick, 1.15), 0.05, 0.6))


## gives back its slot. `in_air`: it flies there, landed() says when it is here
func add(t: Timber, in_air := false, burnt := 0.0) -> int:
	var b := Burning.new()
	b.t = t
	while wood.any(func(o: Burning) -> bool: return o.slot == b.slot):
		b.slot += 1
	var w := worth(t)
	b.secs = w.x
	b.bright = w.y
	b.leaves = w.z
	b.burnt = burnt
	b.lit = 1.0 if burnt > 0.0 else 0.0
	b.late = in_air
	b.at = _seat(t, b.slot)
	wood.append(b)
	if not in_air:
		_build()
	return b.slot


func landed() -> void:
	for b in wood:
		if b.late:
			b.late = false
			break
	_build()
	if cold:
		Sfx.play("wood_knock", global_position, 0.6)
		return
	_since = 0.0
	_fresh = 1.0
	Sfx.play("ember", global_position + Vector3.UP * 0.2, 0.9)


## the same while it doesn't burn yet
func landed_cold() -> void:
	for b in wood:
		if b.late:
			b.late = false
			break
	_build()


func has_place(slot: int) -> bool:
	return wood.any(func(b: Burning) -> bool: return b.slot == slot)


func place(slot: int) -> Transform3D:
	for b in wood:
		if b.slot == slot:
			return b.at
	return Transform3D()


## They lean in like a tent of five; a second five on top, between them. In a small one they lie side by side
func _seat(t: Timber, slot: int) -> Transform3D:
	if seats.has(t.log):
		return seats[t.log]
	var r := t.wide() * 0.5
	var spin := Basis(Vector3.UP, t.log * 2.4 + slot)
	if small:
		var x: float = [-0.06, 0.05, 0.0, -0.115, 0.115, 0.055][slot] * wide
		var up2 := int(slot > 1 and (slot < 3 or wide < 1.3) or slot == 5)      # which of them lie on top
		var lean := 0.10 + 0.12 * up2
		var d := Vector3(0.10 * sin(slot * 2.1), sin(lean), -cos(lean)).normalized()
		return Transform3D(Basis(Quaternion(Vector3.UP, d)) * spin, Vector3(x, r + 0.02 + 0.07 * up2, 0.02) + Vector3.UP * d.y * t.half)
	var up := slot / 5
	var a := deg_to_rad(-22.0 + 72.0 * [0, 2, 4, 1, 3][slot % 5] + 22.0 * up) + 0.10 * sin(t.log * 1.7 + slot)
	var lean := (0.50 if up == 0 else 0.82) + 0.05 * sin(slot * 2.7)
	var out := Vector3(cos(a), 0, sin(a))
	var d := -out * cos(lean) + Vector3.UP * sin(lean)
	var foot := out * (0.42 - 0.05 * up) + Vector3.UP * (r * cos(lean) + 0.03 + 0.05 * up)
	return Transform3D(Basis(Quaternion(Vector3.UP, d)) * spin, foot + d * t.half)


# ---------------------------------------------------------------- burning. Everybody works it out alike, and the host's numbers put it right now and then

func burn(dt: float) -> void:
	if cold:
		flame = 0.0
		embers = 0.0
		return
	var sum := 0.0
	var red := 0.0
	var busy := 0
	for b in wood:
		if b.late:
			continue
		if b.burnt >= 1.0:
			b.fall = minf(1.0, b.fall + dt / 1.6)
			continue
		var turn := busy < AT_ONCE or b.burnt > 0.0
		if not turn:
			continue
		busy += 1
		var catch := (2.5 + 9.0 * clampf(b.secs / LONG, 0.1, 1.6)) * (1.0 if embers + flame > 0.7 else 1.5)
		b.lit = minf(1.0, b.lit + dt / catch)
		b.burnt = minf(1.0, b.burnt + dt / b.secs * lerpf(0.4, 1.0, b.lit) * lerpf(0.2, 1.0, air))
		var now := b.lit * b.lit * (1.0 - smoothstep(0.72, 1.0, b.burnt) * 0.85)
		sum += b.bright * now
		red += b.leaves / b.secs * smoothstep(0.05, 0.5, b.burnt) * 1.35
	for b in wood.duplicate():
		if b.fall >= 1.0:
			wood.erase(b)
	embers = clampf(embers + (red - (embers - LOW) / STAY) * dt, LOW, 1.0)
	flame = move_toward(flame, maxf(minf(LOW, sum), clampf(sum, LOW, 1.0) * lerpf(0.25, 1.0, air) * lerpf(1.0, 0.55, wet)), dt * 0.12) if wet > 0.0 else move_toward(flame, clampf(sum, LOW, 1.0) * lerpf(0.25, 1.0, air), dt * 0.12)


## for friends: what really burns here
func pack() -> PackedFloat32Array:
	var out := PackedFloat32Array([flame, embers])
	for b in wood:
		out.append_array([b.slot, b.burnt, b.lit])
	return out


func put_right(w: PackedFloat32Array) -> void:
	flame = w[0]
	embers = w[1]
	for i in range(2, w.size(), 3):
		for b in wood:
			if b.slot == int(w[i]):
				b.burnt = w[i + 1]
				b.lit = maxf(b.lit, w[i + 2])


func pack_wood() -> PackedByteArray:
	var s := StreamPeerBuffer.new()
	s.put_float(flame)
	s.put_float(embers)
	s.put_u8(wood.size())
	for b in wood:
		b.t.pack(s)
		s.put_u8(b.slot)
		s.put_float(b.burnt)
		s.put_float(b.lit)
	return s.data_array


func unpack_wood(data: PackedByteArray) -> void:
	var s := StreamPeerBuffer.new()
	s.data_array = data
	wood.clear()
	flame = s.get_float()
	embers = s.get_float()
	for i in s.get_u8():
		var t := Timber.unpack(s)
		add(t, true)
		var b: Burning = wood[-1]
		b.slot = s.get_u8()
		b.burnt = s.get_float()
		b.lit = s.get_float()
		b.late = false
		b.at = _seat(t, b.slot)
	_build()


## a good fire with some of its wood already burnt
func start() -> void:
	wood.clear()
	flame = 1.0
	embers = 1.0
	for i in ((3 if wide < 1.3 else 5) if small else 6):
		var t := Timber.whole(300 + i, 0.075 if small else 0.088, 0.29 if small else 0.32)
		for n in 2:
			var side := t.best_split()
			t = t.split(side, side.dot(t.middle()), 1 + n)[(i >> n) & 1]
		add(t, true, [0.10, 0.22, 0.05, 0.16, 0.28, 0.0][i])
		wood[-1].late = false
	_build()


# ---------------------------------------------------------------- how it looks

func _ready() -> void:
	if title == "camp":
		_camp = self
	_mat.shader = preload("res://fire/burning.gdshader")
	_mat.set_shader_parameter("paint", load("res://wood/wood.png"))
	_mat.set_shader_parameter("grit", load("res://assets/scans/stone.png"))
	_mesh.material_override = _mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	var q := QuadMesh.new()
	var fm := ShaderMaterial.new()
	fm.shader = preload("res://fire/flame.gdshader")
	fm.set_shader_parameter("grit", load("res://assets/scans/stone.png"))
	_many(_flames, q, fm, 6)
	_flames.custom_aabb = AABB(Vector3(-0.8, 0, -0.8), Vector3(1.6, 1.4, 1.6))
	var cm := ShaderMaterial.new()
	cm.shader = preload("res://fire/coal.gdshader")
	_many(_coals, _lump(), cm, COALS)
	_strew()
	var sq := QuadMesh.new()
	sq.size = Vector2(0.018, 0.018)
	_spark_mat.shader = preload("res://fire/sparks.gdshader")
	_spark_mat.render_priority = 121
	_many(_sparks, sq, _spark_mat, 6 if small else 38)
	for i in _sparks.multimesh.instance_count:
		_sparks.multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3(0, 0.18 if small else 0.40, 0)))
	_sparks.custom_aabb = AABB(Vector3(-1.5, 0, -1.5), Vector3(3, 4, 3))
	if not small:
		_smoke = MultiMeshInstance3D.new()
		_smoke_mat.shader = preload("res://fire/smoke.gdshader")
		_smoke_mat.set_shader_parameter("grit", load("res://assets/scans/ash.png"))
		_smoke_mat.render_priority = 120
		_many(_smoke, q, _smoke_mat, 19)
		for i in 19:
			_smoke.multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3(0.05 * sin(i * 2.4), 0, 0.05 * cos(i * 2.4))))
		_smoke.custom_aabb = AABB(Vector3(-4, 0, -4), Vector3(10, 19, 8))
	start()


func _many(n: MultiMeshInstance3D, mesh: Mesh, m: Material, count: int) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	n.multimesh = mm
	n.material_override = m
	n.layers = 2
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(n)


## a broken lump of charcoal, about 1 long
static func _lump() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p: Array[Vector3] = []
	for k in 2:
		for i in 5:
			var a := TAU * i / 5.0 + 0.4 * k
			p.append(Vector3(cos(a) * (0.5 if k == 0 else 0.36), -0.18 + 0.48 * k + 0.07 * sin(i * 2.6 + k), sin(a) * (0.40 if k == 0 else 0.30)))
	var tri := func(a: Vector3, b: Vector3, c: Vector3) -> void:
		var n := (c - a).cross(b - a).normalized()
		for v: Vector3 in [a, b, c]:
			st.set_normal(n)
			st.add_vertex(v)
	for i in 5:
		var j := (i + 1) % 5
		tri.call(p[i], p[j], p[5 + i])
		tri.call(p[j], p[5 + j], p[5 + i])
		if i > 0 and i < 4:
			tri.call(p[5], p[5 + i], p[5 + i + 1])
	return st.commit()


## where the embers lie: a heap in the middle, thinner outside
func _strew() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = 11 + number
	for i in COALS:
		var f := sqrt((i + 0.5) / COALS)
		var a := i * 2.39996
		var p := Vector3(cos(a) * f * 0.115 * wide, 0, sin(a) * f * 0.17 * minf(wide, 1.35)) if small else Vector3(cos(a), 0, sin(a)) * f * 0.41
		p += Vector3(g.randf_range(-0.012, 0.012), 0, g.randf_range(-0.012, 0.012))
		p.y = (0.012 + 0.030 * (1.0 - f)) if small else 0.045 + 0.055 * (1.0 - f * f)
		_spots.append(p)


func _build() -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var u2 := PackedVector2Array()
	var col := PackedColorArray()
	var ix := PackedInt32Array()
	var foot := PackedVector4Array()
	var head := PackedVector4Array()
	foot.resize(12)
	head.resize(12)
	for b in wood:
		if b.late:
			continue
		if b.arrays.is_empty():
			b.arrays = _laid(b)
		var from := v.size()
		v.append_array(b.arrays[0])
		n.append_array(b.arrays[1])
		uv.append_array(b.arrays[2])
		col.append_array(b.arrays[3])
		u2.append_array(b.arrays[4])
		for i: int in b.arrays[5]:
			ix.append(from + i)
		var a := b.at * Vector3(0, -b.t.half, 0)
		var z := b.at * Vector3(0, b.t.half, 0)
		foot[b.slot] = Vector4(a.x, a.y, a.z, b.t.slim())
		head[b.slot] = Vector4(z.x, z.y, z.z, 0)
	_mat.set_shader_parameter("foot", foot)
	_mat.set_shader_parameter("head", head)
	_look_now()
	if v.is_empty():
		_mesh.mesh = null
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = u2
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_mesh.mesh = m


func _laid(b: Burning) -> Array:
	var a := b.t.arrays(b.t.middle())
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var u2 := PackedVector2Array()
	for p in v:
		u2.append(Vector2(b.slot, atan2(p.z, p.x) * b.t.thick * 0.5 + b.slot * 0.37))
	return [b.at * v, Transform3D(b.at.basis, Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array), a[Mesh.ARRAY_TEX_UV], a[Mesh.ARRAY_COLOR], u2, a[Mesh.ARRAY_INDEX]]


func _look_now() -> void:
	var state := PackedVector4Array()
	state.resize(12)
	state.fill(Vector4(1, 0, 1, 0))                           # what is not there any more has fallen apart
	for b in wood:
		state[b.slot] = Vector4(b.burnt, b.lit, b.fall, 0)
	_mat.set_shader_parameter("state", state)


func _process(dt: float) -> void:
	_since += dt
	_fresh = maxf(0.0, _fresh - dt / 7.0)
	_shown = _shown.lerp(Vector2(flame, embers), 1.0 - exp(-dt * 2.0))
	_show -= dt
	if _show > 0.0:
		return
	_show = 0.08                                              # the flames have twelve pictures a second anyway
	_look_now()
	_spark_mat.set_shader_parameter("much", clampf(_shown.x * 1.2 - 0.15, 0.0, 1.0) * (0.4 if small else 1.0))
	_spark_mat.set_shader_parameter("since", _since)
	if _smoke:
		_smoke_mat.set_shader_parameter("fresh", _fresh)
		_smoke_mat.set_shader_parameter("much", 0.55 + 0.45 * _shown.x)
	_set_flames()
	_set_coals()


func _set_flames() -> void:
	var mm := _flames.multimesh
	var f := _shown.x
	var size := Vector3(0.42 * wide, 0.42 * pow(wide, 0.6), 1.0) if small else Vector3.ONE        # broader, but not as much higher: it licks along what stands over it
	if lick != Vector3.ZERO:                                  # the draught pulls them along under the dome
		size *= Vector3(1.0 + 0.7 * f, 1.0 + 0.25 * f, 1.0)
	mm.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3(lerpf(0.46, 0.84, f), lerpf(0.20, 0.52, f), 1.0) * size), Vector3(0, 0.04, -0.05 if small else 0.0) + lick * Vector3(1.0 + f, 1.0, 1.0)))
	mm.set_instance_custom_data(0, Color(clampf(0.25 + f, 0, 1), 0.13, 0, 0))
	for k in 5:                                               # one on each place where wood burns, licking up its sides
		var hot := 0.0
		var a := deg_to_rad(-22.0 + 72.0 * k)
		var mid := Vector3(cos(a), 0, sin(a)) * 0.23
		for b in wood:
			if b.late or b.burnt <= 0.0:
				continue
			var p := b.at.origin
			if small and b.slot == k or not small and Vector2(p.x, p.z).normalized().dot(Vector2(cos(a), sin(a))) > 0.80:
				hot = maxf(hot, b.lit * (1.0 - smoothstep(0.75, 1.0, b.burnt)) * clampf(b.bright / 0.21, 0.6, 1.35))
				if small:
					mid = Vector3(p.x, p.y, p.z - 0.05) + lick * 0.8
		_card[k + 1] = lerpf(_card[k + 1], hot, 0.10)
		hot = _card[k + 1]
		var across := lerpf(0.10, 0.60, minf(hot, 1.0))
		mm.set_instance_transform(k + 1, Transform3D(Basis.from_scale(Vector3(across, maxf(0.02, hot * (0.50 + 0.10 * sin(k * 2.3))), 1.0) * size), mid + Vector3.UP * 0.05))
		mm.set_instance_custom_data(k + 1, Color(clampf(hot, 0, 1) if hot > 0.05 else 0.0, 0.31 * k + 0.2, 0, 0))


func _set_coals() -> void:
	var mm := _coals.multimesh
	var n := int(COALS * lerpf(0.30, 1.0, _shown.y))
	if n == _count and Engine.get_process_frames() % 5:
		return
	_count = n
	for i in COALS:
		var s := (0.030 if small else 0.062) * (0.65 + 0.5 * fposmod(i * 0.618, 1.0)) * (1.0 if i < n else 0.0001)
		mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(0.3 * sin(i * 1.9), i * 2.4, 0.3 * cos(i * 2.9))).scaled(Vector3.ONE * s), _spots[i]))
		var f := sqrt((i + 0.5) / COALS)
		mm.set_instance_custom_data(i, Color(clampf(0.35 + 0.85 * _shown.y - 0.55 * f, 0.0, 1.0), fposmod(i * 0.381, 1.0), 0, 0))


## heat of a small one, by the rules of cooking/heat.gd
func heat_at(where: Vector3, facing := Vector3.ZERO) -> float:
	var d := global_transform.affine_inverse() * where
	var far := Vector2(d.x, d.z).length() / wide
	if far > 0.8 or d.y > 0.9 or d.y < -0.1:
		return 0.0
	var see := 1.0
	if facing != Vector3.ZERO:
		see = clampf(facing.normalized().dot((global_position + Vector3.UP * 0.1 - where).normalized()) * 0.8 + 0.25, 0.04, 1.0)
	return clampf(((1.0 - smoothstep(0.15, 0.8, far)) * flame * 0.8 + (1.0 - smoothstep(0.10, 0.45, far)) * (1.0 - smoothstep(0.1, 0.5, d.y)) * embers * 0.5) * see, 0.0, 1.0)
