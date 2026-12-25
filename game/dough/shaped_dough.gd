class_name ShapedDough
extends Item
## A piece of dough that hands have rolled into something: round and round makes a ball, to and fro a boat and then a longer and longer rope.
## Everything between a ball and a rope is one shape with a few numbers, so it never jumps from one to the other. The net never changes either,
## its shader (shaped.gdshader) lays it out, also when the rope goes round a stick.
## It lies along its X, zero is under its middle. Rolling makes it out of a Dough, and under the pin or pressed flat it is one again.

const RINGS := 64
const SPOKES := 12
const THINNEST := 0.0070         # metres, half as thick: nobody rolls it thinner
const MOST := 260.0              # grams: more than that is no piece for the flat of the hand,
const LOAF := 480.0              # unless it is kneaded well: then both hands make a loaf of it
const LEAST := 12.0
const ROLLS := 0.10              # after so many metres under the hand it is round
const AROUND := 8                # places round a stick where one knows how brown it is
const ALONG := 5
const SETTLES := 7.0             # seconds until it has sunk down as far as it does
const SLITS := 7                 # so many cuts are enough for a loaf

var long := 0.09                 # metres from end to end
var round_ := 0.0                # 0 as it lay there .. 1 rolled round
var first := Vector3(0.04, 0.012, 0.3)       # half as wide and half as high as it was when it still was a lump, and where it was widest
var turned := 0.0                # how far it has rolled over, radians
var mix := Dough.PLAIN.duplicate()
var loose := {}
var kneaded := 1.0
var floury := 0.3
var tense := 0.0
var puff := 0.0
var cover := 0.0                 # a cloth lies over it
var worked := false              # hands are on it: they move it, nothing else does
var wound := 0.0                 # metres of it that are on a stick by now
var on: Item                     # and that stick
var sharp := 0.5                 # 0.5 its ends are round, 1 they are pulled to points
var sat := 0.0                   # how far it has settled since hands were on it, 0..1
var slits := PackedVector4Array()            # cut with a knife, from and to: along it and across it, each -1..1
var opened := 0.0                # and how far these gape, 0..1
var baking := Crusting.new()
var form := LoafForm.new()       # what comes out of all these numbers
var _mat := ShaderMaterial.new()
var _age := 0.0
var _sag := 0.0
var _goes := PackedFloat32Array()            # what a friend told, on its way, see GOES
var _box := BoxShape3D.new()
var _box_at := CollisionShape3D.new()
static var _net: ArrayMesh

const GOES: Array[String] = ["long", "round_", "turned", "sharp", "sat"]      # what hands change while they roll it

static func net() -> ArrayMesh:
	if _net:
		return _net
	var p := PackedVector3Array()
	var ix := PackedInt32Array()
	for i in RINGS:
		for k in SPOKES + 1:
			p.append(Vector3(i / (RINGS - 1.0), float(k) / SPOKES, 0))
	for i in RINGS - 1:
		for k in SPOKES:
			var o := i * (SPOKES + 1) + k
			ix.append_array([o, o + 1, o + SPOKES + 1, o + 1, o + SPOKES + 2, o + SPOKES + 1])
	var n := PackedVector3Array()
	n.resize(p.size())
	n.fill(Vector3.UP)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = p
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_INDEX] = ix
	_net = ArrayMesh.new()
	_net.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _net


static func paint() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://dough/shaped.gdshader")
	m.set_shader_parameter("paint", preload("res://dough/dough.png"))
	return m


func _dress() -> void:
	card = Cards.all[kind].duplicate()
	skin = MeshInstance3D.new()
	skin.mesh = net()
	skin.material_override = _mat
	_mat = paint()
	skin.material_override = _mat
	skin.custom_aabb = AABB(Vector3(-0.4, -0.4, -0.4), Vector3(0.8, 0.8, 0.8))
	add_child(skin)
	_box_at.shape = _box
	add_child(_box_at)
	_mat.set_shader_parameter("crook", Vector3(0.0016, fmod(id * 1.7, TAU), fmod(id * 2.9, TAU)))
	fit()


# ---------------------------------------------------------------- its shape

## as long as this it is a ball
func ball() -> float:
	return 2.0 * pow(amount() * 0.75 / PI, 1.0 / 3.0)


func longest() -> float:
	return minf(amount() / (PI * THINNEST * THINNEST), 0.62 if grams() < MOST else 0.33)      # a loaf has to go into an oven


func grams() -> float:
	var s := 0.0
	for k: String in mix:
		s += float(mix[k])
	return s


## cubic metres
func amount() -> float:
	return grams() / Dough.DENSE * 1e-6 * (1.0 + 1.1 * puff)


