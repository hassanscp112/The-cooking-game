extends Node
## How far does the wrist have to bend to take a thing, whichever way it lies on the table?
##   godot --headless res://tests/wrists.tscn


func _ready() -> void:
	var main := Main.new()
	get_tree().root.add_child.call_deferred(main)
	await get_tree().create_timer(0.3).timeout
	main.start()
	await get_tree().create_timer(0.3).timeout
	var k := main.kitchen
	var c := k.my_cook()
	var seen := {}
	for it in k.items:
		if seen.has(it.kind) or it is Dough or it is Haul:
			continue
		seen[it.kind] = true
		var line := ""
		for i in 12:
			var b := Basis(Vector3.UP, i * TAU / 12)
			var p := Vector3(0.1, 1.0, -0.15)
			var t := Transform3D(b * Basis.from_euler((it.card.get("lay", Vector3.ZERO) as Vector3) * PI / 180.0), p)
			var worst := 0.0
			for side: float in ([1.0, -1.0] if it.card.has("two") else [1.0]):
				var arm := c.shoulder(side) - p
				var near := t.affine_inverse() * (p + (c.facing().x * side * it.wide() if it.card.has("two") else Vector3.ZERO))
				var g := t * it.easy_grip(side, near, t.basis.inverse() * arm, t)
				var to: Vector3 = c.shoulder(side) - g * Vector3(0, 0, 0.054)
				worst = maxf(worst, rad_to_deg(g.basis.z.angle_to(to)))
			line += "%4d" % roundi(worst)
		print("WRIST %-8s %s" % [it.kind, line])
	get_tree().quit()
