extends "res://tests/drive.gd"
## Our horse without the cart. Says what is wrong, each word by itself:
##   godot --headless --fixed-fps 60 res://ride/tests/run.tscn -- up keys home journey      getting on, every key, and down again near its place
##   ... -- sign journey         nobody can pack while it is away
##   ... -- about journey        rides about by chance for some minutes: through nothing, and never hangs
##   ... -- village journey      along the road to the village, down, on foot into the grocery, and home again

var r: Ride
var horse: Horse


func call_words(words: Array) -> void:
	r = k.get_node("Ride")
	horse = (k.get_node("Stable") as Stable).ours
	for w: String in words:
		print("-- ", w)
		await call(w)
	words.clear()
	print("RIDE %d wrong" % bad)


func _mind() -> void:
	_watch_ride()
	if _near_people != null:
		_people_near()


var _near_people: Variant                     # who -> [how near it came to the horse's middle line, where, how fast the horse was]


func _people_near() -> void:
	var d := r._ahead()
	var here := Vector2(horse.position.x, horse.position.z)
	for o in Villager.everybody:
		if o.visible and o.is_inside_tree():
			var p := Vector2(o.global_position.x, o.global_position.z)
			var far := p.distance_to(Geometry2D.get_closest_point_to_segment(p, here + d * 0.95, here - d * 0.75))
			if far < _near_people.get(o.kind, [9.0])[0]:
				_near_people[o.kind] = [snappedf(far, 0.01), p.snapped(Vector2.ONE * 0.1), snappedf(r.v, 0.1), snappedf(o.speed, 0.1)]


## through the village at some hours of the day: HOURS=8,12,16
func folk() -> void:
	await up()
	var inside: Array = VillageLand.info().road
	for h: String in (OS.get_environment("HOURS") if OS.has_environment("HOURS") else "8,12,16").split(","):
		hour(float(h))
		var l := []
		for p: Array in inside:
			if p[0] > 64.0 and p[0] < 150.0:
				l.append(Vector2(p[0], p[1]))
		horse.stand_at(Vector3(l[0].x, 0, l[0].y), atan2(l[0].x - l[3].x, l[0].y - l[3].y))
		if OS.has_environment("OFF"):                          # as if nobody saw it coming, to compare
			r._asks_nobody()
		await secs(3.0)
		_near_people = {}
		var n := 0
		for i in range(3, l.size(), 3):
			if await ride_to(l[i], 2.2, OS.has_environment("FAST"), 12.0):
				n += 1
			else:
				print("   stuck near %s, somebody ahead %.1f, free %.1f" % [l[i], r._someone_ahead(), r._free])
				break
		print("   people there: %d" % Villager.everybody.filter(func(o: Villager) -> bool: return o.visible and o.is_inside_tree()).size())
		check("%s:00 through the village" % h, n >= (l.size() - 3) / 3 - 1, "%d of %d, %s" % [n, (l.size() - 3) / 3, horse.position])
		for w: String in _near_people:
			check("%s:00 %s" % [h, w], _near_people[w][0] > 0.42, _near_people[w])
		_near_people = null