func fit() -> void:
	form.out_of(amount(), long, sharp, sat * round_, baking.rise, spring())
	if round_ < 1.0:                                         # it still is the lump it was, in part
		var b := baking.rise
		form.half = (Vector2(first.x, first.y) * Vector2(1.0 + b * (0.02 + 0.09 * spring()), 1.0 + b * (0.06 + 0.40 * spring()))).lerp(form.half, round_)
		form.low = lerpf(first.z, form.low, round_)
		form.cap = lerpf(form.long * 0.5, form.cap, round_)
	form.tell(_mat)
	_mat.set_shader_parameter("rolled", turned)
	_mat.set_shader_parameter("slit_wide", gapes())
	body()


## how much the oven can lift it: what the leaven made, and a skin that was cut gives way more easily
func spring() -> float:
	return puff * (1.0 if slits else 0.74) * (0.55 + 0.45 * kneaded)


## metres, half as wide as its slits are
func gapes() -> float:
	return 0.0010 + form.half.x * (0.058 * opened + 0.085 * baking.rise * (0.35 + 0.65 * puff))


func tall() -> float:
	return form.half.y * 2.0


func fat() -> float:
	return form.half.y


## how high it stands there, metres, in its own space
func height(x: float, z: float) -> float:
	return form.height(x, z)


## how far it reaches from its middle this way, seen from above
func edge(u: Vector2) -> float:
	return form.edge(u)


## so much room it takes in an oven or on a peel, metres from its middle
func flat_round() -> float:
	return maxf(form.long * 0.5, form.half.x) if on == null and not worked else 0.0


func footprint() -> Vector2:
	return Vector2(maxf(form.long * 0.5 - form.half.x, 0.0), form.half.x)


func look() -> void:
	_mat.set_shader_parameter("kneaded", kneaded)
	_mat.set_shader_parameter("flour", flour_on(floury, loose))
	_mat.set_shader_parameter("puff", puff)
	_mat.set_shader_parameter("wet", smoothstep(0.70, 1.0, float(mix.get("water", 0.0)) / maxf(float(mix.get("flour", 0.0)), 1.0)))
	_mat.set_shader_parameter("slits", slits_of(slits))
	_mat.set_shader_parameter("many", slits.size())
	baking.show(_mat)
	Dough.show_specks(_mat, mix, loose, grams())
	mass = clampf(grams() * 0.001, 0.02, 1.0)


## `n` clean cuts, as a baker makes them. slant: side by side, all the same way. leaf: short ones on both sides, like the veins of a leaf. long: one along it.
## Never do two of them meet
static func score(way: String, n: int) -> PackedVector4Array:
	var out := PackedVector4Array()
	if way == "long":
		out.append(Vector4(-0.68, 0.0, 0.68, 0.0))
	for i in (n if way != "long" else 0):
		var x := ((i + 0.5) / n * 2.0 - 1.0) * 0.72
		if way == "slant":
			out.append(Vector4(x - 0.17, 0.60, x + 0.17, -0.60))
		else:
			var side := 1.0 if i % 2 == 0 else -1.0
			out.append(Vector4(x - 0.06, 0.16 * side, x + 0.16, 0.74 * side))
	return out


static func flour_on(floury_: float, loose_: Dictionary) -> float:
	return clampf(0.25 + 0.3 * floury_ + float(loose_.get("flour", 0.0)) / 12.0, 0.0, 1.0)


static func good_slits(all: PackedVector4Array) -> bool:
	return all.size() <= SLITS and not Array(all).any(func(v: Vector4) -> bool: return not v.is_finite() or absf(v.x) > 1.0 or absf(v.y) > 1.0 or absf(v.z) > 1.0 or absf(v.w) > 1.0)


func scored(all: PackedVector4Array) -> void:
	if slits.is_empty() or all.is_empty():                   # the first one is only a line, then it opens
		opened = 0.0
	slits = all
	_mat.set_shader_parameter("slits", slits_of(slits))
	_mat.set_shader_parameter("many", slits.size())
	_mat.set_shader_parameter("slit_wide", gapes())


## as the shader wants them, always eight
static func slits_of(all: PackedVector4Array) -> PackedVector4Array:
	var out := all.duplicate()
	out.resize(8)
	return out


## what a hand finds, and what it lies on
func body() -> void:
	var _half := form.half
	var long := form.long
	var h := Vector3(long * 0.48, _half.y * 0.96, _half.x * 0.86)
	if h.is_equal_approx(_box.size * 0.5):
		return
	_box.size = h * 2.0
	_box_at.position.y = _half.y
	card.solid = [{box = Vector3(0, _half.y, 0), half = h, base = 0.0}]
	if long < 0.13:                                          # it lies in the open hand
		card.grips = [{ball = Vector3(0, _half.y, 0), r = maxf(_half.y, 0.012)}]
		card.palm = 14.0
	else:
		card.erase("palm")
		card.grips = [{bar = Vector3(-long * 0.40, _half.y, 0), to = Vector3(long * 0.40, _half.y, 0), r = _half.y, any = true}]
	_wide = maxf(h.x, h.z)


