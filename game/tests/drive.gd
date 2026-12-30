extends "res://tests/travel.gd"
## The horse and the cart by the walking keys, over the land that is there. Says what is wrong:
##   godot --headless --fixed-fps 60 res://tests/drive.tscn -- keys journey       what each key does
##   ... -- about journey      drives about by chance for some minutes: through nothing, and never hangs
## and films, one shot for each word: ride out ... (film before them)

var jolt := 0.0
var _worst := ""
var tight_ := INF


func check_all() -> void:
	pass


func call_words(words: Array) -> void:
	for w: String in words:
		await call(w)


func _ready() -> void:
	var words := Array(OS.get_cmdline_user_args())
	RenderingServer.render_loop_enabled = false
	get_tree().root.add_child.call_deferred(main)
	await frames(6)
	Saved.dir = "user://test_%d/" % OS.get_process_id()
	Saved.everything = false
	Saved.journey = true
	main.start()
	main.kitchen.get_node("Evening").begin()
	main.kitchen.get_node("Guests").coming = false
	main.hud.visible = false
	k = main.kitchen
	c = k.my_cook()
	f = k.flat
	main.mouse.set_process(false)
	await frames(30)
	t = k.get_node("Travel")
	(k.get_node("Journey") as Journey).fire.unpack({stones = 2, kindled = true, burns = true, poles = 1.0})
	await frames(10)
	hour(16.0)
	words.erase("journey")
	words.erase("film")
	await call_words(words)
	print("DRIVE %d wrong" % bad)
	get_tree().quit(1 if bad else 0)


## the keys: x right, y -1 forward, and the one for galloping. Watches the ride meanwhile
func keys(x: float, y: float, s: float, fast := false) -> void:
	f.walk = Vector2(x, y)
	f.sprint = fast
	for i in int(s * fps()):
		await get_tree().process_frame
		_mind()
	f.walk = Vector2.ZERO
	f.sprint = false


var _seat_was: Array[Vector3] = []


func _mind() -> void:
	tight_ = minf(tight_, minf(Coachman.land(t.way.at(t.s + Travel.HORSE)), Coachman.land(t.way.at(t.s))))
	_seat_was.append(t.seat_at(0).origin)
	if _seat_was.size() > 12:
		_seat_was.pop_front()
		var a := (_seat_was[11] - 2.0 * _seat_was[6] + _seat_was[1]) / pow(5.0 * get_process_delta_time(), 2.0)
		if absf(a.y) > jolt:
			jolt = absf(a.y)
			_worst = what()


func ready_cart(at := Travel.START) -> void:
	_packed(at)
	await _on_seat(0)


## stands on the lane before the village, or wherever
func at_place(from: Vector2, to: Vector2) -> void:
	_packed(40.0)
	t.way = TravelWay.straight(from, to, 38.0, Travel.HORSE + 3.0, 40.0)
	t.coach.way = null
	t._changed()
	t._harness(true)                                          # its feet are there, too
	t.harness.jump()
	await _on_seat(0)


func what() -> String:
	return "s %.1f v %.2f gait %d at %s free %.1f" % [t.s, t.v, t.gait, Vector2(t._pose.origin.x, t._pose.origin.z).snapped(Vector2.ONE * 0.1), t.coach.free]


func start() -> void:
	await ready_cart()
	await secs(1.0)
	check("it stands without a key", t.v == 0.0 and t.home(), what())
	await keys(0, -1, 3.0)
	check("forward: it trots", t.v > 3.0, what())
	await keys(0.6, -1, 3.0)
	print(what())
	await keys(0, 0, 3.0)
	check("without a key it comes to a stand", t.v == 0.0 and t.gait == 0, what())
	var was := t.s
	await keys(0, 1, 2.0)
	check("back: in its own track", t.s < was - 1.0 and t.v < 0.0, [was, what()])
	await keys(0, 0, 1.6)
	check("and stands again", t.v == 0.0, what())
	await keys(-1, 0, 3.0)
	check("left alone: a slow turn", t.v > 0.8 and t.v < 2.0, what())
	f.hop = true
	await frames(2)
	f.hop = false
	await secs(2.0)
	check("a jump gets one down, and then it stands", not t.seats.has(1) and t.v == 0.0, what())
	print("tightest %.2f jolt %.1f" % [tight_, jolt])


## Somebody at a keyboard who wants to go along these places: left, right or nothing, never half. Gives back how many seconds it took, -1: they gave up
func follow(points: Array, fast := false, near := 3.0, until := 90.0) -> float:
	var n := 0
	var i := 0
	var slow := 0
	while i < points.size() and n < until * fps():
		n += 1
		var h := t.way.at(t.s + Travel.HORSE)
		var d := t.way.dir(t.s + Travel.HORSE)
		var to: Vector2 = points[i]
		if h.distance_to(to) < near or i + 1 < points.size() and (to - h).dot((points[i + 1] as Vector2) - to) < 0.0 and h.distance_to(to) < near * 2.5:
			i += 1
			continue
		var off := d.angle_to(to - h)
		f.walk = Vector2(0.0 if absf(off) < 0.09 else signf(off), -1)
		f.sprint = fast
		await get_tree().process_frame
		_mind()
		if n % 60 == 0 and OS.has_environment("TRACE"):
			print("   ", what(), " to ", to)
		slow = slow + 1 if absf(t.v) < 0.1 else 0
		if slow > 90:
			print("   stands before something: ", what())
			slow = 0
			f.walk = Vector2(0, 1)
			for k_ in int(3.0 * fps()):
				await get_tree().process_frame
	f.walk = Vector2.ZERO
	f.sprint = false
	return n / fps() if i >= points.size() else -1.0


