class_name KittenBody
extends StaticBody3D
## What a look finds of a cat. Nothing bumps into it and it pushes nothing: it gets out of the way by itself.
## While you hold something it doesn't eat it can't even be aimed at, so it never stands between you and the table.

var kit: Kitten


func _init(k: Kitten) -> void:
	kit = k
	collision_mask = 0
	collision_layer = Item.CARRIED
	var b: Array = k.breed.belly
	var trunk := CapsuleShape3D.new()
	trunk.radius = b[0] * k.size
	trunk.height = b[1] * k.size
	_add(trunk, Vector3(0, b[2], 0.2 * b[0] + 0.007) * k.size).rotation.x = PI / 2
	var skull := SphereShape3D.new()
	skull.radius = k.round_ + 0.011 * k.size
	_add(skull, k.breed.head * k.size)


func _add(s: Shape3D, at: Vector3) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	c.shape = s
	c.position = at
	add_child(c)
	return c


func _process(_dt: float) -> void:
	(get_child(0) as Node3D).position.y = kit.breed.belly[3 if kit.pose in ["loaf", "sleep"] else 2] * kit.size
	(get_child(1) as Node3D).global_position = kit.head().origin
