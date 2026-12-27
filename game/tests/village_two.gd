extends "res://market/tests/friends_play.gd"
## One of the two cooks in the check village_two.sh. More commands than in market/tests/friends_play.gd:
##   ways FILE        what tests/village_walk.tscn has found: the way to every door and counter, from the cart
##   run GOAL         runs there on its own feet, from the nearest point of that way. run back GOAL: the other way round
##   stall NAME       from now on "need" and "aim" mean this shop, the real one             stand WHERE    in the shop, where a hand gets at what "aim" means next
##   who PEER         how the friend is drawn here
## Twenty times a second it writes down where it believes both cooks and the gate to be, with this machine's clock: TRACK time peer x z feet gate

var _ways := {}
var _name := ""
var _next := 0.0
var _track: FileAccess


func _stall() -> Stall:
	var m: Market = main.kitchen.get_node("Market")
	return m.stalls.get(_name) if _name else super()


func _process(dt: float) -> void:
	super(dt)
	_next -= dt
	if _next > 0.0 or main.kitchen == null or main.kitchen.cooks.size() < 2:
		return
	_next = 0.05
	if _track == null:
		_track = FileAccess.open(out.path_join("track.txt"), FileAccess.WRITE)
	for c: Cook in main.kitchen.cooks.values():
		_track.store_line("%.3f %d %d %.3f %.3f %.3f %.3f %d" % [Time.get_unix_time_from_system(), c.peer, int(c.local), c.place.x, c.place.y, c.head.y, _east().open, int(c.is_visible_in_tree())])
	_track.flush()


func _east() -> Gate:
	return (main.find_children("*", "Clearing", true, false)[0] as Clearing).gates.East


func _do(line: String) -> void:
	var w := line.split(" ", false)
	var k := main.kitchen
	var c := k.my_cook() if k else null
	match w[0] if w else "":
		"ways":
			_ways = JSON.parse_string(FileAccess.get_file_as_string(w[1])).ways
		"stall":
			_name = w[1]
		"run":
			var back := w[1] == "back"
			var way := []
			for p: Array in _ways[" ".join(w.slice(2 if back else 1))]:
				way.append(Vector2(p[0], p[1]))
			if back:                                             # home is the free ground before the camp: at the fire guests stand in the way
				way.reverse()
				while way[-1].y < 9.0:
					way.pop_back()
			if not back:                                          # between the counter and the road stand stations and guests: from the free ground before the camp
				while way[0].y < 9.0:
					way.pop_front()
				if c.place.distance_to(way[0]) > 6.0:
					await super("go %f %f" % [way[0].x + float(c.seat) * 0.9, way[0].y])
			var near := 0
			for i in way.size():
				if c.place.distance_to(way[i]) < c.place.distance_to(way[near]):
					near = i
			var from := Time.get_ticks_msec()
			while near < way.size() - 1 and Time.get_ticks_msec() - from < 75000:
				while near < way.size() - 1 and c.place.distance_to(way[near]) < 0.5:
					near += 1
				var d: Vector2 = way[near] - c.place
				c.yaw = atan2(-d.x, -d.y)
				k.flat.walk = Vector2(0, -1)
				await get_tree().process_frame
			k.flat.walk = Vector2.ZERO
			print("RUN %s: %.1f s, %.2f m from the goal" % [" ".join(w.slice(1)), (Time.get_ticks_msec() - from) / 1000.0, c.place.distance_to(way[-1])])
		"stand":                                                # the first place round about from which the hand would get at it
			var s := _stall()
			var p := _place(w)
			for ring: float in [0.75, 0.95, 1.15, 1.4]:
				for i in 16:
					var q := Vector2(p.x, p.z) + Vector2.from_angle(TAU * i / 16.0) * ring
					if Clearing.room_for(q, Clearing.high(q), true).distance_to(q) > 0.03 or q.distance_to(s.centre) > minf(s.wide, Vector2(p.x, p.z).distance_to(s.centre) + 0.3):
						continue
					c.place = q
					await _look(_place.bind(w), 0.15)
					await get_tree().create_timer(0.15).timeout
					var on := k.flat.over
					if w[1] == "ware" and on and on.kind == w[2] or w[1] == "tray" and k.flat._hit and s.over_tray(k.flat._hit.position) or w[1] == "purse" and k.flat.job == "pay":
						print("STAND %s at %s" % [" ".join(w.slice(1)), q.snappedf(0.01)])
						return
			print("NEVER SEEN: no place for ", line)
		"who":
			for o: Cook in k.cooks.values():
				if not o.local:
					print("WHO at %s, head %.2f over the ground, body %s, seen %s" % [o.place.snappedf(0.01), o.head.y - Clearing.high(o.place), o.runner.get_class() if o.runner else o.body, o.is_visible_in_tree()])
		_:
			await super(line)
