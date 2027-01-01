extends "res://tests/animals.gd"
## A film of the barbecue out of a cook's eyes: a whole lamb on the spit, raw inside and then done, its ribs on the grate, spices, sauce, a traveler who eats them.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --write-movie OUT.avi --fixed-fps 30 --resolution 1280x720 res://grill/tests/film.tscn -- [_lamb _grill _eats]
## It says which of its pictures are worth keeping: KEEP name from to

var _from := 0


func tests() -> Array[Callable]:
	super()
	k.get_node("Guests").coming = false
	k.get_node("Day").set_to(17.6, 1)
	return [_lamb, _grill, _eats] if "_look_round" not in OS.get_cmdline_user_args() else [_look_round]


func on() -> void:
	RenderingServer.render_loop_enabled = true
	_from = Engine.get_process_frames()


func off(name_: String) -> void:
	print("KEEP %s %d %d" % [name_, _from, Engine.get_process_frames()])
	RenderingServer.render_loop_enabled = false


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	await super()


func grill() -> Grill:
	return k.get_node("Grill")


func mid() -> Vector3:
	return grill().grate.global_position + Vector3.UP * 0.02


## the eye goes there as a person's does, not in a jump
func glance(to: Vector3, secs := 0.5) -> void:
	var from := f.cook.head - f.cook.camera.global_basis.z * f.cook.head.distance_to(to)
	var t := 0.0
	f._after = Vector3.INF                                   # as when a hand moves the mouse
	while t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()
		f.look_to(from.lerp(to, smoothstep(0.0, secs, t)))


func step_to(look: Vector3, aside := 0.0) -> void:
	var cook: Vector2 = Places.GROUND.grill.cook
	var x := grill().global_basis.x * aside
	var from := c.place
	var to := Vector2(cook.x + x.x, cook.y + x.z)
	if from.distance_to(to) > 1.5:
		await stand(to.x, to.y, look)
		return
	var t := 0.0
	while t < 0.5:
		await get_tree().process_frame
		t += get_process_delta_time()
		c.place = from.lerp(to, smoothstep(0.0, 0.5, t))


func lay(o: Food, p: Vector3) -> void:
	var box := o.box()
	var up := o.global_basis * (box[1] as Basis)[(box[0] as Vector3).min_axis_index()]
	o.global_basis = Basis(Quaternion(up.normalized(), Vector3.UP)) * o.global_basis
	o.global_position = p
	o.freeze = false
	await wait(1.0)


func held(secs: float) -> void:
	f.grip = true
	await wait(secs)
	f.grip = false
	await wait(0.4)


func faster(secs: float, speed: float) -> void:
	Engine.time_scale = speed
	await wait(secs * speed)
	Engine.time_scale = 1.0


func _lamb() -> void:
	await hang()
	n.spit().speed = 0.0
	roast(38.0, 0.6)
	var a := sheep()
	var side := a.limbs[3]
	await stand(WHEEL.x, WHEEL.y, side.global_transform * side.heart())
	await wait(0.6)
	print("  looks at ", f.over, " '", main.hud._word, "'")
	on()
	await wait(1.8)
	for i in 120:                                            # the same lamb, a few minutes later
		roast(1.5, 0.6)
		await get_tree().process_frame
		f.look_to(side.global_transform * side.heart())
	print("  and then ", f.over, " '", main.hud._word, "'")
	await wait(1.6)
	off("lamb")
	var cleaver := thing("cleaver")
	k.grab(f.hand(), cleaver, cleaver.easy_grip(1.0, Vector3.ZERO, Vector3.BACK))
	await wait(0.5)
	f.look_to(side.global_transform * side.heart())
	await wait(0.4)
	print("  with the cleaver: '", f.job, "' ", main.hud._word, " ", a.left_on())
	on()
	await wait(0.5)
	f.grip = true
	for i in 40:
		await wait(0.1)
		if a.left_on() < 9:
			break
	f.grip = false
	await wait(1.6)
	print("  left on it ", a.left_on(), " in the hands ", c.hands.map(func(h: Hand) -> Variant: return h.held))
	off("ribs")


