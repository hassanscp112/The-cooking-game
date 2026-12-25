class_name Mince
extends Item
## What lies under the knife on the butcher's block: a heap of chopped meat, fat, onion or herbs. It grows with every piece that is chopped into it.
## Two hands take all of it at once.

var mix := Mix.new({}, 1.0, 0.0, 0.0)
var mound := Mound.new()
var _up := false                 # it is in somebody's hands
var _r := 0.05
var _can := CylinderShape3D.new()
var _body := CollisionShape3D.new()


func _dress() -> void:
	card = Cards.all[kind].duplicate()
	skin = mound
	mound.set_meta("aimed", _aimed())
	add_child(mound)
	_body.shape = _can
	_can.margin = 0.002
	add_child(_body)
	redraw()


static var _light: ShaderMaterial


## what you aim at becomes a little lighter, but meat stays red
static func _aimed() -> ShaderMaterial:
	if _light == null:
		_light = ShaderMaterial.new()
		_light.shader = preload("res://look/aimed.gdshader")
		_light.set_shader_parameter("paint", preload("res://kebab/grains.png"))
		_light.set_shader_parameter("tint", Color(0.34, 0.17, 0.14))
	return _light


func _ready() -> void:
	lock_rotation = true


func setup(k: String, number: int, at: Transform3D, in_kitchen: Kitchen) -> void:
	super.setup(k, number, at, in_kitchen)
	physics_material_override.friction = 1.0


func wide() -> float:
	return _r


func round_part() -> float:
	return minf(_r, 0.07)


func shapes_middle() -> Vector3:
	return Vector3(0, mound.peak() * 0.4, 0)


## it is only lost if there is nothing in it
func one_of_many() -> bool:
	return true


func hold_changed() -> void:
	super.hold_changed()
	if holders.is_empty() == _up:
		_up = not _up
		if _up:
			mound.ball_up()
		else:
			mound.slide(3)
		redraw()


func add(what: Mix, at: Vector2, heap: Mound = null) -> void:
	mound.drop(at, what.volume(), heap.mean()[0] if heap else what.colour(), what.fine)
	mix.add(what)


## the heap and everything that has to know how big it is
func redraw() -> void:
	mound.fit(mix.volume())
	mound.wet = mix.wet()
	mound.worked = mix.worked
	mound.redraw()
	_r = clampf(mound.reach(), 0.02, 0.14)
	var high := maxf(0.008, mound.peak())
	_can.radius = _r * 0.88
	_can.height = high * 0.8
	_body.position.y = high * 0.4
	mass = maxf(0.02, mix.grams() * 0.001)
	card.mass = mass
	card.solid = [{can = 0.0, to_y = high * 0.8, r = _r * 0.9}]
	card.grips = [{rim = _r, y = high * 0.35}]


func pack() -> PackedByteArray:
	return var_to_bytes([mix.pack(), mound.pack(), _up])


func unpack(data: PackedByteArray) -> void:
	if data.size():
		var w: Array = bytes_to_var(data)
		mix = Mix.from(w[0])
		mound.unpack(w[1])
		_up = w[2]
		redraw()