func shapes_middle() -> Vector3:
	return Vector3(0, form.half.y, 0)


## on the table, where hands can work on it
func lies() -> bool:
	return holders.is_empty() and inside == null and not afloat and not shelved and skin.visible and global_basis.y.y > 0.8


## hands can still make something else of it
func soft() -> bool:
	return baking.raw()


# ---------------------------------------------------------------- from a dough, and back

## A dough that somebody begins to roll, `along`: the way it is going to be long, in the dough's own space. Gives back where it lies in the world
func take(d: Dough, along: Vector2) -> Transform3D:
	var u := along.normalized()
	var n := Vector2(-u.y, u.x)
	var fat_ := minf(d.h[0], 0.03) * 0.42                    # it is drawn that much wider, see Dough._draw
	var a := d.edge_at(u) + fat_
	var b := d.edge_at(-u) + fat_
	var c := d.edge_at(n) + fat_
	var e := d.edge_at(-n) + fat_
	long = a + b
	first = Vector3((c + e) * 0.5, maxf(d.h[0], d.tall) * 0.5, 0.34)
	round_ = 0.0
	mix = d.mix.duplicate()
	loose = d.loose.duplicate()
	for what: String in ["kneaded", "floury", "tense", "puff"]:
		set(what, d.get(what))
	var mid := u * (a - b) * 0.5 + n * (c - e) * 0.5
	var x := d.global_basis * Vector3(u.x, 0, u.y)
	return Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)).orthonormalized(), d.global_transform * Vector3(mid.x, 0, mid.y))


func pack() -> PackedByteArray:
	return var_to_bytes([mix, loose, kneaded, floury, tense, puff, long, round_, first, turned, sharp, sat, opened, slits, baking.pack()])


func unpack(data: PackedByteArray) -> void:
	var a: Variant = bytes_to_var(data)
	if not a is Array or a.size() != 15 or not a[0] is Dictionary or not a[1] is Dictionary or not a[8] is Vector3 or not (a[8] as Vector3).is_finite():
		return
	for i: int in [2, 3, 4, 5, 6, 7, 9, 10, 11, 12]:
		if not a[i] is float or not is_finite(a[i]):
			return
	if not a[13] is PackedVector4Array or not good_slits(a[13]):
		return
	mix = a[0]
	loose = a[1]
	kneaded = clampf(a[2], 0.0, 1.0)
	floury = clampf(a[3], 0.0, 1.0)
	tense = clampf(a[4], 0.0, 1.0)
	puff = clampf(a[5], 0.0, 1.0)
	long = clampf(a[6], 0.01, 0.7)
	round_ = clampf(a[7], 0.0, 1.0)
	first = a[8]
	turned = a[9]
	sharp = clampf(a[10], 0.5, 1.0)
	sat = clampf(a[11], 0.0, 1.0)
	opened = clampf(a[12], 0.0, 1.0)
	slits = a[13]
	baking.unpack(a[14])
	look()
	fit()


## this part of it is gone, while somebody holds it
func less(share: float) -> void:
	var k := clampf(1.0 - share, 0.02, 1.0)
	var s := pow(k, 1.0 / 3.0)
	for what: Dictionary in [mix, loose]:
		for kind_: String in what:
			what[kind_] = float(what[kind_]) * k
	long *= s
	first *= Vector3(s, s, 1.0)
	skin.scale /= s
	look()
	fit()


# ---------------------------------------------------------------- what goes on in it

func settle() -> void:
	super()
	if worked and not freeze:
		freeze = true


func work(on_: bool) -> void:
	worked = on_
	settle()


## what hands have made of it so far
func now() -> PackedFloat32Array:
	return PackedFloat32Array([long, round_, turned, sharp, sat])


## what a friend's hands make of it, a moment later here
func goes_to(w: PackedFloat32Array) -> void:
	_goes = w


func arrive() -> void:
	if _goes:
		for i in GOES.size():
			set(GOES[i], _goes[i])
		_goes.clear()
		fit()


## somebody points at it. Its net is only bent into a dough by its own shader, so nothing else may be drawn over it
func light(on: bool) -> void:
	_mat.set_shader_parameter("aimed", 1.0 if on else 0.0)


