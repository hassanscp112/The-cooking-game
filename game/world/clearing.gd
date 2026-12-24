class_name Clearing
extends Node3D
## The place: the cart in a forest clearing at night, its lanterns, and the solid parts you can put things on.

const NIGHT := Color("1b211f")
const LANTERNS := [Vector3(-0.78, 2.16, 0.63), Vector3(0.78, 2.16, -0.63)]
var key := SpotLight3D.new()


func _ready() -> void:
	_light()
	_cart()
	_forest()


func _light() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = NIGHT
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("5f7690")
	e.ambient_light_energy = 0.13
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
	key.light_color = Color("ffbe88")
	key.light_energy = 1.7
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
	for part in [["Cart", Paint.mat("res://assets/cart/cart.png")], ["Lanterns", Paint.mat(Cards.KIT_PAINT)], ["Lantern_Glow", Paint.mat(Cards.KIT_PAINT, 1.6)]]:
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


func _forest() -> void:
	var g := MeshInstance3D.new()
	g.mesh = PlaneMesh.new()
	g.mesh.size = Vector2(22, 22)
	g.material_override = Paint.mat("res://assets/forest/ground.png")
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(g)
	var far := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 24.0
	cy.bottom_radius = 24.0
	cy.height = 22.0
	cy.radial_segments = 32
	cy.rings = 1
	cy.cap_bottom = false
	far.mesh = cy
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://look/sky.gdshader")
	sm.set_shader_parameter("paint", load("res://assets/forest/distance.png"))
	sm.set_shader_parameter("night", NIGHT)
	far.material_override = sm
	far.position.y = 8.2
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(far)
	var skirt := MeshInstance3D.new()                        # the ground between the last trees and the painted ones
	skirt.mesh = PlaneMesh.new()
	skirt.mesh.size = Vector2(60, 60)
	skirt.position.y = -0.03
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = NIGHT
	skirt.material_override = gm
	skirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(skirt)

	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var firs := []
	for i in 26:
		var a := TAU * i / 26.0 + rng.randf_range(-0.09, 0.09)
		var r := rng.randf_range(6.6, 8.2) if i % 2 else rng.randf_range(9.2, 13.0)
		var p := Vector3(cos(a) * r * 1.1, 0, sin(a) * r)
		if absf(p.z + 3.4) < 1.0 and absf(p.x) > 4.0:       # leave the road open
			p.z += 2.4
		firs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.85, 1.35)), p))
	var fir := Paint.part("res://assets/forest/forest.glb", "Fir")
	_many(fir.mesh, Paint.mat("res://assets/forest/fir.png"), firs)
	fir.free()
	var q := QuadMesh.new()
	q.size = Vector2(0.55, 0.55)
	q.center_offset = Vector3(0, 0.25, 0)
	var pm := ShaderMaterial.new()
	pm.shader = preload("res://look/plants.gdshader")
	pm.render_priority = 120
	pm.set_shader_parameter("paint", load("res://assets/forest/plants.png"))
	var tufts := []
	while tufts.size() < 190:
		var a := rng.randf() * TAU
		var r := rng.randf_range(3.4, 10.0)
		var p := Vector3(cos(a) * r * 1.2, 0, sin(a) * r)
		if absf(p.z + 3.2) < 1.3 and rng.randf() < 0.9:
			continue
		tufts.append(Transform3D(Basis(Vector3.UP, rng.randf() * PI).scaled(Vector3.ONE * rng.randf_range(0.7, 1.7)), p))
	_many(q, pm, tufts)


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
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
