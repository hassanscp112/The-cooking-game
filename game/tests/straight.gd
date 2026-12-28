extends "res://tests/new_camp.gd"
## Straight from where one works at a station to every other station, on foot, as somebody walks who only looks at where they want to go.
## Nobody may get caught on the way; behind a wide thing one may have to go round it:
##   godot --headless --fixed-fps 60 res://tests/straight.tscn [-- tripod cutting ...]     only from these

const STARTS := [Vector2(0, 0), Vector2(0.18, 0), Vector2(-0.18, 0), Vector2(0, 0.18), Vector2(0.12, 0.12), Vector2(-0.12, 0.12)]


func tests() -> Array[Callable]:
	return [_stays, _all_ways]


func _places() -> Dictionary:
	var out := {tripod = Vector2(0.0, -4.72), counter = Vector2(0.0, -0.85)}
	for t: String in Places.TABLES:
		if t not in ["tray_stand", "block"]:
			out[t] = Places.stand(t)
	for g: String in Places.GROUND:
		if Places.GROUND[g].has("cook") and g not in ["wagon_1", "wagon_2", "wagon_3", "gifts", "guest_horse", "horse"]:
			out[g] = Places.ground(g).cook
	return out


func _all_ways() -> void:
	var at := _places()
	var from := Array(OS.get_cmdline_user_args()).filter(func(a: String) -> bool: return at.has(a))
	var ways := 0
	var bad := 0
	for a: String in from if from else at.keys():
		for b: String in at:
			if a == b:
				continue
			for off: Vector2 in STARTS:
				c.place = k.way_for(at[a] + off, at[a] + off, 0.0)
				c.stride = Stride.new()
				var was := c.place
				var secs := _run(at[b])
				ways += 1
				if c.place.distance_to(at[b]) > 0.35:
					bad += 1
					print("CAUGHT %-10s to %-12s from %.2v at %.2v, %.1f m before it, after %.1f s" % [a, b, was, c.place, c.place.distance_to(at[b]), secs])
	check("one gets there by walking straight on, from anywhere to anywhere", bad < ways * 0.02, "%d of %d ways end somewhere else" % [bad, ways])
	await wait(0.1)


## who leans against what they work at, or looks over the counter at the travelers, doesn't wander off round it
func _stays() -> void:
	for x: float in [-1.5, -0.8, 0.0, 0.9, 1.6]:
		check("at the counter, looking at the travelers", not _wanders(Vector2(x, -0.8), Vector2(x * 0.5, 4.0), -0.1) and c.place.y < -0.5, c.place)
	var at := _places()
	for spot: String in at:
		var to: Vector2 = Places.line(spot)[0] if Places.TABLES.has(spot) else Places.ground(spot).at if Places.GROUND.has(spot) else Vector2.ZERO if spot == "counter" else Vector2(Clearing.FIRE.x, Clearing.FIRE.z)
		check("at work: " + spot, not _wanders(at[spot], to, -0.75), "%v, was %v" % [c.place, at[spot]])


func _wanders(from: Vector2, to: Vector2, pitch: float) -> bool:
	c.place = from
	c.stride = Stride.new()
	c.pitch = pitch
	c.yaw = atan2(from.x - to.x, from.y - to.y)
	var out := false
	for i in 180:
		c.stride.frame(c, Vector2(0, -1), false, 1.0 / 60)
		out = out or c.stride._side != 0
	return out


## without waiting for pictures: only the feet
func _run(to: Vector2) -> float:
	var t := 0.0
	var near := INF
	var stuck := 0.0
	c.pitch = -0.2
	while t < 14.0 and c.place.distance_to(to) > 0.15:
		c.yaw = atan2(c.place.x - to.x, c.place.y - to.y)
		c.stride.frame(c, Vector2(0, -clampf(c.place.distance_to(to) * 1.6, 0.25, 1.0)), false, 1.0 / 60)
		t += 1.0 / 60
		stuck = 0.0 if c.place.distance_to(to) < near - 0.002 else stuck + 1.0 / 60
		near = minf(near, c.place.distance_to(to))
		if stuck > 4.0:                                       # going round something it gets no nearer for a while
			break
	return t