func hold_changed() -> void:
	super()
	if holders:
		_mat.set_shader_parameter("held", Vector2(clampf(holders[0].grip.origin.x, -long * 0.35, long * 0.35), _sag))


func _process(dt: float) -> void:
	if skin.scale.x > 1.0:
		skin.scale = Vector3.ONE * maxf(1.0, lerpf(1.0, skin.scale.x, exp(-10.0 * dt)) - 0.0002)
	var want := smoothstep(0.12, 0.20, long) * smoothstep(0.032, 0.018, form.half.y) * (1.0 - baking.skin) if holders else 0.0      # a rope hangs down, a loaf does not
	if absf(want - _sag) > 0.002 or want > 0.0:
		_sag = lerpf(_sag, want, 1.0 - exp(-9.0 * dt))
		if absf(want - _sag) < 0.003:
			_sag = want
		var c := clampf(holders[0].grip.origin.x, -long * 0.35, long * 0.35) if holders else float((_mat.get_shader_parameter("held") as Vector2).x)
		_mat.set_shader_parameter("held", Vector2(c, _sag))
		_mat.set_shader_parameter("down", (global_basis.inverse() * Vector3.DOWN).normalized())
	if on:
		_follow_stick()
	if _goes:
		var k := 1.0 - exp(-12.0 * dt)
		for i in GOES.size():
			set(GOES[i], lerpf(get(GOES[i]), _goes[i], k))
		if absf(long - _goes[0]) < 0.0004 and absf(round_ - _goes[1]) < 0.004:
			arrive()
		fit()


func _physics_process(dt: float) -> void:
	super(dt)
	_age += dt
	if _age < 0.3 or shelved:
		return
	tense *= exp(-_age / 26.0)
	if holders.is_empty() and not worked and wound == 0.0 and round_ > 0.0 and (sat < 1.0 or slits and opened < 1.0):
		sat = minf(1.0, sat + _age / SETTLES)
		if slits:
			opened = minf(1.0, opened + _age / 2.0)
		if long < 0.25:
			fit()
	var old := float(mix.get("leaven", 0.0)) / maxf(grams(), 1.0)
	if old > 0.004 and puff < 1.0 and baking.raw() and holders.is_empty() and not worked and wound == 0.0:       # the same as in a Dough
		var warm := Heat.at(kitchen, global_position + Vector3.UP * 0.05)
		var was := puff
		puff = minf(1.0, puff + _age / Dough.RISES * lerpf(0.4, 1.0, smoothstep(0.01, 0.10, old)) * (1.0 + 2.5 * smoothstep(0.05, 0.35, warm)) * (1.4 if cover > 0.5 else 1.0))
		if puff - was > 0.0:
			long = minf(long * (1.0 + 0.10 * (puff - was)), 0.62)
			first *= Vector3(1.0 + 0.3 * (puff - was), 1.0 + 0.4 * (puff - was), 1.0)
			fit()
			_mat.set_shader_parameter("puff", puff)
	_age = 0.0


## It was in the heat for so long. Gives back whether anything came of it
func bake(dt: float, sweet: float, steam: float) -> bool:
	var was := baking.rise
	if not baking.step(kitchen, drawn(), form, dt, sweet, steam):
		return false
	show_baking()
	if baking.rise != was:
		fit()
	return true


func show_baking() -> void:
	baking.show(_mat)


## all that the bread has to know to look just like it
func for_loaf() -> Dictionary:
	return {form = form.pack(), slits = slits, wide = gapes(), rolled = turned, kneaded = kneaded, floury = floury, puff = puff, mix = mix, loose = loose}


# ---------------------------------------------------------------- round a stick

## The stick rolls over it and takes it along. `begins`: 1 at its end towards X, -1 at the other
func winds(stick: Item, much: float, coil: Vector4, begins: Vector2) -> void:
	on = stick
	wound = much
	_mat.set_shader_parameter("coil", coil)
	_mat.set_shader_parameter("begins", begins)
	_mat.set_shader_parameter("wound", wound)
	_follow_stick()


func unwinds() -> void:
	on = null
	wound = 0.0
	_mat.set_shader_parameter("wound", 0.0)


## what the stick has to know to look just like it
func for_stick(coil: Vector4, begins: Vector2) -> Dictionary:
	return {mix = mix, kneaded = kneaded, floury = floury, puff = puff, long = long, half = form.half.y, cap = form.cap, turned = turned, coil = coil, begins = begins, crook = _mat.get_shader_parameter("crook")}


func _follow_stick() -> void:
	if not is_instance_valid(on):
		unwinds()
		return
	var t := global_transform.affine_inverse() * (on as BreadStick).turned()
	_mat.set_shader_parameter("stick", t)
	_mat.set_shader_parameter("back", t.affine_inverse())
