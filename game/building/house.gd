class_name House
extends Node3D
## A house corner that stands in the world and follows its drawing (HousePlan). `plan` may change at any time: `build()` remakes only the lumps that differ,
## `follow()` does the same beside the game while somebody pulls.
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
var took := {}                                               # milliseconds, for the checks: each lump,
var lasted := Vector2.ZERO                                   # and the last build from the wish to the new house, and how much of that the picture had to wait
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
	HouseThatcher.rows()                                       # both are shared by all who work at the same time, so they must be there before
	HouseThatcher.tuft()
	_tell("clock", _clock)
	_tell("done", done)


func _tell(what: String, v: Variant) -> void:
	for m: ShaderMaterial in _own.values():
		m.set_shader_parameter(what, v)


func _process(delta: float) -> void:
	_clock += delta
	if _task >= 0 and WorkerThreadPool.is_group_task_completed(_task):
		_finish()
		if _again:
			_start()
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


## One lump that has to be made: what it is called, what it follows from, its paints, who makes it. Its maker only fills pens, so many can be made at the same time
class Job:
	var name_: String
	var key: Array
	var paints: Array
	var make: Callable
	var pens := []
	var more: Variant
	var keys := {}                                           # its parts: when each of them came
	var ms := 0.0


signal built(news: Dictionary)
var _jobs: Array[Job] = []
var _keep := {}                                              # every lump of the house as it is drawn now: is it `carried`, so it only moves up and down with the walls' height
var _drawn: HousePlan                                        # the drawing that is being built. `plan` may go on changing meanwhile
var _task := -1
var _again := false
var _from := 0.0                                             # the clock when the work began
var _since := 0


## the whole house as it is drawn, right now
func build() -> void:
	_finish()
	_start()
	_finish()


## the same, but made beside the game: the picture never waits. Call it as often as the drawing changes, it always catches up with the newest
func follow() -> void:
	if _task >= 0:
		_again = true
	else:
		_start()


func _start() -> void:
	_again = false
	_drawn = plan.copy()
	_from = _clock
	_since = Time.get_ticks_usec()
	_jobs.clear()
	_keep = {}
	_order()
	_task = WorkerThreadPool.add_group_task(_make, maxi(_jobs.size(), 1), -1, true)


func _finish() -> void:
	if _task < 0:
		return
	WorkerThreadPool.wait_for_group_task_completion(_task)
	_task = -1
	_hang()


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_task)
		_task = -1


## which lumps the house has, and which of them are not there yet or not any more as they were
func _order() -> void:
	var p := _drawn
	for w in 2:
		for k in HouseMason.lumps(p.long[w]):
			var near := p.long[w] - k * HouseMason.LUMP < HouseMason.LUMP * 1.5 + 0.8      # a stone at the end may begin in the lump before the last
			_lump("foot%d_%d" % [w, k], [p.long[w] if near else 0.0], ["stone", "lime"], func(pens: Array, came: Callable) -> void:
				HouseMason.lump(p, w, k, pens[0], pens[1], came))
		_lump("frame%d" % w, [p.long[w], p.tall], ["oak"], func(pens: Array, came: Callable) -> void: HouseCarpenter.wall(p, pens[0], w, came))
		_lump("clay%d" % w, [p.long[w], p.tall, p.open[w]], ["clay", "hazel"], func(pens: Array, came: Callable) -> void: HouseDauber.wall(p, pens[0], pens[1], w, came))
		_lump("roof%d" % w, [p.long[w]], ["oak", "hazel"], func(pens: Array, came: Callable) -> void: HouseCarpenter.roof(p, pens[0], pens[1], w, came), true)
		_lump("inner%d" % w, [p.long[w], p.tall], ["oak", "stone"], func(pens: Array, came: Callable) -> void: HouseCarpenter.inner(p, pens[0], pens[1], w, came))
		for k in range(1, HouseThatcher.lumps(p, w) + 1):
			var last := k == HouseThatcher.lumps(p, w)
			_lump("straw%d_%d" % [w, k], [p.long[w] if last else 0.0], ["straw", "hazel", "stalks"], func(pens: Array, came: Callable) -> Array: return HouseThatcher.lump(p, pens[0], pens[1], w, k, came), true)
	_lump("shade", [p.long[0], p.long[1]], ["shade"], func(pens: Array, _came_: Callable) -> void: _shade(p, pens[0]))
	_lump("hip", [], ["oak"], func(pens: Array, came: Callable) -> void: HouseCarpenter.hip(p, pens[0], came), true)
	_lump("straw_corner", [], ["straw", "hazel", "stalks"], func(pens: Array, came: Callable) -> Array: return HouseThatcher.lump(p, pens[0], pens[1], 0, 0, came), true)


