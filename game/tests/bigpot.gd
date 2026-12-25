extends "res://tests/moving.gd"
## The big pot and its two-handed ladle:   godot --headless --fixed-fps 60 res://tests/bigpot.tscn

var l: Liquids
var pot: BigPot
var ladle: BigLadle


func tests() -> Array[Callable]:
	l = k.get_node("Liquids")
	pot = k.thing(BigPotPlace.POT)
	ladle = k.thing(BigPotPlace.LADLE)
	return [_probe]


func at_pot(way := Vector2.INF) -> void:
	var m := Vector2(pot.global_position.x, pot.global_position.z)
	var p: Vector2 = Places.GROUND.big_pot.cook if way == Vector2.INF else m + way.normalized() * 0.96
	await stand(p.x, p.y, pot.global_position + Vector3.UP * 0.72)


## circles with the mouse, `a_second` of them, for so long
func circles(a_second: float, secs: float, size := 0.115, each := Callable()) -> void:
	var t := 0.0
	var turn := TAU * a_second
	while t < secs:
		await get_tree().process_frame
		var dt := 1.0 / 60.0
		t += dt
		f.drag += Vector2.from_angle(turn * t) * size * turn * dt
		if each:
			each.call(t)


func turning() -> float:
	return l.flows[pot.id].turn


func _probe() -> void:
	for speed: float in [0.3, 0.6, 1.0, 1.6]:
		ladle.calm()
		l.flows[pot.id].turn = 0.0
		await at_pot()
		f.grip = true
		await wait(0.5)
		var line := []
		var said := [0.0]
		await circles(speed, 9.0, 0.115, func(t: float) -> void:
			if t > said[0]:
				said[0] += 1.0
				line.append("%.2f/%.2f" % [ladle.u.length(), turning()]))
		f.grip = false
		print("circles %.1f a second: ladle m/s / soup rad/s each second: %s" % [speed, " ".join(line)])
		line.clear()
		for i in 8:
			await wait(1.0)
			line.append("%.2f/%.2f" % [ladle.u.length(), turning()])
		print("   let go: ", " ".join(line), "  soup ", l.brews[pot.id].amount())
