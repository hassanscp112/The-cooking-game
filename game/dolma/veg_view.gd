class_name VegView
extends Node3D
## Draws everything that is stuffed and is no leaf, the ribs, the boiled onions and the corer: one picture call, however many there are.

const KINDS := ["zucchini", "aubergine", "pepper", "tomato", "rib", "bulb", "corer", "core"]
const AROUND := 15               # three lobes and five both fit into it

## For every kind the net's rows [the long way, how wide], metres: 9 outside from the closed end to the rim, 5 inside from the rim to the
## hole's floor, 6 of the cap, 3 of its stalk
const SHAPES := {
	zucchini = [[-.052, 0], [-.051, .008], [-.046, .0155], [-.035, .0190], [-.015, .0198], [.005, .0192], [.022, .0184], [.034, .0177], [.0385, .0174],
		[.0385, .0148], [.030, .0145], [-.010, .0145], [-.036, .0125], [-.038, 0],
		[.0385, .0176], [.043, .0166], [.047, .0140], [.049, .0105], [.050, .0085], [.0502, 0], [.050, .0075], [.060, .0068], [.061, 0]],
	aubergine = [[-.050, 0], [-.0485, .011], [-.042, .0190], [-.028, .0245], [-.010, .0255], [.008, .0235], [.020, .0208], [.029, .0184], [.032, .0177],
		[.032, .0152], [.020, .0168], [-.005, .0195], [-.032, .0160], [-.036, 0],
		[.0285, .0205], [.034, .0184], [.039, .0145], [.043, .0092], [.045, .0060], [.0455, 0], [.044, .0050], [.058, .0042], [.059, 0]],
	pepper = [[-.034, 0], [-.0335, .012], [-.030, .0215], [-.020, .0280], [-.004, .0310], [.008, .0315], [.016, .0300], [.020, .0275], [.0215, .0258],
		[.0215, .0238], [.015, .0260], [-.005, .0270], [-.024, .0210], [-.027, 0],
		[.0215, .0262], [.026, .0225], [.0285, .0160], [.0275, .0085], [.0265, .0050], [.0265, 0], [.0265, .0055], [.038, .0040], [.0405, 0]],
	tomato = [[-.027, 0], [-.0265, .012], [-.0215, .0225], [-.011, .0295], [0, .0310], [.008, .0300], [.0145, .0270], [.0185, .0242], [.0195, .0232],
		[.0195, .0208], [.012, .0240], [-.004, .0255], [-.018, .0190], [-.020, 0],
		[.0195, .0234], [.0235, .0185], [.0255, .0120], [.0252, .0070], [.0245, .0040], [.0245, 0], [.0245, .0035], [.0300, .0030], [.0310, 0]],
	rib = [[-.046, 0], [-.045, .0080], [-.040, .0125], [-.020, .0140], [0, .0135], [.015, .0130], [.024, .0115], [.029, .0085], [.030, .0060],
		[.030, .0060], [.030, 0], [.030, 0], [.030, 0], [.030, 0],
		[.026, .0048], [.040, .0040], [.052, .0044], [.058, .0042], [.0595, .0026], [.060, 0], [.060, 0], [.060, 0], [.060, 0]],
	bulb = [[-.030, 0], [-.029, .008], [-.024, .0200], [-.010, .0290], [.003, .0300], [.015, .0240], [.022, .0150], [.027, .0085], [.031, .0060],
		[.031, .0060], [.031, 0], [.031, 0], [.031, 0], [.031, 0],
		[.031, .0060], [.036, .0045], [.0375, .0030], [.038, 0], [.038, 0], [.038, 0], [.038, 0], [.038, 0], [.038, 0]],
	corer = [[-.075, 0], [-.074, .0070], [-.070, .0095], [-.050, .0100], [-.035, .0088], [-.020, .0095], [-.012, .0085], [-.010, .0075], [-.0095, .0060],
		[-.0095, .0060], [-.0095, 0], [-.0095, 0], [-.0095, 0], [-.0095, 0],
		[-.010, .0060], [.020, .0062], [.070, .0064], [.0705, .0064], [.0705, .0052], [.050, .0052], [.050, .0052], [.050, .0052], [.050, .0052]],
	core = [[-.022, 0], [-.022, .0100], [-.020, .0115], [-.010, .0120], [0, .0120], [.010, .0118], [.020, .0110], [.022, .0100], [.0225, 0],
		[.0225, 0], [.0225, 0], [.0225, 0], [.0225, 0], [.0225, 0],
		[.0225, 0], [.0225, 0], [.0225, 0], [.0225, 0], [.0225, 0], [.0225, 0], [.0225, 0], [.0225, 0], [.0225, 0]],
}
## lobes (3 or 5, never 4), how deep, flatness, how wide the picture of its inside is; then the colour it takes when it is done, and its bend
const WAYS := {
	zucchini = [[0, 0, 1, .0148], [1.25, .92, .55, 3.0]], aubergine = [[0, 0, 1, .0195], [1.45, 1.30, .60, 3.6]], pepper = [[3, .075, 1, .0270], [.98, .78, .50, 0]],
	tomato = [[5, .030, 1, .0250], [.80, .90, .85, 0]], rib = [[0, 0, .56, .0120], [.62, 1.05, .82, 5.0]], bulb = [[0, 0, 1, .0300], [1, 1, 1, 0]],
	corer = [[0, 0, 1, .0100], [1, 1, 1, 0]], core = [[0, 0, 1, .0120], [1, 1, 1, 0]],
}

