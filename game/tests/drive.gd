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
	if OS.has_environment("KITCHEN"):                         # the food cart stands already
		var j := k.get_node("Journey") as Journey
		j._kept = true                                          # all that lies on the first cart goes aside with it, as when a saved evening is opened
		j.unpack(j.pack().merged({roof = Journey.DONE, stands = [1, 2, 3, 4, 5, 6], pulled = 1.0, kitchen = {stage = KitchenComes.DONE, high = 1.0, stowed = [1.0, 1.0], back = KitchenComes.old_long(), s = 99.0}}, true))
		j._kept = false
	await frames(10)
	hour(16.0)
	words.erase("journey")
	words.erase("film")
	await call_words(words)
	print("LONGEST arm ", longest)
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
	if _people != null:
		_who_comes_near()
	if _touches >= 0:
		_touch()
	var tight := minf(Coachman.land(t.way.at(t.s + Travel.HORSE)), Coachman.land(t.way.at(t.s)))
	if OS.has_environment("JOLTS") and tight < tight_ - 0.02 and tight < -0.1:
		print("  tight %.2f horse %.2f cart %.2f %s" % [tight, Coachman.land(t.way.at(t.s + Travel.HORSE)), Coachman.land(t.way.at(t.s)), what()])
	if OS.has_environment("JOLTS") and t.v > 0.0 and t.coach.room(t.coach.p) < -0.04:
		print("  in p %s %.2f free %.2f k %.2f h %.2f l %.2f end %.2f bed %.2f feet %.2f %s" % [t.coach.p, t.coach.room(t.coach.p), t.coach.free, t.coach.k, t.coach.h, t.coach.l, t.way.long, VillageLand.cart_room(t.coach.p), Clearing.room_at(t.coach.p), what()])
	tight_ = minf(tight_, tight)
	_seat_was.append(t.seat_at(0).origin)
	if _seat_was.size() > 12:
		_seat_was.pop_front()
		var a := (_seat_was[11] - 2.0 * _seat_was[6] + _seat_was[1]) / pow(5.0 * get_process_delta_time(), 2.0)
		if OS.has_environment("JOLTS") and absf(a.y) > 15.0:
			print("  jolt %.1f %s y %s" % [a.y, what(), _seat_was.map(func(q: Vector3) -> float: return snappedf(q.y, 0.001))])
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
func follow(points: Array, fast := false, near := 3.0, until := 90.0, round_ := false) -> float:
	var n := 0
	var i := 0
	var slow := 0
	var again := 0.0                                          # seconds they back up: further every time it was not enough
	var stood := Vector2.INF
	while i < points.size() and n < until * fps():
		n += 1
		var h := t.way.at(t.s + Travel.HORSE)
		var d := t.way.dir(t.s + Travel.HORSE)
		var to: Vector2 = points[i]
		if h.distance_to(to) < near or not round_ and i + 1 < points.size() and (to - h).dot((points[i + 1] as Vector2) - to) < 0.0 and h.distance_to(to) < near * 2.5:
			i += 1
			continue
		if round_ and (h.distance_to(points[i + 1]) < h.distance_to(to) if i + 1 < points.size() else (to - h).dot(d) < 0.0 and h.distance_to(to) < near * 2.5):
			i += 1                                              # they went round something and are past it: nobody would turn back for that
			continue
		var off := d.angle_to(to - h)
		f.walk = Vector2(0.0 if absf(off) < 0.09 else signf(off), -1)
		f.sprint = fast
		await get_tree().process_frame
		_mind()
		if n % 60 == 0 and OS.has_environment("TRACE"):
			print("   ", what(), " to ", to, " k %.2f avoids %s others %s land %.2f" % [t.coach.k, t.coach.avoids, t.coach.others, t.coach.room(t.coach.p)])
		slow = slow + 1 if absf(t.v) < 0.1 else 0
		if slow > 90:
			var q := t.coach.p + Vector2.from_angle(t.coach.h) * 0.6
			print("   stands before something: ", what(), " there %s looks %.0f wants %s," % [q.snapped(Vector2.ONE * 0.1), rad_to_deg(t.coach.h), to], " land %.2f there %.2f beds %.2f walk %.2f others %s tables %d" % [Coachman.land(q), t.coach.room(q), VillageLand.cart_room(q), Clearing.room_at(q), t.coach.others.filter(func(o: Vector3) -> bool: return q.distance_to(Vector2(o.x, o.y)) < o.z + 1.5), t.coach.tables.size()])
			slow = 0
			f.walk = Vector2(0, 1)
			again = again + 3.0 if h.distance_to(stood) < 4.0 else 3.0
			stood = h
			for k_ in int(again * fps()):
				await get_tree().process_frame
				_mind()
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


