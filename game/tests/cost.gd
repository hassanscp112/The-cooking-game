extends "res://tests/film_wade.gd"
## What does every node's own work take in a frame? Calls each _process and _physics_process by hand and keeps the time.
##   godot --headless --fixed-fps 60 res://tests/cost.tscn -- title | cook [FRAMES] [full | journey]

var _sum := {}
var _most := {}
var _all := []
var _slow := []                                          # [microseconds, which picture, node -> its share]


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	get_tree().root.add_child.call_deferred(main)
	await frames(6)
	k = main.kitchen
	if a[0] != "title":
		main.start()
		main.hud.visible = false
		c = k.my_cook()
		f = k.flat
		(k.get_node("Day") as Day).running = true
		if a.has("guests"):
			k.get_node("Guests").coming = true
	else:
		main.menu.open()
		Net.search(true)
	await frames(240)
	if a.has("watch"):                                       # for godot -d --profiling
		print("WATCH")                                       # one picture a second is written down
		await frames(int(a[1]))
		get_tree().quit()
		return
	if a.has("leave"):                                       # for a friend who comes in later: cost.tscn -- cook 900 full guests leave /tmp/whole
		await frames(int(a[1]))
		FileAccess.open(a[a.find("leave") + 1], FileAccess.WRITE).store_var(k.whole())
		get_tree().quit()
		return
	if a.has("join"):                                        # how long does one stand still while that kitchen comes? join /tmp/whole
		var w: Dictionary = FileAccess.open(a[a.find("join") + 1], FileAccess.READ).get_var()
		k.clear_cooks()
		w.cooks = [[1, 0, ""]]
		w.holds = []
		for p in k.parts.duplicate():
			for how: String in ["unpack_first", "unpack"]:
				if p.has_method(how) and w.parts.has(p.name):
					var t := Time.get_ticks_usec()
					p.call(how, w.parts[p.name])
					var d := Time.get_ticks_usec() - t
					if d > 15000:
						print("JOIN %7.1f ms  %s %s" % [d / 1000.0, p.name, how])
		for i in 2:
			var t := Time.get_ticks_usec()
			k.become(w)
			var d := Time.get_ticks_usec() - t
			await get_tree().process_frame
			print("JOIN all of it %.0f ms, and the picture after that %.0f ms" % [d / 1000.0, (Time.get_ticks_usec() - t - d) / 1000.0])
		get_tree().quit()
		return
	if a.has("jobs"):                                        # what does it cost to ask each job whether it fits what one looks at?
		await _ask_jobs()
		get_tree().quit()
		return
	process_priority = 5000
	var n := int(a[1]) if a.size() > 1 else 600
	var list := []
	for node: Node in get_tree().root.find_children("*", "", true, false):
		if node == self or node.get_script() == null or is_ancestor_of(node):
			continue
		for how: String in ["_process", "_physics_process"]:
			if node.has_method(how) and (node.is_processing() if how == "_process" else node.is_physics_processing()):
				list.append([node, how, "%s %s" % [(node.get_script() as Script).resource_path.trim_prefix("res://"), how], node.process_priority])
	for l: Array in list:
		if l[1] == "_process": (l[0] as Node).set_process(false)
		else: (l[0] as Node).set_physics_process(false)
	list.sort_custom(func(x: Array, y: Array) -> bool: return x[3] < y[3])
	for i in n:
		await get_tree().process_frame
		var whole := 0
		var this := {}
		for l: Array in list:
			if not is_instance_valid(l[0]) or not (l[0] as Node).is_inside_tree():
				continue
			var t := Time.get_ticks_usec()
			(l[0] as Node).call(l[1], 1.0 / 60.0)
			var d := Time.get_ticks_usec() - t
			_sum[l[2]] = _sum.get(l[2], 0) + d
			_most[l[2]] = maxi(_most.get(l[2], 0), d)
			whole += d
			this[l[2]] = this.get(l[2], 0) + d
		_all.append(whole)
		_slow.append([whole, i, this])
	var keys := _sum.keys()
	keys.sort_custom(func(x: String, y: String) -> bool: return _sum[x] > _sum[y])
	_all.sort()
	print("COST usual %.2f ms, 99 %% under %.2f, most %.2f" % [_all[n / 2] / 1000.0, _all[int(n * 0.99)] / 1000.0, _all[-1] / 1000.0])
	_slow.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	for l: Array in _slow.slice(0, 14):                      # the worst pictures, and who made them so: more than it usually takes
		var who := (l[2] as Dictionary).keys()
		who.sort_custom(func(x: String, y: String) -> bool: return l[2][x] - _sum[x] / float(n) > l[2][y] - _sum[y] / float(n))
		print("COST picture %4d  %6.2f ms: %s" % [l[1], l[0] / 1000.0, ", ".join(who.slice(0, 4).map(func(x: String) -> String: return "%s %.1f" % [x.get_slice(" ", 0), l[2][x] / 1000.0]))])
	for x: String in keys.slice(0, 32):
		print("COST %7.3f ms  most %7.2f  %s" % [_sum[x] / 1000.0 / n, _most[x] / 1000.0, x])
	get_tree().quit()