## somebody walks along the road, and a horse comes from behind, or towards them, with W only (OFF=1: as if nobody saw it coming)
func behind() -> void:
	await up()
	if OS.has_environment("OFF"):
		r._asks_nobody()
	hour(10.0)
	horse.stand_at(Vector3(100.0, 0, 42.0), 0.0)
	await secs(2.0)
	var who: Neighbour = Villager.everybody.filter(func(o: Villager) -> bool: return o is Neighbour and o.visible)[0]
	var l: Array = VillageLand.info().road.map(func(p: Array) -> Vector2: return Vector2(p[0], p[1]))
	var all := Curve2D.new()
	for p: Vector2 in l:
		all.add_point(p)
	var at := all.get_closest_offset(Vector2(110.0, 45.0))
	for way: float in [1.0, -1.0]:
		for aside: float in [0.0, 0.5, -0.5]:
			who._run += 1
			var a := all.sample_baked(at)
			var b := all.sample_baked(at + 14.0)
			var d := (b - a).normalized()
			a += Vector2(-d.y, d.x) * aside
			b += Vector2(-d.y, d.x) * aside
			who.stand_at(Vector3(a.x, Clearing.high(a), a.y), atan2(-d.x, -d.y))
			who.walk([Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y)], atan2(-d.x, -d.y))
			var from := all.sample_baked(at - 7.0) if way > 0.0 else all.sample_baked(at + 13.0)
			horse.stand_at(Vector3(from.x, 0, from.y), atan2(-d.x * way, -d.y * way))
			_near_people = {}
			f.walk = Vector2(0, -1)
			for i in int(3.6 * fps()):
				await frames(1)
				_mind()
			f.walk = Vector2.ZERO
			var near: Array = _near_people[who.kind]
			var far := from.distance_to(Vector2(horse.position.x, horse.position.z))
			check("%s, %.1f aside: they step to the edge, it goes by" % ["from behind" if way > 0.0 else "towards them", aside], far > 12.0 and near[0] > 0.9 or OS.has_environment("OFF"), [snappedf(far, 0.1), near])
			_near_people = null
			await secs(1.0)


var _v_was := 0.0
var _p_was := Vector3.INF
var worst := INF
var fastest_ := 0.0
var jumps := 0.0
var _jump_at := []
var _worst_at := []


func _watch_ride() -> void:
	if not r.out:
		return
	var now := r._tight(horse.position, horse.yaw)
	if now < worst:
		worst = now
		_worst_at = [horse.position, horse.yaw, r.v]
	if _p_was != Vector3.INF:
		var by := Vector2(horse.position.x - _p_was.x, horse.position.z - _p_was.z).length() * fps() - maxf(absf(r.v), _v_was)
		if by > jumps:
			jumps = by
			_jump_at = [horse.position, horse.yaw, r.v, r._tight(horse.position, horse.yaw)]
	_v_was = absf(r.v)
	fastest_ = maxf(fastest_, _v_was)
	_p_was = horse.position


func beside(side := -1.0, z := 0.1, far := 0.95) -> void:
	var p := horse.global_transform * Vector3(side * far, 0, z)
	await put(p.x, p.z, Vector2(horse.position.x, horse.position.z), -0.3)


func saddle() -> Vector3:
	return horse.global_transform * horse.bones.carried("body", Vector3(0, 1.30, 0.10))


func up() -> void:
	var cart := t.cart.global_transform
	await beside()
	await see(saddle())
	check("the back of the horse says ride", f.job == "ride", how())
	var n := 0
	f.grip = true
	await frames(3)
	f.grip = false
	while (not c.gets_out.is_valid()) and n < 300:
		n += 1
		await frames(1)
	check("you sit on it", r.rider == c.peer and c.sits.is_valid(), "after %.2f s" % (n / fps()))
	check("and look where it looks", absf(angle_difference(c.yaw, horse.yaw)) < 0.05, rad_to_deg(angle_difference(c.yaw, horse.yaw)))
	check("higher than on foot", c.head.y - Clearing.high(c.place) > 2.1, c.head.y - Clearing.high(c.place))
	check("the cart did not move", t.cart.global_transform.is_equal_approx(cart) and t.home() and not t.harnessed())
	check("its place is free", not k.blocks.any(func(b: Vector3) -> bool: return Vector2(b.x, b.y).distance_to(Vector2(horse.position.x, horse.position.z)) > 1.2 and Vector2(b.x, b.y).distance_to(Vector2(-8.4, -1.7)) < 0.3))


