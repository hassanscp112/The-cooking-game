class_name Cozy
extends Node3D
## What travelers bring that only makes the place nicer: cushions on the logs, two lanterns where one comes in, a cloth along the cart,
## new mittens. Nothing here can be lost, broken or forgotten about.

const MODEL := "res://evening/art/cozy.glb"
const PAINT := "res://evening/art/cozy.png"
const WOOL := [Color(1.02, 0.52, 0.36), Color(0.52, 0.74, 0.62), Color(1.06, 0.78, 0.36), Color(0.56, 0.66, 0.88), Color(0.92, 0.60, 0.62)]
const POSTS := [Vector3(1.62, 6.74, PI), Vector3(-1.32, 6.90, 0.0)]      # x, z and which way it leans: over the way in
const HANGS := Vector3(0.245, 1.665, 0.0)                    # the end of the branch

var kitchen: Kitchen
var evening: Evening
var _there := {}                                             # id -> what was put up for it
var _seats: MultiMesh
var _soft := PackedFloat32Array()                            # how far each cushion is pressed flat, 0 to 1
var _lamps := []                                             # [glass, halo's paint, light, node that swings, halo]
var _houses: MultiMesh
var _flames: MultiMesh
var _t := 0.0


func _ready() -> void:
	evening.gifts.came.connect(_came)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _came(id: String) -> void:
	if _there.has(id) or not id in ["cushions", "lanterns", "cloths", "mittens"]:
		return
	var n := Node3D.new()
	n.name = id.capitalize()
	add_child(n)
	_there[id] = n
	match id:
		"cushions":
			_cushions(n)
		"lanterns":
			_lanterns(n)
		"cloths":
			_cloths(n)


## only what this cart really has
func only(ids: Array) -> void:
	for id: String in _there.keys():
		if id not in ids:
			_there[id].queue_free()
			_there.erase(id)
			match id:
				"cushions":
					_seats = null
				"lanterns":
					_lamps.clear()
					for p: Vector3 in POSTS:
						kitchen.blocks.erase(Vector3(p.x, p.y, 0.09))
				"mittens":
					for c: Cook in kitchen.cooks.values():
						c.sleeve.set_shader_parameter("tint", Color.WHITE)


func _cushions(n: Node3D) -> void:
	_seats = MultiMesh.new()
	_seats.transform_format = MultiMesh.TRANSFORM_3D
	_seats.use_colors = true
	_seats.mesh = Paint.part(MODEL, "Cushion").mesh
	_seats.instance_count = Clearing.camp().seats.size()
	_soft.resize(_seats.instance_count)
	_soft.fill(-1.0)
	for i in _seats.instance_count:
		_seats.set_instance_color(i, WOOL[i % WOOL.size()])
	var m := ShaderMaterial.new()
	m.shader = preload("res://evening/cushion.gdshader")
	m.set_shader_parameter("paint", load(PAINT))
	var all := MultiMeshInstance3D.new()
	all.multimesh = _seats
	all.material_override = m
	n.add_child(all)
	_press(1.0)


## whoever sits down makes them flat
func _press(dt: float) -> void:
	var g := evening.guests()
	for i in _seats.instance_count:
		var on := false
		for t: Traveler in g.who.values() if g else []:
			on = on or t.seat_no == i and t.sitting > 0.4
		var want := 1.0 if on else 0.0
		if absf(_soft[i] - want) < 0.002:
			continue
		_soft[i] = lerpf(_soft[i], want, 1.0 - exp(-(14.0 if on else 3.0) * dt)) if _soft[i] >= 0.0 else want
		var s: Dictionary = Clearing.camp().seats[i]
		var k: float = 1.0 - 0.66 * _soft[i]
		var b := Basis(Vector3.UP, float(s.face) + 0.12 * sin(i * 2.3)) * Basis.from_scale(Vector3(1.0 + 0.05 * _soft[i], 1.2 * k, 1.0 + 0.05 * _soft[i]))
		_seats.set_instance_transform(i, Transform3D(b, Vector3(s.at[0], Clearing.high(Vector2(s.at[0], s.at[2])) + float(s.high) - 0.012, s.at[2])))


