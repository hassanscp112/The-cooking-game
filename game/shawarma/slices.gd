class_name Slices
extends Item
## A stack of thin raw slices out of the marinade, as one carries it to the spit. Zero is under its middle, Y goes up through it.
## The long knife makes them: Slices.from(kitchen, "lamb_leg", grams, where, number) begins a stack, add(grams) lays the next sheet on it and
## top() is where that one lands. Everybody has to do the same, with the same number.

const MOST := 16                             # so many are as much as one can carry
const GRAMS := 90.0                          # of cut meat make one slice of the roll
const RINGS := MOST + 2
const SPOKES := 32

var kinds := PackedByteArray()               # Roll.RED, CHICKEN or FAT, from the bottom up
var _part := 0.0                             # what was laid on and isn't a whole slice yet
var _shown := 0.0
var _v := 0.0
var _paint := ShaderMaterial.new()
var _tex: ImageTexture
static var _net: ArrayMesh
static var _far: ArrayMesh
static var _shape: ImageTexture
static var _skin: ImageTexture


static func from(in_kitchen: Kitchen, of: String, grams: float, at: Transform3D, number: int) -> Slices:
	var s: Slices = in_kitchen.make("slices", number, at)
	s.add(grams, of)
	return s


## which slices of the roll this meat makes
static func kind_of(food: String) -> int:
	return Roll.CHICKEN if food.contains("chicken") else Roll.FAT if food.contains("fat") else Roll.RED


## a stack as it lies ready: the red one has its tail fat with it
static func ready_made(chicken: bool) -> PackedByteArray:
	var out := PackedByteArray()
	for i in MOST:
		out.append(Roll.CHICKEN if chicken else Roll.FAT if i % 8 == 4 else Roll.RED)
	return out


func _dress() -> void:
	card = Cards.all[kind]
	ShapeMath.add_bodies(card.solid, self)
	if _net == null:
		_net = Roll.make_net(RINGS, SPOKES)
		_far = Roll.make_net(RINGS, SPOKES, 2)
		var a := PackedFloat32Array()
		var b := PackedByteArray()
		for k in SPOKES:
			for i in RINGS:
				var w := TAU * k / SPOKES
				a.append(0.132 + 0.006 * sin(w * 3.0 + i * 1.3) + 0.005 * sin(w * 5.0 - i * 2.1) + 0.004 * sin(i * 2.7))
				a.append(0.0)
				b.append_array([0, 255, 90, 0])
		_shape = ImageTexture.create_from_image(Image.create_from_data(RINGS, SPOKES, false, Image.FORMAT_RGF, a.to_byte_array()))
		_skin = ImageTexture.create_from_image(Image.create_from_data(RINGS, SPOKES, false, Image.FORMAT_RGBA8, b))
	_paint.shader = preload("res://shawarma/roll.gdshader")
	_tex = ImageTexture.create_from_image(Image.create_empty(MOST, 1, false, Image.FORMAT_R8))
	for u: Array in [["flesh", preload("res://shawarma/flesh.png")], ["shape", _shape], ["skin", _skin], ["kinds", _tex], ["rings", RINGS], ["spokes", SPOKES], ["slices", float(MOST)],
			["thick", Roll.THICK], ["bar", 0.001], ["wide", 0.135], ["full", 0.0], ["fresh", Vector3(0.40, 0.62, 0.75)]]:
		_paint.set_shader_parameter(u[0], u[1])
	skin = MeshInstance3D.new()
	skin.mesh = _net
	skin.material_override = _paint
	skin.basis = Basis(Vector3.RIGHT, -PI * 0.5)                          # the net lies along Z
	skin.position = Vector3(0, MOST * Roll.THICK * 0.5, 0)
	skin.custom_aabb = AABB(Vector3(-0.16, -0.16, -0.08), Vector3(0.32, 0.32, 0.16))
	add_child(skin)
	_wide = 0.135


## on the ground it is lost
func one_of_many() -> bool:
	return true


func wide() -> float:
	return 0.135


func shapes_middle() -> Vector3:
	return Vector3(0, kinds.size() * Roll.THICK * 0.5, 0)


func holds(k: PackedByteArray) -> void:
	kinds = k
	_shown = k.size()
	_redraw()


## more sheets of this meat, about so many grams. Gives back how many whole slices it has now
func add(grams: float, of := "") -> int:
	if of != "":
		set_meta("of", of)
	_part += grams / GRAMS
	while _part >= 1.0 and kinds.size() < MOST:
		_part -= 1.0
		kinds.append(kind_of(get_meta("of", "")))
	_redraw()
	return kinds.size()


## where the next sheet lands, in the world
func top() -> Transform3D:
	return global_transform * Transform3D(Basis(), Vector3(0, kinds.size() * Roll.THICK, 0))


## the lowest ones go: they are pressed on to the roll
func take(n: int) -> PackedByteArray:
	n = mini(n, kinds.size())
	var out := kinds.slice(0, n)
	kinds = kinds.slice(n)
	_shown = maxf(0.0, _shown - n)
	_v = 0.0
	_redraw()
	return out


func _redraw() -> void:
	var b := PackedByteArray()
	b.resize(MOST)
	for i in kinds.size():
		b[i] = [0, 128, 255][kinds[i]]
	_tex.update(Image.create_from_data(MOST, 1, false, Image.FORMAT_R8, b))
	_paint.set_shader_parameter("full", _shown)
	skin.visible = not kinds.is_empty()


func _process(dt: float) -> void:
	if Engine.get_process_frames() % 16 == 0:
		skin.mesh = _far if Roll.is_far(self) else _net
	if _shown != kinds.size():
		var e := Glide.ease_to(_shown, _v, kinds.size(), 0.18, dt)
		_shown = kinds.size() if absf(e.x - kinds.size()) < 0.02 else e.x
		_v = e.y
		_paint.set_shader_parameter("full", _shown)


func pack() -> PackedByteArray:
	return kinds


func unpack(data: PackedByteArray) -> void:
	holds(data.slice(0, MOST))
