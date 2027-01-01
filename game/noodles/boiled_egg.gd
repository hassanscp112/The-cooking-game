class_name BoiledEgg
extends Food
## An egg that has been in hot water long enough for its white to be set. It still has its shell on, until somebody peels it.
## Then the knife goes through it like through any food, and one sees how long it was in there: the yolk sets from its edge inwards.

const EGG := preload("res://noodles/boiled_egg.gdshader")
const WHITE_SET := 0.62          # as well done as that when its white is just set: it is no raw egg any more

var shell := 0.0:                # 1 all of it is on, 0 peeled
	set(v):
		var had := shell > 0.0
		shell = clampf(v, 0.0, 1.0)
		if shell > 0.0 and _coat == null:
			_coat = Paint.part("res://pan/pan.glb", "Egg")
			_coat.scale = Vector3.ONE * 1.02
			var m := ShaderMaterial.new()
			m.shader = preload("res://noodles/shell.gdshader")
			m.set_shader_parameter("paint", load("res://pan/pan.png"))
			_coat.material_override = m
			add_child(_coat)
		if _coat:
			_coat.visible = shell > 0.0
			(_coat.material_override as ShaderMaterial).set_shader_parameter("gone", 1.0 - shell)
		if had != (shell > 0.0):
			_suit()
var _coat: MeshInstance3D


func sprout() -> Food:
	return BoiledEgg.new()


## with its shell on it is no food yet: it floats about whole, and nobody lays it on noodles
func _suit() -> void:
	if shell > 0.0:
		card = Cards.all[kind].duplicate()
		card.erase("food")
	elif not card.has("food"):
		card = Cards.all[kind]


func reshape(l: Lump, at: Vector3, mesh: Mesh = null) -> void:
	super(l, at, mesh)
	if dice == null:
		_paint.shader = EGG
	_suit()


## in its shell it stays as large and as round as it is
func wear(done: float, gone: float, melted: float, wet := false) -> void:
	if shell <= 0.0:
		super(done, gone, melted, wet)


func set_cooked(much: float) -> void:
	super(much)
	_paint.set_shader_parameter("firm", smoothstep(0.60, 1.40, much))


func light(on: bool) -> void:
	super(on)
	if _coat:
		(_coat.material_override as ShaderMaterial).set_shader_parameter("lit", 1.0 if on else 0.0)


func _physics_process(dt: float) -> void:
	super(dt)
	if shell > 0.0:
		leave_alone()                                          # no knife goes through a shell


func pack() -> PackedByteArray:
	return PackedByteArray([int(shell * 255.0)])


func unpack(data: PackedByteArray) -> void:
	if data:
		shell = data[0] / 255.0