func _ask_jobs() -> void:
	const TIMES := 200
	for pitch: float in [0.35, 0.9, 0.0]:
		c.pitch = -pitch
		await frames(20)
		var hit: Dictionary = f._find()
		var took := {}
		for j in f.jobs:
			var t := Time.get_ticks_usec()
			for i in TIMES:
				if j.fits(null, hit) == null and not j.no_place:
					j.fits_place(null, hit)
			took[(j.get_script() as Script).resource_path.get_file()] = (Time.get_ticks_usec() - t) / float(TIMES)
		var all: float = took.values().reduce(func(x: float, y: float) -> float: return x + y, 0.0)
		var names := took.keys()
		names.sort_custom(func(x: String, y: String) -> bool: return took[x] > took[y])
		print("JOBS looking at ", hit.get("collider"), ": ", took.size(), " jobs, ", snappedf(all / 1000.0, 0.01), " ms")
		for n: String in names.slice(0, 14):
			print("JOBS    %6.1f us  %s" % [took[n], n])
	var ev := k.get_node("Evening")
	var n := Time.get_ticks_usec()
	var keep: Dictionary = ev.to_keep()
	var t1 := Time.get_ticks_usec()
	var whole := k.whole()
	var t2 := Time.get_ticks_usec()
	var raw := var_to_bytes({cart = keep, whole = whole})
	var t3 := Time.get_ticks_usec()
	var small := raw.compress(FileAccess.COMPRESSION_ZSTD)
	var t4 := Time.get_ticks_usec()
	print("JOBS saving: to_keep %.1f, whole %.1f, to bytes %.1f (%d KB), smaller %.1f ms (%d KB)" % [(t1 - n) / 1000.0, (t2 - t1) / 1000.0, (t3 - t2) / 1000.0, raw.size() / 1024, (t4 - t3) / 1000.0, small.size() / 1024])
	for p in k.parts:
		if p.has_method("pack"):
			n = Time.get_ticks_usec()
			p.pack()
			if Time.get_ticks_usec() - n > 250:
				print("JOBS    pack %.2f ms  %s" % [(Time.get_ticks_usec() - n) / 1000.0, p.name])
	for i in 3:
		n = Time.get_ticks_usec()
		var can: Dictionary = ev.can()
		t1 = Time.get_ticks_usec()
		var w := Wishes.pick("hood", can, ev._luck)
		t2 = Time.get_ticks_usec()
		k.get_node("Guests").call_one()
		t3 = Time.get_ticks_usec()
		print("JOBS somebody comes: can %.1f, wish %.1f, call %.1f ms, %s" % [(t1 - n) / 1000.0, (t2 - t1) / 1000.0, (t3 - t2) / 1000.0, w.get("say", "")])
	var parts := {"look_round": func() -> void: f.look_round(1.0 / 60.0), "cook.frame": func() -> void: c.frame(1.0 / 60.0), "hands.frame": func() -> void: f.frame(1.0 / 60.0), "    _see": f._see, "    _find": f._find,
		"    _idle": func() -> void: f._idle(1.0 / 60.0), "    _left_hand": func() -> void: f._left_hand(1.0 / 60.0), "cook.after": func() -> void: c.after(1.0 / 60.0)}
	for what: String in parts:
		var t := Time.get_ticks_usec()
		for i in TIMES:
			parts[what].call()
		print("JOBS of every picture: %6.1f us  %s" % [(Time.get_ticks_usec() - t) / float(TIMES), what])
