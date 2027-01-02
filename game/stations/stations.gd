class_name Stations
extends Node3D
## Every side station has a body of its own (Hassan: "the four side tables are boring", they were the same plain table four times):
## mortar and cold food on a big tree stump, dough on a floury trough, rice and dolma at a low clay hearth, the pantry in a small shelf wagon.
## Each one has a small lantern that is lit at dusk, one after the other, as if somebody went round.
##
## A table asks for its body itself (`dress`, called by core/table.gd), so whoever says `kitchen.bring_table("back_left")` gets the stump.
## This node looks after what they share: the lanterns, the light in the damp air round them, and what lies on the ground.
## Models: tools/stations/. What the parts that work here may count on: README.md in this folder.

const MODEL := "res://stations/stations.glb"
const PAINT := "res://stations/stations.png"
const NEW := ["Knives", "Stoves", "Basin"]                   # these came with the big kitchen, in a model and a picture of their own: tools/stations/kitchen.py
## in the table's own x and z, y up from the ground:
##   lamp    the middle of the flame
##   corner  round corners of the working surface, table.gd keeps things on it
##   solid   what a dropped thing falls on: boxes [middle, half], drums [middle, radius, half its height]
##   feet    where nobody can walk, beside the 0.30 m round the working surface
##   shelf   the working surface itself is a box unless the corners are round
const BODY := {
	back_left = {mesh = "Stump", lamp = Vector3(0.89, 1.655, 0.365), corner = 0.20,      # 2.10 x 0.90 m: SW, SD in tools/stations/shapes.py
		solid = [], feet = [Rect2(-1.07, -0.45, 2.16, 1.06)]},
	end_left = {mesh = "Bench", lamp = Vector3(0.995, 1.635, 0.270), file = "res://pizza/art/bench",      # the bakers' long bench over its flour trough, see tools/stations/bakers_bench.py
		solid = [[Vector3(-0.01, 0.68, 0), Vector3(1.055, 0.14, 0.235)], [Vector3(1.22, 0.575, 0), Vector3(0.18, 0.024, 0.20)], [Vector3(1.391, 0.70, 0), Vector3(0.022, 0.19, 0.34)],
			[Vector3(1.215, 0.70, 0.245), Vector3(0.16, 0.135, 0.026)], [Vector3(1.215, 0.70, -0.245), Vector3(0.16, 0.135, 0.026)], [Vector3(0.14, 0.205, 0), Vector3(0.94, 0.018, 0.15)]],
		feet = [Rect2(-1.08, -0.31, 2.50, 0.92)]},
	back_right = {mesh = "Hearth", lamp = Vector3(-0.05, 1.104, 0.516), power = 0.85,      # it stands close to what it lights. 2.10 x 0.90 m, the numbers of its shape are in tools/stations/shapes.py
		solid = [[Vector3(0, 0.40, 0), Vector3(1.065, 0.44, 0.465)], [Vector3(0, 0.74, 0.518), Vector3(1.065, 0.17, 0.0625)], [Vector3(-0.05, 0.96, 0.518), Vector3(0.18, 0.052, 0.06)],
			[Vector3(1.35, 0.36, -0.12), 0.262, 0.36], [Vector3(-1.21, 0.36, 0.27), Vector3(0.10, 0.36, 0.10)], [Vector3(-1.49, 0.28, 0.295), Vector3(0.20, 0.27, 0.07)], [Vector3(-1.77, 0.21, 0.13), Vector3(0.10, 0.20, 0.17)]],
		feet = [Rect2(-1.91, -0.43, 3.54, 1.02)]},
	end_right = {mesh = "Wagon", lamp = Vector3(0.56, 1.735, -0.32),
		solid = [[Vector3(0, 0.63, 0.14), Vector3(0.748, 0.19, 0.50)], [Vector3(0, 0.94, 0.258), Vector3(0.72, 0.063, 0.38)], [Vector3(0, 1.066, 0.376), Vector3(0.72, 0.063, 0.262)], [Vector3(0, 1.19, 0.493), Vector3(0.72, 0.065, 0.145)],
			[Vector3(-0.92, 0.487, 0), Vector3(0.19, 0.013, 0.34)]],
		feet = [Rect2(-1.12, -0.36, 2.26, 1.12)]},
	cutting = {mesh = "Knives", lamp = Vector3(0.590, 1.615, 0.285),      # half a trunk on two rounds of it
		solid = [[Vector3(0, 0.82, 0), Vector3(0.90, 0.06, 0.32)], [Vector3(0, 0.72, 0), Vector3(0.90, 0.05, 0.22)], [Vector3(-0.52, 0.34, 0.06), 0.21, 0.34], [Vector3(0.55, 0.34, 0.05), 0.225, 0.34],
			[Vector3(0.01, 0.235, 0.05), Vector3(0.36, 0.018, 0.15)], [Vector3(0.845, 1.36, 0.42), 0.024, 0.36]],
		feet = [Rect2(-0.90, -0.36, 1.80, 0.82)]},
	stoves = {mesh = "Stoves", lamp = Vector3(0.745, 1.590, 0.300),       # field stones with slabs on them
		solid = [[Vector3(0, 0.71, 0), Vector3(1.05, 0.22, 0.36)], [Vector3(0, 0.27, 0.20), Vector3(1.08, 0.27, 0.18)], [Vector3(-0.95, 0.27, -0.16), Vector3(0.13, 0.27, 0.23)], [Vector3(-0.295, 0.27, -0.16), Vector3(0.09, 0.27, 0.22)],
			[Vector3(0.335, 0.27, -0.16), Vector3(0.09, 0.27, 0.22)], [Vector3(0.96, 0.27, -0.16), Vector3(0.12, 0.27, 0.23)], [Vector3(0.957, 1.36, 0.397), 0.014, 0.36]],
		feet = [Rect2(-1.12, -0.38, 2.24, 0.82)]},
	meats = {mesh = "Stall", lamp = Vector3(0.838, 1.690, -0.075), file = "res://meats/art/stall",      # three steps of cold stone, see meats/ and tools/stations/meat_stall.py
		solid = [[Vector3(0, 0.70, 0), Vector3(0.93, 0.18, 0.43)], [Vector3(0, 0.945, 0.143), Vector3(0.90, 0.065, 0.287)], [Vector3(0, 1.075, 0.287), Vector3(0.90, 0.065, 0.143)],
			[Vector3(0, 0.185, 0.03), Vector3(0.80, 0.018, 0.18)], [Vector3(-0.935, 1.47, 0.44), Vector3(0.026, 0.30, 0.03)], [Vector3(0.935, 1.47, 0.44), Vector3(0.026, 0.30, 0.03)], [Vector3(0, 1.786, 0.434), Vector3(0.97, 0.028, 0.033)]],
		feet = [Rect2(-0.95, -0.44, 1.90, 0.91)]},
	far = {mesh = "Far", lamp = Vector3(-0.822, 1.660, -0.082), file = "res://east/art/stall",      # three steps of bamboo and straw mats, see east/ and tools/stations/far_stall.py
		solid = [[Vector3(0, 0.70, 0), Vector3(0.93, 0.18, 0.43)], [Vector3(0, 0.945, 0.143), Vector3(0.90, 0.065, 0.287)], [Vector3(0, 1.075, 0.287), Vector3(0.90, 0.065, 0.143)],
			[Vector3(0, 0.185, 0.03), Vector3(0.80, 0.018, 0.18)], [Vector3(-0.935, 1.42, 0.44), Vector3(0.026, 0.28, 0.03)], [Vector3(0.935, 1.42, 0.44), Vector3(0.026, 0.28, 0.03)], [Vector3(0, 1.690, 0.434), Vector3(0.97, 0.026, 0.030)]],
		feet = [Rect2(-0.95, -0.44, 1.90, 0.91)]},
}
const POST := Vector3(-0.185, 1.80, -0.085)                  # the bakers' lamp, from the foot of its post
const COLOUR := Color("ffbd7c")                              # a little yellower than the cart's, or clay and wood look the same
const POWER := 0.95
const RANGE := 3.0
const BEFORE := 0.40                                         # so many hours before the cart's lanterns the first of these is lit: out here under the trees it gets dark first
const AFTER := 0.25                                          # and so long after them it goes out in the morning
const APART := 0.09                                          # each one so much later than the one before
const DOTS := Vector2(512, 640)                              # ground.png, 80 dots to the metre
const PART := Vector2(256, 160)                              # so much of it is one station's, and 3.2 x 2.0 m of ground
const CELLS := {Stump = Vector2(0, 0), Bench = Vector2(256, 0), Hearth = Vector2(0, 480), Wagon = Vector2(256, 160), Post = Vector2(0, 320), Knives = Vector2(0, 0), Stoves = Vector2(0, 160), Stall = Vector2(0, 0), Far = Vector2(0, 0)}
const LONG := {Hearth = Vector2(320, 160)}                   # who needs more of it