func _grill() -> void:
	k.get_node("Day").set_to(float(OS.get_environment("HOUR")) if OS.has_environment("HOUR") else 18.1, 1)
	var g := grill()
	var ribs := k.make("lamb_rack", k.new_id(), Transform3D(Basis(), Vector3(0, 3, 0))) as Food
	var beef := k.make("short_ribs", k.new_id(), Transform3D(Basis(), Vector3(0, 3, 1))) as Food
	var steak: Food
	var cut_ := InPan.cut(k, k.make("meat", k.new_id(), Transform3D(Basis(), Vector3(0, 3, 2))) as Food, 0.026)
	steak = cut_[cut_.size() / 2]
	for p in cut_:
		if p != steak:
			k.vanish(p, false)
	for i in 300:
		g.iron().warm(0.95, 0.1)
	await step_to(mid())
	var right := g.global_basis.x
	var far := g.global_basis.z
	await lay(beef, mid() + right * 0.10 + Vector3.UP * 0.04)
	await lay(steak, mid() - right * 0.11 + far * 0.10 + Vector3.UP * 0.03)
	await lay(ribs, mid() - right * 0.06 - far * 0.09 + Vector3.UP * 0.05)
	var bowl := thing("rub_bowl")
	await step_to(bowl.global_position, -0.15)
	await glance(mid(), 0.1)
	await wait(0.5)
	on()
	await wait(0.4)
	await glance(bowl.global_position + Vector3.UP * 0.030, 0.6)
	for i in 12:                                             # the back straightens up again meanwhile
		f.look_to(bowl.global_position + Vector3.UP * 0.030)
		await get_tree().process_frame
	print("  over the bowl '", f.job, "' ", main.hud._word)
	await click()
	await wait(0.6)
	step_to(mid())
	await glance(beef.global_transform * beef.heart(), 0.7)
	await wait(0.5)
	print("  with the spices '", f.job, "' ", main.hud._word, " in the hand ", f.hand().held)
	await held(2.8)
	await glance(steak.global_transform * steak.heart(), 0.4)
	await held(1.6)
	off("spices")
	k.release(f.hand())
	bowl.global_transform = bowl.home
	var t := thing("grill_turner")
	k.grab(f.hand(), t, t.easy_grip(1.0, Vector3.ZERO, Vector3.BACK))
	await faster(10.0, 1.0)
	f.look_to(beef.global_transform * beef.heart())
	await wait(0.5)
	on()
	await wait(0.6)
	for o: Food in [beef, steak, ribs]:
		await glance(o.global_transform * o.heart(), 0.45)
		await wait(0.2)
		print("  turner over ", o.kind, " '", f.job, "' ", main.hud._word, " the eye ", g.to_local(c.head))
		await click()
		await wait(1.1)
	off("turned")
	k.release(f.hand())
	t.global_transform = t.home
	var b: Item
	for it in k.items:
		if it is SauceTool and it.id >= Grill.FIRST and it.id < Grill.FIRST + 10:
			b = it
	k.grab(f.hand(), b, b.easy_grip(1.0, Vector3.ZERO, Vector3.BACK))
	f.look_to(beef.global_transform * beef.heart())
	await wait(0.6)
	on()
	await wait(0.4)
	await held(5.2)
	await glance(ribs.global_transform * ribs.heart(), 0.5)
	await held(4.2)
	off("sauce")
	k.release(f.hand())
	b.global_transform = b.home
	f.look_to(mid())
	await wait(20.0)
	on()
	for o: Food in [beef, steak, ribs]:
		await glance(o.global_transform * o.heart(), 0.5)
		await wait(1.1)
		print("  ", o.kind, " '", main.hud._word, "' ", Dish.of(k, o).get("what"))
	off("words")