func all_keys() -> void:
	if r.rider == 0:
		await up()
	var from := horse.position
	await keys(0, 0, 1.0)
	check("no key, no step", horse.position.distance_to(from) < 0.02, horse.position.distance_to(from))
	var yaw := horse.yaw
	await keys(-1, 0, 0.8)
	check("A turns it to its left, on the spot", angle_difference(yaw, horse.yaw) > 0.8 and horse.position.distance_to(from) < 0.4, [rad_to_deg(angle_difference(yaw, horse.yaw)), horse.position.distance_to(from)])
	check("and you with it", absf(angle_difference(c.yaw, horse.yaw)) < 0.05)
	yaw = horse.yaw
	await keys(1, 0, 0.8)
	check("D to its right", angle_difference(yaw, horse.yaw) < -0.8, rad_to_deg(angle_difference(yaw, horse.yaw)))
	await to_road()
	await keys(0, -1, 2.0)
	check("W trots", absf(r.v - Ride.TROT) < 0.4, r.v)
	check("with Shift it gallops", await along(_near_road(), 51) and fastest_ > Ride.TROT + 0.8, [fastest_, horse.position])
	var v_ := r.v
	var n := 0
	f.walk = Vector2(0, 1)
	while r.v > 0.0 and n < 300:
		n += 1
		await frames(1)
		_mind()
	check("S stops it", n / fps() < 2.2, "from %.1f in %.2f s" % [v_, n / fps()])
	f.walk = Vector2.ZERO
	await secs(0.3)
	await keys(0, 1, 1.0)
	check("and then goes back", r.v < -0.5, r.v)
	await keys(0, 0, 1.5)
	check("it stands when you let go", r.v == 0.0, r.v)
	check("through nothing", worst > -0.05, [worst, _worst_at])
	check("nothing jumps", jumps < 1.5, [jumps, _jump_at])


## steers with the keys, as somebody does who looks where they ride
func ride_to(goal: Vector2, near := 2.0, fast := false, most := 60.0) -> bool:
	var n := 0
	while n < most * fps():
		n += 1
		var d := goal - Vector2(horse.position.x, horse.position.z)
		if d.length() < near:
			return true
		var off := angle_difference(horse.yaw, atan2(-d.x, -d.y))
		f.walk = Vector2(clampf(-off * 2.5, -1.0, 1.0) if absf(off) > 0.05 else 0.0, -1.0 if absf(off) < 1.0 else 0.0)
		f.sprint = fast and absf(off) < 0.5
		if OS.has_environment("TRACE") and n % 20 == 0:
			print("   %s yaw %.2f v %.1f to %s off %.2f turning %.2f free %.1f keys %s %s" % [Vector2(horse.position.x, horse.position.z).snapped(Vector2.ONE * 0.1), horse.yaw, r.v, goal, off, r.turning, r._free, f.walk, f.sprint])
		await get_tree().process_frame
		_mind()
	return false


func along(from: int, to: int, fast := true) -> bool:
	var all: Array = Clearing.camp().road.map(func(p: Array) -> Vector2: return Vector2(p[0], p[1]))
	for i in range(from, to, 3 if to > from else -3):
		if not await ride_to(all[i], 2.2, fast, 12.0):
			print("  stuck near ", all[i], " at ", horse.position, " yaw ", horse.yaw, " room ", r._tight(horse.position, horse.yaw), " free ", r._free, " v ", r.v)
			return false
	return true


func _near_road() -> int:
	var all: Array = Clearing.camp().road
	var best := 0
	for i in all.size():
		if Vector2(all[i][0], all[i][1]).distance_to(Vector2(horse.position.x, horse.position.z)) < Vector2(all[best][0], all[best][1]).distance_to(Vector2(horse.position.x, horse.position.z)):
			best = i
	return best


func to_road() -> void:
	if r.rider == 0:
		await up()
	check("out of the camp", await ride_to(Vector2(-7.3, 4.0)) and await ride_to(Vector2(-8.0, 13.0)), horse.position)
	check("on the road", await ride_to(Vector2(-11.2, 14.9), 1.5) and await ride_to(Vector2(-15.0, 14.1), 1.5), horse.position)      # west, away from the village
	await halt()


