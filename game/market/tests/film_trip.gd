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


func enter(shop: String, x: float, z: float) -> void:
	s = m.stalls[shop]
	var p := spot(x, z)
	await put(p.x, p.y, s.centre, -0.08)
	for i in 90:
		await get_tree().process_frame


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


func lying(id: String) -> Vector3:
	var it := k.thing(s.stock[id])
	return it.skin.global_transform * it.skin.mesh.get_aabb().get_center() if it.skin and it.skin.mesh else it.global_position


func purse() -> Vector3:
	return s._pouch.global_position + Vector3.UP * 0.05


func grocery() -> void:
	k.get_node("Gather").act("wear", [39510])
	await enter("grocery", -1.9, 2.4)
	rolls("grocery", true)
	await steps(spot(-1.4, 0.7), there(-2.5, 0.75, -0.2), 1.8)
	for id: String in beside("tomato", 2):
		await steps(spot(-1.55, 0.35), lying(id), 0.7)
		await frames(4)
		await press()
		await frames(16)
	await steps(spot(-0.35, 1.0), s.table.spot_on(), 1.1)
	await frames(5)
	await press()
	await frames(40)
	await eyes(purse(), 0.5, 0.15)
	await press()
	await frames(20)
	await steps(spot(-0.75, 1.25), s.keeper.global_position + Vector3.UP * 1.35, 0.9)
	await frames(60)
	rolls("grocery", false)


## this one and what costs something right beside it
func beside(id: String, n: int) -> Array:
	var at := lying(id)
	var all := s.stock.keys().filter(func(w: String) -> bool: return int(Worth.ware(w).get("price", 0)) > 0 and k.thing(s.stock[w]) != null)
	all.sort_custom(func(a: String, b: String) -> bool: return lying(a).distance_to(at) < lying(b).distance_to(at))
	print("BESIDE ", all.slice(0, 8))
	return all.slice(0, n)


func butcher() -> void:
	(k.get_node("Gather")).act("wear", [0])
	await enter("butcher", -2.95, 5.0)
	rolls("butcher", true)
	await steps(spot(-1.72, 0.95), lying(s._cut), 2.0)
	await frames(8)
	await press()
	await frames(20)
	await steps(spot(0.35, 0.95), s.table.spot_on(), 0.9)
	await frames(4)
	await press()
	await frames(36)
	await eyes(purse(), 0.5, 0.15)
	await press()
	await frames(18)
	await eyes(s.table.spot_on() + Vector3(0, 0.30, 0), 0.8, 3.0)
	rolls("butcher", false)


func gear() -> void:
	hour(12.6)
	coins(75)
	await enter("gear", -0.8, 3.0)
	rolls("gear", true)
	await eyes(there(-1.1, 1.0, -2.5), 1.2, 0.3)
	var tag := lying("manqal")
	await steps(spot(-0.6, -0.9), tag, 1.8)
	await frames(6)
	await press()
	await frames(16)
	await steps(spot(1.5, 0.8), s.table.spot_on(), 1.4)
	await frames(4)
	await press()
	await frames(30)
	await eyes(purse(), 0.5, 0.15)
	await press()
	await frames(34)
	await steps(spot(0.75, -1.0), there(-1.1, 0.75, -2.5), 0.9)
	await frames(84)
	var small: Node3D = s.root.get_node("Mini_manqal")
	await steps(spot(0.45, -0.75), small.global_position, 1.0)
	await frames(50)
	rolls("gear", false)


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