func _lump(name_: String, from: Array, paints: Array, make: Callable, carried := false) -> void:
	_keep[name_] = carried
	var key := [from, _drawn.seed]
	if _lumps.has(name_) and _lumps[name_][0] == key:
		return
	var j := Job.new()
	j.name_ = name_
	j.key = key
	j.paints = paints
	j.make = make
	_jobs.append(j)


## runs beside the game, several at once: it may read, but only its own job is written to
func _make(i: int) -> void:
	if i >= _jobs.size():
		return
	var j := _jobs[i]
	var t := Time.get_ticks_usec()
	for k in j.paints:
		j.pens.append(HousePen.new())
	j.more = j.make.call(j.pens, func(key: String) -> float:
		var when: float = _came[key] if _came.has(key) else -100.0 if quiet else _from
		j.keys[key] = when
		return when)
	j.ms = (Time.get_ticks_usec() - t) / 1000.0


## puts the new lumps in the old ones' places
func _hang() -> void:
	var t := Time.get_ticks_usec()
	news = {}
	for j in _jobs:
		var nodes := []
		for i in j.paints.size():
			if j.paints[i] == "stalks":
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_custom_data = true
				mm.mesh = HouseThatcher.tuft()
				mm.instance_count = (j.more[0] as PackedFloat32Array).size() / 16
				mm.buffer = j.more[0]
				var s := MultiMeshInstance3D.new()
				s.multimesh = mm
				s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				nodes.append(s)
			elif not (j.pens[i] as HousePen).faces.is_empty():
				var mesh := ArrayMesh.new()
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, j.pens[i].arrays())
				var n := MeshInstance3D.new()
				n.mesh = mesh
				nodes.append(n)
			else:
				continue
			nodes[-1].material_override = _own.get(j.paints[i])
			if j.paints[i] == "shade":
				nodes[-1].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			nodes[-1].name = j.name_ + "_" + j.paints[i]
			nodes[-1].set_meta("paint", j.paints[i])
		if _lumps.has(j.name_):
			_away(j.name_, j.keys)
		for n: Node in nodes:
			add_child(n)
		for key: String in j.keys:
			if not _came.has(key):
				_came[key] = j.keys[key]
				if not quiet:
					_moving = 0.6
					var k: String = {s = "stone", q = "stone", p = "wood", r = "wood", b = "wood", i = "wood", l = ""}.get(key[0], "")
					news["straw" if key.begins_with("straw") else "wood" if key.begins_with("stave") else "" if key.begins_with("sill") else k] = true
		_lumps[j.name_] = [j.key, nodes, _drawn.tall, j.keys]
		took[j.name_] = j.ms
	for name_: String in _lumps.keys():
		if not _keep.has(name_):
			_away(name_, {})
			_lumps.erase(name_)
		elif _keep[name_]:
			for n: Node3D in _lumps[name_][1]:
				n.position.y = _drawn.tall - _lumps[name_][2]
	_jobs.clear()
	lasted = Vector2(Time.get_ticks_usec() - _since, Time.get_ticks_usec() - t) / 1000.0
	built.emit(news)


func _away(name_: String, stays: Dictionary) -> void:
	for n: Node in _lumps[name_][1]:
		remove_child(n)
		n.queue_free()
	for k: String in _lumps[name_][3]:                           # what went may come new again
		if not stays.has(k):
			_came.erase(k)


## the sky sees less of the ground under a roof and along a wall
static func _shade(p: HousePlan, pen: HousePen) -> void:
	var a := p.long[0] + 0.9
	var b := p.long[1] + 0.9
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
			left = lerpf(left, 1.0, maxf(smoothstep(p.long[0] - 0.5, a, x), smoothstep(p.long[1] - 0.5, b, z)))
			pen.dot(Vector3(x, p.ground.call(x, z) + 0.035, z), Vector3.UP, Vector2.ZERO, Color(left, left, left))
	pen.net(0, nx, nz)
