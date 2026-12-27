extends "res://tests/new_camp.gd"
## Films a meal in the real game out of the cook's eyes, from the first cut to the traveler who takes the bowl:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-method gl_compatibility --resolution 1280x720 --write-movie OUT.avi --fixed-fps 30 res://tests/film_meal.tscn
## The log says at which second it begins (FILM FROM) and ends (FILM TO)

const PACE := 0.62                                           # of the running speed: a film out of somebody's eyes is easier to watch slowly


func tests() -> Array[Callable]:
	return [_film]


func _film() -> void:
	RenderingServer.render_loop_enabled = false
	k.get_node("Day").set_to(18.3, 1)
	main.hud.visible = false
	var l: Liquids = k.get_node("Liquids")
	l.brews[thing("cauldron").id] = Brew.new({"water": 5200.0, "broth": 2600.0, "onion": 500.0, "potato": 500.0, "#potato": 14, "#green": 12}, 88.0)
	l.brews[thing("cauldron").id].melted["~salt"] = l.brews[thing("cauldron").id].amount() * 0.0075
	l._changed = true
	var g: Guests = k.get_node("Guests")
	var e: Evening = k.get_node("Evening")
	Saved.dir = "user://test_%d/" % OS.get_process_id()
	e.on = true
	g.coming = false
	g.next_kids = []
	for i in 3:
		g.call_one()
		await wait(2.5)
	c.place = Vector2(-0.45, -0.95)
	f.look_to(Vector3(0.2, 1.2, 5.0))
	var t := 0.0
	while t < 45.0 and e.slips.size() < 2:
		await wait(0.5)
		t += 0.5
	for n: int in e.slips:
		e.slips[n].want = {what = ["soup"]}
		e.slips[n].say = "something warm, please"
		e.papers._write(n)
	RenderingServer.render_loop_enabled = true
	print("FILM FROM %.2f slips %d" % [Engine.get_process_frames() / 30.0, e.slips.size()])
	await wait(1.6)
	await _meal()
	await look(Vector3(0.3, 1.25, 3.0))
	await wait(5.0)
	print("FILM TO %.2f" % (Engine.get_process_frames() / 30.0))


## the head turns there like a head
func look(p: Vector3) -> void:
	var from := Vector2(c.yaw, c.pitch)
	f.look_to(p)
	var to := Vector2(c.yaw, c.pitch)
	var far := maxf(absf(angle_difference(from.x, to.x)), absf(from.y - to.y))
	var secs := clampf(far / 2.6, 0.12, 0.9)
	var t := 0.0
	while t < secs:
		t += get_process_delta_time()
		var s := smoothstep(0.0, 1.0, minf(t / secs, 1.0))
		f.look_to(p)
		to = Vector2(c.yaw, c.pitch)
		c.yaw = lerp_angle(from.x, to.x, s)
		c.pitch = lerpf(from.y, to.y, s)
		await get_tree().process_frame
	f.look_to(p)
	await wait(0.15)


func walk_to(p: Vector2, secs := 8.0) -> float:
	var t := 0.0
	var v := 0.0
	while t < secs and c.place.distance_to(p) > 0.12:
		var dt := get_process_delta_time()
		var to := p - c.place
		if to.length() > 0.6:
			c.yaw = lerp_angle(c.yaw, atan2(-to.x, -to.y), 1.0 - exp(-5.0 * dt))
			c.pitch = lerpf(c.pitch, -0.28, 1.0 - exp(-4.0 * dt))
		v = minf(minf(v + 2.5 * dt, PACE), 0.12 + to.length() * 0.9)
		f.walk = to.normalized().rotated(c.yaw) * v
		t += dt
		await get_tree().process_frame
	f.walk = Vector2.ZERO
	await wait(0.15)
	return t


## A take that is lost because one click went beside it would cost ten minutes: it tries again
func press(p: Vector3, after := 1.0) -> void:
	var empty := f.hand().held == null
	await super(p, after)
	if empty and f.hand().held == null:
		print("AGAIN at %.2v: %s over %s" % [p, f.job, f.over])
		await super(p + Vector3(0.02, 0.0, 0.0), after)
