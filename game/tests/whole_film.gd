extends "res://tests/whole.gd"
## A film of it from the cook's own eyes, KEEP a b says which pictures of it are worth keeping:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-method gl_compatibility --write-movie OUT.avi --fixed-fps 30 --resolution 1280x720 res://tests/whole_film.tscn -- _hen_pot   (or _hen_oven, _leg_oven, _goat)

var _from := 0


func tests() -> Array[Callable]:
	super()
	main.hud.visible = false
	o.hot = 0.8
	return [_hen_pot, _hen_oven, _leg_oven, _goat]


func on() -> void:
	_from = Engine.get_frames_drawn()


func off() -> void:
	print("KEEP %d %d" % [_from, Engine.get_frames_drawn()])


func _into(a: Item, v: Item, far: float) -> void:
	var to := v.global_position
	await stand(to.x, -1.10 if absf(to.z) < 0.9 else to.z + far, to)
	await hold(a)
	f.look_to(to + Vector3.UP * (k.rim_of(v) - to.y - 0.04))
	await wait(0.5)
	on()
	await wait(0.6)
	await click()
	await wait(2.0)


func _boils(v: Item, secs: float, long: float) -> void:
	var t := 0.0
	while t < long:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		l.brews[v.id].heat = 99.0
		all.now += dt * secs / long
		all._in_pots(dt * secs / long)
		l.stew.step(dt * secs / long)


func _bakes(secs: float, long: float) -> void:
	var t := 0.0
	while t < long:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		o.hot = 0.8
		for it in o.lying():
			for x: Food in ((it as Animal).here() if it is Animal else [it]):
				o.roaster.bake(x, dt * secs / long)


func _hen_pot() -> void:
	var v := thing("pot")
	k.vanish(thing("ladle"))
	l.brews[v.id] = Brew.new({water = 5000.0}, 95.0)
	await _into(hen(), v, 0.95)
	await _boils(v, 165.0, 6.0)
	f.look_to(Vector3(v.global_position.x, (l.tops[v.id] as Surface).high + 0.01, v.global_position.z))
	await wait(0.5)
	await click()
	await wait(2.0)
	off()


func _roasting(it: Item, secs: float) -> void:
	await at_oven()
	await hold(it)
	f.look_to(o.room.to_global(Vector3(0.14, 0.05, 0.10)))
	await wait(0.5)
	on()
	await wait(0.6)
	await click()
	await wait(1.5)
	await _bakes(secs, 6.0)
	f.look_to((it as Animal).limbs[0].global_position if it is Animal else it.global_position)
	await wait(0.4)
	await click()
	await wait(2.2)
	off()


func _hen_oven() -> void:
	await _roasting(hen(), 140.0)


func _leg_oven() -> void:
	await _roasting(await piece("lamb_leg"), 130.0)


func _goat() -> void:
	var v := thing("bigpot")
	l.brews[v.id] = Brew.new({water = 26000.0}, 95.0)
	await _into(n.all.filter(func(a: Animal) -> bool: return a.kind == "goat")[0], v, 1.0)
	await _boils(v, 165.0, 6.0)
	await wait(1.0)
	off()
