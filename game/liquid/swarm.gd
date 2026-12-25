class_name Swarm
extends MultiMeshInstance3D
## What swims in one soup by the spoonful: rice, lentils, peas, herbs, lumps of flour. How much there is stands in the Brew (`loose`)
## and is the same for everybody; where each grain is, only the graphics card knows (swarm.gdshader).

const MANY := 520                # in a pot. More nobody could tell apart
const FEW := 90                  # in a ladle or a cup
const PER := 4                   # kinds at the same time
## half the length, height and width of one, metres, and how uneven they are. A little bigger than real: a grain is only two dots wide
const SHAPES := {
	rice = Vector4(0.0052, 0.0017, 0.0019, 0.2),
	bulgur = Vector4(0.0026, 0.0018, 0.0022, 0.6),
	lentils = Vector4(0.0034, 0.0018, 0.0034, 0.15),
	peas = Vector4(0.0046, 0.0044, 0.0046, 0.1),
	lump = Vector4(0.0100, 0.0068, 0.0084, 1.0),
	flour = Vector4(0.0060, 0.0012, 0.0050, 1.0),
}
## what they look like in there, where that is not the colour of a dry heap: [raw, done]
const COLOURS := {
	lentils = [Color(0.88, 0.60, 0.30), Color(0.92, 0.76, 0.42)],
	lump = [Color(0.95, 0.92, 0.82), Color(0.95, 0.89, 0.72)],
	peas = [Color(0.42, 0.62, 0.20), Color(0.52, 0.68, 0.24)],
	rice = [Color(0.90, 0.86, 0.74), Color(0.97, 0.94, 0.86)],
	parsley = [Color(0.36, 0.64, 0.16), Color(0.36, 0.44, 0.12)],
	dill = [Color(0.40, 0.66, 0.20), Color(0.38, 0.45, 0.13)],
	mint = [Color(0.34, 0.63, 0.26), Color(0.34, 0.40, 0.13)],
}
const HERB := Vector4(0.0040, 0.0007, 0.0024, 0.8)
const CRUMB := Vector4(0.0040, 0.0030, 0.0034, 0.8)
const SWELLS := 0.22             # so much longer, wider and higher it is when it is done

static var _bean: ArrayMesh

var mat := ShaderMaterial.new()
var _roll := 0.0
var _up := 1.0
var _shown := 0.0
var _room := 0


## `side`: how many dots of the soup's picture each of its corners has for them, 0: there is no picture
func _init(side: int, dots: int) -> void:
	if _bean == null:
		_bean = _make()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _bean
	_room = mini(side * side * 4, MANY) if side else FEW
	mm.instance_count = _room
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in _room:
		var x := i / 4 % maxi(side, 1)
		var y := i / 4 / maxi(side, 1)
		if i % 2 == 1:
			x = dots - 1 - x
		if i % 4 >= 2:
			y = dots - 1 - y
		mm.set_instance_transform(i, Transform3D())
		mm.set_instance_custom_data(i, Color((x + 0.5) / dots, (y + 0.5) / dots, rng.randf(), i))               # a whole number: it only has 11 bits
	mm.visible_instance_count = 0
	multimesh = mm
	mat.shader = preload("res://liquid/swarm.gdshader")
	mat.render_priority = 103
	mat.set_shader_parameter("grains", float(_room))
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	custom_aabb = AABB(Vector3(-1.1, -0.3, -1.1), Vector3(2.2, 0.8, 2.2))


## linear, the one there is most of first
static func colours(b: Brew) -> Array[Color]:
	var foods := b.swimmers()
	foods.sort_custom(func(p: String, q: String) -> bool: return b.grams_of(p) > b.grams_of(q))
	var out: Array[Color] = []
	for food in foods:
		out.append(colour_of(food, b.done_of(food)))
	return out if out else [Color(0.7, 0.6, 0.4)] as Array[Color]


static func colour_of(food: String, done: float) -> Color:
	var g := Grain.line(food)
	var two: Array = COLOURS.get(food, [g.raw, g.done])
	return (two[0] as Color).lerp(two[1], clampf(done, 0.0, 1.0)).srgb_to_linear()


