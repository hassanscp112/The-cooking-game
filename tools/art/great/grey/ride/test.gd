extends Node
## Trying it out without hands. After `-- test`:
##   road fast|slow [back]   rides the whole road by the same keys a player has
##   spots              200 places on foot, 80 on the horse: does anybody fall through, hang, stand in a tree or in a wall?
##   pops DIR X Z YAW    what changes in a still picture while the land is drawn for somebody galloping by, two pictures 1/60 s apart each time: see tools/world_test/pops.py
##   keys               every key once, and riding over each edge of the land
##   memory N           N jumps and short gallops: does anything grow? What the whole program holds is seen from outside (ps)
##   film DIR FROM TO    the film of one minute, pictures FROM to TO of it (30 a second), so that several can be taken at once
##   shot FILE.json     pictures: [{file, at: [x, z], yaw, pitch, high (over the ground), hour, trees, foot (walk, no horse), size}]
var main: Node
var args: PackedStringArray


func _ready() -> void:
	match args[0]:
		"shot": _shots.call_deferred()
		_: call_deferred(args[0])


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shots() -> void:
	main.auto = func() -> Array: return [Vector2.ZERO, false]
	main.set_process(false)
	for s: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(args[1])):
		if s.has("place"):
			main.jump(int(s.place), false)
		else:
			main.mount.stands(Vector2(s.at[0], s.at[1]), deg_to_rad(s.get("yaw", 0.0)))
			main.me = main.mount.at
			main._settle(main.me)
			main.horse.stand_at(main._here(main.me, 0.0), main.mount.yaw)
		main.yaw = main.mount.yaw + deg_to_rad(s.get("look", 0.0))
		main.pitch = deg_to_rad(s.get("pitch", -3.0))
		main.hour_to = int(s.get("hour", 1))
		main.trees = s.get("trees", true)
		main.view.still = true
		main._say.visible = false
		main.map.visible = s.get("map", 0) > 0                     # 1: the small map, 2: the big one
		main.map.big = s.get("map", 0) > 1
		main.horse.visible = not s.has("high")
		if s.has("foot"):                                        # beside the horse: how far back, how far to its right
			var b := Basis(Vector3.UP, main.mount.yaw)
			var q: Vector3 = b * Vector3(s.foot[1], 0, s.foot[0])
			main.riding = false
			main.me += Vector2(q.x, q.z)
			main.feet = main.land.floor_at(main.me.x, main.me.y)
		else:
			main.riding = true
		for k in 3:
			main._light(1.0)
			main.horse.frame(0.016)
			main._look(1.0)
			if s.has("high"):
				main.cam.position.y = main.land.height(main.me.x, main.me.y) + s.high
				if s.has("up"):
					main.cam.rotation.x = deg_to_rad(s.pitch)
				main.view.show_from(main.cam.position)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		main.get_viewport().get_texture().get_image().save_png(s.file)
		print("SHOT ", s.file, " ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " faces ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " draws")
	get_tree().quit()




func _road_at(k: int) -> Vector2:
	var r: Array = main.land.info.road[clampi(k, 0, main.land.info.road.size() - 1)]
	return Vector2(r[0], r[1])


func road() -> void:
	var fast: bool = args[1] == "fast"
	var back := args.size() > 2
	var n: int = main.land.info.road.size()
	var s := {k = n - 1 if back else 0, t = 0.0, off = 0.0, slow = 0.0, least = INF, steep = 0.0, deck = 0.0, hang = 0.0, at_camp = 0.0}
	var way := -1 if back else 1
	main.mount.stands(_road_at(s.k), main._to(_road_at(s.k), _road_at(s.k + 4 * way)))
	main.me = main.mount.at
	main.horse.stand_at(main._here(main.me, 0.0), main.mount.yaw)
	main.ridden = 0.0
	var stood := []
	main.auto = func() -> Array:
		while _road_at(s.k).distance_to(main.me) < 5.0 and s.k > 0 - int(not back) and s.k < n - int(not back):
			s.k += way
		var d := angle_difference(main.mount.yaw, main._to(main.me, _road_at(s.k)))
		var near_bridge := false                                 # who gallops lets go of Shift before a bridge
		for b: Dictionary in main.land.info.bridges:
			near_bridge = near_bridge or s.k > b.a - 30 and s.k < b.b + 30
		return [Vector2(clampf(-d * 2.5, -1, 1), -1), fast and not near_bridge and absf(d) < 0.35]
	var was := Vector2.ZERO
	while s.t < 1500.0 and main.me.distance_to(_road_at(0 if back else n - 1)) > 6.0:
		await get_tree().process_frame
		var dt := 1.0 / 30.0
		s.t += dt
		var m: RefCounted = main.mount
		if s.t > 2.0 and m.v < 1.0:
			s.slow += dt
			if stood.is_empty() or stood[-1].distance_to(m.at) > 4.0:
				stood.append(m.at)
		var near := INF
		for j in range(maxi(0, s.k - 12), mini(n, s.k + 12)):
			near = minf(near, _road_at(j).distance_to(m.at))
		s.off = maxf(s.off, near)
		if s.at_camp == 0.0 and m.at.distance_to(_road_at(int(main.land.info.at_camp))) < 4.0:
			s.at_camp = s.t
		s.least = minf(s.least, m.room(m.at))
		s.steep = maxf(s.steep, absf(m._rise(m.at, m.ahead())))
		s.hang = maxf(s.hang, absf(main.horse.position.y - main.land.floor_at(m.at.x, m.at.y)))
		if s.slow > 30.0:
			break
	print("ROAD ", args, " took %d:%02d, at the camp after %d:%02d, arrived %s; furthest from the middle of the road %.1f m, least room %.2f m, steepest %.2f, hung %.3f, stood still %.1f s at %s" % [int(s.t) / 60, int(s.t) % 60, int(s.at_camp) / 60, int(s.at_camp) % 60, main.me.distance_to(_road_at(0 if back else n - 1)) <= 6.0, s.off, s.least, s.steep, s.hang, s.slow, stood])
	get_tree().quit()


