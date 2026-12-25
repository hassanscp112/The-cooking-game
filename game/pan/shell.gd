class_name EggShell
extends Item
## An egg as the hen made it. Tapped on a rim it has a crack all round; pulled apart it opens downwards, and what is in it falls out.
## Thrown or dropped from high it breaks.

const HINGE := Vector3(0, 0.024, 0)      # both halves turn round this while it opens
const HARD := 2.6                        # comes down faster than this, metres a second: broken

var cracked := false
var open := 0.0:                         # 0 closed, 1 wide open
	set(v):
		if absf(v - open) > 0.001 or v == 0.0:
			open = v
			_show()
var _a: MeshInstance3D
var _b: MeshInstance3D
var _fell := 0.0


func _show() -> void:
	if not cracked:
		return
	if _a == null:
		_a = half("Shell_A")
		_b = half("Shell_B")
		skin.add_child(_a)
		skin.add_child(_b)
		skin.mesh = null
	var gap := 0.0004 + 0.004 * minf(open * 4.0, 1.0)
	_a.transform = opened(-1.0, open, gap)
	_b.transform = opened(1.0, open, gap)


## where one half is, in the egg. `side`: -1 the blunt one
static func opened(side: float, how: float, gap: float) -> Transform3D:
	var turn := Basis(Vector3.RIGHT, -side * 1.15 * smoothstep(0.0, 1.0, how))
	return Transform3D(turn, HINGE - turn * HINGE + Vector3(0, 0, side * (gap + 0.010 * how)))


static func half(which: String) -> MeshInstance3D:
	var m := Paint.part("res://pan/pan.glb", which)
	m.material_override = Paint.mat("res://pan/pan.png", 0.0)
	return m


## Its long side lies across, seen from you, and the hand has it by one end, so that you see it open
func use_grip(side: float, _was: Transform3D, _arm: Vector3) -> Transform3D:
	var y := Vector3(0.10, 0.62, -0.78 * side).normalized()
	var z := Vector3(0.90, 0.0, -0.42 * side)
	z = (z - y * z.dot(y)).normalized()
	var b := Basis(y.cross(z), y, z)
	return Transform3D(b, Vector3(0, 0.002, -0.012 * side) - b * Vector3(-0.006 * side, -0.043, -0.044))


func crack() -> void:
	if not cracked:
		cracked = true
		_show()


func shapes_middle() -> Vector3:
	return Vector3.ZERO


func pack() -> PackedByteArray:
	return PackedByteArray([int(cracked)])


func unpack(data: PackedByteArray) -> void:
	if data and data[0]:
		crack()


func _physics_process(dt: float) -> void:
	super(dt)
	if not mine() or freeze or not holders.is_empty() or inside or carrier or shelved:
		_fell = 0.0
		return
	var v := linear_velocity.length()
	if _fell > HARD and v < _fell * 0.65:
		_fell = 0.0
		var f := kitchen.get_node_or_null("Frying") as Frying
		if f:
			f.smash.call_deferred(self)
		return
	_fell = maxf(v, _fell - dt * 30.0)
