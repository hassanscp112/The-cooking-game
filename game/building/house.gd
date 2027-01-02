class_name House
extends Node3D
## A house corner that stands in the world and follows its drawing (HousePlan). `plan` may change at any time: `build()` remakes only the lumps that differ.
## `done` tells how far the work has come, in turns of the building order: with HousePlan.T.all everything is there.

const AT := "res://assets/building/"
static var _paints := {}
var plan := HousePlan.new()
var done := 1e6:
	set(v):
		done = v
		_tell("done", v)
var quiet := true                                            # the first time nothing settles, it has always stood there
var news := {}                                               # what came new with the last build: stone, wood, straw. For the ear
var took := {}                                               # milliseconds, for the checks
var _clock := 0.0
var _came := {}
var _lumps := {}                                             # name: [what it was made from, its nodes]
var _own := {}
var _moving := 0.0


static func picture(name: String) -> Texture2D:
	return load(AT + name + ".webp")


## the paints. `tell` hands over what the land's light needs (ForestFloor.tell), `moss` is the land's own
func dress(tell: Callable, moss: Texture2D) -> void:
	var skins := {
		stone = ["stone", {skin = "stone", skin_n = "stone_n", skin_2 = "stone_warm", skin_2_n = "stone_warm_n"}, {}],
		lime = ["stone", {skin = "lime", skin_n = "lime_n"}, {lime = 1.0, deep = 0.7}],
		oak = ["oak", {skin = "oak", skin_n = "oak_n", ends = "oak_end", ends_n = "oak_end_n"}, {}],
		hazel = ["oak", {skin = "oak", skin_n = "oak_n", ends = "oak_end", ends_n = "oak_end_n"}, {hazel = 1.0}],
		clay = ["clay", {skin = "clay", skin_n = "clay_n", wash = "wash", wash_n = "wash_n"}, {}],
		straw = ["straw", {skin = "straw", skin_n = "straw_n", ends = "straw_end", ends_n = "straw_end_n"}, {}],
		stalks = ["stalks", {}, {}],
		shade = ["shade", {}, {}],
	}
	for k: String in skins:
		var m := ShaderMaterial.new()
		m.shader = load("res://building/%s.gdshader" % skins[k][0])
		for u: String in skins[k][1]:
			m.set_shader_parameter(u, picture(skins[k][1][u]))
		for u: String in skins[k][2]:
			m.set_shader_parameter(u, skins[k][2][u])
		if skins[k][0] in ["stone", "clay"]:
			m.set_shader_parameter("coat", moss)
		tell.call(m)
		_own[k] = m
	_tell("clock", _clock)
	_tell("done", done)


func _tell(what: String, v: Variant) -> void:
	for m: ShaderMaterial in _own.values():
		m.set_shader_parameter(what, v)


func _process(delta: float) -> void:
	_clock += delta
	if _moving > 0.0:
		_moving -= delta
		_tell("clock", _clock if _moving > 0.0 else 1e6)


## puts the house there: its corner at `at`, turned by `yaw`. The foot's top is set so that it looks out of the ground everywhere a wall may ever reach
func stand(at: Vector2, yaw: float, ground: Callable) -> void:
	var b := Basis(Vector3.UP, yaw)
	var top := -INF
	for w in 2:
		for i in 19:
			var q := b * (HousePlan.wall(w) * Vector3(i * 0.5, 0, 0)) + Vector3(at.x, 0, at.y)
			top = maxf(top, ground.call(Vector2(q.x, q.z)))
	transform = Transform3D(b, Vector3(at.x, top + 0.42, at.y))
	var back := transform
	plan.ground = func(x: float, z: float) -> float:
		var q := back * Vector3(x, 0, z)
		return ground.call(Vector2(q.x, q.z)) - back.origin.y


func _when(key: String) -> float:
	if not _came.has(key):
		_came[key] = -100.0 if quiet else _clock
		if not quiet:
			_moving = 0.6
			var k: String = {s = "stone", q = "stone", p = "wood", r = "wood", b = "wood", i = "wood", l = ""}.get(key[0], "")
			news["straw" if key.begins_with("straw") else "wood" if key.begins_with("stave") else "" if key.begins_with("sill") else k] = true
	_keys[key] = true
	return _came[key]


var _keys := {}                                              # the parts of the lump that is being made


