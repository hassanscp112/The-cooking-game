extends Node3D
## Measures the camp kitchen as planned in core/places.gd:   godot --headless res://tests/places.tscn
## Is there room for feet at every station, can two pass a third who works, does one get everywhere, how far is it between things that belong together,
## and does nothing hide the fire and the travelers from the cook?

const FEET := 0.30                                            # so near a cook gets to a table
const COOKS := Stride.WIDE * 2.0                              # so near to another cook
var bad := 0
var tables: Array[Table] = [Table.cart()]


func _says(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok   " if ok else "BAD  ", what)


## how far a place is from the nearest station, table or thing of the camp; `but`: this one doesn't count
func _gap(p: Vector2, but := "nothing") -> float:
	var near := INF
	for t in tables:
		if t.spot != but:
			near = minf(near, t.gap(p))
			for r in t.feet:                                  # the end of the trough, the shafts of the wagon: feet may come 8 cm closer to those
				near = minf(near, p.distance_to(t.out(t.mine(p).clamp(r.position, r.end))) + 0.08)
	for g: String in Places.GROUND:
		if g != but:
			near = minf(near, Places.gap(g, p))
	return near


func _ready() -> void:
	tables[0].half = Vector2(1.72, 0.37)                      # the thin cart of 2026-12-27; Kitchen.TABLE follows when its model is in
	for t: String in Places.TABLES:
		tables.append(Table.on(t))
	# nothing stands in something else
	var who: Array = []
	for t in tables:
		who.append([t.spot if t.spot else "cart", func(p: Vector2) -> float: return t.gap(p)])
	for g: String in Places.GROUND:
		who.append([g, func(p: Vector2) -> float: return Places.gap(g, p)])
	var far := {}
	for ix in 200:
		for iz in 270:
			var p := Vector2(-11.0 + ix * 0.1, -15.5 + iz * 0.1)
			var d := who.map(func(w: Array) -> float: return w[1].call(p))
			var on := d.find(0.0)
			if on < 0:
				continue
			for b in who.size():
				if b != on and not Places.side_by_side(who[on][0], who[b][0]):
					var k: String = "%s %s" % [who[mini(on, b)][0], who[maxi(on, b)][0]]
					far[k] = minf(far.get(k, INF), d[b])
	var tight: Array = far.keys().filter(func(k: String) -> bool: return far[k] < 1.0)
	_says(not tight.any(func(k: String) -> bool: return far[k] < 0.06), "nothing stands in anything else; closer than 1 m: %s" % ", ".join(tight.map(func(k: String) -> String: return "%s %.2f" % [k, far[k]])))
	for g: String in Places.GROUND:
		var p: Vector2 = Places.GROUND[g].at
		var free: bool = g == "split_wood" or Clearing.room_for(p).distance_to(p) < 0.03      # that stack stands there already and is solid
		_says(Clearing.water_at(p) == -INF and free, "%s stands on free, dry ground" % g)
	for t in tables.slice(1):
		var ok := true
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2.ZERO]:
			var p: Vector2 = t.out(c * t.half)
			ok = ok and Clearing.water_at(p) == -INF and Clearing.room_for(p).distance_to(p) < 0.03 and absf(Clearing.high(p)) < 0.10
		_says(ok, "table %s stands on free, dry, level ground" % t.spot)
	# the lanes: how wide it is between the cart and what stands round it
	var cart := tables[0]
	for l: Array in [["behind the counter, at the left", Vector2(1.5, -0.37), Vector2(0, -1), 4.0], ["behind the counter, to the stones of the fire", Vector2(0.0, -0.37), Vector2(0, -1), 3.9], ["behind the counter, at the right", Vector2(-1.5, -0.37), Vector2(0, -1), 4.0],
			["at the left end", Vector2(1.72, 0), Vector2(1, 0), 3.0], ["at the right end", Vector2(-1.72, -0.2), Vector2(-1, 0), 3.0], ["before the cart", Vector2(0, 0.37), Vector2(0, 1), 3.5],
			["from the tripod to the left", Vector2(1.1, -5.5), Vector2(1, 0), 3.3], ["from the tripod to the right", Vector2(-1.1, -5.5), Vector2(-1, 0), 3.3]]:
		var d := 0.02
		while d < 4.0 and _gap(l[1] + l[2] * d) > 0.0 and Clearing.room_for(l[1] + l[2] * d).distance_to(l[1] + l[2] * d) < 0.03 or d < 0.03:
			d += 0.02
		_says(d >= l[3], "%s: %.2f m wide, %.2f are needed" % [l[0], d, l[3]])
	# one stands well at everything, and a friend passes behind
	for g: String in Places.GROUND:
		for one: String in ["cook", "helper"]:
			if not Places.GROUND[g].has(one):
				continue
			var c: Vector2 = Places.GROUND[g][one]
			_says(_gap(c) >= FEET - 0.02 and Clearing.room_for(c).distance_to(c) < 0.03, "room for the %s at %s, %.2f m from it" % [one, g, Places.gap(g, c)])
	for t in tables.slice(1):
		var c := Places.stand(t.spot)
		_says(_gap(c) >= FEET - 0.02 and Clearing.room_for(c).distance_to(c) < 0.03 and Clearing.water_at(c) == -INF, "room for the cook at table %s, %.2f m from anything" % [t.spot, _gap(c)])
	var end: Table = tables.filter(func(t: Table) -> bool: return t.spot == "back_right")[0]
	_says(end.mine(Places.GROUND.stove.at).distance_to(Vector2(-1.16, 0.06)) < 0.03, "the stove goes with its table: %s" % end.mine(Places.GROUND.stove.at))
	# flood: where feet get to, 10 cm at a time
	var seen := {}
	var open: Array = [Vector2i(0, -12)]
	var step := func(q: Vector2) -> bool: return _gap(q) >= FEET and Clearing.room_for(q).distance_to(q) < 0.03
	seen[open[0]] = 0
	var head := 0
	while head < open.size():
		var k: Vector2i = open[head]
		head += 1
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var n := k + d
			if not seen.has(n) and (Vector2(n) * 0.1).length() < 19.0 and step.call(Vector2(n) * 0.1):
				seen[n] = 1
				open.append(n)
	var goals := {"the pool": Vector2(0.4, -17.7), "the road": Vector2(0.4, 13.4), "the way to the pond": Vector2(-8.4, 4.4), "the way to the forest": Vector2(2.4, -16.0)}
	for s: Dictionary in Clearing.camp().seats:
		goals["the seat at %.1f %.1f" % [s.at[0], s.at[2]]] = Vector2(s.stand[0], s.stand[2])
	for g: String in Places.GROUND:
		goals[g] = Places.GROUND[g].cook
	for g: String in goals:
		var got := false
		for x in range(-3, 4):
			for z in range(-3, 4):
				got = got or seen.has(Vector2i((goals[g] * 10.0).round()) + Vector2i(x, z))
		_says(got, "one gets to %s" % g)
	# how far one walks between what belongs together
	var at := {"board": Vector2(-0.4, -1.1), "pot": Vector2(0, -1.1), "pan": Vector2(0.42, -1.1), "burgers": Vector2(1.0, -1.1), "tea": Vector2(-1.5, -1.1), "fire": Vector2(0.0, -4.45), "stream": Vector2(0.4, -17.7)}
	for t in tables.slice(1):
		at[t.spot] = Places.stand(t.spot)
	for g: String in Places.GROUND:
		at[g] = Places.GROUND[g].cook
	for w: Array in [["pot", "fire", 4.0], ["end_right", "cutting", 9.5], ["cutting", "fire", 5.5], ["end_right", "fire", 6.0], ["back_right", "fire", 5.5], ["back_left", "fire", 5.5], ["stoves", "fire", 7.2], ["stoves", "pot", 9.5], ["end_left", "fire", 6.5], ["end_left", "tannour", 3.0], ["end_left", "oven", 4.5],
			["oven", "split_wood", 3.5], ["fire", "manqal", 9.5], ["fire", "big_pot", 10.5], ["fire", "trough", 7.0], ["block", "manqal", 12.0], ["end_right", "spit", 9.0], ["fire", "spit", 10.0], ["fire", "chopping", 13.0], ["pot", "stream", 20.0]]:
		var m := _way(at[w[0]], at[w[1]], step)
		_says(m < w[2], "%s to %s: %.1f m, %.1f s on the screen, %.1f s in VR" % [w[0], w[1], m, m / Stride.RUN, m / 1.7])
	# "i dont want to leave the cart and go to another station then i have to go around": from every place at the counter a straight line ends where you work
	for x: float in [-1.4, -0.7, 0.0, 0.5, 1.1]:
		for t in tables.slice(1):
			var from := Vector2(x, -0.75)
			var m := _way(from, Places.stand(t.spot), step)
			_says(m < from.distance_to(Places.stand(t.spot)) * 1.15 + 0.1 and m < 10.5, "from the counter at x %.1f straight to %s: %.1f m, as the crow flies %.1f" % [x, t.spot, m, from.distance_to(Places.stand(t.spot))])
	# what the cook sees: from every place at the counter to every seat and the fire
	var hides := {}
	for x: float in [-1.4, -0.7, 0.0, 0.5, 1.1]:
		var eye := Vector2(x, -0.70)
		var there: Array = Clearing.camp().seats.map(func(s: Dictionary) -> Vector2: return Vector2(s.at[0], s.at[2])) + [Vector2(0, 5.2), Vector2(0.4, 12.5)]
		for q: Vector2 in there:
			for i in range(10, 98):
				var p := eye.lerp(q, i / 100.0)
				for g: String in Places.GROUND:
					if not Places.GROUND[g].has("low") and Places.gap(g, p) <= 0.12:
						hides["%s from x %.1f" % [g, x]] = true
	_says(hides.is_empty(), "nothing hides the fire, the travelers or the road from the counter: %s" % ", ".join(hides.keys()))
	print("PLACES: %s" % ("all good" if bad == 0 else "%d WRONG" % bad))
	get_tree().quit(1 if bad else 0)


## the shortest walk, on a grid of 10 cm
func _way(a: Vector2, b: Vector2, step: Callable) -> float:
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(-120, -190, 240, 330)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for x in range(-120, 120):
		for z in range(-190, 140):
			if not _free(Vector2i(x, z), step):
				grid.set_point_solid(Vector2i(x, z))
	var line := grid.get_point_path(_near(grid, a), _near(grid, b))
	var m := 0.0
	for i in line.size() - 1:
		m += line[i].distance_to(line[i + 1])
	return m * 0.1 if line.size() else INF


var _known := {}


func _free(k: Vector2i, step: Callable) -> bool:
	if not _known.has(k):
		_known[k] = step.call(Vector2(k) * 0.1)
	return _known[k]


func _near(grid: AStarGrid2D, p: Vector2) -> Vector2i:
	var k := Vector2i((p * 10.0).round())
	var best := k
	var near := INF
	for x in range(-5, 6):
		for z in range(-5, 6):
			var n := k + Vector2i(x, z)
			if grid.is_in_boundsv(n) and not grid.is_point_solid(n) and Vector2(x, z).length() < near:
				near = Vector2(x, z).length()
				best = n
	return best