func halt() -> void:
	var n := 0
	f.sprint = false
	while r.v > 0.0 and n < 300:
		n += 1
		f.walk = Vector2(0, 1)
		await frames(1)
		_mind()
	f.walk = Vector2.ZERO


func down() -> void:
	f.walk = Vector2.ZERO
	f.hop = true
	await secs(0.7)
	check("a jump, and you are down", r.rider == 0 and not c.sits.is_valid(), c.place)
	await secs(1.2)
	check("beside it, on your feet", absf(c.head.y - Clearing.high(c.place) - Cook.TALL) < 0.08 and c.rides == null and r._going_home or c.place.distance_to(Vector2(horse.position.x, horse.position.z)) < 1.5, [c.head.y - Clearing.high(c.place), c.place.distance_to(Vector2(horse.position.x, horse.position.z))])


func home() -> void:
	if r.rider == 0:
		await up()
	var at := Places.at("horse")
	check("it is called away", r.away() and t.sign_waits() == "Fetch the horse first", t.sign_waits())
	check("back to its place", (horse.position.z < 5.0 or await ride_to(Vector2(-11.2, 14.9), 1.5) and await ride_to(Vector2(-8.0, 13.0))) and await ride_to(Vector2(-7.3, 4.0)) and await ride_to(Vector2(-7.5, 1.2), 1.0), horse.position)
	await down()
	var n := 0
	while r.out and n < 1200:
		n += 1
		await frames(1)
	check("it takes the last steps by itself", not r.out and horse.position.distance_to(at.origin) < 0.1 and absf(angle_difference(horse.yaw, at.basis.get_euler().y)) < 0.05, "%.1f s" % (n / fps()))
	check("and is the camp's horse again", t.sign_waits() == "" and not horse.led.is_valid() and horse.is_processing(), t.sign_waits())
	var was := horse.position
	await turn_(true)
	t.act("means", [true])
	await secs(1.5)
	check("the cart can have it", horse.position.distance_to(was) > 0.3 or t._calls == 1, t._calls)
	check("and then nobody gets on", not r.is_free())


func sign() -> void:
	await up()
	check("nobody packs while somebody rides", t.sign_waits() == "Fetch the horse first" and not t._may_sign(1, true), t.sign_waits())


func about() -> void:
	await up()
	var luck := RandomNumberGenerator.new()
	luck.seed = int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 7
	if OS.has_environment("VILLAGE"):
		var p := Vector2(92, 49.0)
		horse.stand_at(Vector3(p.x, 0, p.y), -1.2)
		await frames(5)
	var hung := 0.0
	var far := 0.0
	var turns := 0
	for i in int(OS.get_environment("TIMES")) if OS.has_environment("TIMES") else 60:
		var x := luck.randf_range(-1, 1)
		x = 0.0 if absf(x) < 0.45 else signf(x)
		var p := horse.position
		await keys(x, -1, luck.randf_range(0.6, 2.4), luck.randf() < 0.5)
		far += p.distance_to(horse.position)
		if p.distance_to(horse.position) < 0.3:
			hung += 1.0
			turns += 1
			p = horse.position
			await keys(0, 1, 1.2)                                # back, and round
			await keys(1 if turns % 2 else -1, 0, 1.0)
			if p.distance_to(horse.position) < 0.2:
				print("   does not get away from ", horse.position, " yaw ", horse.yaw, " tight ", r._tight(horse.position, horse.yaw))
	check("through nothing", worst > -0.08, [worst, _worst_at])
	check("nothing jumps", jumps < 2.5, [jumps, _jump_at])
	print("   %.0f metres, stood before something %d times, ends at %s" % [far, hung, horse.position])


