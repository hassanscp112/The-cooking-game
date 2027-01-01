class_name Crust
extends MeshInstance3D
## What a soup leaves on the inside of its pot: a film on the wall where it stood before it boiled down, darkest at the old edge,
## and what has stuck to the bottom. One thin skin over the whole inside; the shader decides where there is something on it.

const SPOKES := 28
static var _skins := {}          # kind of vessel -> mesh
static var _mat_of: Shader

var mat := ShaderMaterial.new()
var film := 0.0                  # how much has dried on the wall, 0..1
var mark := -1.0                 # how high the soup stood, metres in the vessel
var _colour := Color.BLACK
var _deep := 0.0
var _told := Vector4(-9, -9, -9, -9)


func _init(v: Item, h: Hollow) -> void:
	if not _skins.has(v.kind):
		_skins[v.kind] = _skin(h)
	mesh = _skins[v.kind]
	mat.shader = preload("res://liquid/crust.gdshader")
	mat.set_shader_parameter("grit", preload("res://liquid/art/grit.png"))
	mat.set_shader_parameter("low", h.bottom)
	mat.render_priority = 100                                # after the wall, before the soup
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


static func _skin(h: Hollow) -> ArrayMesh:
	var line: Array[Vector2] = [Vector2(0.0, h.bottom)]
	for i in 3:
		line.append(Vector2(float(h.wall[0][0]) * (i + 1) / 3.0, h.bottom))
	for w: Array in h.wall.slice(1):
		line.append(Vector2(w[0], w[1]))
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var t := PackedInt32Array()
	for i in line.size():
		var d := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		var into := Vector2(-d.y, d.x)                       # away from the wall
		for s in SPOKES + 1:
			var a := TAU * s / SPOKES
			var p := line[i] + into * 0.0012
			v.append(Vector3(cos(a) * p.x, p.y, sin(a) * p.x))
			n.append(Vector3(cos(a) * into.x, into.y, sin(a) * into.x))
			uv.append(Vector2(float(s) / SPOKES, 0.0))
	for i in line.size() - 1:
		for s in SPOKES:
			var a := i * (SPOKES + 1) + s
			var b := a + SPOKES + 1
			t.append_array([a, b, a + 1, a + 1, b, b + 1])
	var m := []
	m.resize(Mesh.ARRAY_MAX)
	m[Mesh.ARRAY_VERTEX] = v
	m[Mesh.ARRAY_NORMAL] = n
	m[Mesh.ARRAY_TEX_UV] = uv
	m[Mesh.ARRAY_INDEX] = t
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m)
	return out


## so deep (metres) something lies on the bottom: this skin is drawn a little nearer than it is, and would lie on top of it
func under(deep: float) -> void:
	if absf(deep - _deep) > 0.0005:
		_deep = deep
		mat.set_shader_parameter("heap", deep)


## the soup stands here now (metres in the vessel, below its bottom: it is empty) and boils this hard
func stands(level: float, boils: float, c: Color, stuck: float, dt: float) -> void:
	if level >= mark:                                        # it covers its old edge, and takes it off the wall
		mark = level
		film = 0.0
	else:
		film = minf(1.0, maxf(film + dt * boils / 60.0, 0.55 * smoothstep(0.002, 0.012, mark - level)))
	if level > 0.0:
		_colour = _colour.lerp(c, 1.0 - exp(-dt * 0.5)) if film > 0.0 else c
	visible = film > 0.02 and mark - level > 0.003 or stuck > 0.03
	if not visible:
		return
	var now := Vector4(level, mark, film, stuck)
	if (now - _told).abs().dot(Vector4(400.0, 400.0, 30.0, 30.0)) < 0.3:
		return
	_told = now
	mat.set_shader_parameter("level", level)
	mat.set_shader_parameter("mark", mark)
	mat.set_shader_parameter("film", film)
	mat.set_shader_parameter("stuck", stuck)
	mat.set_shader_parameter("tint", Vector3(_colour.r, _colour.g, _colour.b))


## washed out
func clean() -> void:
	film = 0.0
	mark = -1.0
	_colour = Color.BLACK
	visible = false
