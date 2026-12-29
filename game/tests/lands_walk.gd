extends SceneTree
## Walks through a country and looks for hitches: how long the land's own work takes in every frame, while squares come and go.
##   godot --headless -s res://tests/lands_walk.gd -- LAND [METRES A SECOND] [PICTURES A SECOND]
## Without --headless the graphics side counts too ("whole frame"), but a computer without a graphics card draws slowly.
func _init() -> void:
	for i in 5:
		await process_frame
	var said := OS.get_cmdline_user_args()
	var fast := float(said[1]) if said.size() > 1 else 6.0
	var rate := float(said[2]) if said.size() > 2 else 60.0
	var drawn := DisplayServer.get_name() != "headless"
	var l := Land.of(said[0]) as Country
	root.add_child(l)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 62.0
	cam.far = 9000.0
	cam.current = true
	l.show_hour(15.0)
	l.set_process(false)
	var way := 0.0
	var i := 0
	var eye := l.line[0] + Vector3.UP * 1.65
	cam.look_at_from_position(eye, l.line[8] + Vector3.UP * 1.65)
	var t := Time.get_ticks_usec()
	l.arrive(eye)
	print("arrive ", (Time.get_ticks_usec() - t) / 1000, " ms, squares ", l.plots.size())
	for k in 3:
		l._process(0.016)
		await process_frame
	for p: Plot in l.plots.values():
		p.slowest = 0
	var times: Array[int] = []
	var frames: Array[int] = []
	var bad := []
	var did := {}
	var steps := {}
	var most := 0
	var came := {}
	while i < l.line.size() - 10:
		way += fast / rate
		while i < l.line.size() - 10 and way > l.line[i].distance_to(l.line[i + 1]):
			way -= l.line[i].distance_to(l.line[i + 1])
			i += 1
		eye = l.line[i].lerp(l.line[i + 1], way / l.line[i].distance_to(l.line[i + 1]))
		eye.y = l.ground(eye.x, eye.z) + 1.65
		cam.look_at_from_position(eye, eye.lerp(l.line[i + 9] + Vector3.UP * 1.65, 1.0))
		var before := l.plots.size()
		for p: Plot in l.plots.values():
			did[p.name] = [p.steps, p.there, p.goes]
		t = Time.get_ticks_usec()
		l._process(1.0 / rate)
		var took := Time.get_ticks_usec() - t
		times.append(took)
		var f := Time.get_ticks_usec()
		await process_frame
		var whole := took + Time.get_ticks_usec() - f
		frames.append(whole)
		if times.size() > 5:
			var what := ["%d>%d squares" % [before, l.plots.size()]]
			for p: Plot in l.plots.values():
				if did.get(p.name) != [p.steps, p.there, p.goes]:
					what.append("%s step %d%s%s" % [p.name, p.steps, " shows" if p.there else "", " goes" if p.goes else ""])
			bad.append([whole if drawn else took, roundi(eye.z), what])
		most = maxi(most, l.plots.size())
		for p: Plot in l.plots.values():
			steps[p.name] = [p.slowest, p.slowest_was, p.steps]
			if p.there:
				came[p.name] = true
	var sorted := times.duplicate()
	sorted.sort()
	print("frames ", times.size(), ", land's own work: half under ", sorted[sorted.size() / 2], " us, 99 of 100 under ", sorted[sorted.size() * 99 / 100], ", longest ", sorted[-1])
	frames.sort()
	print("whole frame: half under ", frames[frames.size() / 2], " us, 99 of 100 under ", frames[frames.size() * 99 / 100], ", longest ", frames[-1])
	var idle := []                                           # frames in which no square was on its way
	var busy := []
	for b: Array in bad:
		(busy if b[2].size() > 1 else idle).append(b[0])
	idle.sort()
	busy.sort()
	print("middle of the frames with nothing on its way ", idle[idle.size() / 2], " us (", idle.size(), "), with a square coming or going ", busy[busy.size() / 2], " us (", busy.size(), ")")
	bad.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("the longest: ", bad.slice(0, 14))
	print("squares at once ", most, ", came ", came.size(), ", slowest step of each ", steps)
	quit()