## All of the village by the keys: over the bridge, up the street, round the place before the gear shop, back, once round the bread oven, and home over the bridge
func tour() -> void:
	var o: Array = VillageLand.info().oven_at.at
	var oven := Vector2(o[0], o[2])
	var there := lane(24.0, 172.0)
	var back := lane(24.0, 150.0)
	back.reverse()
	var ring := []
	for a in range(60, 60 - 361, -30):
		ring.append(oven + Vector2.from_angle(deg_to_rad(a)) * 7.6)
	var yard := []
	for a in range(230, 230 + 361, 30):
		yard.append(Vector2(148.0, 61.0) + Vector2.from_angle(deg_to_rad(a)) * 5.0)
	var parts := {"up to the gear shop": there.slice(2).filter(func(p: Vector2) -> bool: return p.x < 143.5), "round before the gear shop": yard,
		"to the end of the road": there.filter(func(p: Vector2) -> bool: return p.x > 149.0 and p.x < 160.0), "and round there": [Vector2(165.0, 86.5), Vector2(160.5, 91), Vector2(156.5, 87), Vector2(151, 78.5)],
		"back to the green": back.filter(func(p: Vector2) -> bool: return p.x < 143.0 and p.x > 111.0), "round the oven": ring,
		"and out over the bridge": back.filter(func(p: Vector2) -> bool: return p.x < 95.0)}
	await at_place(there[0], there[1] - there[0])
	for n: String in parts:
		if OS.has_environment("UNTIL") and n.begins_with(OS.get_environment("UNTIL")):
			break
		tight_ = INF
		jolt = 0.0
		var from := t.s
		var secs_ := await follow(parts[n], OS.has_environment("FAST") and not n.begins_with("round"), 4.5 if n.begins_with("round") else 3.0, 90.0, n.begins_with("round"))
		print("%s %.0f m in %.0f s, tightest %.2f, jolt %.1f at %s" % [n, t.s - from, secs_, tight_, jolt, _worst])
		check(n, secs_ > 0.0 and tight_ > -0.2, what())


func beds() -> void:
	for to: Vector2 in [Vector2(-0.9, -0.3), Vector2(-0.8, -0.6), Vector2(-1.0, -0.1), Vector2(-1.0, 0.2)]:
		for x: float in [0.0, 0.5, -0.5]:
			await at_place(Vector2(145.0, 33.0), to)
			tight_ = INF
			for i in 40:
				await keys(x, -1, 0.1, true)
				var c_ := t.coach
				if c_.room(c_.p) < -0.05:
					print("   p %s %.2f free %.2f k %.2f h %.2f v %.2f bed %.2f" % [c_.p, c_.room(c_.p), c_.free, c_.k, c_.h, t.v, VillageLand.cart_room(c_.p)])
			check("no bed is driven over %s %.1f" % [to, x], tight_ > -0.25, [tight_, what()])


## Into a corner, back in its own track, and out another way. JOLTS=1 prints each picture that is too rough
func corner() -> void:
	await at_place(Vector2(143.0, 58.0), Vector2(1.0, 0.25))
	for k in 5:
		await keys([1.0, -1.0, 0.6, -0.4, 1.0][k], -1, 5.0, k % 2 == 1)
		await keys(0, 1, 2.0 + 1.5 * k)
		check("in and back %d" % k, tight_ > -0.25 and jolt < 20.0, [what(), snappedf(tight_, 0.01), jolt, _worst])
		tight_ = INF
		jolt = 0.0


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
	if OS.has_environment("VILLAGE"):                         # somewhere on its street
		var l := lane(24.0, 172.0)
		var i := randi_range(1, l.size() - 2)
		await at_place(l[i], l[i + 1] - l[i])
	else:
		await ready_cart()
	tight_ = INF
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


## Drives through the village at every hour of the day and measures how near anybody comes to horses and carts:  -- folk journey.
## FROM=7 TO=19 the hours, FAST=1 at a gallop, OFF=1 as if nobody waited, SAYS=1 what somebody did who came too near
func folk() -> void:
	if OS.has_environment("OFF"):
		Neighbour.lets_by = Callable()
	var from := int(OS.get_environment("FROM")) if OS.has_environment("FROM") else 7
	var to := int(OS.get_environment("TO")) if OS.has_environment("TO") else 19
	var l := lane(float(OS.get_environment("START")) if OS.has_environment("START") else 70.0, 150.0)      # whoever stands just there is in the middle of them at once: then begin elsewhere
	for at in range(from, to):
		hour(at)
		await at_place(l[0], l[1] - l[0])
		_people = {}
		_stood = 0
		var secs_ := await follow(l.slice(2), OS.has_environment("FAST"))
		for w: String in _people:
			check("%02d:00 %s" % [at, w], _people[w][0] > 0.18, _people[w])
		check("%02d:00 there" % at, secs_ > 0.0, "%.0f s, stood %.0f s" % [secs_, _stood / fps()])
		_people = null
		t._do_hop(1)
		await secs(0.5)


