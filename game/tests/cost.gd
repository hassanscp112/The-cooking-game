extends "res://tests/film_wade.gd"
## What does every node's own work take in a frame? Calls each _process and _physics_process by hand and keeps the time.
##   godot --headless --fixed-fps 60 res://tests/cost.tscn -- title | cook [FRAMES] [full | journey]

var _sum := {}
var _most := {}
var _all := []
var _frames := 0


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
		print("WATCH")
		await frames(300)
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
		for l: Array in list:
			if not is_instance_valid(l[0]) or not (l[0] as Node).is_inside_tree():
				continue
			var t := Time.get_ticks_usec()
			(l[0] as Node).call(l[1], 1.0 / 60.0)
			var d := Time.get_ticks_usec() - t
			_sum[l[2]] = _sum.get(l[2], 0) + d
			_most[l[2]] = maxi(_most.get(l[2], 0), d)
			whole += d
		_all.append(whole)
	var keys := _sum.keys()
	keys.sort_custom(func(x: String, y: String) -> bool: return _sum[x] > _sum[y])
	_all.sort()
	print("COST usual %.2f ms, 99 %% under %.2f, most %.2f" % [_all[n / 2] / 1000.0, _all[int(n * 0.99)] / 1000.0, _all[-1] / 1000.0])
	for x: String in keys.slice(0, 32):
		print("COST %7.3f ms  most %7.2f  %s" % [_sum[x] / 1000.0 / n, _most[x] / 1000.0, x])
	get_tree().quit()