static var _net: ArrayMesh
static var _shut: ArrayMesh
static var _table: ImageTexture

var pieces := MultiMeshInstance3D.new()
var mat := ShaderMaterial.new()
var lit := 0.0


## `shut`: for a pot full of them, where nobody looks into one
func _init(many: int, shut := false) -> void:
	if _net == null:
		_net = _weave(false)
		_shut = _weave(true)
		_table = _shapes()
	mat.shader = preload("res://dolma/veg.gdshader")
	mat.set_shader_parameter("shapes", _table)
	mat.set_shader_parameter("paint", preload("res://dolma/veg.png"))
	mat.set_shader_parameter("grains", preload("res://grains/grains.png"))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _shut if shut else _net
	mm.instance_count = many
	mm.visible_instance_count = 0
	pieces.multimesh = mm
	pieces.material_override = mat
	add_child(pieces)


func _ready() -> void:
	RenderingServer.multimesh_set_physics_interpolated(pieces.multimesh.get_rid(), false)


## Deep in a pot or in a basket nobody misses their shadows, and a weak phone draws only half as much
func no_shade() -> void:
	pieces.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func count(n: int) -> void:
	pieces.multimesh.visible_instance_count = n


func many() -> int:
	return pieces.multimesh.instance_count


func room(box: AABB) -> void:
	pieces.custom_aabb = box


## number `i` lies there, x is its long way. `bare`: without its cap. `full`: only for one that is just being filled
func put(i: int, at: Transform3D, w: Wrap, bare := false, full := -1.0) -> void:
	pieces.multimesh.set_instance_transform(i, at)
	pieces.multimesh.set_instance_custom_data(i, Color(1.0 if bare else 0.0, (full if full >= 0.0 else w.level()) if w.open > 0.5 else -1.0, KINDS.find(w.kind) + clampf(fposmod(w.seed, 1.0), 0.0, 0.99), minf(w.done, w.meat)))
	pieces.multimesh.set_instance_color(i, w.looks())


## only its cap, standing on its rim
func cap(i: int, at: Transform3D, w: Wrap) -> void:
	put(i, at, w)
	var c := pieces.multimesh.get_instance_custom_data(i)
	c.r = 2.0
	c.g = 0.0
	pieces.multimesh.set_instance_custom_data(i, c)


## how far from its middle the cap begins
static func rim(kind: String) -> float:
	return SHAPES[kind][14][0]


## something that isn't stuffed: a bulb, the corer, what was cut out of a vegetable (`whose`)
func thing(i: int, at: Transform3D, kind: String, seed_ := 0.0, whose := 0.0) -> void:
	pieces.multimesh.set_instance_transform(i, at)
	pieces.multimesh.set_instance_custom_data(i, Color(0, -1, KINDS.find(kind) + clampf(seed_, 0.0, 0.99), whose))
	pieces.multimesh.set_instance_color(i, Color(0, 0, 0, 0))


func light_up(on: float) -> void:
	lit = on
	mat.set_shader_parameter("lit", on)


func dress(h: Dictionary) -> void:
	WrapsView.colour(mat, h)


# ---------------------------------------------------------------- the net

static func _weave(shut: bool) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var ix := PackedInt32Array()
	for g: Array in [[0, 8], [9, 13], [14, 19], [20, 22], [23, 26]]:
		if shut and g[0] == 9:
			continue
		for row in range(g[0], g[1] + 1):
			for k in AROUND + 1:
				var a := TAU * k / AROUND
				v.append(Vector3(row * 0.004 - 0.05, cos(a) * 0.02, sin(a) * 0.02))
				n.append(Vector3(0, cos(a), sin(a)))
				uv.append(Vector2(float(k) / AROUND, 0))
				uv2.append(Vector2(row, g[0] + g[1] * 32))
				if row < g[1] and k < AROUND:
					var i := v.size() - 1
					ix.append_array([i, i + 1, i + AROUND + 1, i + 1, i + AROUND + 2, i + AROUND + 1])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


static func _shapes() -> ImageTexture:
	var im := Image.create_empty(26, KINDS.size(), false, Image.FORMAT_RGBAF)
	for k in KINDS.size():
		var s: Array = SHAPES[KINDS[k]]
		for i in s.size():
			im.set_pixel(i, k, Color(s[i][0], s[i][1], 0, 1))
		var w: Array = WAYS[KINDS[k]]
		im.set_pixel(23, k, Color(w[0][0], w[0][1], w[0][2], w[0][3]))
		im.set_pixel(24, k, Color(w[1][0], w[1][1], w[1][2], w[1][3]))
		im.set_pixel(25, k, Color(s[13][0], s[9][0], s[12][1], s[9][1]))
	return ImageTexture.create_from_image(im)
