extends "res://travelers/tests/friends.gd"
## friends.gd with a word more, for eating and sitting (yum/):
##   body               you see yourself as your friends do (needs `cam`)     hold_me KIND, soup_me ML, plate_me KIND N     something in your right hand
##   perch SEAT LOG M   that friend sits on the log, so many metres along     bench LOG M      you do, with a click, as in the game
##   look X Y Z, look_friend SEAT [DOWN]    press S    step    rest S         friend_has SEAT bowl|KIND   also what they drink

const Helpers = preload("res://tests/yum.gd")

var y: Yum
var _body: Runner
var _cups := {}


func _process(dt: float) -> void:
	super(dt)
	for f: Friend in friends.values():                       # nobody is there to lift the cup
		var it := f.hands[0].held
		if it and y and f.news and it.kind in ["bowl", "glass"]:
			var to := f.head + Basis(Vector3.UP, f.y) * Vector3(0.17, -0.46, -0.36)      # level before its chest, as a player's own hand has it
			if y.toasts.has(it.id):
				to = y.toasts[it.id][0]
			var was: Vector3 = _cups.get(it.id, to)
			_cups[it.id] = was.lerp(to, 1.0 - exp(-9.0 * dt))
			f.lifted = Transform3D(Basis(Vector3.UP, f.y), _cups[it.id]) * f.hands[0].grip
		else:
			f.lifted = null
	if _body:
		_body.follow(dt)


func _make(kind: String) -> Item:
	return main.kitchen.make(kind, main.kitchen.new_id(), Transform3D(Basis(), Vector3(0.3, 1.2, 9.0)))


func _put(h: Hand, it: Item) -> void:
	var g := it.easy_grip(h.side, Vector3.ZERO, Vector3(0, 0.3, 1))
	h.aim = it.global_transform * g
	main.kitchen._hold(h.cook.peer, h.number, it.id, g)


func _look_there(at: Callable) -> void:
	var c := main.kitchen.my_cook()
	for i in 14:
		await get_tree().process_frame
		var a := c.yaw
		var b := c.pitch
		main.kitchen.flat.look_to(at.call())
		c.yaw = lerp_angle(a, c.yaw, 0.35)
		c.pitch = lerpf(b, c.pitch, 0.35)
		main.kitchen.flat.look = Vector2(0.01, 0) if i < 7 else Vector2.ZERO


func _fill(it: Item, ml: float) -> void:
	main.kitchen.get_node("Liquids").brews[it.id] = Brew.new({"water": ml * 0.8, "carrot": ml * 0.2, "~salt": 2.0}, 58.0)


func _do(c: String) -> void:
	var w := c.split(" ", false)
	if w.is_empty():
		return
	var k := main.kitchen
	var me := k.my_cook()
	y = k.get_node("Yum")
	match w[0]:
		"body":
			_body = Runner.wear(me, int(w[1]) if w.size() > 1 else 0)
			me.runner = _body                                      # as on a friend's screen: the arms begin at this body, not at your own eyes
			me.sleeve.shader = preload("res://travelers/sleeve.gdshader")
			for h: Hand in me.hands:
				var skin := h._model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
				var there := (load(h._model.scene_file_path) as PackedScene).instantiate()
				skin.mesh = Hand._covered((there.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh)
				there.free()
			me.camera.visible = false
		"hold_me":
			_put(me.hands[0], _make(w[1]))
			await get_tree().create_timer(0.4).timeout
		"plate_me":
			var p := _make("flat_plate")
			var n := int(w[2])
			for i in n:
				k.make(w[1], k.new_id(), Transform3D(Basis(Vector3.UP, i), p.global_position + Vector3(0.045 * cos(i * TAU / n), 0.025, 0.045 * sin(i * TAU / n))))
			_put(me.hands[0], p)
			await get_tree().create_timer(0.4).timeout
		"soup_me":
			_fill(me.hands[0].held, float(w[1]))
		"friend_has":
			var f: Friend = friends[int(w[1])]
			var it := _make(w[2])
			_put(f.hands[0], it)
			if w[2] == "bowl":
				_fill(it, 220.0)
		"perch":
			var who := 100 + int(w[1])
			y._do_sit(who, int(w[2]), float(w[3]), y.room(who, int(w[2]), float(w[3]))[2])
			var f: Friend = friends[int(w[1])]
			var on := y.final_place(who)
			f.y = on.basis.get_euler().y
			f.p = Vector2(on.origin.x, on.origin.z)
			f.low = Cook.TALL + Clearing.high(f.p) - on.origin.y - Cook.SITS - Cook.ON_LOG
		"bench":
			var at := y._on(int(w[1]), float(w[2]))
			await _look_there(func() -> Vector3: return at + Vector3.DOWN * 0.02)
			print("JOB ", k.flat.job)
			await _do("press 0.05")
			await get_tree().create_timer(0.8).timeout
		"look":
			await _look_there(func() -> Vector3: return Vector3(float(w[1]), float(w[2]), float(w[3])))
		"look_friend":
			await _look_there(func() -> Vector3: return friends[int(w[1])].head + Vector3.DOWN * (float(w[2]) if w.size() > 2 else 0.0))
		"press":
			print("JOB ", k.flat.job)
			k.flat.grip = true
			await get_tree().create_timer(float(w[1])).timeout
			k.flat.grip = false
		"down":
			print("JOB ", k.flat.job)
			k.flat.grip = true
		"up":
			k.flat.grip = false
		"step":
			k.flat.walk = Vector2(0, -1)
			await get_tree().create_timer(0.35).timeout
			k.flat.walk = Vector2.ZERO
		"heads":                                              # the eyes and the figure's own hood, over the seat
			for f: Friend in friends.values():
				print("LOG head ", f.head, " figure ", f.runner.transform * f.runner.puppet.bones.transform * f.runner.puppet.place[f.runner.puppet.at.head], " ", f.runner.puppet.rest[f.runner.puppet.at.head])
		"arms":                                               # how each arm lies: from the shoulder, seen from the body (right, up, back)
			for o: Cook in k.cooks.values():
				for h in o.hands:
					var b := (o.runner as Runner).transform.basis.inverse() if o.runner else Basis()
					var s := o.shoulder(h.side)
					print("LOG arm ", o.peer, " ", h.side, " elbow ", (b * (h.elbow - s)).snappedf(0.01), " wrist ", (b * (h.shown * Hand.WRIST - s)).snappedf(0.01), " hand's way ", (b * h.shown.basis.z).snappedf(0.01), " upper ", snappedf(h.elbow.distance_to(s), 0.01))
		"laps":                                               # laps NAME: everybody who sits there, one picture each from before their knees
			for t: Traveler in g.who.values():
				var from := t.global_transform * Vector3(0.45, 1.05 * t.puppet.small + 0.15, -1.55)
				var on := t.global_transform * Vector3(0, 0.68 * t.puppet.small, -0.1)
				await super("cam %f %f %f %f %f %f 50" % [from.x, from.y, from.z, on.x, on.y, on.z])
				await get_tree().create_timer(0.15).timeout
				await super("shot %s%d" % [w[1], t.number])
		"where":
			for i in 2:
				for m: float in [0.6, 1.2, 1.8, 2.4]:
					print("LOG ", i, " ", m, " ", y._on(i, m), " ", y.room(1, i, m), " fire ", Clearing.FIRE)
		_:
			await super(c)
