extends "res://tests/pan_play.gd"
## Like pan_play.tscn, to look at food while it cooks, from right above and as near as a cook bends down:
##   near [HIGH] [BACK] [FOV] (the camera over the pan), where_all (the places of all stations)
## and to film it, with --write-movie: the cook stands at the pan (cook), takes the turner (take pan_turner), stirs (sweep), turns pieces over
## (turn_each), while the fire works so many times faster (lapse)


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
		"grain":                                             # grain KIND GRAMS HEAT OIL SECONDS,SECONDS ... [still|stay]: loose things in the pan, a spoon goes round in them. stay: nobody stirs, and they are still there afterwards
			await _grain(w[1], float(w[2]), float(w[3]), float(w[4]), w[5], w.size() > 6, w.size() > 6 and w[6] == "stay")
		"many":                                              # many KIND N: so many whole ones fall into the pan
			var on := OnStation.new(k)
			for i in int(w[2]):
				var o := on.pieces(w[1], "whole")[0]
				on._drop(o, InPan.pan(k).global_position + Vector3(0.06 * cos(i * 2.4), 0.05, 0.06 * sin(i * 2.4)) * Vector3(sqrt((i + 1.0) / float(w[2])), 1.0, sqrt((i + 1.0) / float(w[2]))))
				await super._do("wait 0.12")
		"add":                                               # add KIND HOW [MOST]: so many pieces fall on top of what is in the pan, nothing is cleaned away. thick: slices of 2 cm
			await _add(w[1], w[2], int(w[3]) if w.size() > 3 else 6)
		"mix":                                               # mix [N]: as if somebody had tossed it N times, everything lands anew somewhere in the pan
			for n in (int(w[1]) if w.size() > 1 else 1):
				var t := (_fry().irons[InPan.pan(k).id] as Skillet).t
				for b in t.bits:
					var in_it := t.now.affine_inverse() * b.at.origin
					var a := randf() * TAU
					var to := Vector3(cos(a), 0, sin(a)) * 0.075 * sqrt(randf())
					t.turn_over(b, Vector3(cos(a), 0, sin(a)))
					b.v += (to - in_it) * Vector3(1, 0, 1) * (Tumble.G / (2.0 * b.v.y))
				await super._do("wait 0.9")
		"cook":                                              # cook [SIDE] [BACK]: I stand at the pan and look into it
			var p := InPan.pan(k).global_position
			k.my_cook().place = Vector2(p.x + (float(w[1]) if w.size() > 1 else 0.0), p.z - (float(w[2]) if w.size() > 2 else 0.62))
			await _look(func() -> Vector3: return InPan.pan(k).global_position + Vector3.UP * 0.02, 0.4)
		"lapse":                                             # lapse SECONDS SPEED: the film goes on, the fire works so many times as fast
			_speed = float(w[2])
			await super._do("wait " + w[1])
			_speed = 1.0
		"speed":                                             # speed X: from now on, while I do something else
			_speed = float(w[1])
		"gentle":                                            # gentle HEAT: the pan never gets hotter than that from now on, as over fewer coals
			_most = float(w[1])
		"clip":                                              # clip NAME: from here on it is filmed. endclip: that was it. It says which pictures of the film these are
			RenderingServer.render_loop_enabled = true
			print("CLIP %s from %d" % [w[1], Engine.get_process_frames()])
		"endclip":
			print("CLIP ends %d" % Engine.get_process_frames())
			RenderingServer.render_loop_enabled = false
		"crack_one":                                         # crack_one X Z: an egg out of the nest, by hand, over this place in the pan
			var shell: EggShell = k.items.filter(func(x: Item) -> bool: return x is EggShell and x.shelved)[0]
			await _look(func() -> Vector3: return shell.global_position + Vector3.UP * 0.01, 0.4)
			await super._do("click")
			await super._do("wait 0.5")
			await _look(func() -> Vector3: return InPan.pan(k).global_position + Vector3(float(w[1]), 0.02, float(w[2])), 0.4)
			k.flat.grip = true
			await super._do("wait 0.45")
			k.flat.grip = false
			await super._do("wait 0.2")
			k.flat.grip = true
			await super._do("wait 0.1")
			await super._do("drag 0 0.24 0.4")
			await super._do("wait 0.15")
			k.flat.grip = false
			await super._do("wait 0.4")
		"drop_it":                                           # what is in my hand goes back to where it belongs
			await super._do("home")
		"sweep":                                             # sweep SECONDS: I stir with what is in my hand
			k.flat.look_to(InPan.pan(k).global_position + Vector3.UP * 0.01)
			k.flat.grip = true
			await super._do("wait 0.05")
			var t_ := 0.0
			while t_ < float(w[1]):
				await get_tree().process_frame
				var dt := get_process_delta_time()
				t_ += dt
				k.flat.drag += Vector2(cos(t_ * 5.2) * 0.62, sin(t_ * 7.1) * 0.34) * dt
			k.flat.grip = false
			await super._do("wait 0.3")
		"turn_each":                                         # turn_each [MOST]: a click of the turner for each piece
			var bits: Array = (_fry().irons[InPan.pan(k).id] as Skillet).t.bits.duplicate()
			for b: Tumble.Bit in bits.slice(0, int(w[1]) if w.size() > 1 else 9):
				await _look(func() -> Vector3: return b.at.origin, 0.25)
				await super._do("click")
				await super._do("wait 0.55")
		"clean":                                             # an empty pan, all food in it gone
			_clean()
		"try":                                               # try KIND HOW [HEAT] [OIL] [SECONDS,SECONDS ...] [turn]: HOW is whole, sliced, half or chopped. One picture after each. turn: somebody turns it over before each
			await _try(w[1], w[2], float(w[3]) if w.size() > 3 else 0.6, float(w[4]) if w.size() > 4 else 10.0, w[5] if w.size() > 5 else "0,20,40,60", w.size() > 6)
		"at":                                                # at STATION KINDS HOW [SECONDS,SECONDS ...]: the same elsewhere. STATION is pan, pot, dry, skewer, embers, oven or plate; KINDS may be several, with a + between them
			await _at(w[1], w[2], w[3], w[4] if w.size() > 4 else "0,30,60")
		_:
			await super._do(line)


