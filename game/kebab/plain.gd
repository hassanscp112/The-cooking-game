extends Item
## A tool of the manqal that has nothing special about it but its own picture. `heap` in its card: charcoal lies in it.
## `peg`: it hangs at its place, and put down nearer to it than this (metres), or fallen to the ground, it is back there

var _alone := 0.0


func _dress() -> void:
	super._dress()
	skin.material_override = Paint.mat(card.paint)
	if card.has("heap"):
		var m := MeshInstance3D.new()
		m.mesh = _heap()
		var s := ShaderMaterial.new()
		s.shader = preload("res://look/world.gdshader")
		s.set_shader_parameter("paint", preload("res://liquid/art/coals.png"))
		s.set_shader_parameter("tint", Color(0.42, 0.40, 0.41))
		m.material_override = s
		skin.add_child(m)



func _process(dt: float) -> void:
	if shelved or not card.has("peg") or not holders.is_empty():
		_alone = 0.0
		return
	_alone += dt
	var far := global_position.distance_to(home.origin)
	if far < card.peg and _alone > 0.05 or _alone > 1.5 and Item.near_ground(global_position, 0.5):
		global_transform = home
		shelve(true)


## crooked lumps of charcoal, a little over the rim
static func _heap() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 17:
		var a := i * 2.4
		var far := 0.078 * sqrt(i / 16.0)
		var at := Vector3(cos(a) * far, 0.108 + 0.028 * (1.0 - far / 0.078), sin(a) * far)
		var turn := Basis.from_euler(Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5)))
		var r := rng.randf_range(0.020, 0.028)
		var u := Vector2(rng.randf(), rng.randf()) * 0.6
		var top := at + turn * Vector3(rng.randf_range(-0.3, 0.3), 0.8, rng.randf_range(-0.3, 0.3)) * r
		for k in 5:
			var p := []
			for n: int in [k, (k + 1) % 5]:
				var w := TAU * n / 5.0
				p.append(at + turn * Vector3(cos(w) * (0.9 + 0.2 * sin(n * 2.0 + i)), 0.2 * sin(n * 3.0 + i), sin(w) * (0.8 + 0.2 * cos(n + i * 2.0))) * r)
			var low := [p[0] + Vector3.DOWN * r, p[1] + Vector3.DOWN * r]
			for t in [[top, p[0], p[1]], [p[0], low[0], low[1]], [p[0], low[1], p[1]]]:
				for v: Vector3 in t:
					st.set_uv(u + Vector2(v.x - at.x, v.z - at.z + v.y - at.y) * 5.0)
					st.add_vertex(v)
	st.generate_normals()
	return st.commit()
