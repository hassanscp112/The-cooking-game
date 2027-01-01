extends "res://ride/tests/errand.gd"
## A film of the errand, one scene per run, every second picture goes to OUT:
##   OUT=dir xvfb-run godot --rendering-method gl_compatibility --resolution 960x540 --fixed-fps 60 res://ride/tests/film.tscn -- _leaves
## Only what is filmed is drawn, so it needs --fixed-fps

var _films := false
var _shots := 0
var _beat := 0
var _from: Callable                     # a camera from outside: () -> [from, to]


func tests() -> Array[Callable]:
	super()
	return [_leaves, _passes, _arrives, _shops, _hangs, _returns, _unload_it]


func _process(dt: float) -> void:
	super(dt)
	if _from.is_valid():
		var p: Array = _from.call()
		main.title_cam.look_at_from_position(p[0], p[1])
		if c.runner:
			c.runner.follow(dt)
	_beat += 1
	RenderingServer.render_loop_enabled = _films and _beat % 2 == 0


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	RenderingServer.frame_post_draw.connect(func() -> void:
		if _films:
			get_viewport().get_texture().get_image().save_jpg("%s/%s_%05d.jpg" % [OS.get_environment("OUT"), OS.get_cmdline_user_args()[0], _shots], 0.93)
			_shots += 1)
	await super()


## the look goes there by itself, like a player's
func looks(to: Vector3, secs := 0.5) -> void:
	var y0 := c.yaw
	var p0 := c.pitch
	var t := 0.0
	while t < secs:
		t += 1.0 / 60
		var d := to - c.head
		var w := smoothstep(0.0, 1.0, minf(t / secs, 1.0))
		c.yaw = lerp_angle(y0, atan2(-d.x, -d.z), w)
		c.pitch = lerpf(p0, atan2(d.y, Vector2(d.x, d.z).length()), w)
		await get_tree().process_frame


## and the feet go there
func walks(to: Vector2, at: Vector3, most := 4.0) -> void:
	var t := 0.0
	while c.place.distance_to(to) > 0.12 and t < most:
		t += 1.0 / 60
		var d := at - c.head
		c.yaw = lerp_angle(c.yaw, atan2(-d.x, -d.z), 0.08)
		c.pitch = lerpf(c.pitch, atan2(d.y, Vector2(d.x, d.z).length()), 0.08)
		var way := to - c.place
		var own := c.facing().inverse() * Vector3(way.x, 0, way.y)
		f.walk = Vector2(own.x, own.z).limit_length(1.0) if way.length() > 0.4 else Vector2(own.x, own.z) * 1.6
		await get_tree().process_frame
	f.walk = Vector2.ZERO


func _sets_the_scene(where := Vector3.INF, yaw := 0.0, full := false) -> void:
	await _starts_out()
	(k.get_node("Journey") as Journey).fire.unpack({stones = 2, kindled = true, burns = true, poles = 1.0})
	main.hud.visible = true
	if full:
		for i in 2:
			for kind: String in [["onion", "tomato", "cucumber"], ["potato", "bag_lentils", "carrot", "lemon"]][i]:
				for n in (4 if not kind.begins_with("bag_") else 1):
					ride.basket(i).add(kind)
			ride.basket(i)._dirty = true
	await wait(5.0)                                          # the sentences of the beginning are over
	if where != Vector3.INF:
		horse.stand_at(where, yaw)
		await wait(0.5)


func _mounts() -> void:
	await looks(horse.global_transform * horse.bones.carried("body", Vector3(0, 1.30, 0.10)), 0.6)
	await wait(0.25)
	await click()
	await wait(1.5)


func _leaves() -> void:
	await _sets_the_scene()
	var h := horse.global_position
	await stand(h.x + 3.4, h.z + 2.6, Vector3(-1.0, 1.0, 0.0))
	await wait(0.5)
	_films = true
	await wait(0.7)
	var p := horse.global_transform * Vector3(-0.95, 0, 0.1)
	var q := horse.global_transform * Vector3(0.95, 0, 0.1)
	var near := p if c.place.distance_to(Vector2(p.x, p.z)) < c.place.distance_to(Vector2(q.x, q.z)) else q
	await walks(Vector2(near.x, near.z), horse.global_transform * Vector3(0, 1.3, 0.1))
	await _mounts()
	f.walk = Vector2(0, -1)
	await wait(0.5)
	await _rides_by([Vector2(-7.3, 4), Vector2(-8, 13), Vector2(-20, 13), Vector2(-30, 12)], true, 6.0)
	_films = false


