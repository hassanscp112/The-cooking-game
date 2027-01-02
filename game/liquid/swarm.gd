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
	chickpeas = Vector4(0.0054, 0.0051, 0.0053, 0.10),
	lump = Vector4(0.0100, 0.0068, 0.0084, 1.0),
	flour = Vector4(0.0060, 0.0012, 0.0050, 1.0),
	egg_white = Vector4(0.0200, 0.0006, 0.0036, 1.0),
	egg_yolk = Vector4(0.0180, 0.0006, 0.0030, 1.0),
	cream = Vector4(0.0050, 0.0009, 0.0036, 1.0),
	burnt = Vector4(0.0052, 0.0007, 0.0036, 1.0),
	beef = Vector4(0.0100, 0.0013, 0.0015, 0.8),
	lamb = Vector4(0.0100, 0.0013, 0.0015, 0.8),
	chicken = Vector4(0.0100, 0.0014, 0.0018, 0.8),
	carp = Vector4(0.0078, 0.0018, 0.0052, 0.8),
	tomato = Vector4(0.0070, 0.0010, 0.0050, 1.0),
	onion = Vector4(0.0090, 0.0010, 0.0026, 0.8),
	potato = Vector4(0.0046, 0.0032, 0.0040, 1.0),
	pumpkin = Vector4(0.0056, 0.0040, 0.0048, 1.0),
}
## what they look like in there, where that is not the colour of a dry heap: [raw, done]
const COLOURS := {
	carrot = [Color(0.94, 0.60, 0.24), Color(0.95, 0.66, 0.32)],
	beef = [Color(0.62, 0.36, 0.24), Color(0.62, 0.43, 0.28)],
	lamb = [Color(0.64, 0.40, 0.27), Color(0.64, 0.46, 0.31)],
	tomato = [Color(0.88, 0.30, 0.14), Color(0.88, 0.38, 0.18)],
	beetroot = [Color(0.62, 0.12, 0.24), Color(0.64, 0.18, 0.28)],
	egg_yolk = [Color(0.95, 0.76, 0.32), Color(0.97, 0.87, 0.55)],
	lentils = [Color(0.88, 0.60, 0.30), Color(0.92, 0.76, 0.42)],
	lump = [Color(0.95, 0.92, 0.82), Color(0.95, 0.89, 0.72)],
	chickpeas = [Color(0.85, 0.80, 0.69), Color(0.99, 0.885, 0.74)],
	peas = [Color(0.60, 0.72, 0.36), Color(0.66, 0.75, 0.38)],
	rice = [Color(0.90, 0.86, 0.74), Color(0.97, 0.94, 0.86)],
	parsley = [Color(0.36, 0.64, 0.16), Color(0.36, 0.44, 0.12)],
	dill = [Color(0.40, 0.66, 0.20), Color(0.38, 0.45, 0.13)],
	mint = [Color(0.34, 0.63, 0.26), Color(0.34, 0.40, 0.13)],
}
## how much one of these is bent
const BENDS := {egg_white = 1.2, egg_yolk = 1.2, beef = 0.30, lamb = 0.30, chicken = 0.25, onion = 0.45, tomato = 0.35, burnt = 0.35, cream = 0.45, carp = 0.2}
## and these lie on top of the soup by themselves
const LIGHT := ["cream", "egg_white", "egg_yolk", "burnt", "carp"]
const HERB := Vector4(0.0040, 0.0007, 0.0024, 0.8)
const CRUMB := Vector4(0.0040, 0.0030, 0.0034, 0.8)
const SWELLS := 0.22             # so much longer, wider and higher it is when it is done
const MORE := {chickpeas = 0.34}                             # and these more than that
const BEAKS := ["chickpeas"]                                 # with a small beak and a furrow
const BALLS := ["chickpeas", "peas"]                         # round all over

const SWIM := preload("res://liquid/swarm.gdshader")
const DANCE := preload("res://grains/dancers.gdshader")

static var _bean: ArrayMesh
static var _string: ArrayMesh    # with more joints
static var _ball: ArrayMesh      # rounder than a bean

var mat := ShaderMaterial.new()
var slowly := false              # they have just fallen in, and come up one by one
var apart := 0.0                 # big ones don't lie in each other, see dye.gdshader. 1 is the vessel's wall
var _roll := 0.0
var _up := 1.0
var _shown := 0.0
var _room := 0


## `side`: how many dots of the soup's picture each of its corners has for them, 0: there is no picture
func _init(side: int, dots: int) -> void:
	if _bean == null:
		_bean = _make([-0.55, 0.55])
		_ball = _make([-0.74, 0.0, 0.74], 7)
		_string = _make([-0.86, -0.62, -0.36, -0.12, 0.12, 0.36, 0.62, 0.86])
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
	mat.shader = SWIM
	mat.render_priority = 103
	mat.set_shader_parameter("grains", float(_room))
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers = Item.IN_A_POT | 4                                # the coals are under the pot, not in it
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
static func _make(joints: Array, sides := 5) -> ArrayMesh:
	var v := PackedVector3Array([Vector3.LEFT])
	var t := PackedInt32Array()
	for x: float in joints:
		for s in sides:
			var a := TAU * s / sides + (0.6 if x > 0.0 and joints.size() == 2 else 0.0)
			var wide := 0.92 if joints.size() == 2 else sqrt(1.0 - x * x) if joints.size() == 3 else 1.0 - 0.45 * x * x
			v.append(Vector3(x, cos(a) * wide, sin(a) * wide))
	v.append(Vector3.RIGHT)
	var end := v.size() - 1
	for s in sides:
		var n := (s + 1) % sides
		t.append_array([0, 1 + s, 1 + n, end, end - sides + n, end - sides + s])
		for j in joints.size() - 1:
			var o := 1 + j * sides
			t.append_array([o + s, o + sides + s, o + n, o + n, o + sides + s, o + sides + n])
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
	var big := 1.0 + float(MORE.get(food, SWELLS)) * clampf(done, 0.0, 1.2) if Grain.line(food).drinks > 0.0 else 1.0
	return Vector4(s.x * big, s.y * big, s.z * big, s.w)


