class_name Coals
extends Node3D
## A bed of charcoal: 16 by 4 patches, each with its coal, its glow, its ash and its flames. Everybody works it out by the
## same rules; the host says now and then how it really is. Coals.new(2) is twice as long, with patches just as big: the manqal has that one.
## A stick that burns lights one spot, and the glow creeps on from coal to coal, much faster when somebody fans. Fresh coals flame up, then
## the flames sink and grey ash comes over the glow: that is the time to grill. Without fanning it gets gentler, but it never goes out.

const NX := 16
const NZ := 4
const N := NX * NZ
const HALF := Vector2(0.378, 0.205)          # half of the bed, metres: a plain one. How big this one really is: `half`
const STEP := 0.1
const LUMP := 0.0325
const FLOOR := 0.052                         # where the bed begins, over the counter
const DEEP := 0.052                          # and how high a full bed is
const EMBERS := 0.20
const FLAMES := 9
const SPECKS := 40

var nx := NX                                 # patches along it
var cells := N
var half := HALF
var tongues := FLAMES
var amount := PackedFloat32Array()           # 0 bare iron .. 1 full
var hot := PackedFloat32Array()              # 0 black .. 0.7 a good glow .. 1 fanned to white
var ash := PackedFloat32Array()              # 0 .. 1 grey all over
var wild := PackedFloat32Array()             # 0 .. 1 open flames
var wind := PackedFloat32Array()             # what the fan does there just now
var lick := PackedFloat32Array()             # flames that dripping fat feeds: high, and soon over
var sound := "manqal"                        # every bed has a voice of its own, "" has none
var glow := 0.0                              # all of it together, for the lamp and the sound
var rests := 1.0                             # how far it glows when nobody fans: 1 as charcoal does of itself. Who can open it or cover it sets this, see spit/turner.gd
var burns := 0.0                              # so much of a full patch is gone after a second of full heat. It never burns down further than EMBERS: a gentle glow stays
var quick := 1.0                             # and how fast it gets there

var _t := 0.0
var _paint := ShaderMaterial.new()
var _state: Image
var _state_tex: ImageTexture
var _light := OmniLight3D.new()
var _flames := MultiMesh.new()
var _tongue := PackedFloat32Array()          # the flame cards: how big each is shown
var _specks := MultiMesh.new()
var _fly := []                               # [place, speed, kind (0 spark, 1 fat, 2 charcoal), age, life, size]
var _rng := RandomNumberGenerator.new()
var _clock := 0.0
var _crackle := 0.0
var _heard := {}                               # name of a sound -> when it was last heard


## `times`: so many plain beds long. `far`: half its length, if it has to fit into something
func _init(times := 1, far := 0.0) -> void:
	nx = NX * times
	cells = nx * NZ
	half.x = far if far > 0.0 else HALF.x * times
	tongues = FLAMES * times
	for x in [amount, hot, ash, wild, wind, lick]:
		x.resize(cells)
	_tongue.resize(tongues)
	_rng.seed = 3


func _ready() -> void:
	_state = Image.create_empty(nx, NZ, false, Image.FORMAT_RGBA8)
	_state_tex = ImageTexture.create_from_image(_state)
	_paint.shader = preload("res://kebab/coals.gdshader")
	_paint.set_shader_parameter("ash", preload("res://liquid/art/coals.png"))
	_paint.set_shader_parameter("state", _state_tex)
	var bed := MeshInstance3D.new()
	bed.mesh = _heap()
	bed.material_override = _paint
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bed)
	_light.light_color = Color("ff6a24")
	_light.omni_range = 0.75 if nx == NX else 1.05
	_light.omni_attenuation = 1.1
	_light.light_cull_mask = 1
	_light.light_energy = 0.0
	_light.position = Vector3(0.06, 0.15, 0)
	add_child(_light)
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var fm := ShaderMaterial.new()
	fm.shader = preload("res://look/flame.gdshader")
	fm.set_shader_parameter("grit", preload("res://assets/scans/stone.png"))
	fm.set_shader_parameter("dots", Vector2(17, 19))
	_many(_flames, q, fm, tongues)
	var dot := QuadMesh.new()
	dot.size = Vector2.ONE
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://kebab/speck.gdshader")
	sm.render_priority = 121
	_specks.use_custom_data = true
	_many(_specks, dot, sm, SPECKS)
	_show()


