extends Node
## Can feet walk through the bridge keeper's house as one sees it: in at the door, up the stairs, all over the upper floor and down again? And do they never get up or down anywhere else?
##   godot --headless res://village/keeper/tests/walk.tscn

var bad := 0
var h: Dictionary
var on: Transform3D


func says(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok   " if ok else "BAD  ", what)


func out(x: float, z: float) -> Vector2:
	var p := on * Vector3(x, 0, z)
	return Vector2(p.x, p.z)


func into(p: Vector2) -> Vector2:
	var q := on.affine_inverse() * Vector3(p.x, 0, p.y)
	return Vector2(q.x, q.z)


## one step as core/stride.gd makes it: a run at 60 frames
func step(at: Array, to: Vector2, speed := 3.9) -> void:
	var p: Vector2 = at[0]
	var way := to - p
	p = Clearing.room_for(p + way.limit_length(speed * Clearing.pace(p, at[1]) / 60.0), at[1], true)
	var y := Clearing.ground_for(p, at[1])
	var slack := 0.30 if VillageLand.deck(p, at[1]) > -INF else 0.14
	if y < at[1] - slack:
		at[2] = maxf(at[2], at[1] - y)
	at[0] = p
	at[1] = lerpf(at[1], y, 1.0 - exp(-22.0 / 60.0)) if y > at[1] - slack else y


func go(at: Array, line: Array, speed := 3.9) -> bool:
	for q: Vector2 in line:
		var to := out(q.x, q.y)
		var n := 0
		while (at[0] as Vector2).distance_to(to) > 0.12:
			step(at, to, speed)
			n += 1
			if n > 400:
				print("     stuck at ", into(at[0]), " feet %.2f on the way to " % (at[1] - on.origin.y), q)
				return false
	return true


func _ready() -> void:
	VillageLand.info()
	h = VillageLand.info().houses.filter(func(x: Dictionary) -> bool: return x.name == "keeper")[0]
	on = VillageLand.house(h)
	var y0 := on.origin.y
	var door := out(-1.25, 5.0)
	var at := [door, Clearing.ground_for(door, Clearing.high(door)), 0.0]
	says(go(at, [Vector2(-1.25, 3.3), Vector2(-1.25, 2.4)]) and absf(at[1] - y0) < 0.05, "in at the door, feet %.2f over the floor" % (at[1] - y0))
	says(go(at, [Vector2(-1.6, -.05), Vector2(-.3, -1.4), Vector2(.8, 1.0), Vector2(.8, 2.4)]), "hearth, bench, window below")
	for speed: float in [3.9, 5.6]:
		at[2] = 0.0
		says(go(at, [Vector2(2.0, 2.4), Vector2(2.0, -1.7), Vector2(2.0, -2.3)], speed) and absf(at[1] - y0 - 3.0) < 0.05, "up the stairs at %.1f m a second, feet %.2f" % [speed, at[1] - y0])
		says(go(at, [Vector2(.75, -2.2), Vector2(.75, 1.5), Vector2(.4, 3.0), Vector2(-1.1, 2.5), Vector2(-1.5, 0.0), Vector2(-.2, -1.3)], speed) and absf(at[1] - y0 - 3.0) < 0.05, "all over the upper floor")
		says(go(at, [Vector2(.75, -2.2), Vector2(2.0, -2.2), Vector2(2.0, 1.0), Vector2(2.0, 2.45), Vector2(.8, 2.4)], speed) and absf(at[1] - y0) < 0.05, "and down again, deepest fall %.2f" % at[2])
	# senseless feet: they never go through a wall, up or down but by the stairs
	seed(4)
	var wrong := {}
	var up := 0
	for who in 60:
		var p := out(randf_range(-1.2, .8), randf_range(-1.0, 2.0))
		var high := who % 2 == 1
		at = [p, y0 + (3.0 if high else 0.0), 0.0]
		var to := p
		for i in 1500:
			if i % 45 == 0:
				to = at[0] + Vector2.from_angle(randf() * TAU) * 6.0
			var was: float = at[1]
			at[2] = 0.0
			step(at, to, 5.6)
			var q := into(at[0])
			var y: float = at[1] - y0
			up += int(y > 2.9)
			var stairs := q.x > 1.4 and q.y < 2.1 and q.y > -1.7
			if y > 0.6 and y < 2.7 and not stairs and absf(q.x) < 2.6 and absf(q.y) < 3.2:
				wrong["between the floors at %.1f %.1f, %.1f" % [q.x, q.y, y]] = true
			if absf(at[1] - was) > 0.5:      # off a stool is no fault
				wrong["jumps %.2f to %.2f at %.1f %.1f" % [at[1] - was, y, q.x, q.y]] = true
			if y > 2.0 and q.length() < 6.0 and (absf(q.x) > 2.75 or q.y > 3.95 or q.y < -3.35):
				wrong["through the upper wall at %.1f %.1f" % [q.x, q.y]] = true
	says(wrong.is_empty(), "60 senseless walkers, %d steps upstairs: %s" % [up, str(wrong.keys().slice(0, 8))])
	print("all good" if bad == 0 else "%d BAD" % bad)
	get_tree().quit(bad)
