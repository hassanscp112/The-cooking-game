class_name Clearing
extends Node3D
## The place: a cart stopped for the night between giant trunks, its lanterns, a camp fire, and the solid parts you can put things on.

const NIGHT := Color("211e19")
const LANTERNS := [Vector3(-0.78, 2.16, 0.63), Vector3(0.78, 2.16, -0.63)]
const FIRE := Vector3(2.35, 0.0, 2.75)                       # the same place as in tools/art/place.py
var key := SpotLight3D.new()
var fire := OmniLight3D.new()
var _lit: Array[ShaderMaterial] = []


func _ready() -> void:
	_light()
	_cart()
	_forest()
	_fire()


func _light() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = NIGHT
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("5f7690")
	e.ambient_light_energy = 0.2
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.fog_enabled = true                                     # a wall one looks into, in the colour of the night
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = NIGHT
	e.fog_depth_begin = 3.0
	e.fog_depth_end = 17.0
	e.fog_depth_curve = 0.75
	e.fog_density = 1.0
	e.fog_sky_affect = 0.0
	we.environment = e
	add_child(we)
	# the lantern at the front left is the key: the shadow under a hand tells you how high it is
	key.light_color = Color("ffc697")
	key.light_energy = 1.25
	key.spot_range = 5.2
	key.spot_angle = 68.0
	key.spot_angle_attenuation = 0.8
	key.spot_attenuation = 0.75
	key.shadow_enabled = true
	key.shadow_bias = 0.03
	key.shadow_normal_bias = 0.7
	key.shadow_opacity = 0.9
	add_child(key)
	key.look_at_from_position(LANTERNS[0] + Vector3(0.03, -0.02, -0.03), Vector3(-0.05, 0.9, 0.02), Vector3.RIGHT)
	for i in LANTERNS.size():
		var l := OmniLight3D.new()
		l.light_color = Color("ffa85c")
		l.light_energy = 0.5 if i else 0.28
		l.omni_range = 3.0
		l.omni_attenuation = 1.5
		l.position = LANTERNS[i]
		add_child(l)
	var moon := DirectionalLight3D.new()                     # hardly there: it only parts the shapes from the night
	moon.light_color = Color("7f9cc4")
	moon.light_energy = 0.05
	add_child(moon)
	moon.look_at_from_position(Vector3(3.0, 4.0, -2.6), Vector3.ZERO)


func _cart() -> void:
	var file := "res://assets/cart/cart.glb"
	var wood := Paint.mat("res://assets/cart/cart.png")
	wood.set_shader_parameter("tint", Color(0.80, 0.77, 0.74))        # years of smoke: the food has to be the brightest thing
	for part in [["Cart", wood], ["Lanterns", Paint.mat(Cards.KIT_PAINT)], ["Lantern_Glow", Paint.mat(Cards.KIT_PAINT, 1.6)]]:
		var m := Paint.part(file, part[0])
		m.material_override = part[1]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF     # its shade is painted on the ground
		add_child(m)
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	var pm := PhysicsMaterial.new()
	pm.friction = 0.8
	b.physics_material_override = pm
	var box := func(at: Vector3, size: Vector3) -> void:
		var s := BoxShape3D.new()
		s.size = size
		s.margin = 0.004
		var c := CollisionShape3D.new()
		c.shape = s
		c.position = at
		b.add_child(c)
	box.call(Vector3(0, 0.94, 0), Vector3(3.44, 0.12, 1.476))
	box.call(Vector3(0, 0.6, 0), Vector3(3.0, 0.56, 1.0))
	for x in [-1.52, 1.52]:
		for z in [-0.63, 0.63]:
			box.call(Vector3(x, 1.7, z), Vector3(0.118, 1.4, 0.118))
	box.call(Vector3(0, -0.25, 0), Vector3(40, 0.5, 40))
	add_child(b)