## by the keys only, past these places
func _rides_by(l: Array, fast: bool, most: float) -> void:
	var t := 0.0
	for to: Vector2 in l:
		while Vector2(horse.position.x, horse.position.z).distance_to(to) > 2.2 and t < most:
			t += 1.0 / 60
			var d := to - Vector2(horse.position.x, horse.position.z)
			var off := angle_difference(horse.yaw, atan2(-d.x, -d.y))
			f.walk = Vector2(clampf(-off * 2.2, -1.0, 1.0) if absf(off) > 0.05 else 0.0, -1.0)
			f.sprint = fast and absf(off) < 0.5
			await get_tree().process_frame


func _passes() -> void:
	await _sets_the_scene(Vector3(-4, 0, 14.0), PI * 0.5, true)
	await _up()
	if c.runner == null:
		c._dress_up()
	main.set_process(false)
	main.title_cam.fov = 46.0
	main.title_cam.make_current()
	main.view.use_camera(main.title_cam)
	_from = func() -> Array: return [horse.global_position + Vector3(-3.1, 1.75, -3.5), horse.global_position + Vector3(-0.2, 1.25, 0)]
	f.walk = Vector2(0, -1)
	await wait(0.8)
	_films = true
	await _rides_by([Vector2(-20, 13), Vector2(-34, 12)], false, 1.6)
	await _rides_by([Vector2(-20, 13), Vector2(-34, 12)], true, 2.2)
	_films = false
	_from = Callable()


func _road() -> Array:
	var door: Vector3 = (s.root.find_child("door", true, false) as Node3D).global_position
	var road := Curve2D.new()
	for p: Array in VillageLand.info().road:
		road.add_point(Vector2(p[0], p[1]))
	var at := road.get_closest_offset(Vector2(door.x, door.z))
	return [road, at]


func _arrives() -> void:
	await _sets_the_scene()
	await _up()
	var w := _road()
	var a: Vector2 = w[0].sample_baked(w[1] - 26.0)
	var b: Vector2 = w[0].sample_baked(w[1] - 22.0)
	horse.stand_at(Vector3(a.x, 0, a.y), atan2(a.x - b.x, a.y - b.y))
	f.walk = Vector2(0, -1)
	await wait(1.2)
	_films = true
	var l := []
	for i in 7:
		l.append(w[0].sample_baked(w[1] - 18.0 + i * 3.0))
	await _rides_by(l, false, 6.0)
	f.walk = Vector2(0, 1)
	await until(func() -> bool: return ride.v <= 0.0, 2.0)
	f.walk = Vector2.ZERO
	await wait(0.3)
	f.hop = true
	await wait(1.7)
	var b_ := ride.basket(0)
	var side := 1.0 if (horse.global_transform.affine_inverse() * Vector3(c.place.x, 0, c.place.y)).x > 0.0 else -1.0
	b_ = ride.basket(0 if side > 0.0 else 1)
	var p := horse.global_transform * Vector3(side * 0.95, 0, 0.5)
	await walks(Vector2(p.x, p.z), b_.global_position, 2.0)
	await looks(b_.global_position + Vector3.UP * 0.10, 0.4)
	await wait(0.2)
	await click()
	await wait(1.0)
	_films = false


func _shops() -> void:
	await _sets_the_scene()
	var w := _road()
	var a: Vector2 = w[0].sample_baked(w[1])
	horse.stand_at(Vector3(a.x, 0, a.y), 0.0)
	await wait(1.0)
	k.get_node("Gather").act("wear", [ride.basket(0).id])
	await wait(0.6)
	var first := true
	for id: String in ["tomato", "onion", "lentils"]:
		var to := (s.shelves[id] as Shelf).top() + Vector3.UP * 0.02
		var q: Vector2 = (await places(to, means_it.bind(id)))[0][0]
		await stand(q.x, q.y, to + Vector3(0.25, 0.15, 0))
		await wait(0.3)
		_films = true
		await looks(to, 0.35)
		await wait(0.2)
		f.grip = true
		await wait(1.0 if id == "tomato" else 0.06)
		f.grip = false
		await wait(0.9)
		_films = false
	await at_counter()
	_films = true
	await wait(0.3)
	f.grip = true
	await wait(0.5)
	while f.working():
		await get_tree().process_frame
	f.grip = false
	await wait(0.6)
	_films = false