func _many(mm: MultiMesh, mesh: Mesh, m: Material, n: int) -> void:
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	var i := MultiMeshInstance3D.new()
	i.multimesh = mm
	i.material_override = m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	i.custom_aabb = AABB(Vector3(-half.x - 0.32, -0.1, -0.7), Vector3(half.x * 2.0 + 0.64, 1.4, 1.4))
	add_child(i)


## crooked lumps in two layers. COLOR: r how high on its lump, g which lump, b how much coal must lie here for this one to be there; UV2: its patch
func _heap() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var lump := func(at: Vector3, r: float, need: float) -> void:
		var pts := []
		var turn := Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4)))
		var n := 5
		for k in n:
			var a := TAU * k / n
			pts.append(at + turn * Vector3(cos(a) * r * rng.randf_range(0.85, 1.2), rng.randf_range(-0.05, 0.40) * r, sin(a) * r * rng.randf_range(0.65, 1.0)))
		var top := at + turn * Vector3(rng.randf_range(-0.35, 0.35) * r, r * rng.randf_range(0.65, 0.95), rng.randf_range(-0.35, 0.35) * r)
		var u := Vector2(rng.randf(), rng.randf()) * 0.7
		var who := rng.randf()
		var cell := Vector2(clampf(at.x / half.x * 0.5 + 0.5, 0.0, 1.0), clampf(at.z / half.y * 0.5 + 0.5, 0.0, 1.0))
		for k in n:
			var a: Vector3 = pts[k]
			var b: Vector3 = pts[(k + 1) % n]
			var a2 := Vector3(lerpf(a.x, at.x, 0.15), at.y - r * 0.75, lerpf(a.z, at.z, 0.15))
			var b2 := Vector3(lerpf(b.x, at.x, 0.15), at.y - r * 0.75, lerpf(b.z, at.z, 0.15))
			for t in [[top, a, b], [a, a2, b2], [a, b2, b]]:
				for v: Vector3 in t:
					st.set_color(Color(clampf((v.y - at.y + r * 0.5) / (r * 1.4), 0, 1), who, need))
					st.set_uv(u + Vector2(v.x - at.x, v.z - at.z + v.y - at.y) * 5.0)
					st.set_uv2(cell)
					st.add_vertex(v)
	for layer: Array in [[12 * nx / NX, 6, 0.0, 0.0, 0.5], [9 * nx / NX, 5, 0.030, 0.55, 0.95]]:
		for i: int in layer[0]:
			for j: int in layer[1]:
				var x: float = ((i + 0.5 + (0.25 if j % 2 else -0.25)) / layer[0] * 2.0 - 1.0) * (half.x - 0.012)
				var z: float = ((j + 0.5) / layer[1] * 2.0 - 1.0) * (half.y - 0.012)
				var r := LUMP * rng.randf_range(0.80, 1.18)
				lump.call(Vector3(x + rng.randf_range(-0.008, 0.008), FLOOR + r * 0.6 + layer[2], z + rng.randf_range(-0.008, 0.008)), r, rng.randf_range(layer[3], layer[4]) * 0.92 + 0.04)
	st.generate_normals()
	return st.commit()


# ------------------------------------------------------------ what others may do with it. Places are in the manqal's own space

func cell(x: float, z: float) -> int:
	return clampi(int((x / half.x * 0.5 + 0.5) * nx), 0, nx - 1) + nx * clampi(int((z / half.y * 0.5 + 0.5) * NZ), 0, NZ - 1)


## how much coal fits here: the floor is higher on one end, so that end stays gentle
func most(x: float) -> float:
	return lerpf(0.60, 1.0, smoothstep(-0.30, 0.05, x + half.x - HALF.x))


