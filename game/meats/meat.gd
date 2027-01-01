class_name MeatCut
extends Food
## A piece of meat that knows at every place what is there: bone, fat, lean. It is done from its outside inwards, and a slice shows how far the heat had come.

const LOOK := preload("res://meats/meat.gdshader")
const DICED := preload("res://meats/meat_diced.gdshader")
const SHADE := Vector3(0.345, 0.255, 0.165)      # the light on it away from the lanterns: the usual one turns its fat orange

const BONY := ["tomahawk", "short_ribs", "beef_shank", "lamb_rack", "lamb_shank", "turkey_drum", "quail", "hen_wing"]

var had := 0.0                   # so done it was when a knife first went through it
var even := 0.0                  # and so done this piece was, at least, when it was cut once more
var _much := 0.0


## its own paint. Also for whoever shows one without its thing (tests/cut_faces.gd)
static func suit(m: ShaderMaterial, kind: String, chips := false) -> void:
	m.shader = DICED if chips else LOOK
	var d: Dictionary = Foods.ALL[kind].deep
	var n := Vector3(d.deep_size[0], d.deep_size[1], d.deep_size[2])
	var pic: Texture2D = load("res://meats/art/%s_deep.png" % kind)
	m.set_shader_parameter("deep", pic)
	m.set_shader_parameter("deep_from", Vector3(d.deep_from[0], d.deep_from[1], d.deep_from[2]))
	m.set_shader_parameter("deep_cell", d.deep_cell)
	m.set_shader_parameter("deep_size", n)
	m.set_shader_parameter("deep_sheet", Vector3(pic.get_width(), pic.get_height(), d.deep_cols))
	m.set_shader_parameter("deep_reach", Vector3(d.reach[0], d.reach[1], d.reach[2]))
	m.set_shader_parameter("deepest", d.deepest)
	var a: Array = d.axes
	m.set_shader_parameter("fibre_axes", Basis(Vector3(a[0][0], a[0][1], a[0][2]), Vector3(a[1][0], a[1][1], a[1][2]), Vector3(a[2][0], a[2][1], a[2][2])))
	for k: String in ["marbled", "marrow", "rosy", "minced", "skinned", "fibrous"]:
		m.set_shader_parameter(k, d[k])
	m.set_shader_parameter("lines_apart", d.period)
	m.set_shader_parameter("bundle_thick", d.bundle)
	m.set_shader_parameter("lean_dark", Color(d.lean[0]))
	m.set_shader_parameter("lean_light", Color(d.lean[1]))
	m.set_shader_parameter("white_dark", Color(d.white[0]))
	m.set_shader_parameter("white_light", Color(d.white[1]))
	m.set_shader_parameter("inner_dark", Color(d.inner[0]))
	m.set_shader_parameter("inner_light", Color(d.inner[1]))
	m.set_shader_parameter("gold_dark", Color(d.gold[0]))
	m.set_shader_parameter("gold_light", Color(d.gold[1]))
	m.set_shader_parameter("done_dark", Color(d.done[0]))
	m.set_shader_parameter("done_light", Color(d.done[1]))
	m.set_shader_parameter("warmth", SHADE)


func reshape(l: Lump, at: Vector3, mesh: Mesh = null) -> void:
	var fresh := _paint == null
	super(l, at, mesh)
	if fresh or _paint.shader != LOOK:
		suit(_paint, kind)
	_tell()


## where this piece lies in the whole, for the heat that comes from its own sides
func _tell() -> void:
	var is_whole := lump == Foods.whole(kind)
	_paint.set_shader_parameter("uncut", is_whole)
	_paint.set_shader_parameter("had", had)
	_paint.set_shader_parameter("even", even)
	if not is_whole:
		_paint.set_shader_parameter("own_mid", form.inverse() * heart() + mid)
		_paint.set_shader_parameter("own_half", _half)
		_paint.set_shader_parameter("own_way", _turn)


func show_dice(d: Dice, arrays: Array, jump: bool) -> void:
	super(d, arrays, jump)
	suit(_paint, kind, true)


func sprout() -> Food:
	var f := MeatCut.new()
	f.shrunk = shrunk
	_knifed()
	f.had = had
	f.even = even
	f._much = _much
	return f


## a knife goes through it: what the heat has done so far stays as it is, and from now on it comes from the new sides too
func _knifed() -> void:
	if lump == Foods.whole(kind):
		had = clampf(_much, 0.0, 1.0)
	elif _much > had + 0.02:
		even = maxf(even, smoothstep(0.0, 1.0, _much))


func set_cooked(much: float) -> void:
	_much = much
	super(much)


func pack() -> PackedByteArray:
	return PackedByteArray([int(clampf(had, 0.0, 1.0) * 255.0), int(clampf(even, 0.0, 1.0) * 255.0)])


func unpack(data: PackedByteArray) -> void:
	if data.size() > 1:
		had = data[0] / 255.0
		even = data[1] / 255.0
		_tell()


## Its bones don't shrink and don't bend: the meat draws back a little and never lies down like a cloth. As a Limb does
func _shape_of(done: float, gone: float, melted: float, wet: bool) -> Vector3:
	var s := super(done, gone, melted, wet)
	return Vector3(lerpf(1.0, s.x, 0.40), lerpf(1.0, s.y, 0.40), 0.0) if kind in BONY else s


func _soft_of(done: float, shape: Vector3, melted: float, wet: bool) -> float:
	return super(done, shape, melted, wet) * (0.25 if kind in BONY else 1.0)


func _look_worn() -> void:
	if kind in BONY:
		curled = 0.0
	super()