var kitchen: Kitchen
var _lamps := []                                             # {skin, light, foot (Transform3D), mesh, at}
var _wait := 0.0
var _glows := MultiMeshInstance3D.new()
var _ground := MeshInstance3D.new()


static func has(spot: String) -> bool:
	return BODY.has(spot)


## a table gets its body, its solid shapes and its lantern
static func dress(t: Table) -> void:
	var b: Dictionary = BODY[t.spot]
	t.add_child(_skin(b.mesh, b.get("file", "")))
	t.add_child(_light(b.lamp))
	var solid := StaticBody3D.new()
	solid.collision_layer = 1
	solid.collision_mask = 0
	solid.physics_material_override = PhysicsMaterial.new()
	solid.physics_material_override.friction = 0.8
	if t.corner > 0.0:
		var plate := ConvexPolygonShape3D.new()
		var pts := PackedVector3Array()
		for i in 24:
			var a := (i + 0.5) / 24.0 * TAU
			var q := Vector2(cos(a), sin(a))
			q = q * t.corner + q.sign() * (t.half - Vector2(t.corner, t.corner))
			pts.append(Vector3(q.x, t.top, q.y))
			pts.append(Vector3(q.x, 0.0, q.y))
		plate.points = pts
		_shape(solid, plate, Vector3.ZERO)
	else:
		_shape(solid, _box(Vector3(t.half.x, 0.06, t.half.y)), Vector3(0, t.top - 0.06, 0))
	for s: Array in b.solid:
		if s.size() == 3:
			var drum := CylinderShape3D.new()
			drum.radius = s[1]
			drum.height = s[2] * 2.0
			_shape(solid, drum, s[0])
		else:
			_shape(solid, _box(s[1]), s[0])
	t.add_child(solid)