static func lane(from: float, to: float) -> Array:
	var r: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/village/village.json")).road
	var out := []
	var far := 0.0
	var was := Vector2(r[0][0], r[0][1])
	var next := from
	for p: Array in r:
		var q := Vector2(p[0], p[1])
		far += q.distance_to(was)
		was = q
		if far >= next and far <= to:
			out.append(q)
			next = far + 5.0
	return out


## the whole road to the village and through it, by the keys, trotting and galloping
func road() -> void:
	for fast: bool in [false, true]:
		var l := lane(24.0, 150.0)
		await at_place(l[0], l[1] - l[0])
		tight_ = INF
		jolt = 0.0
		_seat_was.clear()
		var from := t.s
		var secs_ := await follow(l.slice(2), fast, 5.0 if fast else 3.0)
		print("%s %.0f m in %.0f s, %.1f m/s, tightest %.2f, jolt %.1f at %s" % ["gallop" if fast else "trot", t.s - from, secs_, (t.s - from) / secs_, tight_, jolt, _worst])
		check("the road, the bridge, the village: by the keys", secs_ > 0.0 and tight_ > -0.2, what())
		await keys(0, 1, 2.5)
		check("the brake stops it", absf(t.v) < Travel.BACKS + 0.1, what())
		await keys(0, 0, 2.0)
		t._do_hop(1)


## out of the camp by the gate, by the keys
func gate() -> void:
	await ready_cart()
	var out := [Vector2(8.6, 3.0), Vector2(8.4, 7.0), Vector2(8.2, 11.0)]
	for p: Array in Clearing.camp().road:
		if p[0] > 8.5 and p[0] < 18.0 and (out[-1] as Vector2).distance_to(Vector2(p[0], p[1])) > 3.0:
			out.append(Vector2(p[0], p[1]))
	await follow(out, false, 2.0)
	print("GATE ", what(), " ", VillageLand._gate, VillageLand._out)
	var g: Vector2 = VillageLand._gate
	var secs_ := await follow([g - VillageLand._out * 4.0, g, g + VillageLand._out * 5.0] + lane(6.0, 40.0), false)
	check("through the gate", secs_ > 0.0 and tight_ > -0.2, [what(), tight_])


## by chance, some minutes
func about() -> void:
	seed(int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 3)
	await ready_cart()
	var still := 0.0
	var stuck := 0
	var far := 0.0
	var worst := 0.0
	for i in int(OS.get_environment("LONG") if OS.has_environment("LONG") else "80"):
		var was := t.s
		var fast := randf() < 0.4
		var x: float = [0.0, 0.0, 0.0, 0.5, -0.5, 1.0, -1.0].pick_random()
		await keys(x, -1, 1.5, fast)
		far += absf(t.s - was)
		if t.v < 0.15:
			stuck += 1
			await keys(0, 1, 3.5)
			var before := t.s
			await keys([1.0, -1.0].pick_random(), -1, 1.5)
			still = still + 1.0 if absf(t.s - before) < 0.3 else 0.0
			worst = maxf(worst, still)
		var room := minf(Coachman.land(t.way.at(t.s + Travel.HORSE)), Coachman.land(t.way.at(t.s)))
		if room < -0.2 and not t.home():
			print("   tight %.2f %s" % [room, what()])
	check("it never gets stuck for long", worst < 4.0, worst)
	check("and never goes through anything", tight_ > -0.45, tight_)
	print("ABOUT %.0f m, %d times before something, tightest %.2f, jolt %.1f, frame %.2f ms" % [far, stuck, tight_, jolt, 0.0])


# ------------------------------------------------------------ films

## out of the driver's own eyes: trot, then a gallop, along the road
func eyes() -> void:
	var l := lane(24.0, 150.0)
	await at_place(l[0], l[1] - l[0])
	await secs(0.6)
	roll(true)
	await secs(0.5)
	await follow(l.slice(2, 8), false)
	await follow(l.slice(8, 19), true, 5.0)
	await secs(2.0)
	roll(false)


## from beside it, the camera goes along: trot, gallop, and from behind
func side() -> void:
	if not OS.has_environment("SHORT"):
		await _beside([4.6, 1.5, 4.4], [2.9, 0.95, 0.0], false)
		await _beside([4.6, 1.3, 4.4], [2.9, 0.95, 0.0], true)
		await _beside([-4.8, 2.2, 3.4], [2.0, 0.9, 0.0], true)
	await _beside([5.2, 0.9, 2.6], [1.0, 1.0, 0.0], true, Vector2(100, 52), Vector2(0.9, 0.5))


func _beside(from: Array, to: Array, fast: bool, start_ := Vector2.ZERO, dir := Vector2.ZERO) -> void:
	var l := lane(66.0, 160.0)
	if start_ != Vector2.ZERO:
		l = [start_, start_ + dir * 5.0, start_ + dir * 40.0]
	await at_place(l[0], l[1] - l[0])
	t.v = Travel.GALLOP if fast else Travel.TROT
	_outside()
	var on := [true]
	var film := func() -> void:
		while on[0]:
			var b := Transform3D(Basis(Vector3.UP, atan2(-t._pose.basis.x.z, t._pose.basis.x.x)), t._pose.origin)
			cam.look_at_from_position(b * Vector3(from[0], from[1], from[2]), b * Vector3(to[0], to[1], to[2]))
			await get_tree().process_frame
	film.call()
	follow(l.slice(2), fast, 5.0, 5.4)
	await secs(1.2)
	roll(true)
	await secs(3.6)
	roll(false)
	on[0] = false
	await secs(1.0)
	t._do_hop(1)
