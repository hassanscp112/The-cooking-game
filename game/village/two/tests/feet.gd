extends Node3D
## Can feet get from the street through both doors to everything one wants to look at, and does the boat behave? By the same rules a cook's feet follow.
##   godot --headless --fixed-fps 60 res://village/two/tests/feet.tscn

const E := 0.1
const GOALS := {"left: at the fire": Vector2(-1.9, -0.6), "left: at the bed": Vector2(-5.3, -2.3), "left: at the dresser": Vector2(-3.9, -2.4), "left: at the hoods": Vector2(-6.2, 2.0),
	"left: at the table": Vector2(-2.6, 2.1), "left: at the basin": Vector2(-1.0, 1.1), "left: at the tools": Vector2(-0.9, 2.5), "right: at the fire": Vector2(1.7, -0.9), "right: at the boat": Vector2(4.4, 0.1), "right: behind the boat": Vector2(4.6, -2.2),
	"right: at the bench": Vector2(2.4, -2.2), "right: at the shoes": Vector2(5.5, 2.4), "right: at the table": Vector2(3.5, 0.9), "right: at the tub": Vector2(0.95, 0.5), "right: at the larder": Vector2(0.85, 1.35)}
var bad := 0


func _says(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok   " if ok else "BAD  ", what)


func _ready() -> void:
	add_child(Clearing.new())
	var h: Dictionary
	for q: Dictionary in VillageLand.info().houses:
		if q.name == "two":
			h = q
	var stands := VillageLand.house(h)
	var free := func(k: Vector2i) -> bool:
		var w := stands * Vector3(k.x * E, 0, k.y * E)
		var q := Vector2(w.x, w.z)
		return Clearing.room_for(q, Clearing.ground_for(q, Clearing.high(q)), true).distance_to(q) < 0.03
	for start: Array in [["left", Vector2(-4.0, 9.6)], ["right", Vector2(4.4, 9.6)]]:
		var first := Vector2i(start[1] / E)
		_says(free.call(first), "%s: one can stand at the garden's way in" % start[0])
		var seen := {first: true}
		var row: Array[Vector2i] = [first]
		while not row.is_empty():
			var next: Array[Vector2i] = []
			for k in row:
				for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var n := k + d
					if seen.has(n) or absi(n.x) > 90 or n.y < -60 or n.y > 97 or absf(n.x * E) < 0.45 and absi(n.y) > 33:      # never over the line between the gardens
						continue
					if free.call(n):
						seen[n] = true
						next.append(n)
			row = next
		for g: String in GOALS:
			if g.begins_with(start[0]):
				var near := INF
				for k: Vector2i in seen:
					if k.y < 34:
						near = minf(near, (Vector2(k) * E).distance_to(GOALS[g]))
				_says(near < 0.35, "%s (%.2f m)" % [g, near])
		var across := 0
		for k: Vector2i in seen:
			if k.y < 34 and k.y > -34 and absi(k.x) < 70 and (k.x > 0) == (start[0] == "left"):
				across += 1
		_says(across == 0, "%s: no way through the wall into the other home (%d places)" % [start[0], across])
		var high := -INF
		for k: Vector2i in seen:
			var w := stands * Vector3(k.x * E, 0, k.y * E)
			if absf(k.y * E) < 3.2 and absf(k.x * E) < 6.8:
				high = maxf(high, Clearing.ground_for(Vector2(w.x, w.z), stands.origin.y + 0.3) - stands.origin.y)
		_says(high < 0.72, "%s: one can step on stools and chests, not on the table (highest %.2f m over the floor)" % [start[0], high])
	_boat(stands)


func _boat(stands: Transform3D) -> void:
	var two := TwoHomes.make()
	two.transform = stands
	add_child(two)
	two.set_process(false)
	var most := 0.0
	var at := stands * Vector3(4.6, 0, 0.6)
	Night.people = [Vector4(at.x, at.y, at.z, 1)] as Array[Vector4]
	for i in 200:                                               # somebody walks against it, and stands there
		at = stands * Vector3(4.6, 0, maxf(0.6 - i * 0.012, -0.55))
		Night.people[0] = Vector4(at.x, at.y, at.z, 1)
		two._swing(1.0 / 60)
		most = maxf(most, two._off.length())
	_says(most > 0.08 and most < 0.45, "the boat gives way (%.2f m)" % most)
	Night.people.clear()
	var worst := 0.0
	var long := 0
	for i in 3000:
		two._swing(1.0 / 60)
		worst = maxf(worst, two.boat.position.distance_to(two._home.origin))
		if two._off.length() > 0.01:
			long = i
	_says(worst < 0.5 and long < 1500, "it swings home and rests after %.0f s, never further than %.2f m" % [long / 60.0, worst])
	for i in 4:
		var a := two.boat.transform * two._ties[i]
		_says(absf(a.distance_to(two._beams[i]) - (two._beams[i] - two._home * two._ties[i]).length()) < 0.05, "rope %d is as long as before" % i)
	print("all good" if bad == 0 else "%d BAD" % bad)
	TwoHomes.forget()
	Paint.forget()
	get_tree().quit(bad)
