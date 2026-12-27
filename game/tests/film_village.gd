extends "res://tests/film_wade.gd"
## Films the way from the cart to the village out of a cook's eyes, in the real game, and says when it passes what and how much is drawn there.
##   godot --headless --fixed-fps 60 res://tests/film_village.tscn -- WAYS.json go          only the walk and its numbers; WAYS.json comes from tests/village_walk.tscn
##   godot --rendering-method gl_compatibility --write-movie OUT.avi --fixed-fps 30 --resolution 1280x720 res://tests/film_village.tscn -- WAYS.json film HOUR

var ways := {}


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var a := OS.get_cmdline_user_args()
	ways = JSON.parse_string(FileAccess.get_file_as_string(a[0])).ways
	get_tree().root.add_child.call_deferred(main)
	await frames(6)
	main.start()
	main.hud.visible = false
	k = main.kitchen
	c = k.my_cook()
	f = k.flat
	await frames(60)
	await call(a[1], a.slice(2))
	get_tree().quit()


func _points(goal: String, every := 4) -> Array:
	var out := []
	var w: Array = ways[goal]
	for i in range(0, w.size(), every):
		out.append(Vector2(w[i][0], w[i][1]))
	out.append(Vector2(w[-1][0], w[-1][1]))
	return out


func _east() -> Gate:
	for n in main.find_children("*", "Clearing", true, false):
		return (n as Clearing).gates.East
	return null


## a cook who runs to the last shop and home again: is the gate open in time, how long does it take
func go(_more: Array) -> void:
	var gate := _east()
	var at := Vector2(VillageLand.info().gate[0], VillageLand.info().gate[2])
	for sprint: bool in [false, true]:
		var there := _points("gear at the counter", 2)
		while there[0].y < 9.0:                                # from the road before the camp: between here and the counter stand stations and guests
			there.pop_front()
		await put(there[0].x, there[0].y, there[1])
		for way: Array in [there, there.duplicate()]:
			if way != there or c.place.distance_to(there[0]) > 3.0:
				way.reverse()
			var t := 0
			var open := -1.0
			var past := -1
			var was := VillageLand.ahead(c.place)
			var i := 0
			while i < way.size() - 1 and t < 2700:
				while i < way.size() - 1 and c.place.distance_to(way[i]) < 0.5:
					i += 1
				var d: Vector2 = way[i] - c.place
				c.yaw = atan2(-d.x, -d.y)
				f.walk = Vector2(0, -1)
				f.sprint = sprint
				await get_tree().process_frame
				t += 1
				if t % 600 == 0:
					print("   %.0f s at %.1f %.1f, feet %.2f, point %d of %d" % [t / 60.0, c.place.x, c.place.y, c.stride.feet, i, way.size()])
				var now := VillageLand.ahead(c.place)
				if signf(now) != signf(was) and c.place.distance_to(at) < 3.0:
					open = gate.open
					past = t
				was = now
			f.walk = Vector2.ZERO
			print("%s %s: %.1f s, the gate was %.2f open when passed after %.1f s, ended %.1f m from the goal" % ["sprinting" if sprint else "running", "there" if i and way[0].distance_to(there[0]) < 1.0 else "home", t / 60.0, open, past / 60.0, c.place.distance_to(way[-1])])
	for i in 400:
		await get_tree().process_frame
	print("the gate afterwards: %.2f" % gate.open)


## the film for Hassan: from the road before the gate up to the gear maker, a look into each shop, home by the garden lane
func film(more: Array) -> void:
	hour(float(more[0]) if more else 16.0)
	var v := VillageLand.info()
	var gate := Vector2(v.gate[0], v.gate[2])
	var road := _points("grocery at the counter", 5).filter(func(p: Vector2) -> bool: return VillageLand.ahead(p) > -7.0)
	await put(road[0].x, road[0].y, gate, -0.06)
	await frames(40)
	roll(true)
	await walk(road.slice(0, -1), false, -0.06)
	await _look(_house("grocery", Vector2(0.4, -1.6)), 2.2)
	await _look(_house("grocery", Vector2(-2.9, 0.6)), 1.6)
	var on := [_house("grocery", Vector2(-2.15, 3.6))] + _between("grocery in the door", "gear at the counter")
	await walk(on, false, -0.05)
	await _look(_house("gear", Vector2(0.5, -3.0)), 2.6)
	roll(false)


func _house(n: String, p: Vector2) -> Vector2:
	for h: Dictionary in VillageLand.info().houses:
		if h.name == n:
			var q := VillageLand.house(h) * Vector3(p.x, 0, p.y)
			return Vector2(q.x, q.z)
	return Vector2.ZERO


## the part of the way to `b` that comes after the place nearest to where the way to `a` ends
func _between(a: String, b: String) -> Array:
	var end := Vector2(ways[a][-1][0], ways[a][-1][1])
	var w := _points(b, 5)
	var k := 0
	for i in w.size():
		if w[i].distance_to(end) < w[k].distance_to(end):
			k = i
	return w.slice(k + 1)


## stands and turns the head there
func _look(to: Vector2, secs: float, pitch := -0.12) -> void:
	for i in int(secs * 30):
		var d := to - c.place
		c.yaw = lerp_angle(c.yaw, atan2(-d.x, -d.y), 0.06)
		c.pitch = lerpf(c.pitch, pitch, 0.06)
		await get_tree().process_frame
