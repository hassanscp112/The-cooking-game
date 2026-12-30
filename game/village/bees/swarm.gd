class_name BeeSwarm
extends MultiMeshInstance3D
## The beekeeper's bees. Each one flies from its hive to a flower, sits there for a while and flies home, and swings aside for whoever stands in the way. All of
## it is worked out by the graphics card from the time (swarm.gdshader): a hundred bees are one thing to draw and cost the game nothing.

const SEEN := 32.0
var paint := ShaderMaterial.new()


static func make(homes: Array, flowers: Array, many := 90) -> BeeSwarm:
	var b := BeeSwarm.new()
	b.name = "Bees"
	b.paint.shader = preload("res://village/bees/swarm.gdshader")
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.use_custom_data = true
	m.mesh = _bee()
	m.instance_count = many
	var r := RandomNumberGenerator.new()
	r.seed = 12
	for i in many:
		var h: Vector3 = homes[i % homes.size()]
		var f: Vector3 = flowers[r.randi() % flowers.size()]
		# not a real transform: where it lives, and from there the ways to its first and its second flower
		var g: Vector3 = flowers[r.randi() % flowers.size()]
		m.set_instance_transform(i, Transform3D(Basis(f - h, g - h, Vector3(r.randf_range(-1, 1), r.randf(), r.randf_range(-1, 1))), h))
		m.set_instance_color(i, Color.WHITE)
		m.set_instance_custom_data(i, Color(r.randf(), r.randf_range(0.7, 1.3), r.randf(), r.randf()))
	b.multimesh = m
	b.material_override = b.paint
	b.layers = 2
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.position = Vector3.ZERO
	b.custom_aabb = AABB(Vector3(-12, -2, -12), Vector3(24, 10, 24))
	return b


## a round furry body in three stripes and two wings, along +z. Colours: r light, g stripe, b wing (its side in a)
static func _bee() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := [[-0.026, 0.002, 0.0], [-0.016, 0.0125, 0.0], [-0.007, 0.0155, 1.0], [0.003, 0.0155, 0.0], [0.011, 0.0135, 1.0], [0.019, 0.010, 0.0], [0.025, 0.002, 0.0]]
	for i in rows.size() - 1:
		for k in 5:
			var p := []
			for c: Array in [[i, k], [i, k + 1], [i + 1, k + 1], [i + 1, k]]:
				var a: float = c[1] * TAU / 5.0
				p.append(Vector3(cos(a) * rows[c[0]][1], sin(a) * rows[c[0]][1], rows[c[0]][0]))
			for j: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(Color(0.62 + 0.38 * clampf(p[j].y / 0.014, -1.0, 1.0), rows[i][2], 0.0, 0.0))
				st.add_vertex(p[j])
	for s: float in [-1.0, 1.0]:
		for j: Vector3 in [Vector3(0.004, 0.012, 0.004), Vector3(0.034, 0.016, -0.004), Vector3(0.026, 0.014, -0.018)]:
			st.set_color(Color(1.0, 0.0, 1.0, s * 0.5 + 0.5))
			st.add_vertex(j * Vector3(s, 1.0, 1.0))
	return st.commit()