var _people: Variant = null      # who -> how near they came. null: nobody asks
var _stood := 0


func _who_comes_near() -> void:
	_stood += int(t.v < 0.05)
	for o in Villager.everybody:
		if not o.visible or not o.is_inside_tree():
			continue
		for w: Array in _rolls():
			var q: Vector3 = (w[1] as Transform3D).affine_inverse() * o.global_position
			var r: Rect2 = w[2]
			var p := Vector2(q.x, q.z)
			var far := p.distance_to(p.clamp(r.position, r.end)) if not r.has_point(p) else -minf(minf(p.x - r.position.x, r.end.x - p.x), minf(p.y - r.position.y, r.end.y - p.y))
			var name_ := "%s %s" % [o.kind, w[0]]
			if far < _people.get(name_, [1.0])[0]:
				_people[name_] = [snappedf(far, 0.01), snappedf(t.s, 0.1), p.snapped(Vector2.ONE * 0.01), snappedf(o.speed, 0.01)]
			if far < 5.0 and OS.has_environment("SAYS") and o.kind == OS.get_environment("SAYS") and Engine.get_process_frames() % 20 == 0 and w == _rolls()[0]:
				print("   %s at %s heads %.2f, beside %.2f, the horse at %s v %.2f, edge %.2f, stops %s, gone %.1f of %.1f, room %.2f" % [o.kind, Vector2(o.spot.x, o.spot.z).snapped(Vector2.ONE * 0.01), o.yaw, t._beside_it(Vector2(o.spot.x, o.spot.z)), t.way.at(t.s + Travel.HORSE).snapped(Vector2.ONE * 0.01), t.v, t._steps_off(o) if o._way else 0.0, o._way != null and t._lets_by(o), o._gone, o._way.get_baked_length() if o._way else -1.0, Clearing.room_at(Vector2(o.spot.x, o.spot.z))])
			if far < 0.18 and OS.has_environment("SAYS") and _stood % 15 == 0:
				print("   %s %.2f at %s, cart %.1f m %.1f m/s, it %.2f m/s, waited %.1f" % [name_, far, p.snapped(Vector2.ONE * 0.01), t.s, t.v, o.speed, o.get("_stood") if o is Neighbour else -1.0])


## Rides along the lane and round the oven and measures on the real shapes, as they are bent in that moment: do the reins go into a horse, do the shafts,
## how far apart are horse and cart where they are tied, and how hard is the seat thrown about:   -- touch journey
func touch() -> void:
	var l := lane(24.0, 150.0)
	await at_place(l[0], l[1] - l[0])
	_skins = []
	for o in _horses():
		for m: MeshInstance3D in o.bones.bones.find_children("*", "MeshInstance3D", true, false):
			if String(m.name) in ["Blanket", "Horse"]:
				var a := m.mesh.surface_get_arrays(0)
				_skins.append([m, a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_BONES], a[Mesh.ARRAY_WEIGHTS], o.bones.bones])
	await secs(1.0)                                           # until the hands have the reins
	_touches = 0
	jolt = 0.0
	var o_: Array = VillageLand.info().oven_at.at
	var ring := []
	for a in range(60, 60 - 361, -30):
		ring.append(Vector2(o_[0], o_[2]) + Vector2.from_angle(deg_to_rad(a)) * 7.6)
	var there := await follow(l.slice(2).filter(func(q: Vector2) -> bool: return q.distance_to(Vector2(o_[0], o_[2])) > 8.0 and q.x < o_[0]))
	await follow(ring, false, 4.5, 60.0, true)
	check("the whole way", there > 0.0, what())
	check("the reins never go into a back", _deep[0] < 0.006, _deep)
	check("nor the shafts into its sides", _flanks[0] > 0.01, _flanks)
	check("the loops hold: from ring to shaft it is never further than they are long", _tie[0] < 0.34, _tie)
	check("the reins end in the hands", _in_hand[0] < 0.05, _in_hand)
	print("seat thrown %.1f m/s2 at most" % jolt)
	_touches = -1


var _skins := []
var _touches := -1               # pictures measured, -1: nobody asks
var _deep := [0.0]
var _flanks := [INF]
var _tie := [0.0]
var _in_hand := [0.0]