## charcoal falls in here. `kg`: 1 fills a good quarter of it. `glowing`: it burns already
func tip(x: float, z: float, kg: float, glowing := 0.0) -> void:
	for i in cells:
		var p := middle(i)
		var near := exp(-(pow((p.x - x) / 0.075, 2.0) + pow((p.y - z) / 0.12, 2.0)))
		var plus := minf(kg * 1.25 * near, maxf(0.0, most(p.x) - amount[i]))
		if plus <= 0.0005:
			continue
		var part := plus / (amount[i] + plus)
		amount[i] += plus
		hot[i] = lerpf(hot[i], glowing, part * 0.8)
		ash[i] *= 1.0 - part
	_show()
	_once("coal", 0.22, Vector3(x, 0.1, z), _rng.randf_range(0.30, 0.50), _rng.randf_range(1.0, 1.25))


## both come ten times a second, but a stroke of the fan is one sound, and lumps roll on
func _once(what: String, gap: float, at: Vector3, loud: float, pitch: float) -> void:
	var now := Time.get_ticks_msec() * 0.001
	if now - _heard.get(what, -1.0) > gap:
		_heard[what] = now
		Sfx.play(what, global_transform * at, loud, pitch)


## a flame is held to it, for `dt` seconds
func light(x: float, z: float, dt: float) -> void:
	for i in cells:
		var p := middle(i)
		var near := exp(-(pow((p.x - x) / 0.050, 2.0) + pow((p.y - z) / 0.070, 2.0)))
		if near > 0.12 and amount[i] > 0.1:
			hot[i] = minf(0.62, hot[i] + near * dt * 0.42) if hot[i] < 0.62 else hot[i]
			if hot[i] > 0.18:
				wild[i] = minf(1.0, wild[i] + near * dt * 0.9)


## one stroke of the fan over this place, 0..1
func blow(x: float, hard: float) -> void:
	_once("fan", 0.30, Vector3(x, 0.25, -0.1), clampf(0.16 + hard * 0.8, 0.0, 0.6), 0.90 + 0.35 * hard)
	for i in cells:
		var p := middle(i)
		wind[i] = minf(1.0, wind[i] + hard * exp(-pow((p.x - x) / 0.15, 2.0)))
	for n in int(hard * 5.0 + _rng.randf()):
		var i := cell(x + _rng.randfn(0.0, 0.10), _rng.randf_range(-half.y, half.y))
		if hot[i] > 0.3:
			var p := middle(i)
			speck(0, Vector3(p.x, top(p.x, p.y), p.y), Vector3(_rng.randfn(0.0, 0.22), _rng.randf_range(0.35, 0.95), _rng.randf_range(0.05, 0.55)), _rng.randf_range(0.5, 1.1), 0.0065)


## molten fat falls into the glow: it hisses, and a flame jumps up
func fat(x: float, z: float, much: float) -> void:
	var i := cell(x, z)
	if hot[i] > 0.25:
		lick[i] = minf(1.0, lick[i] + much * smoothstep(0.35, 0.8, hot[i]) * (1.0 - 0.4 * ash[i]))
		_once("hiss", 0.4, Vector3(x, 0.1, z), 0.16 + 0.2 * much, _rng.randf_range(1.2, 1.6))      # drops fall by the dozen, and every one took a voice from all other sounds


func middle(i: int) -> Vector2:
	return Vector2(((i % nx + 0.5) / nx * 2.0 - 1.0) * half.x, ((i / nx + 0.5) / NZ * 2.0 - 1.0) * half.y)


func top(x: float, z: float) -> float:
	return FLOOR + 0.02 + DEEP * amount[cell(x, z)]


func burning() -> bool:
	return glow > 0.05


## how much heat rises here, 0..1, right over the coals
func rises(x: float, z: float) -> float:
	var u := clampf((x / half.x * 0.5 + 0.5) * nx - 0.5, 0.0, nx - 1.001)
	var v := clampf((z / half.y * 0.5 + 0.5) * NZ - 0.5, 0.0, NZ - 1.001)
	var i := int(v) * nx + int(u)
	var fu := u - int(u)
	var fv := v - int(v)
	var low := lerpf(_gives(i), _gives(i + 1), fu)
	return lerpf(low, lerpf(_gives(i + nx), _gives(i + nx + 1), fu), fv)


func _gives(i: int) -> float:
	return hot[i] * (0.52 + 0.56 * amount[i]) * (1.0 - 0.10 * ash[i]) + (wild[i] + lick[i]) * 0.40


