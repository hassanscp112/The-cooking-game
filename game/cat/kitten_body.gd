class_name KittenBody
extends StaticBody3D
## What a look finds of the kitten. Nothing bumps into it and it pushes nothing: it gets out of the way by itself.
## While you hold something it doesn't eat it can't even be aimed at, so it never stands between you and the table.

var kit: Kitten


func _init(k: Kitten) -> void:
	kit = k
	collision_mask = 0
	collision_layer = Item.CARRIED
	for s: Array in [[0.056, 0.17, Vector3(0, 0.088, 0.018)], [0.056, 0.0, Vector3(0, 0.131, -0.088)]]:       # its body and its head
		var c := CollisionShape3D.new()
		if s[1] > 0.0:
			var p := CapsuleShape3D.new()
			p.radius = s[0] * Kitten.SIZE
			p.height = s[1] * Kitten.SIZE
			c.shape = p
			c.rotation.x = PI / 2
		else:
			var b := SphereShape3D.new()
			b.radius = s[0] * Kitten.SIZE
			c.shape = b
		c.position = (s[2] as Vector3) * Kitten.SIZE
		add_child(c)


func _process(_dt: float) -> void:
	var low := 0.05 if kit.pose in ["loaf", "sleep"] else 0.0
	(get_child(0) as Node3D).position.y = lerpf(0.088 * Kitten.SIZE, 0.052 * Kitten.SIZE, low / 0.05)
	(get_child(1) as Node3D).global_position = kit.face.global_transform * Vector3(0, 0, -0.03)
