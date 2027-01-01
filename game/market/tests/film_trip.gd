extends "res://tests/film_wade.gd"
## Films a shopping trip out of a cook's eyes, with real hands:
##   godot --rendering-driver opengl3 --write-movie OUT.avi --fixed-fps 30 --resolution 1280x720 res://market/tests/film_trip.tscn -- grocery butcher gear cart soup
## One shot for each word. "SHOT name from to" says which pictures of the film are it; what lies between is black.

var m: Market
var s: Stall
var e: Evening
var _from := 0


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	get_tree().root.add_child.call_deferred(main)
	await frames(6)
	k = main.kitchen
	e = k.get_node("Evening")
	e.on = true
	Saved.start_new(false)                                   # an empty cart: only soup
	main.start()
	(k.get_node("Guests") as Guests).coming = true
	await frames(20)
	c = k.my_cook()
	f = k.flat
	m = k.get_node("Market")
	(k.get_node("Guests") as Guests).crowd.on = false
	coins(140)
	await frames(30)
	hour(15.5)
	for what: String in OS.get_cmdline_user_args():
		await call(what)
	get_tree().quit()


func coins(n: int) -> void:
	e.coins = n
	e.purse.tell(n)


func rolls(what: String, on: bool) -> void:
	RenderingServer.render_loop_enabled = on
	if on:
		_from = Engine.get_process_frames()
	else:
		print("SHOT %s %d %d" % [what, _from, Engine.get_process_frames()])


## a place in the shop, in its own measures: x to the right for somebody in the street, z out of the door
func spot(x: float, z: float) -> Vector2:
	var p := s.root.global_transform * Vector3(x, 0, z)
	return Vector2(p.x, p.z)


func there(x: float, y: float, z: float) -> Vector3:
	return s.root.global_transform * Vector3(x, y, z)


## turns the head there, as somebody does, and stays
func eyes(at: Vector3, secs: float, stay := 0.0) -> void:
	var yaw := c.yaw
	var pitch := c.pitch
	var t := 0.0
	while t < secs + stay:
		await get_tree().process_frame
		t += 1.0 / 30.0
		f.look_to(at)
		var q := smoothstep(0.0, 1.0, minf(1.0, t / secs))
		c.yaw = lerp_angle(yaw, c.yaw, q)
		c.pitch = lerpf(pitch, c.pitch, q)


## goes to a place without looking where it goes, eyes on something
func steps(to: Vector2, at: Vector3, secs: float) -> void:
	var from := c.place
	var yaw := c.yaw
	var pitch := c.pitch
	var t := 0.0
	while t < secs:
		await get_tree().process_frame
		t += 1.0 / 30.0
		var q := smoothstep(0.0, 1.0, minf(1.0, t / secs))
		c.place = from.lerp(to, q)
		f.look_to(at)
		c.yaw = lerp_angle(yaw, c.yaw, q)
		c.pitch = lerpf(pitch, c.pitch, q)


func press(sec := 0.07) -> void:
	f.grip = true
	await frames(maxi(2, int(sec * 30)))
	f.grip = false


## the one a press would take there. `id`: the food, or its place on the shelf
func lying(id: String) -> Vector3:
	var place := id
	if not s.shelves.has(place):
		place = s.shelves.keys().filter(func(q: String) -> bool: return s.shelves[q].id == id)[0]
	return (s.wares[place] as Transform3D).origin + Vector3.UP * 0.02


## where a node of the shop is
func mark(n: String) -> Vector3:
	return (s.root.find_child(n, true, false) as Node3D).global_position


## so far before a thing, on the side where the middle of the shop is, or where there is room
func by(p: Vector3, away := 0.85) -> Vector2:
	var at := Vector2(p.x, p.z)
	var best := s.centre
	for i in 24:
		var way := (s.centre - at).normalized().rotated((1 if i % 2 else -1) * (i + 1) / 2 * TAU / 24.0)
		var q := at + way * away
		if Clearing.room_for(q, Clearing.high(q), true).distance_to(q) < 0.03:
			best = q
			break
	return best


## One round, as anybody would do it: in at the door, a basket from beside it, these things, and one hold at the counter
func trip(what: String, ids: Array, basket := true, stay := 1.8) -> void:
	s = m.stalls[what]
	var door := mark("door")
	var into := (s.centre - Vector2(door.x, door.z)).normalized()
	var from := Vector2(door.x, door.z) + into * 0.5
	await put(from.x, from.y, s.centre, -0.10)
	await frames(90)
	if what == "butcher":
		ids = ids.map(func(id: String) -> String: return s._cut if id == "cut" else id)
	rolls(what, true)
	await frames(12)
	if basket:
		var b: Trug = m.lent().filter(func(t: Trug) -> bool: return t.worn == 0 and t.global_position.distance_to(s._basket.origin) < 0.5)[0]
		await steps(by(b.global_position), b.global_position + Vector3.UP * 0.15, 0.9)
		await frames(3)
		await press()
		await frames(26)
	var last := ""
	for id: String in ids:
		var at := lying(id)
		if id != last:                                       # the same once more: only another press
			await steps(by(at, 1.05), at, clampf(c.place.distance_to(by(at, 1.05)) / 2.4, 0.45, 1.6))
		else:
			await eyes(at, 0.12)
		last = id
		await frames(3)
		await press()
		await frames(14)
	var to := s.before()
	await steps(to + Vector2(s._toward.x, s._toward.z) * 0.35, s._mid + Vector3.UP * 0.05, clampf(c.place.distance_to(to) / 2.4, 0.6, 1.8))
	await frames(6)
	f.grip = true
	var t := 0
	while t < 240 and (t < 10 or f.working()):
		t += 1
		await get_tree().process_frame
	f.grip = false
	print("HELD %.1f s, bought %s" % [t / 30.0, ids])
	await eyes(s._bell.global_position.lerp(s.keeper.global_position + Vector3.UP * 1.35, 0.6), 0.6, stay)
	rolls(what, false)