# ------------------------------------------------------------ time

func frame(dt: float) -> void:
	_clock += dt
	_t += dt
	if _t > 0.5:                                                  # the phone slept
		_t = 0.5
	while _t >= STEP:
		_t -= STEP
		step(STEP)
		_show()
	_fires(dt)
	_flying(dt)


func step(dt: float) -> void:
	var sum := 0.0
	var lean := 0.0
	var was := hot.duplicate()
	for i in cells:
		if amount[i] < 0.04:
			hot[i] = 0.0
			wild[i] = 0.0
			wind[i] = 0.0
			lick[i] = 0.0
			continue
		var x := i % nx
		var z := i / nx
		var near := 0.0
		near = maxf(near, was[i - 1] if x > 0 else 0.0)
		near = maxf(near, was[i + 1] if x < nx - 1 else 0.0)
		near = maxf(near, was[i - nx] if z > 0 else 0.0)
		near = maxf(near, was[i + nx] if z < NZ - 1 else 0.0)
		var h := hot[i]
		var w := wind[i]
		if h < 0.30:                                              # it has not caught by itself yet
			h += dt * maxf(0.0, near - 0.32) * (0.16 + 1.9 * w)
			if h < 0.02 and near < 0.32:
				h = maxf(0.0, h - dt * 0.02)
			if h >= 0.30:
				wild[i] = maxf(wild[i], 0.75)                        # there it flames up
		else:
			var rest := _rest(i)
			h = move_toward(h, rest, dt * (0.035 if h < rest else 0.030 + 0.05 * (h - rest)) * quick)
			h = minf(1.0, h + w * dt * 0.80 * (1.12 - h))
			ash[i] = clampf(ash[i] + dt * (0.045 if wild[i] < 0.2 else 0.0) * quick * (_grey() - ash[i]) - w * dt * 1.6 * ash[i], 0.0, 1.0)
		hot[i] = h
		if burns > 0.0 and amount[i] > EMBERS:
			amount[i] = maxf(EMBERS, amount[i] - burns * h * dt)
		wild[i] = maxf(0.0, wild[i] - dt * (0.11 + 0.9 * w))        # flames sink, and wind takes them away
		wind[i] = maxf(0.0, w - dt * 2.6)
		lick[i] = maxf(0.0, lick[i] - dt * (0.22 + 0.55 * lick[i] + 2.0 * w))
		sum += h * amount[i]
		lean += h * amount[i] * (x + 0.5)
	glow = minf(1.0, sum / N)                                     # a long bed of which one half glows is no weaker than a plain one
	if nx > NX and sum > 0.01:                                    # the light of a long bed is where most of it glows
		_light.position.x = move_toward(_light.position.x, (lean / sum / nx * 2.0 - 1.0) * half.x, dt * 0.5)


func _rest(i: int) -> float:
	return minf(0.98, lerpf(0.52, 0.72, amount[i]) * rests)


## so much ash comes over it in the end: none stays on a fierce fire
func _grey() -> float:
	return clampf(0.9 - 2.6 * maxf(0.0, rests - 1.0), 0.2, 0.9)


func _fires(dt: float) -> void:
	# a flame card for every few patches
	var n := 0
	for k in tongues:
		var most_ := 0.0
		var at := 0
		for i in range(k * nx / tongues, (k + 1) * nx / tongues):
			for z in NZ:
				if wild[i + z * nx] + lick[i + z * nx] > most_:
					most_ = wild[i + z * nx] + lick[i + z * nx]
					at = i + z * nx
		_tongue[k] = move_toward(_tongue[k], minf(most_, 1.0), dt * (5.0 if most_ > _tongue[k] else 2.0))
		if _tongue[k] < 0.10:
			continue
		var p := middle(at)
		var s := 0.05 + 0.13 * sqrt(_tongue[k])
		_flames.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(s * 1.05, s * 1.25, s * 1.05)), Vector3(p.x, top(p.x, p.y) - 0.022, p.y)))
		n += 1
	_flames.visible_instance_count = n
	var beat := 1.0 + 0.09 * sin(_clock * 2.3) + 0.06 * sin(_clock * 5.9 + 1.0) + 0.10 * sin(_clock * 13.0) * (0.3 + float(n) / tongues)
	_light.light_energy = clampf(glow * rests * rests + n * 0.07, 0.0, 1.2 * maxf(1.0, rests)) * beat
	_light.visible = _light.light_energy > 0.01
	if glow > 0.04:
		if sound:
			Sfx.hold(sound, "fire", global_position + Vector3.UP * 0.1, clampf(0.10 + glow * 0.25 + n * 0.05, 0.0, 0.5))
		_crackle -= dt * (0.3 + glow + n * 0.4)
		if _crackle < 0.0:
			_crackle = _rng.randf_range(0.5, 2.2)
			Sfx.play("ember", to_global(Vector3(_rng.randf_range(-0.8, 0.8) * half.x, 0.1, 0)), _rng.randf_range(0.15, 0.35))


