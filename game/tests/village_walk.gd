extends Node3D
## Walks from the cart to the village by numbers, by the same rules a cook's feet follow, and says how long it takes. Then looks whether feet stand
## on what one sees, and whether a head has room everywhere.
##   godot --headless res://tests/village_walk.tscn [-- OUT.json]

const E := 0.2
var bad := 0
var seen := {}                                                # square -> how many 4 cm steps to it
var from := {}
var ways := {}


func _says(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok   " if ok else "BAD  ", what)


func _free(q: Vector2) -> bool:
	if absf(q.x) < 1.72 + 0.3 and absf(q.y) < 0.74 + 0.3:
		return false
	if VillageLand.has(q) and Clearing.water_at(q) > -INF:       # a cook may wade through the brook, but the way asked for here is the dry one
		return false
	return Clearing.room_for(q, Clearing.ground_for(q, Clearing.high(q)), true).distance_to(q) < 0.03


func _ready() -> void:
	var place := Clearing.new()
	add_child(place)
	var start := Vector2i(0, -7)
	seen[start] = 0
	var shut := {}
	var rows := [[start]]
	var row := 0
	while row < rows.size():
		for k: Vector2i in rows[row]:
			if seen[k] < row:
				continue
			for x in range(-1, 2):
				for y in range(-1, 2):
					var n := k + Vector2i(x, y)
					var long: int = row + (7 if x and y else 5)
					if n == k or shut.has(n) or seen.get(n, 1 << 30) <= long or n.x < -15 or n.y < -15:
						continue
					if not seen.has(n) and not _free(Vector2(n) * E):
						shut[n] = true
						continue
					seen[n] = long
					from[n] = k
					while rows.size() <= long:
						rows.append([])
					rows[long].append(n)
		row += 1
	var v := VillageLand.info()
	var goals := {gate = [Vector2(v.gate[0], v.gate[2]), 0.3]}
	for g: String in v.marks:                                 # the bridge, the oven, the bench on the hill, the end of the road
		goals[g] = [Vector2(v.marks[g][0], v.marks[g][2]), v.marks[g][3]]
	for h: Dictionary in v.houses:
		var t := Transform3D(Basis(Vector3.UP, deg_to_rad(h.turn)), Vector3(h.at[0], h.at[1], h.at[2]))
		var p := func(x: float, z: float) -> Vector2: return Vector2((t * Vector3(x, 0, z)).x, (t * Vector3(x, 0, z)).z)
		if h.get("shop", false):
			for o: Dictionary in h.openings:
				if o.kind in ["door", "gate"]:
					goals[h.name + " in the door"] = [p.call((o.from + o.to) * 0.5, h.inside[1] * 0.5 + h.wall * 0.5), 0.25]
				elif o.kind == "hatch":
					goals[h.name + " at the hatch"] = [p.call((o.from + o.to) * 0.5, h.inside[1] * 0.5 + h.wall + 0.7), 0.5]
			var a := deg_to_rad(h.keeper[2])
			goals[h.name + " at the counter"] = [p.call(h.keeper[0] + sin(a) * 1.8, h.keeper[1] + cos(a) * 1.8), 0.4]
		elif v.doors.has(h.name):
			var d: Dictionary = v.doors[h.name]
			goals[h.name + "'s door"] = [Vector2(d.at[0], d.at[2]) + Vector2(sin(d.face), cos(d.face)) * 0.2, 0.5]
		elif h.name == "hay":                                 # among the hens, and up the steps cut into the hay
			goals["hay barn"] = [p.call(3.6, 1.2), 0.5]
			goals["up in the hay"] = [p.call(-5.1, 0.0), 0.5]
	for s: Dictionary in v.seats:
		goals["seat at %.0f %.0f" % [s.at[0], s.at[2]]] = [Vector2(s.at[0], s.at[2]), 0.9]
	var told := {}
	for g: String in goals:
		var k := _nearest(goals[g][0], goals[g][1])
		_says(k.x < 1 << 20, "%s: %s" % [g, "%.0f m, %.1f s running, %.1f s sprinting" % _run(k, told, g) if k.x < 1 << 20 else "no way there"])
	var off := 0
	for k: Vector2i in seen:
		if VillageLand.has(Vector2(k) * E):
			off += 1
	_says(off > 15000, "%.0f square metres of the village can be walked" % (off * E * E))
	await get_tree().physics_frame
	await get_tree().physics_frame
	_feet_and_heads()
	var a := OS.get_cmdline_user_args()
	if a.size():
		FileAccess.open(a[0], FileAccess.WRITE).store_string(JSON.stringify({told = told, ways = ways}))
	print("all good" if bad == 0 else "%d BAD" % bad)
	get_tree().quit(mini(bad, 1))


func _nearest(q: Vector2, near: float) -> Vector2i:
	var best := Vector2i(1 << 21, 0)
	var least := INF
	var wide := ceili(near / E) + 1
	var m := Vector2i((q / E).round())
	for x in range(-wide, wide + 1):
		for y in range(-wide, wide + 1):
			var n := m + Vector2i(x, y)
			if seen.has(n) and (Vector2(n) * E).distance_to(q) <= near + 0.05 and seen[n] < least:
				least = seen[n]
				best = n
	return best


## runs along the way that was found, as a cook does: metres, seconds running, seconds sprinting
func _run(k: Vector2i, told: Dictionary, g: String) -> Array:
	var way := PackedVector2Array([Vector2(k) * E])
	while from.has(k):
		k = from[k]
		way.append(Vector2(k) * E)
	way.reverse()
	var out := []
	var long := 0.0
	for speed: float in [3.9, 5.6]:
		var q := way[0]
		var feet := Clearing.high(q)
		var i := 0
		var secs := 0.0
		long = 0.0
		while i < way.size() - 1 and secs < 120.0:
			while i < way.size() - 1 and q.distance_to(way[i]) < 0.35:      # looks a little ahead and so cuts the corners
				i += 1
			var to := q.move_toward(way[i], speed * Clearing.pace(q) / 60.0)
			var n := Clearing.room_for(to, feet, true)
			long += n.distance_to(q)
			q = n
			feet = lerpf(feet, Clearing.ground_for(q, feet), 1.0 - exp(-22.0 / 60.0))
			secs += 1.0 / 60.0
		out.append(secs)
		if secs >= 120.0:
			_says(false, "%s: stuck at %s on the way to %s, feet at %.2f, ground %.2f, room %.2f" % [g, q, way[i], feet, Clearing.high(q), Clearing.room_at(q)])
	told[g] = [long, out[0], out[1]]
	ways[g] = Array(way).map(func(p: Vector2) -> Array: return [snappedf(p.x, 0.01), snappedf(p.y, 0.01)])
	return told[g]


## in a house with an upper floor and stairs this question is one for its own test (village/keeper/tests/walk.tscn)
func _two_floors(p: Vector2) -> bool:
	for u: Array in VillageLand._storeys:
		var q: Vector3 = u[0] * Vector3(p.x, 0.0, p.y)
		if q.x > u[2].inside[0] - 0.5 and q.x < u[2].inside[2] + 0.5 and q.z > u[2].inside[1] - 0.5 and q.z < u[2].inside[3] + 0.5:
			return true
	return false


## from every square metre a ray down and a ray up: the ground lies where the numbers say it does, and no head is in a roof
func _feet_and_heads() -> void:
	var space := get_world_3d().direct_space_state
	var n := 0
	var wrong := []
	var hit := []
	for k: Vector2i in seen:
		if k.x % 2 or k.y % 2:
			continue
		var q := Vector2(k) * E
		if not VillageLand.has(q) or VillageLand.ahead(q) < 7.0:
			continue
		var y := Clearing.ground_for(q, Clearing.high(q))
		n += 1
		var up := PhysicsRayQueryParameters3D.create(Vector3(q.x, y + 1.0, q.y), Vector3(q.x, y + 1.72, q.y), 1)
		up.hit_back_faces = true
		up.hit_from_inside = false
		if not space.intersect_ray(up).is_empty() and not _two_floors(q):
			hit.append(q)
		if Clearing.water_at(q) > -INF or Clearing.pace(q) < 0.999:             # over a low wall there is a soft way up that one does not see
			continue
		var gap := 9.0
		for o: Vector2 in [Vector2.ZERO, Vector2(0.05, 0.03), Vector2(-0.04, 0.05)]:      # one of three: between two boards is a gap
			var down := PhysicsRayQueryParameters3D.create(Vector3(q.x + o.x, y + 1.0, q.y + o.y), Vector3(q.x + o.x, y - 1.5, q.y + o.y), 1)
			var at := space.intersect_ray(down)
			if not at.is_empty() and absf(y - at.position.y) < absf(gap):
				gap = y - at.position.y
		if absf(gap) > 0.17:
			wrong.append([q, snappedf(gap, 0.01)])
	wrong.sort_custom(func(a: Array, b: Array) -> bool: return absf(a[1]) > absf(b[1]))
	_says(wrong.size() < n * 0.01, "feet stand on what one sees: %d of %d places are more than 17 cm off %s" % [wrong.size(), n, wrong.slice(0, 14)])
	_says(hit.size() < n * 0.0002, "a head has room: %d of %d places have something between 1.0 and 1.72 m %s" % [hit.size(), n, hit.slice(0, 60)])