## how many dots a corner of such a picture has that no soup ever needs
static func corner(dots: int) -> int:
	return int(dots * 0.105)


## a bean, one long and one thick in each direction from its middle
static func _make() -> ArrayMesh:
	var v := PackedVector3Array([Vector3.LEFT])
	var t := PackedInt32Array()
	for x: float in [-0.55, 0.55]:
		for s in 5:
			var a := TAU * s / 5.0 + (0.6 if x > 0.0 else 0.0)
			v.append(Vector3(x, cos(a) * 0.92, sin(a) * 0.92))
	v.append(Vector3.RIGHT)
	for s in 5:
		var n := (s + 1) % 5
		t.append_array([0, 1 + s, 1 + n, 1 + s, 6 + s, 1 + n, 1 + n, 6 + s, 6 + n, 11, 6 + n, 6 + s])
	var n := PackedVector3Array()
	for p in v:
		n.append(p.normalized())
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_INDEX] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


static func shape_of(food: String, done: float) -> Vector4:
	var s: Vector4 = SHAPES.get(food, HERB if Grain.line(food).what == 2 else CRUMB)
	var big := 1.0 + SWELLS * clampf(done, 0.0, 1.2) if Grain.line(food).drinks > 0.0 else 1.0
	return Vector4(s.x * big, s.y * big, s.z * big, s.w)


## `busy`: how much goes on in the soup, `f` may be null
func show_brew(b: Brew, wide: float, f: Flow, boil: float, dt: float) -> void:
	var all := maxf(b.amount(), 1.0)
	var part := b.swim_ml() / all
	visible = part > 0.0004
	if not visible:
		_shown = 0.0
		return
	var hold := smoothstep(0.10, 0.40, part) * 0.7 + smoothstep(0.35, 0.9, b.thick()) * 0.8       # thick soup carries them, and where there are many some lie on top
	var stir := f.wild * 1.6 if f else 0.0
	_up = lerpf(_up, clampf(maxf(hold, 0.28) + stir + boil * 1.4, 0.0, 1.0), 1.0 - exp(-dt * (2.5 if stir + boil > 0.3 else 0.35)))
	_roll += dt * (0.02 * minf(1.0, f.busy * 4.0) + 0.05 * minf(stir, 1.5) + 0.22 * boil * (1.0 - 0.6 * minf(b.thick(), 1.0)) if f else 0.0)
	var kinds := PackedVector4Array()
	var shapes := PackedVector4Array()
	var n := 0.0
	var room := PI * wide * wide
	var foods := b.swimmers()
	foods.sort_custom(func(p: String, q: String) -> bool: return b.grams_of(p) > b.grams_of(q))
	for food in foods.slice(0, PER):
		var ml := Brew.room_of("%" + food, b.grams_of(food)) + b.water_in(food)
		var s := shape_of(food, b.done_of(food))
		var one := 4.2 * s.x * s.y * s.z * 1e6
		var covers := minf(1.7 * pow(ml / all, 0.75), 0.9) * room / (PI * s.x * s.z)
		n += minf(covers, ml / one)                          # no more of them than there are
		var c := colour_of(food, b.done_of(food))
		kinds.append(Vector4(c.r, c.g, c.b, n))
		shapes.append(s)
	for i in kinds.size():
		kinds[i].w /= maxf(n, 0.001)
	while kinds.size() < PER:
		kinds.append(kinds[-1])
		shapes.append(shapes[-1])
	kinds[PER - 1].w = 2.0
	_shown = n if _shown == 0.0 else lerpf(_shown, n, 1.0 - exp(-dt * 3.0))
	multimesh.visible_instance_count = clampi(roundi(_shown), 1 if n > 0.5 else 0, _room)
	mat.set_shader_parameter("kinds", kinds)
	mat.set_shader_parameter("shapes", shapes)
	mat.set_shader_parameter("up", _up)
	mat.set_shader_parameter("roll", _roll)


func rolled() -> float:
	return _roll