## Rice lies on the bottom of a pot, but where the water boils some of it is thrown up and about: `n` grains of it, see Grains.
## `bed`: metres the heap stands over the water
func dance(food: String, done: float, n: float, bed: float, boil: float, dt: float) -> void:
	_shown = lerpf(_shown, n, 1.0 - exp(-dt * 3.0))
	visible = _shown > 1.5
	multimesh.visible_instance_count = clampi(roundi(_shown), 0, _room)
	if not visible:
		return
	if mat.shader != DANCE:
		mat.shader = DANCE
		layers = 1                                           # lit like the heap
	_up = lerpf(_up, clampf(boil * 1.2, 0.0, 0.9), 1.0 - exp(-dt * 2.5))
	_roll += dt * (0.10 + 0.42 * boil)
	multimesh.mesh = _bean
	var g := Grain.line(food)
	var c := (g.raw as Color).lerp(g.done, clampf(done, 0.0, 1.0)).srgb_to_linear()
	var s := shape_of(food, done)
	mat.set_shader_parameter("grain", Vector3(c.r, c.g, c.b))
	mat.set_shader_parameter("half_", Vector3(s.x, s.y, s.z))
	mat.set_shader_parameter("bed", bed)
	mat.set_shader_parameter("up", _up)
	mat.set_shader_parameter("roll", _roll)


## `busy`: how much goes on in the soup, `f` may be null
func show_brew(b: Brew, wide: float, f: Flow, boil: float, dt: float) -> void:
	var all := maxf(b.amount(), 1.0)
	var part := b.swim_ml() / all
	visible = part > 0.0004
	if not visible:
		_shown = 0.0
		return
	if mat.shader == DANCE:
		mat.shader = SWIM
		layers = Item.IN_A_POT | 4
	var light := 0.0
	for food: String in LIGHT:
		light += b.grams_of(food) * 0.9 / maxf(b.swim_ml(), 0.1)
	var hold := light * 0.85 + smoothstep(0.10, 0.40, part) * 0.7 + smoothstep(0.35, 0.9, b.thick()) * 0.8       # thick soup carries them, and where there are many some lie on top
	var stir := f.wild * 1.6 if f else 0.0
	_up = lerpf(_up, clampf(maxf(hold, 0.28) + stir + boil * 1.4, 0.0, 1.0), 1.0 - exp(-dt * (2.5 if stir + boil > 0.3 else 0.35)))
	_roll += dt * (0.02 * minf(1.0, f.busy * 4.0) + 0.05 * minf(stir, 1.5) + 0.22 * boil * (1.0 - 0.6 * minf(b.thick(), 1.0)) if f else 0.0)
	var kinds := PackedVector4Array()
	var shapes := PackedVector4Array()
	var bends := Vector4.ZERO
	var beaks := Vector4.ZERO
	var soaked := Vector4.ZERO
	var balls := false
	var n := 0.0
	var room := PI * wide * wide
	var foods := b.swimmers()
	foods.sort_custom(func(p: String, q: String) -> bool: return b.grams_of(p) > b.grams_of(q))
	for food in foods.slice(0, PER):
		var ml := Brew.room_of("%" + food, b.grams_of(food)) + b.water_in(food)
		var s := shape_of(food, b.done_of(food))
		var one := 4.2 * s.x * s.y * s.z * 1e6
		var covers := minf((4.5 if food in LIGHT else 2.4 if food in BALLS else 1.7) * pow(ml / all, 0.75), 0.9) * room / (PI * s.x * s.z)
		n += minf(covers, ml / one)                          # no more of them than there are
		var c := colour_of(food, b.done_of(food))
		kinds.append(Vector4(c.r, c.g, c.b, n))
		bends[shapes.size()] = BENDS.get(food, 0.0)
		beaks[shapes.size()] = float(food in BEAKS)
		soaked[shapes.size()] = clampf(b.done_of(food), 0.0, 1.0) if Grain.line(food).what == 3 else 0.0
		balls = balls or food in BALLS
		shapes.append(s)
	multimesh.mesh = _ball if balls else _string if bends != Vector4.ZERO else _bean
	for i in kinds.size():
		kinds[i].w /= maxf(n, 0.001)
	while kinds.size() < PER:
		kinds.append(kinds[-1])
		shapes.append(shapes[-1])
	kinds[PER - 1].w = 2.0
	if _shown == 0.0:
		_shown = 1.0 if slowly else n
	_shown = lerpf(_shown, n, 1.0 - exp(-dt * 3.0))
	multimesh.visible_instance_count = clampi(roundi(_shown), 1 if n > 0.5 else 0, _room)
	apart = 0.0
	if balls:
		apart = minf(shapes[0].x * 1.95 / wide, 1.6 / sqrt(maxf(multimesh.visible_instance_count, 1.0)))
	mat.set_shader_parameter("even", float(multimesh.visible_instance_count) if apart > 0.0 else 0.0)
	mat.set_shader_parameter("kinds", kinds)
	mat.set_shader_parameter("shapes", shapes)
	mat.set_shader_parameter("bends", bends)
	mat.set_shader_parameter("beaks", beaks)
	mat.set_shader_parameter("soaked", soaked)
	mat.set_shader_parameter("up", _up)
	mat.set_shader_parameter("roll", _roll)


func rolled() -> float:
	return _roll
