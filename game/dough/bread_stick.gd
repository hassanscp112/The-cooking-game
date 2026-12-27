class_name BreadStick
extends Item
## A hazel stick, peeled at its tip. A rope of dough goes round it (see ShapedDough and Sticks), and over the camp fire that becomes bread.
## Zero is where the hand's end begins, the tip looks to -Z. How brown it is is known at 8 places round the stick and 5 along it.

const BUTT := 0.130
const POINT := -0.572
const THICK := 0.0070            # half, where the bread goes
const TIP := -0.548              # there the first turn begins
const PITCH := 1.32              # one turn lies so many times its own thickness beside the next
const ROOM := 0.255              # metres of stick it may take up
const RAW := 0.62                # less done than this it is dough inside
const THROUGH := 0.052           # a second at full heat all round
const SWELLS := 0.16             # so much thicker, even without leaven

var dough := {}                  # what is on it: mix, kneaded, floury, puff, long, half, coil (Vector4), begins (Vector2)
var brown := PackedFloat32Array()
var wet := PackedFloat32Array()
var done := 0.0                  # 0 dough .. 1 bread
var hot := 0.0                   # how much heat it gets just now, all round
var hottest := 0.0               # and on the side that gets most
var stands := false              # its thick end is in the ground by the fire
var gone := 0.0                  # so much of it is eaten
var spin := 0.0                  # fingers turn it: so far round it is in the hand, radians. The hand stays as it is
var foot := Transform3D()        # where it stands, if it does
var _soft := 0.0                 # the spin a friend told, on its way
var _mat: ShaderMaterial
var _glow := 0.0
var _blaze := Vector3.ZERO
var _bread: MeshInstance3D
var _aimed := false


func _dress() -> void:
	super()
	card = card.duplicate()
	_mat = ShapedDough.paint()
	_bread = MeshInstance3D.new()
	_bread.mesh = ShapedDough.net()
	_bread.material_override = _mat
	_bread.custom_aabb = AABB(Vector3(-0.05, -0.05, TIP - 0.03), Vector3(0.10, 0.10, ROOM + 0.06))
	_bread.visible = false
	add_child(_bread)
	brown.resize(ShapedDough.AROUND * ShapedDough.ALONG)
	wet.resize(brown.size())


## how the wood is turned right now, in the world
func turned() -> Transform3D:
	return drawn() * Transform3D(Basis(Vector3.BACK, spin), Vector3.ZERO)


func spin_to(a: float, far := false) -> void:
	if far:
		_soft = a - spin
		return
	spin = a
	_soft = 0.0
	skin.rotation.z = spin
	_bread.rotation.z = spin


func bare() -> bool:
	return dough.is_empty()


## How a rope goes round it: [coil for the shader, metres of rope that one radian takes, metres of stick it needs]
static func way_round(long: float, fat: float, way: float) -> Array:
	var full := THICK + fat
	var pitch := 2.0 * fat * PITCH
	var k := sqrt(full * full + pitch * pitch / (TAU * TAU))
	return [Vector4(TIP + fat, pitch, THICK, way), k, long / k / TAU * pitch + 2.0 * fat]


## from where to where on the stick there is bread
func span() -> Vector2:
	var fat: float = dough.half
	return Vector2(TIP, TIP + float(way_round(dough.long, fat, 1.0)[2]) * lerpf(1.0, 1.0 + SWELLS, 0.25 * done))


func grams() -> float:
	var s := 0.0
	for k: String in dough.get("mix", {}):
		s += float(dough.mix[k])
	return s


## the last bit of a rope is round it
func put_on(what: Dictionary) -> void:
	dough = what
	brown.fill(0.0)
	wet.fill(0.55)                                           # its skin has to dry before it browns
	done = 0.0
	gone = 0.0
	_new()


func take_off() -> void:
	dough = {}
	_new()


func _new() -> void:
	_bread.visible = not bare()
	mass = Cards.all[kind].mass + grams() * 0.001
	if bare():
		card.erase("eaten")
		return
	var how := {"long_": dough.long, "half_": Vector2.ONE * float(dough.half), "cap": dough.cap, "wound": float(dough.long) + 0.1, "coil": dough.coil, "begins": dough.begins, "rolled": dough.turned}
	for k: String in how:
		_mat.set_shader_parameter(k, how[k])
	_mat.set_shader_parameter("crook", dough.crook)
	_mat.set_shader_parameter("kneaded", dough.kneaded)
	_mat.set_shader_parameter("flour", clampf(0.25 + 0.3 * float(dough.floury), 0.0, 1.0))
	Dough.show_specks(_mat, dough.mix, {}, grams())
	var s := span()
	card.eaten = {how = "bite", from = Vector3(0, 0, s.x), to = Vector3(0, 0, s.y), sound = "crust"}
	show_baking()


## half as thick as bread and stick are together
func wide_there() -> float:
	return THICK + 2.0 * float(dough.half) * swell() if dough else THICK


func swell() -> float:
	return 1.0 + (SWELLS + 0.30 * float(dough.get("puff", 0.0))) * smoothstep(0.10, 0.75, done)