## a picture from above of where it has room: white much, grey little, black none. MAP=x,z,wide,long in metres
func map_() -> void:
	var m := PackedFloat64Array([-24, -14, 44, 40])
	if OS.has_environment("MAP"):
		m = OS.get_environment("MAP").split_floats(",")
	var pic := Image.create(int(m[2] * 8), int(m[3] * 8), false, Image.FORMAT_RGB8)
	horse.position = Vector3(m[0] + m[2] * 0.5, 0, m[1] + m[3] * 0.5)
	r.horse = horse
	r._look_around()
	for x in pic.get_width():
		for y in pic.get_height():
			var q := Vector2(m[0] + x / 8.0, m[1] + y / 8.0)
			var g := r.eyes.room(q)
			pic.set_pixel(x, y, Color.BLACK if g < 0.0 else Color.from_hsv(0.0, 0.0, 0.35 + minf(g, 2.0) * 0.3))
			if Stable.on_stones(q) and g > 0.0:
				pic.set_pixel(x, y, Color(0.8, 0.7, 0.4))
	pic.save_png(OS.get_environment("OUT"))


## to the village by the road, down before the grocery, and on foot to its door. Then home again
func village() -> void:
	await to_road()
	var n := 0
	var all: Array = Clearing.camp().road
	check("along the road to the village", await along(_near_road(), all.size()), horse.position)
	var inside: Array = VillageLand.info().road
	var i := 0
	while i < inside.size() and inside[i][0] < 101.0:
		if inside[i][0] > horse.position.x and i % 3 == 0 and not await ride_to(Vector2(inside[i][0], inside[i][1]), 2.2, true, 12.0):
			break
		i += 1
	check("and through it", horse.position.x > 96.0, horse.position)
	print("   at most %.1f metres a second" % fastest_)
	await halt()
	await down()
	var there := horse.position
	await walk([Vector2(103.0, 50.0)], true)
	check("on foot one goes where one wants", c.place.distance_to(Vector2(103.0, 50.0)) < 1.0, c.place)
	check("and it waits", horse.position.distance_to(there) < 0.05 and r.out and r.rider == 0)


# ------------------------------------------------------------ the saddle and its two baskets

func g_() -> Gather:
	return k.get_node("Gather")


## somebody has brought the saddle
func gift() -> void:
	check("without the gift there is no saddle", not r.saddled and r.hook_near(horse.global_transform * Vector3(0.3, 1.1, 0.5)) < 0 and k.thing(39514) == null)
	var e: Evening = k.get_node("Evening")
	e.gifts.owned.append("saddle")
	e.gifts.give(Worth.gift("saddle"), PackedInt32Array())
	await frames(4)
	check("it wears the saddle", r.saddled and r._leather.size() == 1 and r._leather[0].is_visible_in_tree())
	check("a basket hangs at each side", r.basket(0) != null and r.basket(1) != null and r.basket(0) != r.basket(1))
	await secs(1.0)
	for i in 2:
		var b := r.basket(i)
		if b:
			var at := horse.global_transform.affine_inverse() * b.global_position
			check("where the bent ash is", at.distance_to(Vector3(0.428 * (1 - 2 * i), 1.030, 0.42)) < 0.05, at)


## take one off, fill it, hang it back at its loins, and ride with it
func baskets() -> void:
	var b := r.basket(1)
	await beside(-1.0, 0.55, 1.0)
	await see(b.global_position + Vector3.UP * 0.08)
	check("the basket says take", f.job == "take", how())
	await click(b.global_position + Vector3.UP * 0.08)
	await secs(0.6)
	check("it is on your arm", b.worn == c.peer and not b.hooked, [b.worn, b.hooked])
	for n in 12:
		b.add(["carrot", "onion", "tomato"][n % 3])
	var loins := func() -> Vector3: return horse.global_transform * horse.bones.carried("body", Vector3(-0.27, 1.25, 0.55))
	await see(loins.call())
	check("its loins say put", f.job == "put", [how(), f._hit.get("collider"), horse.global_transform.affine_inverse() * (f._hit.get("position", Vector3.ZERO) as Vector3)])
	await click(loins.call())
	await secs(0.8)
	check("it hangs there again, with everything in it", b.hooked and b.hook == Gather.FIXED + 1 and b.things.size() == 12, [b.hooked, b.hook, b.things.size()])
	await beside()
	await see(saddle())
	check("and its back says ride", f.job == "ride", how())


