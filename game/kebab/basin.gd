class_name Basin
extends Item
## The wide wooden bowl minced meat is worked in.

const WIDE := 0.122              # how far the meat may reach in it
const BALL := Vector2(0.1992, 0.1855)      # its inside is part of a ball: how high the middle of that is, and how big, see bowl() in tools/art/kebab.py

var mix := Mix.new()
var _heap := MeshInstance3D.new()
var _paint := ShaderMaterial.new()


func _dress() -> void:
	super._dress()
	skin.material_override = Paint.mat(card.paint)
	_paint.shader = preload("res://kebab/heap.gdshader")
	_paint.set_shader_parameter("grains", preload("res://kebab/grains.png"))
	_heap.material_override = _paint
	add_child(_heap)
	redraw()


func take(g: float) -> Mix:
	var out := mix.take(g)
	redraw()
	return out


func pack() -> PackedByteArray:
	return var_to_bytes(mix.pack())


func unpack(data: PackedByteArray) -> void:
	if data.size():
		mix = Mix.from(bytes_to_var(data))
		redraw()


static func _floor(r: float) -> float:
	return BALL.x - sqrt(maxf(0.0, BALL.y * BALL.y - r * r))


## a mound that grows with what is in it
func redraw() -> void:
	var vol := mix.grams() / Meat.DENSE
	_heap.visible = vol > 1e-6
	if not _heap.visible:
		return
	mix.paint(_paint)
	var r := minf(WIDE, pow(vol / 0.75, 1.0 / 3.0) * 1.15)
	var h := vol / (PI * r * r * 0.56)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var around := 22
	var rows := 6
	for i in rows + 1:
		var q := float(i) / rows
		for k in around + 1:
			var t := TAU * (k % around) / around
			var wob := 1.0 + 0.05 * sin(t * 3.0 + 1.0) + 0.04 * sin(t * 5.0)
			var y := h * (1.0 - pow(q, 2.6)) * (1.0 + 0.10 * sin(t * 4.0 + q * 5.0) * q) + 0.007 * sin(t * 2.0 + 0.7) * q * (1.0 - q) * 4.0
			var p := Vector3(cos(t) * r * q * wob, 0.0, sin(t) * r * q * wob)
			p.y = maxf(_floor(0.0) + y, _floor(r * q * wob) + 0.0015 - (0.004 if i == rows else 0.0))
			st.set_uv(Vector2(p.x, p.z) / 0.140)
			st.add_vertex(p)
	for i in rows:
		for k in around:
			var o := i * (around + 1) + k
			for n: int in [o, o + around + 1, o + 1, o + 1, o + around + 1, o + around + 2]:
				st.add_index(n)
	st.generate_normals()
	_heap.mesh = st.commit()
