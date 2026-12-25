class_name Melt
extends MeshInstance3D
## What a slice of cheese looks like once it is warm. It takes the place of the slice's own skin; the slice stays the same thing.

const WIDE := 18                 # so many squares along each side
static var _net: ArrayMesh

var much := 0.0                  # 0 cold .. 1 hanging down in drops
var on := 0.055                  # how far the thing under it reaches
var off := Vector2.ZERO
var drop := 0.012
var brown := 0.0
var cuts := 0
var paint_ := ShaderMaterial.new()


## `up`: the side of the slice that is up, in its own space
func dress(o: Food, up: Vector3) -> void:
	mesh = net()
	paint_.shader = preload("res://burger/melt.gdshader")
	paint_.set_shader_parameter("paint", load(o.traits.paint))
	paint_.set_shader_parameter("seed", fposmod(o.id * 0.6180339, 1.0) * 6.283)
	material_override = paint_
	custom_aabb = AABB(Vector3(-0.09, -0.08, -0.09), Vector3(0.18, 0.12, 0.18))
	cuts = o.cuts
	turn(o, up)
	o.add_child(self)


func turn(o: Food, up: Vector3) -> void:
	var box := Frying.box_of(o)
	var h: Vector3 = box[0]
	var b: Basis = box[1].basis
	var a := 0 if absf(up.dot(b.x)) > 0.8 else 1 if absf(up.dot(b.y)) > 0.8 else 2
	var u: Vector3 = b[a] * signf(up.dot(b[a]))
	var i := (a + 1) % 3
	var x: Vector3 = b[i]
	transform = Transform3D(Basis(x, u, x.cross(u)), box[1].origin - u * h[a])
	paint_.set_shader_parameter("half_", Vector2(h[i], h[3 - a - i]))
	paint_.set_shader_parameter("thick", h[a] * 2.0)


func show_it() -> void:
	paint_.set_shader_parameter("melt", much)
	paint_.set_shader_parameter("reach", on)
	paint_.set_shader_parameter("off", off)
	paint_.set_shader_parameter("drop", drop)
	paint_.set_shader_parameter("brown", brown)


## a flat box of squares. UV: where on the slice, UV2.x: 0 its underside, 1 its top
static func net() -> ArrayMesh:
	if _net:
		return _net
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var w := WIDE + 1
	for s in 2:
		for z in w:
			for x in w:
				# closer together near the edge, where it bends
				var p := Vector2(x, z) / WIDE * 2.0 - Vector2.ONE
				p = Vector2(sin(p.x * PI * 0.5), sin(p.y * PI * 0.5)).lerp(p, 0.55)
				v.append(Vector3(p.x * 0.045, s * 0.006, p.y * 0.045))
				n.append(Vector3.UP * (s * 2 - 1))
				uv.append(p * 0.5 + Vector2.ONE * 0.5)
				uv2.append(Vector2(s, 0))
	var all := w * w
	for z in WIDE:
		for x in WIDE:
			var k := z * w + x
			idx.append_array([k, k + w, k + 1, k + 1, k + w, k + w + 1])
			k += all
			idx.append_array([k, k + 1, k + w, k + 1, k + w + 1, k + w])
	for i in WIDE:
		for e: Array in [[i, i + 1], [WIDE * w + i + 1, WIDE * w + i], [(i + 1) * w, i * w], [i * w + WIDE, (i + 1) * w + WIDE]]:
			idx.append_array([e[0], e[1], e[0] + all, e[1], e[1] + all, e[0] + all])
	var m := []
	m.resize(Mesh.ARRAY_MAX)
	m[Mesh.ARRAY_VERTEX] = v
	m[Mesh.ARRAY_NORMAL] = n
	m[Mesh.ARRAY_TEX_UV] = uv
	m[Mesh.ARRAY_TEX_UV2] = uv2
	m[Mesh.ARRAY_INDEX] = idx
	_net = ArrayMesh.new()
	_net.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m)
	return _net