var _far_ := [0.0, 0.0]


func _hangs() -> void:
	for i in 2:
		var b := r.basket(i)
		if b:
			var rim := horse.global_transform.affine_inverse() * (b.global_transform * Vector3(0, Trug.HANDLE, 0))
			_far_[0] = maxf(_far_[0], (rim - horse.global_transform.affine_inverse() * r.on(Vector3(0.428 * (1 - 2 * i), 1.402, 0.42))).length())
			_far_[1] = maxf(_far_[1], b.global_basis.y.angle_to(Vector3.UP))


## pictures from outside, as a friend sees it:   OUT=dir ... -- up shots journey
func shots() -> void:
	var dir := OS.get_environment("OUT")
	_dressed()
	_outside()
	await secs(0.3)
	for p: Array in [["left", Vector3(-3.0, 1.7, 0.4), Vector3(0, 1.45, 0)], ["right", Vector3(2.6, 1.9, -0.8), Vector3(0, 1.45, 0)], ["front", Vector3(-1.6, 1.9, -2.6), Vector3(0, 1.5, 0)], ["back", Vector3(0.0, 2.2, 3.4), Vector3(0, 1.4, 0)], ["foot", Vector3(-1.5, 0.9, -0.7), Vector3(-0.2, 1.0, 0)], ["lap", Vector3(-1.1, 2.3, -0.9), Vector3(0, 1.65, -0.05)]]:
		await _pic("%s/%s.png" % [dir, p[0]], horse.global_transform * (p[1] as Vector3), horse.global_transform * (p[2] as Vector3))


var _seen := false


func _dressed() -> void:
	if c.runner == null:
		c._dress_up()
	_seen = true


func _process(dt: float) -> void:
	super(dt)
	if _seen and c and c.runner:
		c.runner.follow(dt)


func _pic(file: String, from: Vector3, to: Vector3) -> void:
	cam.look_at_from_position(from, to)
	RenderingServer.render_loop_enabled = true
	await frames(3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(file)
	RenderingServer.render_loop_enabled = false
	var back := horse.global_transform.affine_inverse()
	print("   the rider %s, drawn %s, the horse drawn %s" % [back * c.runner.global_position, back * c.runner.get_global_transform_interpolated().origin, back * horse.get_global_transform_interpolated().origin])


## and with your own eyes
func own() -> void:
	RenderingServer.render_loop_enabled = true
	await frames(3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/own%d.png" % [OS.get_environment("OUT"), _owns])
	_owns += 1
	RenderingServer.render_loop_enabled = false


var _owns := 0


func look_down() -> void:
	c.pitch = -0.75
	await secs(0.5)
	await own()
	c.pitch = -0.2
	c.yaw = horse.yaw + 1.9
	c.pitch = -0.7
	await secs(1.0)
	await own()
	c.yaw = horse.yaw
	c.pitch = -0.2


## one of the forest's baskets is on your arm
func arm() -> void:
	g_().act("wear", [39510])
	var b := k.thing(39510) as Trug
	for n in 9:
		b.add(["carrot", "onion", "tomato"][n % 3])
	await secs(0.6)


## the same from outside while it trots, a few steps of it
func trots() -> void:
	_dressed()
	_outside()
	f.walk = Vector2(0, -1)
	f.sprint = OS.has_environment("FAST")
	await secs(1.6)
	for i in 6:
		await frames(4 if not f.sprint else 3)
		await _pic("%s/trot%d.png" % [OS.get_environment("OUT"), i], horse.global_transform * Vector3(-3.1, 1.6, 0.2), horse.global_transform * Vector3(0, 1.3, 0))
	f.walk = Vector2.ZERO
	f.sprint = false
