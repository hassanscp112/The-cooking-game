class_name KittenBody
extends StaticBody3D
## What a look finds of a cat. Nothing bumps into it and it pushes nothing: it gets out of the way by itself.
## While you hold something it doesn't eat it can't even be aimed at, so it never stands between you and the table.

var soul: CatSoul                # whose it is
var kit: Kitten


func _init(s: CatSoul) -> void:
	soul = s
	kit = s.kit
	var k := kit
	collision_mask = 0
	collision_layer = Item.CARRIED
	var b: Array = k.breed.belly
	var trunk := CapsuleShape3D.new()
	trunk.radius = b[0] * k.size
	trunk.height = b[1] * k.size
	_add(trunk, Vector3(0, b[2], 0) * k.size)
	var skull := SphereShape3D.new()
	skull.radius = k.round_ + 0.011 * k.size
	_add(skull, k.breed.head * k.size)


func _add(s: Shape3D, at: Vector3) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	c.shape = s
	c.position = at
	add_child(c)
	return c


## called by its soul: the trunk along its back, however it stands, sits or lies
func follow() -> void:
	var a := kit.back(0.0).origin
	var b := kit.back(1.0).origin
	var thick: float = kit.breed.belly[0] * kit.size
	var y := (a - b).normalized()
	var x := y.cross(Vector3.UP).normalized() if absf(y.y) < 0.98 else kit.global_basis.x
	var up := x.cross(y)
	var mid := (a + kit.back(0.5).origin * 2.0 + b) * 0.25 - up * thick * 0.6          # a little over the fur, for a round back
	mid.y = maxf(mid.y, kit.global_position.y + thick * 0.8)
	(get_child(0) as Node3D).global_transform = Transform3D(Basis(x, y, x.cross(y)), mid)
	(get_child(1) as Node3D).global_position = kit.head().origin
