extends Node
## Films a cook who walks over everything, out of its own eyes, and a friend in the pond:
##   godot --rendering-method gl_compatibility --write-movie OUT.avi --fixed-fps 30 --resolution 1280x720 res://tests/film_wade.tscn -- pool logs pond
## one shot for each word, in that order. The first pictures are black.

var main := Main.new()
var k: Kitchen
var c: Cook
var f: FlatHands


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	get_tree().root.add_child.call_deferred(main)
	await frames(6)
	main.start()
	main.hud.visible = false
	k = main.kitchen
	c = k.my_cook()
	f = k.flat
	await frames(30)
	for what: String in OS.get_cmdline_user_args():
		await call(what)
	get_tree().quit()


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func roll(on: bool) -> void:
	RenderingServer.render_loop_enabled = on
	if on:
		print("FILM from picture ", Engine.get_process_frames())


func hour(h: float) -> void:
	(k.get_node("Day") as Day).set_to(h)


func put(x: float, z: float, to: Vector2, pitch := -0.25) -> void:
	c.stride = Stride.new()
	c.place = Vector2(x, z)
	c.stride.feet = Clearing.bed(c.place)
	c.yaw = atan2(x - to.x, z - to.y)
	c.pitch = pitch
	await frames(45)


## walks through these places, looks where it goes, a little down
func walk(points: Array, sprint := false, pitch := -0.25) -> void:
	for i in points.size():
		var p: Vector2 = points[i]
		var t := 0
		while c.place.distance_to(p) > (0.9 if i < points.size() - 1 else 0.25) and t < 400:
			t += 1
			var d := p - c.place
			c.yaw = lerp_angle(c.yaw, atan2(-d.x, -d.y), 0.075)
			c.pitch = lerpf(c.pitch, pitch, 0.06)
			f.walk = Vector2(0, -1)
			f.sprint = sprint
			await get_tree().process_frame
	f.walk = Vector2.ZERO
	f.sprint = false


## with a full pot from the counter through the pool, over to the other bank and back
func pool() -> void:
	hour(13.5)
	var l: Liquids = k.get_node("Liquids")
	var pot: Item = k.items.filter(func(it: Item) -> bool: return it.kind == "pot")[0]
	l.brews[pot.id] = Brew.new({water = Hollow.of(pot).room * 0.55, broth = Hollow.of(pot).room * 0.25}, 80.0)
	await put(0.3, -1.3, Vector2(0.6, -4.5))
	k.grab(f.hand(), pot, Grips.best(pot.card, f.hand().side, Vector3(0.12, 0.1, 0), Vector3(0, 0, 1)))
	await frames(60)
	roll(true)
	await frames(12)
	await walk([Vector2(0.5, -3.0), Vector2(0.9, -4.6), Vector2(1.9, -6.3), Vector2(2.1, -8.2)], false, -0.42)
	await frames(8)
	await walk([Vector2(1.4, -6.2), Vector2(0.4, -4.5), Vector2(-0.4, -2.4)], false, -0.20)
	await frames(15)
	roll(false)
	k.release(f.hand())


## from the road over the logs to the kitchen, without a jump
func logs() -> void:
	hour(15.0)
	await put(-0.2, 11.2, Vector2(-1.2, 8.6))
	roll(true)
	await frames(10)
	await walk([Vector2(-1.3, 8.0), Vector2(-1.6, 6.3), Vector2(-2.2, 4.0), Vector2(-1.6, 2.2)], false, -0.34)
	await frames(15)
	roll(false)


## a friend wades past the jetty to the island, in the evening
func pond() -> void:
	hour(18.3)
	c.place = Vector2(-12.0, 6.0)                              # out of the picture
	var o := k.add_cook(77, 1, "")
	var at := Vector2(-17.6, 1.2)
	print("FRIEND drawn things: ", o.runner.find_children("*", "GeometryInstance3D", true, false).filter(func(n: Node3D) -> bool: return n.is_visible_in_tree()).size())
	var way := PackedVector2Array([at, Vector2(-22.0, 1.4), Vector2(-27.0, -0.8), Vector2(-32.5, -3.2), Vector2(-34.2, -3.6)])
	var feet := Clearing.bed(at)
	var cam := main.title_cam
	main.set_process(false)
	cam.make_current()
	main.view.use_camera(cam)
	cam.fov = 58
	var leg := 1
	var eye := Vector3(at.x, 0.0, at.y)
	for i in 330:
		if i == 20:
			roll(true)
		var to := way[leg] - at
		if to.length() < 0.6 and leg < way.size() - 1:
			leg += 1
		at += to.normalized() * minf(to.length(), Stride.RUN * Clearing.pace(at) / 30.0)
		feet = lerpf(feet, k.ground_for(at, feet), 1.0 - exp(-22.0 / 30.0))
		o.yaw = lerp_angle(o.yaw, atan2(-to.x, -to.y), 0.12) if i else atan2(-to.x, -to.y)
		o.place = at
		o.head = Vector3(at.x, Cook.TALL + feet, at.y)
		var s := smoothstep(0.0, 1.0, i / 330.0)              # from beside it to behind it, where the sun goes down
		eye = eye.lerp(Vector3(at.x, 0.0, at.y), 0.10)
		cam.look_at_from_position(eye + Vector3(0.2, 0.75, 3.3).lerp(Vector3(3.7, 0.95, 1.5), s), eye + Vector3(-0.4, 0.05, 0).lerp(Vector3(-0.6, 0.35, 0), s))
		await get_tree().process_frame
	roll(false)
	k.drop_cook(77)