func spots() -> void:
	var l := RandomNumberGenerator.new()
	l.seed = 4
	var keys := [Vector2.ZERO, false]
	main.auto = func() -> Array: return keys
	var bad := 0
	var walked := 0.0
	for k in 280:
		var p := Vector2.ZERO
		while true:
			p = Vector2(l.randf_range(0, 6656), l.randf_range(0, 6656))
			main.mount.at = p
			main.mount._asked = Vector2.INF
			if main.land.deep(p.x, p.y) == 0.0 and main.mount.room(p) > 0.9:
				break
		var rides := k >= 200
		main.mount.stands(p, l.randf_range(-PI, PI))
		main.riding = rides
		main.me = p
		main.feet = main.land.floor_at(p.x, p.y)
		main.yaw = main.mount.yaw
		if not rides:
			main.mount.at = p + Vector2(0, 30)
		main.horse.stand_at(main._here(main.mount.at, 0.0), main.mount.yaw)
		var from := p
		var worst := 0.0
		var least := INF
		var deep := 0.0
		for f in 120 if not rides else 150:
			keys[0] = Vector2(0.0 if f % 50 < 30 else (1.0 if k % 2 else -1.0), -1)
			keys[1] = k % 3 != 0
			await get_tree().process_frame
			if f < 2:
				continue
			var g: float = main.land.floor_at(main.me.x, main.me.y)
			var eye: float = main.cam.position.y - g
			worst = maxf(worst, absf(main.feet - g))
			if eye < 1.0 or eye > 3.1:
				worst = maxf(worst, 9.0 + eye)
			var r := INF
			main.mount._asked = Vector2.INF
			var h: Vector2 = main.mount.at
			main.mount.at = main.me
			r = main.mount.room(main.me)
			main.mount.at = h
			main.mount._asked = Vector2.INF
			least = minf(least, r)
			deep = maxf(deep, main.land.deep(main.me.x, main.me.y))
		walked += from.distance_to(main.me)
		if worst > 0.36 or least < (0.35 if rides else 0.1) or deep > 1.3 or from.distance_to(main.me) < 1.0:
			bad += 1
			print("SPOT %d %s at %s: off the ground %.2f, least room %.2f, water %.2f, came %.1f m" % [k, "rides" if rides else "walks", p, worst, least, deep, from.distance_to(main.me)])
	print("SPOTS 280, bad ", bad, ", came on average %.1f m" % (walked / 280.0))
	get_tree().quit()


func pops() -> void:
	main.set_process(false)
	main._say.visible = false
	main._line.visible = false
	main._count.visible = false
	main.map.visible = false
	main.horse.visible = false
	main.screen.look = 0
	main.screen._strong = false
	main.screen._fit()
	var at := Vector2(float(args[2]), float(args[3]))
	main._settle(at)
	var high: float = main.land.height(at.x, at.y) + 2.2
	main._light(1.0)
	main.cam.position = main._here(at, high)
	main.cam.rotation = Vector3(-0.02, deg_to_rad(float(args[4])), 0)
	var ahead: Vector3 = -main.cam.global_basis.z
	ahead.y = 0.0
	for k in 16:
		for h in 2:
			main.view.still = true
			main.view.show_from(main.cam.position + ahead * (k * 6.3 - 50.0 + h * 0.175))
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			main.screen.view.get_texture().get_image().save_png("%s/%03d%s.png" % [args[1], k, "ab"[h]])
	get_tree().quit()