func grocery() -> void:
	await trip("grocery", ["tomato", "tomato", "tomato", "parsley", "parsley", "lentils", "oil"])


func butcher() -> void:
	if (k.get_node("Gather") as Gather).trug_of(k.me()):
		m.takes_back((k.get_node("Gather") as Gather).trug_of(k.me()))
	await trip("butcher", ["lamb", "bone", "cut"])


func gear() -> void:
	hour(12.6)
	coins(110)
	if (k.get_node("Gather") as Gather).trug_of(k.me()):
		m.takes_back((k.get_node("Gather") as Gather).trug_of(k.me()))
	await trip("gear", ["manqal", "bowls"], false, 0.2)
	rolls("down", true)
	var hangs := mark("rope_manqal")
	await steps(s.centre.lerp(Vector2(hangs.x, hangs.z), 0.35), hangs + Vector3.UP * 0.5, 0.8)
	await frames(70)
	var small: Node3D = s.root.get_node("Mini_manqal")
	await steps(by(small.global_position), small.global_position, 1.0)
	await frames(50)
	rolls("down", false)


## at the cart: the rope off, the bundle in both arms, to its flag, and there it stands
func cart() -> void:
	hour(16.2)
	if e.gifts.slot_of("manqal") < 0:
		e.gifts.deliver("manqal")
	await frames(20)
	var i := e.gifts.slot_of("manqal")
	var at := e.gifts.middle(i)
	var from := (Vector3(0, 0, 4.5) - at).normalized()
	var near := Vector2(at.x + from.x * 1.05, at.z + from.z * 1.05)
	await put(at.x + from.x * 3.2, at.z + from.z * 3.2, Vector2(at.x, at.z), -0.2)
	rolls("cart", true)
	await steps(near, at, 1.5)
	await frames(5)
	await press()
	await frames(44)
	await press()
	await frames(24)
	var to := e.gifts.place("manqal").origin
	var stand := to + (Vector3(at.x, 0, at.z) - to).normalized() * 1.25
	await steps(Vector2(stand.x, stand.z).lerp(near, 0.5), to + Vector3.UP * 0.5, 1.2)
	await steps(Vector2(stand.x, stand.z), to, 1.2)
	await frames(5)
	await press()
	await frames(24)
	await eyes(to + Vector3.UP * 0.55, 0.7, 2.4)
	rolls("cart", false)


## what was bought at the grocer's and the butcher's, at home
func home() -> void:
	hour(16.4)
	var p := k.get_node("Pantry") as Pantry
	if not p.has("tomato"):
		p.bring(["tomato", "garlic"])
	await put(-1.9, -1.1, Vector2(-4.6, -0.3), -0.3)
	rolls("home", true)
	await steps(Vector2(-3.1, -0.75), Vector3(-4.6, 0.85, -0.3), 1.4)
	await frames(40)
	var cut := k.items.filter(func(it: Item) -> bool: return it.kind.begins_with("cut_") and it.global_position.length() < 7.0)
	print("AT HOME ", cut.map(func(it: Item) -> String: return it.kind))
	if cut:
		await steps(Vector2(cut[0].global_position.x - 0.1, -0.95), cut[0].global_position, 1.6)
		await frames(50)
	rolls("home", false)


## the pantry wagon with everything from the shops, near
func full() -> void:
	hour(13.0)
	var p := k.get_node("Pantry") as Pantry
	p.bring(Worth.WARES.keys().filter(func(id: String) -> bool: return not Worth.WARES[id].has("gift")))
	await put(-2.9, -1.3, Vector2(-4.6, -0.3), -0.3)
	await frames(20)
	rolls("full", true)
	await steps(Vector2(-3.55, -1.15), Vector3(-4.9, 0.8, -0.9), 1.4)
	await frames(24)
	await steps(Vector2(-3.55, 0.25), Vector3(-4.9, 0.8, 0.35), 1.4)
	await frames(24)
	await steps(Vector2(-4.0, -1.6), Vector3(-5.0, 0.3, -1.5), 1.2)
	await frames(24)
	rolls("full", false)