var _speed := 1.0                # so many times as fast as life
var _most := 9.0
var _more := 0.0
var _where := "pan"              # which station that is, and what lies there
var _some: Array[Item] = []
var _on: OnStation


func _process(dt: float) -> void:
	super(dt)
	if main.kitchen and _most < 1.0 and InPan.pan(main.kitchen):
		var i: Skillet = _fry().irons.get(InPan.pan(main.kitchen).id)
		if i:
			i.heat = minf(i.heat, _most)
	if _speed <= 1.0 or main.kitchen == null:
		return
	if _on == null:
		_on = OnStation.new(main.kitchen)
	_more += dt * (_speed - 1.0)
	var h := 0.125 if _where == "pan" else 0.25
	while _more >= h:
		_more -= h
		_on.step(_where, _some, h)
		var loose := Grains.at(main.kitchen).lot(InPan.pan(main.kitchen)) if _where == "pan" else null
		if loose and loose.grams() > 0.5:
			Grains.at(main.kitchen)._cooks(h)
	if _where == "pan":
		_fry()._report()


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


func _add(kind: String, how: String, most: int) -> void:
	var k := main.kitchen
	var f := OnStation.new(k).pieces(kind, "whole")[0] as Food
	var some: Array[Food] = [f]
	match how:
		"sliced":
			some = InPan.cut(k, f, 0.010)
		"thick":
			some = InPan.cut(k, f, 0.020)
		"half":
			some = InPan.cut(k, f, (f.box()[0] as Vector3).y if f.traits.axis == 1 else (f.box()[0] as Vector3).z)
		"wedges":
			some = InPan.cut(k, f, (f.box()[0] as Vector3).y if f.traits.axis == 1 else (f.box()[0] as Vector3).z, 1)
		"chopped":
			some = InPan.chopped(k, f, 0.010, 0.010)
	for o in some.slice(most):
		k.vanish(o)
	InPan.fill(k, some.slice(0, most))
	await super._do("wait 1.2")


func _try(kind: String, how: String, heat: float, oil: float, at: String, turn := false) -> void:
	var k := main.kitchen
	_clean()
	await super._do("wait 0.1")
	var pan := InPan.pan(k)
	var i: Skillet = _fry().irons[pan.id]
	i.heat = heat
	if oil > 0.0:
		k.get_node("Liquids").fill(pan, {oil = oil}, 20.0)
	var f := OnStation.new(k).pieces(kind, "whole")[0]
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
		if turn and float(t) > 0.0:
			for b in i.t.bits:
				i.t.turn_over(b, Vector3(1, 0, 0.2))
			await super._do("wait 1")
		was = float(t)
		await super._do("wait 0.15")
		await super._do("shot %s_%s_%03d" % [kind, how, int(t)])
		for b in i.t.bits:
			if k.thing(b.id) is Food:
				var o := k.thing(b.id) as Food
				print("PIECE %d limp %.2f worn %s ringed %s box %s turn %.2f dice %s fine %s" % [o.id, o.limp, o.worn, o.ringed, o.box()[0], (o.box()[1] as Basis)[o.sags].y, o.dice != null, o._fine])
		print("TRY %s %s %s heat %.2f fat %.1f juice %.1f sauce %.1f in pan %d | %s" % [kind, how, t, i.heat, i.fat(), i.juice, i.sauce, i.t.bits.size(),
				" ".join(i.t.bits.slice(0, 2).map(func(b: Tumble.Bit) -> String: return "d%.2f b%.2f most %.2f gone %.2f melted %.2f" % [_fry().sears[b.id].done, _fry().sears[b.id].average(), Array(_fry().sears[b.id].brown).max(), _fry().sears[b.id].gone, _fry().sears[b.id].melted]))])