func show_baking() -> void:
	if bare():
		return
	_mat.set_shader_parameter("crusts", brown.duplicate())      # a copy: the same array again would count as nothing new
	_mat.set_shader_parameter("done", done)
	_mat.set_shader_parameter("swell", swell())
	_mat.set_shader_parameter("span", span())


# ---------------------------------------------------------------- over the fire

## the way a place on the bread looks, in the stick's own space
static func out_(i: int) -> Vector3:
	return Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / ShapedDough.AROUND)


## Everybody works this out alike, and now and then the host says how it is
func bake(dt: float) -> void:
	hot = 0.0
	hottest = 0.0
	if bare():
		return
	var s := span()
	var t := drawn()
	var heats := PackedFloat32Array()
	heats.resize(brown.size())
	var there := t * Vector3(0, 0, (s.x + s.y) * 0.5)
	var near_tip := Heat.at(kitchen, t * Vector3(0, 0, s.x))
	var near_hand := Heat.at(kitchen, t * Vector3(0, 0, s.y))
	if maxf(near_tip, near_hand) < 0.03:
		return
	var mean := maxf((near_tip + near_hand) * 0.5, 0.01)
	var sum := 0.0
	var from := Vector3.ZERO                                 # which way the fire is, from it
	var r := wide_there()
	for i in ShapedDough.AROUND:
		var o := t.basis * out_(i).rotated(Vector3.BACK, spin)
		var h := Heat.at(kitchen, there + o * r, o)
		sum += h
		from += o * h
		hottest = maxf(hottest, h)
		for j in ShapedDough.ALONG:
			var n := j * ShapedDough.AROUND + i
			heats[n] = Crusting.kinder(minf(1.0, h * lerpf(near_tip, near_hand, j / (ShapedDough.ALONG - 1.0)) / mean * (1.0 + 0.10 * sin(i * 2.4 + j * 1.9))), brown[n])
	hot = sum / ShapedDough.AROUND
	_blaze = there + (from.normalized() if from.length() > 0.02 * sum else Vector3.DOWN) * 0.20
	Browning.step(brown, wet, heats, dt)
	done = minf(1.4, done + THROUGH * maxf(hot - 0.06, 0.0) * dt * clampf(0.0095 / float(dough.half), 0.5, 1.5))
	show_baking()


## how brown on the whole, and how much of it is burnt
func sum_up() -> Vector2:
	var b := 0.0
	var c := 0.0
	for x in brown:
		b += x
		c += smoothstep(Browning.DARK, Browning.COAL, x)
	return Vector2(b, c) / brown.size()


# ---------------------------------------------------------------- eaten

func eaten_to(share: float) -> void:
	gone = share
	var s := span()
	_mat.set_shader_parameter("gone", lerpf(s.x - 0.01, s.y + 0.02, share) if share > 0.0 else -9.0)


func shapes() -> Array:
	if bare():
		return card.solid
	var s := span()
	return card.solid + [{bar = Vector3(0, 0, s.x), to = Vector3(0, 0, s.y), r = wide_there()}]


func _process(dt: float) -> void:
	var glow := smoothstep(0.03, 0.5, hot) * 0.70            # the fire shines on it
	if absf(glow - _glow) > 0.002 or glow > 0.0:
		_glow = lerpf(_glow, glow, 1.0 - exp(-5.0 * dt)) if glow > 0.0 or _glow > 0.004 else 0.0
		_mat.set_shader_parameter("burns", _glow)
		_mat.set_shader_parameter("blaze", _blaze)
	if _soft != 0.0:                                         # what a friend's fingers do
		var by := _soft * (1.0 - exp(-12.0 * dt))
		var rest := _soft - by
		spin_to(spin + by)
		_soft = 0.0 if absf(rest) < 0.004 else rest
	if (skin.material_overlay != null) != _aimed:
		_aimed = not _aimed
		_mat.set_shader_parameter("aimed", 1.0 if _aimed else 0.0)


func hold_changed() -> void:
	if holders:
		stands = false
	super()
	if stands:
		stand(foot)


## its thick end goes into the ground there. Everybody does that, nobody moves it any more
func stand(at: Transform3D) -> void:
	stands = true
	foot = at
	if holders.is_empty():
		shelve(true)
		global_transform = foot
		reset_physics_interpolation()


# ---------------------------------------------------------------- for friends

func pack() -> PackedByteArray:
	return var_to_bytes([dough, brown, wet, done, stands, spin, foot])


func unpack(data: PackedByteArray) -> void:
	var a: Variant = bytes_to_var(data) if data.size() else null
	if not a is Array or a.size() != 7 or not a[0] is Dictionary or not a[1] is PackedFloat32Array or a[1].size() != brown.size() or not a[2] is PackedFloat32Array or a[2].size() != wet.size():
		return
	dough = a[0]
	brown = a[1]
	wet = a[2]
	done = clampf(a[3], 0.0, 1.4)
	_new()
	spin_to(a[5])
	if a[4]:
		stand(a[6])
