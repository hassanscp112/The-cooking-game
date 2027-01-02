extends Item
## A tool of the manqal that has nothing special about it but its own picture. `heap` in its card: charcoal lies in it. On a journey it gets less, and
## another basket of it from the shop is poured in (Stock.opens).
## `peg`: it hangs at its place, and put down nearer to it than this (metres), or fallen to the ground, it is back there

const LUMPS := 17

static var _heaps := {}                  # so many lumps -> their mesh

var _alone := 0.0
var _lumps: MeshInstance3D
var _many := LUMPS


func _dress() -> void:
	super._dress()
	skin.material_override = Paint.mat(card.paint)
	if card.has("heap"):
		var m := MeshInstance3D.new()
		_lumps = m
		m.mesh = _heap(LUMPS)
		var s := ShaderMaterial.new()                         # a full one from the shop is a market/filled.gd
		s.shader = preload("res://look/world.gdshader")
		s.set_shader_parameter("paint", preload("res://liquid/art/coals.png"))
		s.set_shader_parameter("tint", Color(0.42, 0.40, 0.41))
		m.material_override = s
		skin.add_child(m)



## how much is still in it, as lumps
func _shows(share: float) -> void:
	var n := ceili(clampf(share, 0.0, 1.0) * LUMPS - 0.001)
	if n != _many:
		_many = n
		_lumps.mesh = _heap(n)
		_lumps.visible = n > 0


## Its place is on the shelf under the trough: whoever fills it stands before that, and tips the other one in from there
func open_side() -> Vector3:
	var m := kitchen.get_node_or_null("Manqal") as Manqal
	return -m.global_basis.z if m and global_position.distance_to(m.global_position) < 1.2 and global_position.y < m.global_position.y else Vector3.ZERO


## charcoal comes in over that edge
func gets_some(lip: Vector3, dt: float) -> void:
	var m := kitchen.get_node_or_null("Manqal") as Manqal
	if m and randf() < dt * 40.0:
		m.coals.speck(2, m.to_local(lip + Vector3(randf_range(-0.03, 0.03), 0, randf_range(-0.03, 0.03))), Vector3(randf_range(-0.1, 0.1), -0.5, randf_range(-0.1, 0.1)), 0.16, randf_range(0.030, 0.044))
		Sfx.play("coal", lip, 0.4, randf_range(1.0, 1.25))


func _process(dt: float) -> void:
	if _lumps and kitchen and Stock.runs_out(self) and kitchen.has_node("Stock"):
		_shows(Stock.at(kitchen).left(self) / Stock.full(self))
	if shelved or not card.has("peg") or not holders.is_empty():
		_alone = 0.0
		return
	_alone += dt
	var far := global_position.distance_to(home.origin)
	if far < card.peg and _alone > 0.05 or _alone > 1.5 and Item.near_ground(global_position, 0.5):
		global_transform = home
		shelve(true)


## crooked lumps of charcoal, a little over the rim. Fewer of them lie lower: seven cover its floor
static func _heap(many: int) -> ArrayMesh:
	if not _heaps.has(many):
		_heaps[many] = _pile(many)
	return _heaps[many]


static func _pile(many: int) -> ArrayMesh:
	if many <= 0:
		return ArrayMesh.new()
	var down := 0.080 * (1.0 - float(many) / LUMPS)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in many:
		var a := i * 2.4
		var far := 0.078 * sqrt(i / 16.0)
		var at := Vector3(cos(a) * far, 0.108 + 0.028 * (1.0 - far / 0.078) * many / LUMPS - down, sin(a) * far)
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