## what the film shows: [seconds, what happens]
const FILM := [[9.0, "camp"], [9.0, "gallop"], [9.0, "bridge"], [8.0, "village"], [9.0, "hill"], [8.0, "north"], [8.0, "bare"]]



## The same six places again and again: after the first round nothing may grow any more
func memory() -> void:
	var s := {t = 0}
	main.auto = func() -> Array: return [Vector2(0.25 * sin(s.t * 0.05), -1.0), true]
	for n in int(args[1]):
		main.jump(n % 6, false)
		for k in (12 if DisplayServer.get_name() == "headless" else 3):
			s.t += 1
			await get_tree().process_frame
		if n % 6 == 5:
			print("MEMORY round %d: %d things, %d nodes, %d left over, %d resources, own %.1f MB, pictures %.1f MB, shapes %.1f MB" % [n / 6 + 1, Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), OS.get_static_memory_usage() / 1048576.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0])
	get_tree().quit()


func _starts(k: int) -> void:
	main.mount.stands(_road_at(k), main._to(_road_at(k), _road_at(k + 5)))
	main.me = main.mount.at
	main._settle(main.me)
	main.horse.stand_at(main._here(main.me, 0.0), main.mount.yaw)
	main.yaw = main.mount.yaw
	main.pitch = -0.05


func film() -> void:
	var lo := int(args[2])
	var hi := int(args[3])
	var s := {k = 0, fast = false, go = true, goal = 1000000}
	main._said = 0.0
	main._count.visible = false                             # it would say how fast the film is, not the game
	main.auto = func() -> Array:
		if not s.go:
			return [Vector2.ZERO, false]
		while _road_at(s.k).distance_to(main.me) < (8.0 if s.fast else 5.0) and s.k < main.land.info.road.size() - 1:
			s.k += 1
		var d := angle_difference(main.mount.yaw, main._to(main.me, _road_at(s.k)))
		return [Vector2(clampf(-d * 2.5, -1, 1), -1 if s.k < s.goal else 0), s.fast]
	var n := 0
	for part: Array in FILM:
		var long := int(part[0] * 30.0)
		if n + long <= lo or n >= hi:
			n += long
			continue
		s.go = true
		s.fast = false
		main.hour_to = 1
		main.trees = true
		main.gone = 0.0
		main.ridden = 0.0
		var at_camp: int = main.land.info.at_camp
		match part[1]:
			"camp":
				s.k = at_camp - 42
				main.last = "Camp"
			"gallop":
				s.k = at_camp + 700
				s.fast = true
				main.last = "Camp"
			"bridge":
				s.k = int(main.land.info.bridges[3].a) - 24
				main.last = "Camp"
			"village":
				s.k = 1
				main.last = "Village"
			"hill", "north", "bare":
				s.go = false
				main.jump({"hill": 2, "north": 4, "bare": 2}[part[1]], false)
				main.hour_to = 0 if part[1] == "north" else 1
		if s.go:
			_starts(s.k)
		main._light(1.0)
		main._said = 0.0
		main.view.still = true
		var y: float = main.yaw
		for f in long:
			var u := f / float(long)
			if not s.go:
				main.yaw = y + lerpf(0.55, -0.55, smoothstep(0.0, 1.0, u)) * (1.0 if part[1] != "north" else 0.6)
			if part[1] == "camp" and f == 150:
				main.hour_to = 2
			if part[1] == "bare" and f == 70:
				main.trees = false
			if part[1] == "bare" and f == 180:
				main.trees = true
			var wanted: bool = n >= lo and n < hi
			RenderingServer.render_loop_enabled = wanted             # needs --fixed-fps
			if wanted:
				await RenderingServer.frame_post_draw
				main.get_viewport().get_texture().get_image().save_jpg("%s/%05d.jpg" % [args[1], n], 0.95)
			else:
				await get_tree().process_frame
			n += 1
	get_tree().quit()