func _touch() -> void:
	_touches += 1
	var h := t.harness
	var shafts := t.cart.get_node("Shafts") as Node3D
	for i in 2:
		var tip := shafts.global_transform * (OpenCart.TIP * Vector3(1, 1, 1 if i else -1))
		var ring := h.on_collar(Harness.RING * Vector3(1 if i else -1, 1, 1))
		var far := tip.distance_to(ring) if _horses().size() == 1 else 0.0      # two have no loops: see _pair_too
		if far > _tie[0]:
			_tie = [far, t.s]
		var gap := h.points()[i][Harness.HEAD + Harness.BACK].distance_to(t.rein_end(1.0 if i else -1.0))
		if gap > _in_hand[0]:
			_in_hand = [gap, t.s]
	_pair_too()
	if _touches % 45:
		return
	var out := shafts.global_transform.affine_inverse()
	for sk: Array in _skins:
		var m: MeshInstance3D = sk[0]
		var bones: Array[Transform3D] = []
		for b in m.skin.get_bind_count():
			var id := m.skin.get_bind_bone(b)
			if id < 0:
				id = (sk[4] as Skeleton3D).find_bone(m.skin.get_bind_name(b))
			bones.append((sk[4] as Skeleton3D).global_transform * (sk[4] as Skeleton3D).get_bone_global_pose(id) * m.skin.get_bind_pose(b))
		var per: int = sk[2].size() / sk[1].size()
		for q in sk[1].size():
			var v: Vector3 = sk[1][q]
			if v.z < -0.36 or v.z > 0.68 or v.y < 0.85:
				continue
			var w := Vector3.ZERO
			for b in per:
				var much: float = sk[3][q * per + b]
				if much > 0.0:
					w += bones[sk[2][q * per + b]] * v * much
			var l := out * w
			var room := 0.36 - 0.034 - absf(l.z) if _horses().size() == 1 else absf(l.z) - OpenCart.JOINED - 0.034      # one goes between them, two beside the pole
			_flank(sk[4], m.name, v, w)
			if absf(l.y) < 0.06 and room < _flanks[0]:
				_flanks = [room, t.s, m.name, v, l]
			for r: PackedVector3Array in h.points():
				for k in range(Harness.HEAD + 1, Harness.HEAD + Harness.BACK - 1):
					var p := Geometry3D.get_closest_point_to_segment(w, r[k], r[k + 1])
					var d := w - p
					if Vector2(d.x, d.z).length() < 0.012 and d.y + Harness.THIN * 0.5 > _deep[0] and d.y < 0.2:
						_deep = [d.y + Harness.THIN * 0.5, t.s, m.name, v]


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


## from beside it, the camera goes along: trot and gallop through the village, a gallop over the meadow, and from behind. Two friends ride along
func side() -> void:
	var meadow := [Vector2(52, 41), Vector2(55, 38), Vector2(61, 29), Vector2(66, 20), Vector2(71, 13)]
	if not OS.has_environment("SHORT"):
		await _beside([4.6, 1.5, 4.4], [2.9, 0.95, 0.0], false)
		await _beside([4.6, 1.3, 4.4], [2.9, 0.95, 0.0], true)
		await _beside([-4.8, 2.2, 3.4], [2.0, 0.9, 0.0], true)
	await _beside([6.2, 1.6, -5.2], [2.2, 0.95, 0.0], true, meadow)


func _beside(from: Array, to: Array, fast: bool, over := []) -> void:
	var l: Array = over if over else lane(66.0, 160.0)
	await at_place(l[0], l[1] - l[0])
	t.v = Travel.GALLOP if fast else Travel.TROT
	if c.runner == null:                                      # from out here one sees who drives
		c._dress_up()
		for n in 2:
			k.add_cook(70 + n, n + 1, "")
	for n in 2:
		k.cooks[70 + n].place = c.place
		t._do_sit(70 + n, n + 1)
		k.cooks[70 + n].yaw = t.seat_at(n + 1).basis.get_euler().y
	_outside()
	var on := [true]
	var film := func() -> void:
		var eye := INF
		while on[0]:
			var b := Transform3D(Basis(Vector3.UP, atan2(-t._pose.basis.x.z, t._pose.basis.x.x)), t._pose.origin)
			var at := b * Vector3(from[0], from[1], from[2])
			at.y = maxf(at.y, Clearing.high(Vector2(at.x, at.z)) + 1.0)
			var y := at.y if is_inf(eye) else lerpf(eye, at.y, 1.0 - exp(-4.0 * get_process_delta_time()))
			eye = y
			cam.look_at_from_position(Vector3(at.x, y, at.z), b * Vector3(to[0], to[1], to[2]))
			c.runner.follow(get_process_delta_time())                # a figure of one's own does not move by itself
			await get_tree().process_frame
	film.call()
	follow(l.slice(1 if over else 2), fast, 5.0, 5.4)
	await secs(1.2)
	roll(true)
	await secs(3.6)
	roll(false)
	on[0] = false
	await secs(1.0)
	t._do_hop(1)
