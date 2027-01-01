extends "res://tests/pan_play.gd"
## Like pan_play.tscn, to look at food while it cooks, from right above and as near as a cook bends down:
##   near [HIGH] [BACK] [FOV] (the camera over the pan), where_all (the places of all stations)


func _do(line: String) -> void:
	var w := line.split(" ", false)
	if w.is_empty():
		return
	var k := main.kitchen
	match w[0]:
		"near":
			var p := InPan.pan(k).global_position
			var h := float(w[1]) if w.size() > 1 else 0.34
			var back := float(w[2]) if w.size() > 2 else 0.22
			await super._do("cam %f %f %f %f %f %f %s" % [p.x, p.y + h, p.z - back, p.x, p.y + 0.01, p.z, w[3] if w.size() > 3 else "40"])
		"where_all":
			for n in k.parts:
				if n is Node3D:
					print("PART ", n.name, " ", (n as Node3D).global_position)
			print("PAN ", InPan.pan(k).global_position, " COOK ", k.my_cook().global_position)
		"kinds":
			for kind: String in Foods.ALL:
				var c: Dictionary = Cards.all.get(kind, {})
				print("FOOD %s script %s larder %s food %s mass %s" % [kind, c.get("script", "-"), Larder.has(kind), c.get("food", false), c.get("mass")])
			for kind: String in Cards.all:
				if Cards.all[kind].get("food", false) and not Foods.has(kind):
					print("OTHER %s script %s larder %s" % [kind, Cards.all[kind].get("script", "-"), Larder.has(kind)])
		"stir":                                              # stir [SECONDS] [FAR]: a turner goes round in it
			await _stir(float(w[1]) if w.size() > 1 else 2.0, float(w[2]) if w.size() > 2 else 0.06)
		"fry":                                               # fry SECONDS [HEAT]: so much longer
			if w.size() > 2:
				_fry().irons[InPan.pan(k).id].heat = float(w[2])
			for n in int(w[1]):
				await super._do("brown 1")
				_fry()._report()
				await super._do("wait 0.05")
		"clean":                                             # an empty pan, all food in it gone
			_clean()
		"try":                                               # try KIND HOW [HEAT] [OIL] [SECONDS,SECONDS ...]: HOW is whole, sliced, half or chopped. One picture after each
			await _try(w[1], w[2], float(w[3]) if w.size() > 3 else 0.6, float(w[4]) if w.size() > 4 else 10.0, w[5] if w.size() > 5 else "0,20,40,60")
		_:
			await super._do(line)


func _stir(secs: float, far: float) -> void:
	var pan := InPan.pan(main.kitchen)
	var was := Vector3.INF
	var s := 0.0
	while s < secs:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		s += dt
		var a := s * 4.2
		var r := far * (0.35 + 0.65 * absf(sin(s * 1.3)))
		var at := pan.drawn() * Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * r, 0.009, sin(a) * r))
		_fry().also[pan.id] = [[at, (at.origin - was) / maxf(dt, 0.001) if was != Vector3.INF else Vector3.ZERO]]
		was = at.origin
	_fry().also.clear()


func _clean() -> void:
	var k := main.kitchen
	var pan := InPan.pan(k)
	for b in _fry().irons[pan.id].t.bits.duplicate():
		if k.thing(b.id):
			k.vanish(k.thing(b.id), false)
	var soups := k.get_node("Liquids") as Liquids
	if soups.brews.has(pan.id):
		soups.brews[pan.id].parts.clear()
		soups.brews[pan.id].melted.clear()
	var i: Skillet = _fry().irons[pan.id]
	i.juice = 0.0
	i.due.clear()
	i.scorch = 0.0
	i.crusts.clear()
	i.specks = 0.0
	i.smoke = 0.0


func _try(kind: String, how: String, heat: float, oil: float, at: String) -> void:
	var k := main.kitchen
	_clean()
	await super._do("wait 0.1")
	var pan := InPan.pan(k)
	var i: Skillet = _fry().irons[pan.id]
	i.heat = heat
	if oil > 0.0:
		k.get_node("Liquids").fill(pan, {oil = oil}, 20.0)
	var f := k.make(kind, k.new_id(), Transform3D(Basis(), Vector3(0.0, Kitchen.TOP + 0.6, -0.1)))
	if not f is Food:
		f.set_boss(k.me())
		f.global_position = pan.global_position + Vector3.UP * 0.08
		f.reset_physics_interpolation()
		f.fly(Vector3.ZERO, Vector3.ZERO)
	else:
		var some: Array[Food] = [f as Food]
		if how == "sliced":
			some = InPan.cut(k, f, 0.010)
		elif how == "half":
			some = InPan.cut(k, f, (f as Food).box()[0].y if f.traits.axis == 1 else (f as Food).box()[0].z)
		elif how == "chopped":
			some = InPan.chopped(k, f, 0.010, 0.010)
		some = some.slice(0, 6)
		InPan.fill(k, some)
	await super._do("wait 1.2")
	var was := 0.0
	for t in at.split(","):
		for k_ in int(float(t) - was):                       # a second at a time: what comes out of the food has to get into the pan, and lies down there
			await super._do("brown 1")
			_fry()._report()
			await super._do("wait 0.05")
		was = float(t)
		await super._do("wait 0.15")
		await super._do("shot %s_%s_%03d" % [kind, how, int(t)])
		for b in i.t.bits:
			if k.thing(b.id) is Food:
				var o := k.thing(b.id) as Food
				print("PIECE %d limp %.2f worn %s ringed %s box %s turn %.2f dice %s fine %s" % [o.id, o.limp, o.worn, o.ringed, o.box()[0], (o.box()[1] as Basis)[o.sags].y, o.dice != null, o._fine])
		print("TRY %s %s %s heat %.2f fat %.1f juice %.1f sauce %.1f in pan %d | %s" % [kind, how, t, i.heat, i.fat(), i.juice, i.sauce, i.t.bits.size(),
				" ".join(i.t.bits.slice(0, 2).map(func(b: Tumble.Bit) -> String: return "d%.2f b%.2f gone %.2f melted %.2f" % [_fry().sears[b.id].done, _fry().sears[b.id].average(), _fry().sears[b.id].gone, _fry().sears[b.id].melted]))])
