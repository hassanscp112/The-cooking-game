extends "res://ride/tests/run.gd"
## Our horse without the cart, with a controller alone: thumbs and triggers do everything.
##   godot --headless --fixed-fps 60 res://ride/tests/pad.tscn -- rides_ journey       (also: unloads_; OUT=dir and a screen: looks_)

var h := Thumb.new()


func _enter_tree() -> void:
	if h.get_parent() == null:
		add_child(h)


func mounts_() -> void:
	await beside()
	h.c = c
	var t_ := await h.human(saddle, func() -> bool: return f.job == "ride", 5.0)
	check("one finds its back", t_ >= 0.0, [snappedf(t_, 0.1), how()])
	await h.squeeze(0)
	var n := 0
	while not c.gets_out.is_valid() and n < 300:
		n += 1
		await frames(1)
	check("the right trigger: you sit on it", r.rider == c.peer and c.sits.is_valid(), "after %.2f s" % (n / fps()))


## out of the camp by looking where one rides
func _steers(goal: Vector2, fast := false, most := 25.0) -> bool:
	var n := 0
	while n < most * fps():
		n += 1
		var d := goal - Vector2(horse.position.x, horse.position.z)
		if d.length() < 2.2:
			return true
		var off := angle_difference(horse.yaw, atan2(-d.x, -d.y))
		h.left(Vector2(clampf(-off * 1.6, -1.0, 1.0), -1.0 if absf(off) < 1.2 else 0.0).limit_length(1.0))
		if fast and n == 60:
			h.tap(JOY_BUTTON_LEFT_STICK)
		await get_tree().process_frame
		_mind()
	return false


func rides_() -> void:
	await mounts_()
	var from := horse.position
	await secs(1.0)
	check("sticks at rest, no step", horse.position.distance_to(from) < 0.02)
	var yaw := horse.yaw
	h.left(Vector2(-1, 0))
	await secs(0.8)
	check("the left stick to the left turns it there", angle_difference(yaw, horse.yaw) > 0.6, rad_to_deg(angle_difference(yaw, horse.yaw)))
	yaw = horse.yaw
	h.left(Vector2(1, 0))
	await secs(0.8)
	check("and to the right", angle_difference(yaw, horse.yaw) < -0.6, rad_to_deg(angle_difference(yaw, horse.yaw)))
	h.left(Vector2.ZERO)
	check("the camp's way out", await _steers(Vector2(-7.3, 4.0)) and await _steers(Vector2(-8.0, 13.0)), horse.position)
	check("onto the road", await _steers(Vector2(-11.2, 14.9)) and await _steers(Vector2(-15.0, 14.1)), horse.position)
	h.left(Vector2(0, -1))
	await secs(1.5)
	check("forwards it trots", absf(r.v - Ride.TROT) < 0.5, r.v)
	h.left(Vector2(0, -0.6))
	await secs(1.5)
	check("half the way is slower", r.v > 0.4 and r.v < Ride.TROT * 0.8, r.v)
	var at := _near_road()
	var all: Array = Clearing.camp().road
	check("pressed in, it gallops", await _steers(Vector2(all[mini(at + 24, all.size() - 1)][0], all[mini(at + 24, all.size() - 1)][1]), true) and fastest_ > Ride.TROT + 0.8, [fastest_, horse.position])
	h.left(Vector2(0, 1))
	await secs(2.4)
	check("back: it stops and steps back", r.v <= 0.0, r.v)
	h.left(Vector2.ZERO)
	await secs(1.5)
	check("let go: it stands", r.v == 0.0, r.v)
	yaw = c.yaw
	h.right(Vector2(0.7, 0))
	await secs(0.5)
	h.right(Vector2.ZERO)
	check("the right stick looks around", absf(angle_difference(c.yaw, yaw)) > 0.2, [yaw, c.yaw])
	await h.tap(JOY_BUTTON_A)
	await secs(2.0)
	check("A gets one down", r.rider == 0 and not c.sits.is_valid(), c.place)
	h.left(Vector2(0, -1))
	await secs(0.6)
	h.left(Vector2.ZERO)
	check("and one walks again", c.stride.v.length() > 0.5 or c.place.distance_to(Vector2(horse.position.x, horse.position.z)) > 1.2, c.stride.v)


## what stands on the glass meanwhile
func looks_() -> void:
	RenderingServer.render_loop_enabled = true
	main.hud.visible = true
	await beside()
	h.c = c
	await h.human(saddle, func() -> bool: return f.job == "ride", 5.0)
	await secs(0.6)
	await _snap_("horse_up")
	await h.squeeze(0)
	await secs(2.5)
	for i in 5:
		await secs(0.35)
		await _snap_("horse_%d" % i)
	h.left(Vector2(0, -0.8))
	await secs(1.5)
	await _snap_("horse_trots")
	h.left(Vector2.ZERO)


func _snap_(title: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT").path_join(title + ".png"))
