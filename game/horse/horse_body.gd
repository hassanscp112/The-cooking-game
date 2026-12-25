class_name HorseBody
extends AnimatableBody3D
## What hands, eyes and thrown things find where a horse stands: a barrel, a neck and a head.

var horse: Horse
var _parts := []


func _init(of: Horse) -> void:
	horse = of
	sync_to_physics = false
	collision_layer = 1
	collision_mask = 0
	for r: float in [0.25, 0.15, 0.21]:
		var s := CapsuleShape3D.new()
		s.radius = r
		var c := CollisionShape3D.new()
		c.shape = s
		add_child(c)
		_parts.append(c)


func _ready() -> void:
	_physics_process(0.0)


func _physics_process(_dt: float) -> void:
	var b := horse.bones
	if b == null:
		return
	_lay(0, b.carried("front", Vector3(0, 1.12, -0.30)), b.carried("body", Vector3(0, 1.16, 0.48)))
	_lay(1, b.joint("neck_a"), b.joint("head"))
	_lay(2, b.joint("head"), b.carried("head", Vector3(0, 1.28, -1.14)))


func _lay(n: int, from: Vector3, to: Vector3) -> void:
	var c: CollisionShape3D = _parts[n]
	var s: CapsuleShape3D = c.shape
	var long := from.distance_to(to) + 2.0 * s.radius
	if absf(s.height - long) > 0.01:
		s.height = long
	c.transform = Transform3D(Basis(Quaternion(Vector3.UP, (to - from).normalized())), (from + to) * 0.5)


## the stable that looks after it
func home() -> Stable:
	return horse.get_parent() as Stable