# ------------------------------------------------------------ sparks, drops of fat, lumps of charcoal

func speck(kind: int, at: Vector3, v: Vector3, life: float, size: float) -> void:
	if _fly.size() >= SPECKS:
		_fly.pop_front()
	_fly.append([at, v, kind, 0.0, life, size])


func _flying(dt: float) -> void:
	var i := 0
	while i < _fly.size():
		var s: Array = _fly[i]
		s[3] += dt
		var v: Vector3 = s[1]
		if s[2] == 0:
			v = v * exp(-dt * 1.4) + Vector3(sin(s[3] * 9.0 + i) * 0.9, 0.35, 0.10) * dt
		else:
			v.y -= 9.8 * dt
		s[1] = v
		s[0] += v * dt
		var p: Vector3 = s[0]
		var landed: bool = s[2] != 0 and absf(p.x) < half.x + 0.02 and absf(p.z) < half.y + 0.02 and p.y < top(p.x, p.z)
		if landed and s[2] == 1:
			fat(p.x, p.z, 0.30)
		if landed or s[3] > s[4] or p.y < -0.02:
			_fly.remove_at(i)
			continue
		i += 1
	for k in _fly.size():
		var s: Array = _fly[k]
		var big: float = s[5] * (1.0 - 0.6 * s[3] / s[4] if s[2] == 0 else 1.0)
		_specks.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * big), s[0]))
		_specks.set_instance_custom_data(k, Color(s[2] / 2.0, s[3] / s[4], fmod(k * 0.618, 1.0), 0))
	_specks.visible_instance_count = _fly.size()


## how it looks patch by patch, for whatever one sees the glow through. Only from the time it is in the kitchen
func picture() -> Texture2D:
	return _state_tex


func _show() -> void:
	if _state == null:
		return
	var b := PackedByteArray()
	b.resize(cells * 4)
	for i in cells:
		b[i * 4] = int(hot[i] * 255.0)
		b[i * 4 + 1] = int(ash[i] * 255.0)
		b[i * 4 + 2] = int(amount[i] * 255.0)
		b[i * 4 + 3] = int(clampf(wild[i], 0.0, 1.0) * 255.0)
	_state.set_data(nx, NZ, false, Image.FORMAT_RGBA8, b)
	_state_tex.update(_state)


# ------------------------------------------------------------ for friends, and for tests

func pack() -> PackedByteArray:
	var b := PackedByteArray()
	for x in [amount, hot, ash, wild]:
		for v: float in x:
			b.append(int(clampf(v, 0.0, 1.0) * 255.0))
	return b


func unpack(b: PackedByteArray) -> void:
	if b.size() != cells * 4:
		return
	var o := 0
	for x: PackedFloat32Array in [amount, hot, ash, wild]:
		for i in cells:
			x[i] = b[o] / 255.0
			o += 1
	_show()


## all of it filled and glowing under its ash, as after ten minutes
func settled() -> void:
	for i in cells:
		amount[i] = most(middle(i).x)
		hot[i] = _rest(i)
		ash[i] = 0.6 + _grey() - 0.9
		wild[i] = 0.0
	_show()


func empty() -> void:
	for x in [amount, hot, ash, wild, wind, lick]:
		x.fill(0.0)
	glow = 0.0
	_show()