func _lanterns(n: Node3D) -> void:
	var glass := Paint.mat(PAINT, 1.6, Color(1.0, 0.66, 0.34))
	var branches := _many(n, "Branch", POSTS.size(), Paint.mat(PAINT))
	_houses = _many(n, "Lamp", POSTS.size(), Paint.mat(PAINT))
	_flames = _many(n, "Lamp_Glow", POSTS.size(), glass)
	(n.get_node("Lamp_Glow") as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new()
	for i in POSTS.size():
		var p: Vector3 = POSTS[i]
		var post := Node3D.new()
		n.add_child(post)
		post.position = Vector3(p.x, Clearing.high(Vector2(p.x, p.y)), p.y)
		post.rotation.y = p.z
		branches.set_instance_transform(i, post.transform)
		var lamp := Node3D.new()
		lamp.position = HANGS
		post.add_child(lamp)
		var halo := MeshInstance3D.new()
		halo.mesh = q
		var gm := ShaderMaterial.new()
		gm.shader = preload("res://look/glow.gdshader")
		gm.render_priority = 122
		halo.material_override = gm
		halo.scale = Vector3.ONE * 1.4
		halo.position.y = -0.13
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamp.add_child(halo)
		var light := OmniLight3D.new()                       # for whoever walks in under it
		light.light_color = Color("ff9f52")
		light.omni_range = 2.4
		light.omni_attenuation = 1.4
		light.light_cull_mask = 1
		light.position.y = -0.13
		lamp.add_child(light)
		_lamps.append([glass, gm, light, lamp, halo])
		kitchen.blocks.append(Vector3(p.x, p.y, 0.09))


func _cloths(n: Node3D) -> void:
	var all := _many(n, "Cloth", 4, Paint.mat(PAINT))
	(n.get_node("Cloth") as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 4:
		var back := i / 2
		all.set_instance_transform(i, Transform3D(Basis(Vector3.UP, PI * back), Vector3(-0.80 + 1.60 * (i % 2), Kitchen.TOP, Kitchen.TABLE.y * (1.0 - 2.0 * back))))


## the same thing a few times, drawn in one go
func _many(on: Node3D, what: String, count: int, m: Material) -> MultiMesh:
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.mesh = Paint.part(MODEL, what).mesh
	all.instance_count = count
	var node := MultiMeshInstance3D.new()
	node.name = what
	node.multimesh = all
	node.material_override = m
	on.add_child(node)
	return all


func _process(dt: float) -> void:
	_t += dt
	if _seats:
		_press(dt)
	for i in _lamps.size():
		var on := Night.lamp(i, Day.hour)
		var l: Array = _lamps[i]
		l[0].set_shader_parameter("glow", 1.6 * on)
		l[1].set_shader_parameter("power", 0.24 * on)
		l[2].light_energy = 0.9 * on * (0.94 + 0.06 * sin(_t * 9.0 + i * 2.0 + 2.0 * sin(_t * 2.3)))
		l[2].visible = on > 0.01
		l[4].visible = on > 0.01
		l[3].rotation = Vector3(0.035 * sin(_t * 1.3 + i), 0.0, 0.045 * sin(_t * 0.9 + 2.0 * i))
		_houses.set_instance_transform(i, l[3].global_transform)
		_flames.set_instance_transform(i, l[3].global_transform)
	if _there.has("mittens"):
		for c: Cook in kitchen.cooks.values():
			if c.sleeve and c.sleeve.get_shader_parameter("tint") != _wool(c.seat):
				c.sleeve.set_shader_parameter("tint", _wool(c.seat))


static func _wool(seat: int) -> Color:
	var c: Color = Cook.COLORS[seat % 4]
	return Color(0.42 + c.r * 1.05, 0.42 + c.g * 1.05, 0.42 + c.b * 1.05)
