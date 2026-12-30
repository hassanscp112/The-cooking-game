extends Node3D
## The bridge keeper's house from the inside: two floors, their light, the fire in the hearth, lanterns that sway when somebody walks under them.
## Shape and places come from tools/shops/inside_keeper.py (keeper.glb, and game/shops/keeper.json for what stands in the way). Its zero is the house's own, see village.gd _own().

const DIR := "res://village/keeper/keeper.glb"
const FILE := "res://shops/keeper.json"
const SEEN := 26.0                                           # metres: so near the inside is there to see
const AWAY := 2.6                                            # upstairs, so far from the stairs nobody sees the floor below
var about := {}                                              # the house's entry in village.json
var paint := ShaderMaterial.new()
var marks := {}
var _is := {}                                                # name of a piece -> its mesh
var _all: Dictionary
var _flames: Array[MeshInstance3D] = []
var _stairs: Dictionary
var _was := {}                                               # who -> where they were
var _stir := {}                                              # who -> how much they stir the air
var _creak := 9.0


func _ready() -> void:
	_all = (load(FILE) as JSON).data
	_stairs = about.get("storeys", [{}])[0]
	paint.shader = preload("res://village/keeper/room.gdshader")
	paint.set_shader_parameter("tiles", preload("res://shops/tiles.png"))
	paint.set_shader_parameter("hooks", Vector3(_all.hooks, _all.upper, 0.62))
	var n: Node = (load(DIR) as PackedScene).instantiate()
	for c: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var m := MeshInstance3D.new()
		m.name = c.name
		m.mesh = c.mesh
		m.material_override = paint
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.layers = 2
		m.visible = false
		add_child(m)
		_is[String(c.name)] = m
	n.free()
	for k: String in _all.marks:
		marks[k] = Transform3D(Basis(Vector3.UP, deg_to_rad(_all.marks[k][1])), _v(_all.marks[k][0]))
	_lamps()
	_fire()
	_stop()


func lit(night: Night) -> void:
	night.lit(paint)


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


## only for what is real in there: hands, figures, what one carries. The room has its own light. Two lamps and the fire, no more: a weak phone counts them
func _lamps() -> void:
	for l: Dictionary in _all.lamps:
		if not l.get("real", false):
			continue
		var o := OmniLight3D.new()
		o.light_color = Color("ffd9ac") if l.kind == "lamp" else Color("ffad6b")
		o.light_energy = 0.52 * l.power
		o.omni_range = 5.0
		o.omni_attenuation = 1.3
		o.position = _v(l.at)
		o.light_cull_mask = 1
		add_child(o)


func _fire() -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var m := ShaderMaterial.new()
	m.shader = preload("res://look/flame.gdshader")
	m.set_shader_parameter("grit", load("res://assets/scans/stone.png"))
	m.set_shader_parameter("dots", Vector2(26, 24))
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = q
	many.instance_count = 3
	for i in 3:
		many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3([0.34, 0.24, 0.20][i], [0.34, 0.26, 0.20][i], 0.3)), Vector3([0.0, 0.07, 0.05][i], 0.0, [0.02, -0.14, 0.16][i])))
	var one := MultiMeshInstance3D.new()
	one.name = "Fire"
	one.multimesh = many
	one.material_override = m
	one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	one.position = marks.fire.origin - Vector3.UP * 0.03
	add_child(one)
	_is.Fire = one


## what things and thrown onions fall on: both floors, the stairs, what stands about
func _stop() -> void:
	var b := StaticBody3D.new()
	b.name = "Solid"
	for s: Array in _all.solid + _all.floors:
		var c := CollisionShape3D.new()
		if s[0] == "box":
			c.shape = BoxShape3D.new()
			c.shape.size = _v(s[2]) * 2.0
			c.rotation.y = s[3]
			if s.size() > 4:
				c.rotation.x = s[4]
		else:
			c.shape = CylinderShape3D.new()
			c.shape.radius = s[2]
			c.shape.height = s[3] * 2.0
		c.position = _v(s[1])
		b.add_child(c)
	add_child(b)


func _process(dt: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	var at := global_transform.affine_inverse() * eye.global_position
	var near := at.length() < SEEN
	var up: float = _all.upper
	var well := Vector2(clampf(at.x, _stairs.well[0], _stairs.well[2]), clampf(at.z, _stairs.well[1], _stairs.well[3])).distance_to(Vector2(at.x, at.z))
	var home := absf(at.x) < 2.8 and absf(at.z) < 4.0
	_is.Below.visible = near and not (home and at.y > up and well > AWAY)
	_is.Above.visible = near
	_is.Fire.visible = near and _is.Below.visible and at.length() < 14.0
	_is.Far.visible = not near
	var plug := get_parent().get_node_or_null("Plug_keeper")      # what one sees in the windows below from far away belongs to the village
	if plug:
		plug.visible = not near and at.length() < Village.LENS
	var h := Day.hour
	var late := maxf(smoothstep(23.6, 23.2, h) * float(h > 12.0), smoothstep(4.6, 5.0, h) * float(h < 12.0))      # as in village.gd: late at night most lanterns are out
	paint.set_shader_parameter("lamps", lerpf(0.30, 1.0, late))
	if not near:
		return
	paint.set_shader_parameter("embers", 0.92 + 0.10 * sin(Time.get_ticks_msec() * 0.0071) + 0.06 * sin(Time.get_ticks_msec() * 0.0173))
	if at.length() < 9.0:
		Sfx.hold("keeper_fire", "oven_fire", global_transform * marks.fire.origin, 0.34, 0.9)
	_walkers(dt)


## Whoever walks through the workshop brings the lanterns over them to swing, and now and then a stair creaks under them
func _walkers(dt: float) -> void:
	var all := PackedVector4Array()
	var back := global_transform.affine_inverse()
	for i in Night.people.size():
		var p := Night.people[i]
		var q := back * Vector3(p.x, p.y, p.z)
		if absf(q.x) > 3.0 or absf(q.z) > 4.6 or all.size() == 4:
			continue
		var went: float = q.distance_to(_was.get(i, q)) / maxf(dt, 0.001)
		_was[i] = q
		_stir[i] = move_toward(_stir.get(i, 0.0), clampf(went / 2.5, 0.0, 1.0), dt * (3.0 if went > 0.5 else 0.45))
		all.append(Vector4(q.x, q.z, q.y, _stir[i]))
		var s: Array = _stairs.stairs
		if q.x > s[0] and q.x < s[2] and q.z < s[1] and q.z > s[3] and q.y > 0.2 and went > 0.6:
			_creak -= went * dt
			if _creak < 0.0:
				_creak = randf_range(0.8, 2.2)
				Sfx.play("creak", global_transform * q, randf_range(0.10, 0.22), 1.2)
	all.resize(4)
	paint.set_shader_parameter("who", all)
