class_name Curd
extends Item
## A lump of scrambled egg: soft, uneven, white and yellow through each other. A turner that goes through a half set egg makes them.

const BIG := Vector3(0.0165, 0.0085, 0.0140)     # half of one, metres
const KINDS := 4

static var _nets: Array[ArrayMesh] = []

var yellow := 0.7                # how well white and yolk are mixed
var white := 5.0                 # grams of each in it
var yolk := 2.5


func _dress() -> void:
	card = Cards.all[kind]
	ShapeMath.add_bodies(card.solid, self)
	skin = MeshInstance3D.new()
	skin.mesh = net(id % KINDS)
	var m := ShaderMaterial.new()
	m.shader = preload("res://pan/curd.gdshader")
	m.set_meta("plain", true)
	m.set_shader_parameter("seed", float(id % 97))
	skin.material_override = m
	skin.scale = Vector3.ONE * size()
	add_child(skin)
	_wide = BIG.x


## a ball pulled out of shape
static func net(which: int) -> ArrayMesh:
	if _nets.is_empty():
		for k in KINDS:
			var r := RandomNumberGenerator.new()
			r.seed = 77 + k
			var bumps := []
			for i in 6:
				bumps.append([Vector3(r.randfn(), r.randfn() * 0.6, r.randfn()).normalized(), r.randf_range(0.18, 0.44), r.randf_range(0.35, 0.75)])
			var ball := SphereMesh.new()
			ball.radius = 1.0
			ball.height = 2.0
			ball.radial_segments = 11
			ball.rings = 6
			var a := ball.surface_get_arrays(0)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for i in v.size():
				var u := v[i].normalized()
				var far := 0.70
				for b: Array in bumps:
					far += float(b[1]) * smoothstep(1.0 - float(b[2]), 1.0, u.dot(b[0]))
				v[i] = u * far * BIG
			var s := SurfaceTool.new()
			s.begin(Mesh.PRIMITIVE_TRIANGLES)
			s.set_smooth_group(0)
			for i: int in a[Mesh.ARRAY_INDEX]:
				s.add_vertex(v[i])
			s.index()
			s.generate_normals()
			_nets.append(s.commit())
	return _nets[which]


func size() -> float:
	return 0.85 + 0.45 * fposmod(id * 0.618, 1.0)


func in_pan_box() -> Array:
	return [BIG * size(), Transform3D()]


## its line in the larder
func larder() -> String:
	return "egg_white"


func mix() -> Dictionary:
	return {egg_white = white, egg_yolk = yolk}


## `done`: 0 half raw and shiny, 1 set, 2 like rubber
func look(done: float, brown: PackedFloat32Array) -> void:
	var m: ShaderMaterial = skin.material_override
	m.set_shader_parameter("done", done)
	m.set_shader_parameter("yellow", yellow)
	m.set_shader_parameter("to", Vector3(brown[0], brown[1], brown[2]))
	m.set_shader_parameter("from", Vector3(brown[3], brown[4], brown[5]))


func eaten_to(share: float) -> void:
	skin.scale = Vector3.ONE * size() * sqrt(maxf(0.0, 1.0 - share))


func pack() -> PackedByteArray:
	return var_to_bytes([yellow, white, yolk])


func unpack(data: PackedByteArray) -> void:
	var w: Variant = bytes_to_var(data)
	if w is Array and w.size() == 3:
		yellow = w[0]
		white = w[1]
		yolk = w[2]
		skin.material_override.set_shader_parameter("yellow", yellow)
