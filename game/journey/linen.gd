class_name Linen
extends RefCounted
## Builds things out of sewn linen and rope, for look/cloth.gdshader: real cloth from a scan (tools/art/wagon_cloth.py), a seam every loom() metres,
## a hem along every edge, light that shines through it, dark when it is wet.
##   var l := Linen.new(); l.net(...); l.rope(way, 0.01); node.mesh = l.mesh(); node.material_override = Linen.mat()

const TWIST := 50.0                          # the picture of the rope is so many times longer than the rope is thick

var p := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()                  # how dark, how free in the wind, 0 thin 0.3 thick 1 rope, what the fire sees
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()              # metres to the hem, how weathered
var order := PackedInt32Array()
var on := Transform3D()

static var _mat: ShaderMaterial
static var _strips := 0
static var wet := 0.0                       # 1: soaked


## So wide is a strip of cloth, then comes a seam. As many strips as it takes so that no seam lies on a hoop: seam, hem and rope would make a cross there
static func loom() -> float:
	if _strips == 0:
		var best := -1.0
		for many in range(ceili(2.0 * JourneyRoof.LONG / 0.86), floori(2.0 * JourneyRoof.LONG / 0.60) + 1):
			var free := 9.0
			for i in range(1, many):
				for h in JourneyRoof.HOOPS:
					free = minf(free, absf(2.0 * JourneyRoof.LONG * i / many - JourneyRoof.LONG - h))
			if free > best:
				best = free
				_strips = many
	return 2.0 * JourneyRoof.LONG / _strips


## `night`: whose light falls on it. Once for each evening that begins
static func light(night: Night) -> void:
	wet = 0.0
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://look/cloth.gdshader")
	_mat.set_shader_parameter("cloth", preload("res://assets/scans/linen.png"))
	_mat.set_shader_parameter("edge", preload("res://assets/scans/linen_edge.png"))
	_mat.set_shader_parameter("strip", loom())
	_mat.set_shader_parameter("ends", float(_strips))
	if night:
		night.lit(_mat)


static func mat() -> ShaderMaterial:
	if _mat == null:
		light(null)
	return _mat


static func soak(much: float) -> void:
	wet = much
	mat().set_shader_parameter("wet", wet)


## A net of points, `wide` in each row. Whoever calls has put them into p, c, uv and uv2 from `first` on; this finds the normals and the order.
## `turned`: its outside is on the other side. `round_`: the last column lies on the first one
func net(first: int, wide: int, turned := false, round_ := false) -> void:
	var rows := (p.size() - first) / wide
	n.resize(p.size())
	for r in rows:
		for k in wide:
			var here := first + r * wide + k
			var a := here - 1 if k > 0 else (here + wide - 2 if round_ else here)
			var b := here + 1 if k < wide - 1 else (here - wide + 2 if round_ else here)
			var u := p[b] - p[a]
			var v := p[here + wide if r < rows - 1 else here] - p[here - wide if r > 0 else here]
			var out := v.cross(u) if turned else u.cross(v)
			n[here] = out.normalized() if out.length_squared() > 1e-14 else Vector3.UP
	order.append_array(weave(first, wide, rows, turned))


static func weave(first: int, wide: int, rows: int, turned := false) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize((rows - 1) * (wide - 1) * 6)
	var i := 0
	for r in rows - 1:
		for k in wide - 1:
			var a := first + r * wide + k
			var q := [a, a + 1, a + wide + 1, a, a + wide + 1, a + wide] if turned else [a, a + wide + 1, a + 1, a, a + wide, a + wide + 1]
			for j in 6:
				out[i + j] = q[j]
			i += 6
	return out


## a rope along this way. `free`: how much its end moves in the wind
func rope(way: PackedVector3Array, r: float, how := 0.9, sides := 5, free := 0.0) -> void:
	var first := p.size()
	var gone := 0.0
	var up := Vector3.UP
	for i in way.size():
		var along := (way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]).normalized()
		if i:
			gone += way[i].distance_to(way[i - 1])
		up = (up - along * up.dot(along))
		if up.length() < 0.05:
			up = along.cross(Vector3.RIGHT if absf(along.x) < 0.8 else Vector3.BACK)
		up = up.normalized()
		var x := along.cross(up)
		for k in sides + 1:
			var a := TAU * k / sides
			p.append(on * (way[i] + (x * cos(a) + up * sin(a)) * r))
			c.append(Color(how, free * i / (way.size() - 1.0), 1, 1))
			uv.append(Vector2(gone / (r * TWIST), float(k) / sides))
			uv2.append(Vector2(1, 0))
	net(first, sides + 1, true, true)
	for e: int in [0, way.size() - 1]:                       # its two ends are closed
		var at := first + e * (sides + 1)
		for k in range(1, sides - 1):
			order.append_array([at, at + k, at + k + 1] if e else [at, at + k + 1, at + k])


func put(at: Vector3, colour: Color, uv_: Vector2, hem: float, old: float) -> void:
	p.append(on * at)
	c.append(colour)
	uv.append(uv_)
	uv2.append(Vector2(hem, old))


func add(from: Linen) -> void:
	var first := p.size()
	p.append_array(on * from.p)
	n.append_array(from.n if on == Transform3D() else Transform3D(on.basis, Vector3.ZERO) * from.n)
	c.append_array(from.c)
	uv.append_array(from.uv)
	uv2.append_array(from.uv2)
	for i in from.order:
		order.append(first + i)


func mesh() -> ArrayMesh:
	var m := ArrayMesh.new()
	if order.is_empty():
		return m
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = p
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = order
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