## Ground, trunks, boughs, the camp fire: all from one file that tools/art/place.py builds out of photo scans.
func _forest() -> void:
	var tiles := {
		"Ground": ["earth", "leaves", "moss"], "Trunk_0": ["bark", "moss", "moss"], "Trunk_1": ["bark", "moss", "moss"],
		"Rocks": ["stone", "moss", "moss"], "Fire_Stones": ["stone", "burned", "moss"], "Logs": ["bark", "burned", "moss"],
		"Log_Ends": ["log_end", "burned", "moss"], "Tripod": ["wood", "burned", "moss"], "Rope": ["rope", "burned", "moss"],
		"Cauldron": ["iron", "burned", "moss"]}
	var leaves := {"Bough": Color(0.75, 0.85, 0.8), "Fern": Color(0.8, 0.8, 0.66), "Grass": Color(1.0, 0.92, 0.72)}
	var place: Node = (load("res://assets/place/place.glb") as PackedScene).instantiate()
	var many := {}
	for n: Node3D in place.get_children():
		var kind := String(n.name).get_slice("_AT_", 0)
		if n.name != kind:
			if not many.has(kind):
				many[kind] = []
			many[kind].append(n.transform)
	for kind: String in tiles.keys() + leaves.keys():
		var mesh: Mesh = (place.get_node(kind) as MeshInstance3D).mesh
		var m := ShaderMaterial.new()
		if kind in tiles:
			m.shader = preload("res://look/scan.gdshader")
			for i in 3:
				m.set_shader_parameter("tile_" + "abc"[i], load("res://assets/scans/%s.png" % tiles[kind][i]))
		else:
			m.shader = preload("res://look/leaf.gdshader")
			m.set_shader_parameter("tile_a", load("res://assets/place/leaves.png"))
			m.set_shader_parameter("tint", leaves[kind])
			m.set_shader_parameter("sway", 0.05 if kind == "Bough" else 0.02)
		if many.has(kind):
			_many(mesh, m, many[kind])
		else:
			var one := MeshInstance3D.new()
			one.mesh = mesh
			one.material_override = m
			one.name = kind
			_still(one)
		_lit.append(m)
	place.free()


## things that never move: the fire lights them in their own shader, its lamp is only for hands, food and guests
func _still(n: GeometryInstance3D) -> void:
	n.layers = 2
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)


func _many(mesh: Mesh, m: Material, at: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = m
	_still(n)


func _fire() -> void:
	var bed := PlaneMesh.new()
	bed.size = Vector2(1.06, 1.06)
	var em := ShaderMaterial.new()
	em.shader = preload("res://look/ember.gdshader")
	em.set_shader_parameter("tile_a", load("res://assets/scans/ash.png"))
	var b := MeshInstance3D.new()
	b.mesh = bed
	b.material_override = em
	b.position = FIRE + Vector3(0, 0.035, 0)
	_still(b)
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var fm := ShaderMaterial.new()
	fm.shader = preload("res://look/flame.gdshader")
	fm.set_shader_parameter("grit", load("res://assets/scans/stone.png"))
	var tongues := []
	for t in [[0.0, 0.0, 0.70, 0.66], [0.21, 0.08, 0.50, 0.80], [-0.20, 0.10, 0.46, 0.68], [0.08, -0.20, 0.52, 0.72], [-0.15, -0.15, 0.42, 0.52]]:
		tongues.append(Transform3D(Basis.from_scale(Vector3(t[2], t[3], t[2])), FIRE + Vector3(t[0], 0.05, t[1])))
	_many(q, fm, tongues)
	var sq := QuadMesh.new()
	sq.size = Vector2(0.018, 0.018)
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://look/spark.gdshader")
	sm.render_priority = 121
	var sparks := []
	for i in 14:
		sparks.append(Transform3D(Basis(), FIRE + Vector3(0, 0.45, 0)))
	_many(sq, sm, sparks)
	(get_child(-1) as GeometryInstance3D).custom_aabb = AABB(FIRE - Vector3(1.5, 0, 1.5), Vector3(3, 4, 3))
	for l in [[FIRE + Vector3(0, 0.55, 0), 4.6, 0.16]] + LANTERNS.map(func(x: Vector3) -> Array: return [x, 1.1, 0.10]):
		var g := MeshInstance3D.new()
		g.mesh = q
		var gm := ShaderMaterial.new()
		gm.shader = preload("res://look/glow.gdshader")
		gm.set_shader_parameter("power", l[2])
		gm.render_priority = 122
		g.material_override = gm
		g.scale = Vector3.ONE * l[1]
		g.position = l[0]
		_still(g)
	fire.light_color = Color("ff8a3c")
	fire.omni_range = 7.0
	fire.omni_attenuation = 1.3
	fire.light_cull_mask = 1
	fire.position = FIRE + Vector3(0, 0.6, 0)
	add_child(fire)
	for m in _lit:
		m.set_shader_parameter("fire_at", fire.position)
	_lit.append(em)


## the fire is never still: two slow swings and a nervous one
func _process(_dt: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	var f := 0.90 + 0.06 * sin(t * 2.1) + 0.04 * sin(t * 5.3 + 1.0) + 0.05 * sin(t * 11.0 + 3.0 * sin(t * 1.7))
	fire.light_energy = 1.5 * f
	for m in _lit:
		m.set_shader_parameter("fire_light", Vector3(1.0, 0.46, 0.15) * 4.2 * f)