func _hangs() -> void:
	await _sets_the_scene(Vector3.INF, 0.0, true)
	var w := _road()
	var a: Vector2 = w[0].sample_baked(w[1])
	var b: Vector2 = w[0].sample_baked(w[1] - 3.0)
	horse.stand_at(Vector3(a.x, 0, a.y), atan2(a.x - b.x, a.y - b.y))
	await wait(1.0)
	k.get_node("Gather").act("wear", [ride.basket(0).id])
	await wait(0.6)
	var p := horse.global_transform * Vector3(2.0, 0, 1.2)
	await stand(p.x, p.z, horse.global_transform * Vector3(0, 1.1, 0.2))
	_films = true
	await wait(0.3)
	p = horse.global_transform * Vector3(0.95, 0, 0.55)
	var loins := horse.global_transform * horse.bones.carried("body", Vector3(0.27, 1.25, 0.55))
	await walks(Vector2(p.x, p.z), loins, 2.0)
	await looks(loins, 0.3)
	await wait(0.2)
	await click()
	await wait(1.1)
	p = horse.global_transform * Vector3(0.95, 0, 0.1)
	await walks(Vector2(p.x, p.z), horse.global_transform * Vector3(0, 1.3, 0.1), 2.0)
	await _mounts()
	f.walk = Vector2(0, -1)
	await wait(1.8)
	_films = false


func _returns() -> void:
	await _sets_the_scene(Vector3(-24.0, 0, 13.0), -PI * 0.5, true)
	await _up()
	f.walk = Vector2(0, -1)
	await _rides_by([Vector2(-20, 13)], true, 2.0)
	_films = true
	await _rides_by([Vector2(-12, 14.7), Vector2(-8, 11), Vector2(-7.6, 5.0)], true, 4.5)
	await _rides_by([Vector2(-7.7, 1.8)], false, 2.5)
	f.walk = Vector2(0, 1)
	await until(func() -> bool: return ride.v <= 0.0, 2.0)
	f.walk = Vector2.ZERO
	await wait(0.2)
	f.hop = true
	await wait(1.4)
	await looks(Vector3(0, 0.9, 0), 0.7)
	await wait(0.6)
	_films = false


func _unload_it() -> void:
	await _sets_the_scene(Vector3.INF, 0.0, true)
	var st := Stock.at(k)
	y().owned.append_array(["food_tomato", "food_potato", "food_lentils", "food_cucumber", "food_lemon"])
	y().give({id = "x", foods = ["tomato", "potato", "lentils", "cucumber", "lemon"]}, PackedInt32Array())
	await wait(1.0)
	for id: String in ["potato", "lemon", "cucumber", "tomato", "onion", "carrot"]:
		st.pantry().gets(id, 2 - st.pantry().crate(id).left)
	st._sets(st.place("lentils"), 150.0)
	await wait(5.0)
	for i in 2:
		k.get_node("Gather").act("wear", [ride.basket(0).id if i == 0 else (k.thing(Gather.SADDLE[1]) as Trug).id])
		await wait(0.6)
		var ids := in_it().keys().map(func(x: String) -> String: return x.trim_prefix("bag_")).filter(func(x: String) -> bool: return st.place(x) != null)
		var mid := Vector3.ZERO
		for id: String in ids:
			mid += (st.place(id) as Node3D).global_position / ids.size()
		var q := Clearing.room_for(Vector2(mid.x, mid.z - 1.05), 0.0, true)
		await stand(q.x - 0.9, q.y - 1.2, mid)
		_films = true
		await walks(q, mid, 2.0)
		await wait(0.5)
		f.back = true
		await wait(0.2)
		while f.working():
			await get_tree().process_frame
		await wait(0.5)
		await looks(mid + Vector3.UP * 0.0, 0.5)
		await wait(0.6)
		_films = false
		var t := trug()
		t.things.clear()
		k.get_node("Gather").act("lay", [t.id, k.get_node("Gather").hung(Gather.FIXED + i), true])
		await wait(0.5)