func _grain(kind: String, grams: float, heat: float, oil: float, at: String, still: bool, stay := false) -> void:
	var k := main.kitchen
	_clean()
	await super._do("wait 0.1")
	var pan := InPan.pan(k)
	var i: Skillet = _fry().irons[pan.id]
	var g := Grains.at(k)
	i.heat = heat
	if oil > 0.0:
		k.get_node("Liquids").fill(pan, {oil = oil}, 20.0)
	g.give(pan, Lot.handful({kind: grams}), Vector2.ZERO, 0.08)
	await super._do("wait 1.0")
	var was := 0.0
	for t in at.split(","):
		for n in int(float(t) - was):
			i.heat = heat
			for q in 4:
				g._cooks(0.25)
			for q in 0 if still else 6:
				var a := (n * 6 + q) * 0.9
				var r := 0.05 * absf(sin(n * 1.7 + q))
				g.stir(pan, Vector2(cos(a), sin(a)) * r, 0.045, 0.3, Vector2(-sin(a), cos(a)) * 0.045)
			await super._do("wait 0.05")
		was = float(t)
		await super._do("wait 0.2")
		await super._do("shot %s_%03d%s" % [kind, int(t), "_still" if still else ""])
		var l := g.lot(pan)
		print("TRY %s %s heat %.2f: %.0f g, done %.2f crust %.2f toast %.2f drunk %.1f oil %.1f at %.0f degrees, in the pan %s" % [kind, t, i.heat, l.grams(), l.done, l.crust, l.toast, l.drunk, l.oil, l.heat, i.brew.parts if i.brew else {}])
	if not stay:
		g.lot(pan).clear()


func _at(station: String, kinds: String, how: String, at: String) -> void:
	var on := OnStation.new(main.kitchen)
	var some: Array[Item] = []
	for kind in kinds.split("+"):
		some.append_array(on.pieces(kind, how, 2 if station == "skewer" else 5))
	some = await on.put(station, some)
	_where = station
	_some = some
	if some.is_empty():
		print(station, " does not take ", kinds)
		return
	await super._do("wait 0.4")
	var eye := on.eye(station, some)
	if station == "oven":
		var from: Vector3 = (main.kitchen.get_node("Oven") as Oven).room.to_global(Vector3(0.10, 0.17, 0.42))
		await super._do("cam %f %f %f %f %f %f 50" % [from.x, from.y, from.z, eye.x, eye.y, eye.z])
	else:
		await super._do("cam %f %f %f %f %f %f %s" % [eye.x, eye.y + (0.42 if station in ["pot", "dry"] else 0.30), eye.z - 0.16, eye.x, eye.y, eye.z, "36" if station in ["pot", "dry"] else "40"])
	var was := 0.0
	for t in at.split(","):
		for n in int(float(t) - was):
			await on.second(station, some)
			if station == "skewer" and n % 8 == 7:
				on.turn()
			if n % 4 == 3:
				await get_tree().physics_frame
		was = float(t)
		await super._do("wait 0.4")
		if station == "pot":                                 # its colour is mixed in pictures that nobody draws meanwhile
			on.soups.flows[on.pot().id].begin(on.soups.brews[on.pot().id].colour())
			await super._do("wait 0.1")
		await super._do("shot %s_%s_%s_%03d" % [station, kinds.replace("+", "_"), how, int(t)])
		var there := some.filter(func(o: Variant) -> bool: return is_instance_valid(o) and main.kitchen.thing(o.id) != null)
		print("AT %s %s %s %s: %d left | %s" % [station, kinds, how, t, there.size(), " ".join(there.slice(0, 2).map(func(o: Item) -> String:
			var m := on.all.of(o)
			return "%s d%.2f b%.2f gone %.2f melted %.2f worn %s" % [o.kind, m.done, m.brown, m.gone, m.melted, (o as Food).worn if o is Food else Vector3.ZERO]))])
		if station in ["pot", "dry"]:
			print("   in it ", on.soups.brews[on.pot().id].parts, " looks ", on.soups.brews[on.pot().id].colour(), " pure ", on.soups.brews[on.pot().id].pure())
