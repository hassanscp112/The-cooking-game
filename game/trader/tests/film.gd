extends "res://market/tests/film_trip.gd"
## The farmer's morning and the trader's visit as a film, and a cook who buys by hand and fills the crates at home:
##   godot --rendering-driver opengl3 --write-movie OUT.avi --fixed-fps 30 --resolution 1280x720 res://trader/tests/film.tscn -- street carries shopping trader buys home
## One shot for each word, see film_trip.gd

var r: Rounds
var day: Day


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	get_tree().root.add_child.call_deferred(main)
	await frames(6)
	k = main.kitchen
	e = k.get_node("Evening")
	e.on = true
	Saved.dir = "user://test_%d/" % OS.get_process_id()
	Saved.start_new(true, true)
	main.start()
	(k.get_node("Guests") as Guests).coming = true
	await frames(40)
	c = k.my_cook()
	f = k.flat
	m = k.get_node("Market")
	r = k.get_node("Trader")
	day = k.get_node("Day")
	(k.get_node("Guests") as Guests).crowd.on = false
	coins(60)
	day.running = true
	for what: String in OS.get_cmdline_user_args():
		await call(what)
	get_tree().quit()


static func hour_at(secs: float) -> float:
	var h := Day.PARTS.morning[0] as float
	while CartLine.secs_at(h) < secs and h < 20.0:
		h += 0.002
	return h


func plan(shop: String, stop: int) -> Dictionary:
	return FarmerWay.line().plan.filter(func(w: Dictionary) -> bool: return w.what == "fills" and w.shop == shop and w.stop == stop)[0]


## the clock a few seconds before that, and the cook near enough for everything to be drawn. Then the real pictures begin
func comes(secs: float, near: Vector2, number := 2) -> void:
	day.set_to(hour_at(secs - 5.0), number)
	day.running = true
	c.place = near
	c.stride.feet = Clearing.high(near)
	await frames(150)


## a camera of its own, each picture where `at` says
func films(what: String, secs: float, fov: float, at: Callable) -> void:
	main.hud.visible = false
	main.set_process(false)
	c.visible = false
	main.title_cam.fov = fov
	main.title_cam.make_current()
	main.view.use_camera(main.title_cam)
	var t := 0.0
	while t < secs:
		var q: Array = at.call(t)
		main.title_cam.look_at_from_position(q[0], q[1])
		if t == 0.0:
			await frames(2)
			rolls(what, true)
		t += 1.0 / 30.0
		await get_tree().process_frame
	rolls(what, false)
	c.visible = true
	main.set_process(true)
	main.hud.visible = true
	c.camera.make_current()
	main.view.use_camera(c.camera)


func up(p: Vector3, high: float) -> Vector3:
	return Vector3(p.x, Clearing.high(Vector2(p.x, p.z)) + high, p.z)


## along beside horse and cart through the street
func street() -> void:
	var walks: Dictionary = FarmerWay.line().plan.filter(func(w: Dictionary) -> bool: return w.what == "goes")[1]      # from the grocer's to the butcher's
	await comes(walks.t0 + 5.0, Vector2(96, 66))
	await films("street", 11.0, 50.0, func(t: float) -> Array:
		var g := r.farmer.cart.global_transform
		var side := lerpf(-4.6, -3.4, t / 11.0)
		return [up(g * Vector3(side, 0, lerpf(-6.5, -2.0, t / 11.0)), 1.65), g * Vector3(0, 0.95, -1.7)])


## a box out of the cart, in at the door, and onto the shelf
func carries() -> void:
	var w := plan("grocery", 3)
	s = m.stalls.grocery
	var d := mark("door")
	await comes(w.out - 0.8, Vector2(d.x + 3.0, d.z - 5.0))
	var b := GoodsCart.beside(GoodsCart.BIG, w.box)
	await films("takes", 4.6, 48.0, func(_t: float) -> Array:
		var q := r.farmer.global_position
		var g := r.farmer.cart.global_transform
		var eye: Vector3 = g * (b + Vector3(signf(b.x) * 1.7, 0, 1.9))
		return [up(eye, 1.65), q + Vector3.UP * 0.95])
	var stand: Vector2 = FarmerWay.stops("grocery")[3].at
	while CartLine.secs() < w.fill - 1.9:
		await get_tree().process_frame
	var f_ := r.farmer
	var back := (s.centre - stand).normalized()
	var eye := stand + back * 2.0 - back.orthogonal() * 1.2
	await films("fills", 7.0, 54.0, func(_t: float) -> Array:
		return [Vector3(eye.x, f_.global_position.y + 1.6, eye.y), f_.global_position.lerp(Vector3(stand.x, f_.global_position.y, stand.y), 0.6) + Vector3(-back.x * 0.35, 0.95, -back.y * 0.35)])