func build() -> void:
	var p := plan
	news = {}
	var keep := {}
	for w in 2:
		for k in HouseMason.lumps(p.long[w]):
			var near := p.long[w] - k * HouseMason.LUMP < HouseMason.LUMP * 1.5 + 0.8      # a stone at the end may begin in the lump before the last
			_lump(keep, "foot%d_%d" % [w, k], [p.long[w] if near else 0.0], ["stone", "lime"], func(pens: Array) -> void:
				HouseMason.lump(p, w, k, pens[0], pens[1], _when))
		_lump(keep, "frame%d" % w, [p.long[w], p.tall], ["oak"], func(pens: Array) -> void: HouseCarpenter.wall(p, pens[0], w, _when))
		_lump(keep, "clay%d" % w, [p.long[w], p.tall, p.open[w]], ["clay", "hazel"], func(pens: Array) -> void: HouseDauber.wall(p, pens[0], pens[1], w, _when))
		_lump(keep, "roof%d" % w, [p.long[w]], ["oak", "hazel"], func(pens: Array) -> void: HouseCarpenter.roof(p, pens[0], pens[1], w, _when), true)
		_lump(keep, "inner%d" % w, [p.long[w], p.tall], ["oak", "stone"], func(pens: Array) -> void: HouseCarpenter.inner(p, pens[0], pens[1], w, _when))
		for k in range(1, HouseThatcher.lumps(p, w) + 1):
			var last := k == HouseThatcher.lumps(p, w)
			_lump(keep, "straw%d_%d" % [w, k], [p.long[w] if last else 0.0], ["straw", "hazel", "stalks"], func(pens: Array) -> Array: return HouseThatcher.lump(p, pens[0], pens[1], w, k, _when), true)
	_lump(keep, "shade", [p.long[0], p.long[1]], ["shade"], func(pens: Array) -> void: _shade(pens[0]))
	_lump(keep, "hip", [], ["oak"], func(pens: Array) -> void: HouseCarpenter.hip(p, pens[0], _when), true)
	_lump(keep, "straw_corner", [], ["straw", "hazel", "stalks"], func(pens: Array) -> Array: return HouseThatcher.lump(p, pens[0], pens[1], 0, 0, _when), true)
	for name_: String in _lumps.keys():
		if not keep.has(name_):
			for n: Node in _lumps[name_][1]:
				remove_child(n)
				n.queue_free()
			for k: String in _lumps[name_][3]:
				_came.erase(k)
			_lumps.erase(name_)

## the sky sees less of the ground under a roof and along a wall
func _shade(pen: HousePen) -> void:
	var a := plan.long[0] + 0.9
	var b := plan.long[1] + 0.9
	var nx := int(a / 0.24) + 5
	var nz := int(b / 0.24) + 5
	for j in nz:
		for i in nx:
			var x := minf(-1.0 + i * 0.24, a)
			var z := minf(-1.0 + j * 0.24, b)
			var out := maxf(maxf(-minf(x, z), 0.0), 0.0)
			var left := 1.0
			var deep := minf(x, z)
			if deep < 0.0:
				left = lerpf(0.55, 1.0, smoothstep(0.0, 0.95, Vector2(minf(x, 0.0), minf(z, 0.0)).length()))
			else:
				left = lerpf(0.34, 0.80, smoothstep(0.3, HousePlan.DEEP, deep)) if deep < HousePlan.DEEP else lerpf(0.80, 1.0, smoothstep(HousePlan.DEEP, HousePlan.DEEP + 0.9, deep))
			left = lerpf(left, 1.0, maxf(smoothstep(plan.long[0] - 0.5, a, x), smoothstep(plan.long[1] - 0.5, b, z)))
			pen.dot(Vector3(x, plan.ground.call(x, z) + 0.035, z), Vector3.UP, Vector2.ZERO, Color(left, left, left))
	pen.net(0, nx, nz)


## one lump: made anew when what it follows from has changed. What is `carried` only moves up and down with the walls' height
func _lump(keep: Dictionary, name_: String, from: Array, paints: Array, make: Callable, carried := false) -> void:
	keep[name_] = true
	var key := [from, plan.seed]
	if _lumps.has(name_) and _lumps[name_][0] == key:
		if carried:
			for n: Node3D in _lumps[name_][1]:
				n.position.y = plan.tall - _lumps[name_][2]
		return
	var t := Time.get_ticks_usec()
	var pens := []
	_keys = {}
	for k in paints:
		pens.append(HousePen.new())
	var more: Variant = make.call(pens)
	var nodes := []
	for i in paints.size():
		if paints[i] == "stalks":
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = HouseThatcher.tuft()
			mm.instance_count = (more[0] as PackedFloat32Array).size() / 16
			mm.buffer = more[0]
			var s := MultiMeshInstance3D.new()
			s.multimesh = mm
			s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			nodes.append(s)
		elif not (pens[i] as HousePen).faces.is_empty():
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pens[i].arrays())
			var n := MeshInstance3D.new()
			n.mesh = mesh
			nodes.append(n)
		else:
			continue
		nodes[-1].material_override = _own.get(paints[i])
		if paints[i] == "shade":
			nodes[-1].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nodes[-1].name = name_ + "_" + paints[i]
		nodes[-1].set_meta("paint", paints[i])
	if _lumps.has(name_):
		for n: Node in _lumps[name_][1]:
			remove_child(n)
			n.queue_free()
		for k: String in _lumps[name_][3]:                       # what went may come new again
			if not _keys.has(k):
				_came.erase(k)
	for n: Node in nodes:
		add_child(n)
	_lumps[name_] = [key, nodes, plan.tall, _keys]
	took[name_] = (Time.get_ticks_usec() - t) / 1000.0