func _key(k: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k as Key
	e.keycode = k as Key
	e.pressed = down
	Input.parse_input_event(e)


func _hits(k: int) -> void:
	_key(k, true)
	await _frames(2)
	_key(k, false)
	await _frames(2)


## every key a player has, in the order of a short visit
func keys() -> void:
	await _frames(5)
	for n in 6:
		await _hits(KEY_1 + n)
		print("KEY ", n + 1, " -> ", main.last, " ", main.me, " off it %.1f m" % main.me.distance_to(main.places[n][0]))
	await _hits(KEY_1)
	_key(KEY_W, true)
	await _frames(90)
	print("KEY W 3 s: %.1f m, %.1f m/s" % [main.ridden, main.mount.v])
	_key(KEY_SHIFT, true)
	await _frames(60)
	print("KEY Shift 2 s: %.1f m, %.1f m/s" % [main.ridden, main.mount.v])
	_key(KEY_SHIFT, false)
	_key(KEY_W, false)
	await _hits(KEY_E)
	await _frames(90)
	print("KEY E: riding ", main.riding, ", from the horse %.1f m" % main.me.distance_to(main.mount.at))
	_key(KEY_S, true)
	await _frames(60)
	_key(KEY_S, false)
	print("KEY S on foot 2 s: from the horse %.1f m" % main.me.distance_to(main.mount.at))
	await _hits(KEY_E)
	print("KEY E far away: riding ", main.riding, ", horse now %.1f m off: " % main.me.distance_to(main.mount.at), main._say.text)
	await _hits(KEY_E)
	await _frames(45)
	print("KEY E: riding ", main.riding, ", up ", main.mounting)
	for k in 3:
		await _hits(KEY_L)
		print("KEY L -> ", main._say.text)
	await _hits(KEY_T)
	await _frames(40)
	print("KEY T -> trees ", main._cull)
	await _hits(KEY_T)
	for k in 3:
		await _hits(KEY_P)
		print("KEY P -> ", main._say.text)
	# over the edge: west from the village
	for d: Array in [[Vector2(40, 2000), PI / 2], [Vector2(40, 3328), PI / 2], [Vector2(6610, 2804), -PI / 2], [Vector2(860, 40), 0.0], [Vector2(2160, 6610), PI]]:
		d[0] = main._free_spot(d[0])
		main.mount.stands(d[0], d[1])
		main.me = d[0]
		_key(KEY_W, true)
		_key(KEY_SHIFT, true)
		var most := 0.0
		var said := ""
		for f in 2400:
			if main._said > 0.0 and "ends" in main._say.text:
				said = main._say.text
			await get_tree().process_frame
			most = maxf(most, maxf(maxf(-main.me.x, main.me.x - 6656.0), maxf(-main.me.y, main.me.y - 6656.0)))
		print("EDGE from ", d[0], ": at most %.0f m over it, after 80 s at " % most, main.me, " ", said)
	_key(KEY_W, false)
	print("FILE ", main.land != null)
	get_tree().quit()


## straight through the wood with W alone, 40 s each time: how often does the horse come to a stop?
func wood() -> void:
	var l := RandomNumberGenerator.new()
	l.seed = int(args[2]) if args.size() > 2 else 9
	var rides := int(args[3]) if args.size() > 3 else 40
	var fast := args.size() > 1 and args[1] == "fast"
	main.auto = func() -> Array: return [Vector2(0, -1), fast]
	var stops := []
	var far := 0.0
	for k in rides:
		var p := Vector2.ZERO
		while p == Vector2.ZERO or main.land.deep(p.x, p.y) > 0.0 or not main._wooded(p):
			p = Vector2(l.randf_range(400, 6200), l.randf_range(400, 6200))
		p = main._free_spot(p)
		main.mount.stands(p, l.randf_range(-PI, PI))
		main.me = p
		var still := 0.0
		var top := 0.0
		var was := 0.0
		for f in 1200:
			await get_tree().process_frame
			var mm: RefCounted = main.mount
			top = maxf(top * 0.985, mm.v)
			if f > 60 and mm.v < 1.0 and was >= 1.0:
				print("HALT ride %d t %.1f top %.1f from %.1f rise %.2f room %.2f means %.2f turning %.2f" % [k, f / 30.0, top, was, mm._rise(mm.at, mm.ahead()), mm.room(mm.at + mm.ahead() * 1.4), angle_difference(mm.yaw, mm.means), mm.turning])
			was = mm.v
			if f > 60 and main.mount.v < 0.3:
				still += 1.0 / 30.0
		far += p.distance_to(main.me)
		if still > 1.0:
			var m: RefCounted = main.mount
			var d: Vector2 = m.at + m.ahead() * 1.4
			stops.append("%s %.0fs water %.1f rise %.2f room %.2f" % [main.me.round(), still, main.land.deep(d.x, d.y), m._rise(m.at, m.ahead()), m.room(d)])
	print("WOOD %d rides of 40 s, came %.0f m on average, stopped %d: " % [rides, far / rides, stops.size()], "\n  ".join(stops))
	get_tree().quit()