func shopping() -> void:
	day.set_to(13.0, 2)
	day.running = false
	await trip("grocery", ["tomato", "tomato", "tomato", "parsley", "parsley", "lentils", "oil"])
	day.running = true


## it comes along the road with the small cart, and lets it down beside the camp
func trader() -> void:
	day.set_to(TraderWay.SETS_OFF - 0.03, 3)
	day.running = true
	c.place = Vector2(6.0, 8.0)
	c.stride.feet = Clearing.high(c.place)
	while r.today.camp.is_empty():
		await get_tree().process_frame
	var l := TraderWay.line()
	var at: float = CartLine.secs() + (l.plan[0].t1 - CartLine.secs())
	day.set_to(hour_at(at - 17.0), 3)
	day.running = true
	await frames(150)
	await films("comes", 20.0, 46.0, func(t: float) -> Array:
		var g := r.trader.cart.global_position
		var eye := Vector3(6.2, 0, 7.2).lerp(Vector3(7.6, 0, 7.9), smoothstep(0.0, 18.0, t))
		return [up(eye, 1.62), g + Vector3.UP * 0.75])


## and a cook buys from its boxes
func buys() -> void:
	while not r.is_open() or r.trader.keeper == null:
		await get_tree().process_frame
	await frames(40)
	s = m.stalls.trader
	var g: Gather = k.get_node("Gather")
	if g.trug_of(k.me()):
		m.takes_back(g.trug_of(k.me()))
	var front := Vector2(s._toward.x, s._toward.z)
	var far := s.before() + front * 2.6
	await put(far.x, far.y, Vector2(s._mid.x, s._mid.z), -0.2)
	rolls("buys", true)
	var b: Trug = m.lent().filter(func(t: Trug) -> bool: return t.worn == 0 and t.global_position.distance_to(s._basket.origin) < 0.5)[0]
	var hangs := Vector2(b.global_position.x, b.global_position.z)
	await steps(hangs + (front + (hangs - s.centre).normalized()).normalized() * 0.95, b.global_position + Vector3.UP * 0.1, 1.5)
	await frames(4)
	await press()
	await frames(26)
	for place: String in ["free_1", "free_1", "free_4", "free_6"]:
		var p := lying(place)
		await steps(Vector2(p.x, p.z) + front * 0.95, p, 0.6)
		await frames(3)
		await press()
		await frames(15)
	await steps(s.before() + Vector2(s._toward.x, s._toward.z) * 0.3, s._mid + Vector3.UP * 0.05, 0.9)
	await frames(5)
	f.grip = true
	var t := 0
	while t < 240 and (t < 10 or f.working()):
		t += 1
		await get_tree().process_frame
	f.grip = false
	await eyes(s.keeper.global_position + Vector3.UP * 1.35, 0.6, 1.6)
	rolls("buys", false)


## at home: the crates half empty, a full basket, and one press
func home() -> void:
	var p := k.get_node("Pantry") as Pantry
	var g: Gather = k.get_node("Gather")
	day.set_to(14.0, 3)
	day.running = false
	for kind: String in ["tomato", "parsley", "potato", "onion", "carrot"]:
		p.gets(kind, -int(p.left(kind) * 0.8))
	if g.trug_of(k.me()) == null:
		g.act("wear", [Gather.TRUGS[2]])
	await frames(6)
	var t := g.trug_of(k.me())
	t.things.clear()
	for q: Array in [["potato", 4], ["onion", 6], ["tomato", 8], ["parsley", 3], ["bag_lentils", 1]]:
		for i in q[1]:
			t.add(q[0])
	var at := p.crate("tomato").global_position
	await put(at.x + 2.6, at.z - 0.6, Vector2(at.x, at.z), -0.3)
	await frames(30)
	rolls("home", true)
	await steps(by(at, 1.15), at, 1.3)
	await frames(6)
	f.back = true
	await frames(20)
	var n := 0
	while n < 420 and (n < 30 or f.working()):
		n += 1
		await get_tree().process_frame
	await eyes(at, 0.6, 1.0)
	rolls("home", false)