static func _box(half: Vector3) -> BoxShape3D:
	var b := BoxShape3D.new()
	b.size = half * 2.0
	b.margin = 0.004
	return b


static func _shape(on: StaticBody3D, s: Shape3D, at: Vector3) -> void:
	var c := CollisionShape3D.new()
	c.shape = s
	c.position = at
	on.add_child(c)


static func _skin(mesh: String, file := "") -> MeshInstance3D:
	if file == "":                                           # the body of a newer station lies in its own folder
		file = (MODEL.replace("stations.glb", "kitchen.glb") if mesh in NEW else MODEL).trim_suffix(".glb")
	var m := Paint.part(file + ".glb", mesh)
	var paint := ShaderMaterial.new()                        # one each: their lanterns are not lit at the same time
	paint.shader = preload("res://stations/body.gdshader")
	paint.set_shader_parameter("paint", load(file + ".png"))
	m.name = "Body"
	m.material_override = paint
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


static func _light(at: Vector3) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = "Lamp"
	l.light_color = COLOUR
	l.omni_range = RANGE
	l.omni_attenuation = 1.0
	l.light_energy = 0.0
	l.visible = false
	l.position = at
	return l


## the lamp on a post between tannour and oven, for whoever builds there. Asked twice, it is still one
static func bring_post(to: Kitchen) -> Node3D:
	var n := to.get_node_or_null("Bakers_Lamp") as Node3D
	if n == null:
		n = Node3D.new()
		n.name = "Bakers_Lamp"
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		n.transform = Places.at("lamp")
		n.add_child(_skin("Post"))
		n.add_child(_light(POST))
		to.add_child(n)
	return n


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var q := QuadMesh.new()
	_glows.multimesh = MultiMesh.new()
	_glows.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_glows.multimesh.mesh = q
	var gm := ShaderMaterial.new()
	gm.shader = preload("res://look/glow.gdshader")
	gm.set_shader_parameter("power", 0.20)
	gm.set_shader_parameter("gone", 34.0)
	gm.render_priority = 122
	_glows.material_override = gm
	var wood := ShaderMaterial.new()
	wood.shader = preload("res://stations/ground.gdshader")
	wood.set_shader_parameter("paint", load("res://stations/ground.png"))
	wood.render_priority = -20                                # under everything else one can see through
	_ground.material_override = wood
	_ground.layers = 2                                        # like the ground
	for n in kitchen.get_parent().get_children():
		if n is Clearing:
			n.night.lit(wood)
	var b := WaterTrough.new()
	b.kitchen = kitchen
	add_child(b)
	for m: GeometryInstance3D in [_glows, _ground]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)


