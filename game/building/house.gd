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
	_seen[key] = true
	return _came[key]


var _seen := {}


func build() -> void:
	var p := plan
	_seen = {}
	var keep := {}
	for w in 2:
		for k in int(ceil(p.long[w] / HouseMason.LUMP)):
			if p.long[w] - k * HouseMason.LUMP <= HouseMason.LUMP * 0.5 and k > 0:
				continue
			var left := p.long[w] - k * HouseMason.LUMP
			_lump(keep, "foot%d_%d" % [w, k], [left if left < HouseMason.LUMP * 1.5 + 0.5 else 0.0], ["stone", "lime"], func(pens: Array) -> void:
				HouseMason.lump(p, w, k, pens[0], pens[1], _when))
		_lump(keep, "frame%d" % w, [p.long[w], p.tall], ["oak"], func(pens: Array) -> void: HouseCarpenter.wall(p, pens[0], w, _when))
		_lump(keep, "clay%d" % w, [p.long[w], p.tall, p.open[w]], ["clay", "hazel"], func(pens: Array) -> void: HouseDauber.wall(p, pens[0], pens[1], w, _when))
		_lump(keep, "roof%d" % w, [p.long[w]], ["oak", "hazel"], func(pens: Array) -> void: HouseCarpenter.roof(p, pens[0], pens[1], w, _when), true)
		_lump(keep, "inner%d" % w, [p.long[w], p.tall], ["oak", "stone"], func(pens: Array) -> void: HouseCarpenter.inner(p, pens[0], pens[1], w, _when))
		for k in range(1, HouseThatcher.lumps(p, w) + 1):
			var last := k == HouseThatcher.lumps(p, w)
			_lump(keep, "straw%d_%d" % [w, k], [p.long[w] if last else 0.0], ["straw", "hazel", "stalks"], func(pens: Array) -> Array: return HouseThatcher.lump(p, pens[0], pens[1], w, k, _when), true)
	_lump(keep, "hip", [], ["oak"], func(pens: Array) -> void: HouseCarpenter.hip(p, pens[0], _when), true)
	_lump(keep, "straw_corner", [], ["straw", "hazel", "stalks"], func(pens: Array) -> Array: return HouseThatcher.lump(p, pens[0], pens[1], 0, 0, _when), true)
	for name_: String in _lumps.keys():
		if not keep.has(name_):
			for n: Node in _lumps[name_][1]:
				n.queue_free()
			_lumps.erase(name_)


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
		nodes[-1].name = name_ + "_" + paints[i]
		nodes[-1].set_meta("paint", paints[i])
	if _lumps.has(name_):
		for n: Node in _lumps[name_][1]:
			n.queue_free()
	for n: Node in nodes:
		add_child(n)
	_lumps[name_] = [key, nodes, plan.tall]
	took[name_] = (Time.get_ticks_usec() - t) / 1000.0