func _eats() -> void:
	var g: Guests = k.get_node("Guests")
	var e: Evening = k.get_node("Evening")
	g.next_kids = []
	e.on = true
	g.next_kind = "wanderer"
	var m := g.call_one()
	await get_tree().process_frame
	await get_tree().process_frame
	var o := Orders.order("beef_ribs_sauced")
	e.slips[m].merge({want = {order = o}, order = o, say = o.name + "."}, true)
	e._slip(m, o.name + ".", "wanderer", e.slips[m].spot, "", "", o)
	var t := 0.0
	while t < 60.0 and not (e._seen[m].slip and g.who[m].state == "waiting"):
		await wait(0.2)
		t += 0.2
	var at_ := e.slip_place(m).origin
	var board := thing("serving_board")
	board.shelve(false) if board.shelved else null
	var ribs := k.make("short_ribs", k.new_id(), Transform3D(Basis(), Vector3(0, 3, 0))) as Food
	var all := Morsels.at(k)
	all.tell(ribs, {done = 1.0, brown = 0.55, how = "grill", heat = 85.0})
	ribs.set_cooked(1.0)
	ribs.set_brown(PackedFloat32Array([0.3, 0.62, 0.3, 0.3, 0.62, 0.3]))
	all.season(ribs, {salt = ribs.mass * 9.0})
	all.soak(ribs, {bbq_sauce = 22.0})
	ribs.set_glaze(PackedFloat32Array([0.5, 0.95, 0.5, 0.5, 0.6, 0.5]), Color(0.34, 0.085, 0.030, 0.9))
	board.global_transform = Transform3D(Basis(Vector3.UP, 0.4), grill().to_global(Vector3(-0.72, GrillFire.SHELF_HIGH + 0.03, 0.05)))
	board.freeze = false
	await wait(0.5)
	await lay(ribs, board.global_position + Vector3.UP * 0.05)
	await stand(at_.x, -0.55, Vector3(at_.x, 1.0, 0.4))
	k.grab(f.hand(), board, board.easy_grip(1.0, Vector3.ZERO, Vector3.BACK))
	await wait(0.8)
	print("  on the board ", Dish.of(k, board).get("what"), " in the hand ", f.hand().held)
	on()
	await wait(1.0)
	f.look_to(Vector3(at_.x + 0.02, Kitchen.TOP, Places.front("bowls")))
	await wait(0.5)
	print("  over the counter '", f.job, "'")
	await click()
	await wait(1.0)
	var who: Traveler = g.who[m]
	t = 0.0
	while t < 14.0 and not e._seen.get(m, {}).has("said"):
		await wait(0.2)
		t += 0.2
		f.look_to(f.cook.head.lerp(who.global_position + Vector3.UP * 1.25, 1.0))
	await wait(1.5)
	print("  said: ", e.slips.get(m, {}).get("line"), " coins ", e.coins_in(m), " after ", t)
	off("eats")


## what one reads on the way round the spit and the cord
func _look_round() -> void:
	await hang()
	n.spit().speed = 0.0
	roast(38.0, 0.6)
	var a := sheep()
	for d: Vector2 in [Vector2(0, 0), Vector2(0.95, 0.25), Vector2(0.95, -0.2), Vector2(1.3, -0.3), Vector2(1.3, -0.6)]:
		for l: Limb in a.here():
			var p := l.global_transform * l.heart()
			await stand(WHEEL.x + d.x, WHEEL.y + d.y, p)
			await wait(0.15)
			var q := PhysicsRayQueryParameters3D.create(c.head, c.head + (p - c.head).normalized() * 4.0, 0xffffffff)
			var hit := c.get_world_3d().direct_space_state.intersect_ray(q)
			print("  at ", d, " ", l.kind, " far ", snappedf(p.distance_to(c.head), 0.01), " hits ", hit.collider if hit else null, " over ", f.over, " job '", f.job, "' '", main.hud._word, "'")