## a cook has moved one of them, or a lamp: the light round it and what lies on the ground belong there, see moves/
func station_moved(_station: String, _by: Transform3D) -> void:
	_lamps.clear()
	_look_round()


func _process(dt: float) -> void:
	_wait -= dt
	if _wait > 0.0:
		return
	_wait = 0.1
	_look_round()
	var late := AFTER if Day.hour < 12.0 else -BEFORE
	for i in _lamps.size():
		var l: Dictionary = _lamps[i]
		var on := Night.lamp(0, Day.hour - late - APART * i)
		if is_equal_approx(on, l.on):
			continue
		l.on = on
		l.light.light_energy = POWER * l.power * on
		l.light.visible = on > 0.01
		l.skin.material_override.set_shader_parameter("glow", on)
		_glows.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * maxf(1.15 * on, 0.001)), l.at))


## has a station come since the last time?
func _look_round() -> void:
	var who: Array[Node] = []
	for t in kitchen.tables:
		if t.spot and has(t.spot) and t.is_inside_tree():
			who.append(t)
	var post := kitchen.get_node_or_null("Bakers_Lamp")
	if post:
		who.append(post)
	if who.size() == _lamps.size() and _lamps.all(func(l: Dictionary) -> bool: return is_instance_valid(l.light)):      # one may have gone in the moment another came
		return
	_lamps.clear()
	for n: Node3D in who:
		var light := n.get_node("Lamp") as OmniLight3D
		_lamps.append({skin = n.get_node("Body"), light = light, foot = n.global_transform, mesh = BODY[n.spot].mesh if n is Table else "Post", power = BODY[n.spot].get("power", 1.0) if n is Table else 1.0, at = light.global_position, on = -1.0})
	_glows.multimesh.instance_count = _lamps.size()
	_spread()


## the pictures on the ground, one mesh for all of them; it follows the ground
func _spread() -> void:
	const N := Vector2i(10, 7)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var first := 0
	for l: Dictionary in _lamps:
		var size: Vector2 = LONG.get(l.mesh, PART)
		for j in N.y + 1:
			for i in N.x + 1:
				var f := Vector2(float(i) / N.x, float(j) / N.y)
				var p: Vector3 = l.foot * Vector3((f.x - 0.5) * size.x / 80.0, 0, (f.y - 0.5) * size.y / 80.0)
				p.y = Clearing.high(Vector2(p.x, p.z)) + 0.006
				st.set_normal(Vector3.UP)
				st.set_uv((CELLS[l.mesh] + (f * size).clamp(Vector2.ONE, size - Vector2.ONE)) / DOTS)
				st.add_vertex(p)
		for j in N.y:
			for i in N.x:
				var a := first + j * (N.x + 1) + i
				for k: int in [0, 1, N.x + 1, 1, N.x + 2, N.x + 1]:
					st.add_index(a + k)
		first += (N.x + 1) * (N.y + 1)
	_ground.mesh = st.commit()
