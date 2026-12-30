class_name Plot
extends Node3D
## One square of a country, 512 m wide: its ground, what grows and lies there, and its materials. It is fetched and put up bit by bit, so that nobody notices:
## numbers and pictures are read beside the game, then every frame does a few steps until all is there. Only then it shows itself, in one frame.

var country: Country
var square: Vector2i
var look := {}
var told := {}
var crowds: Array[Throng] = []
var there := false                                           # it is what one sees; before that the far land lies here
var goes := false                                            # on its way out
var steps := 0
var slowest := 0                                             # the longest step so far, in microseconds, and which it was
var slowest_was := ""
var _folder := ""
var _heights := PackedFloat32Array()
var _reads := -1
var _wants: Array[String] = []
var _held: Array[Resource] = []
var _mats := {}
var _todo: Array[Callable] = []
var _ready_to := false


func _init(of: Country, at: Vector2i, which: String) -> void:
	country = of
	square = at
	name = "%d_%d" % [at.x, at.y]
	if which:
		look = Land.look_of(which)
	_folder = "%s%s/" % [of.path(""), name]
	visible = false
	_begin()


## what has to be read, all of it beside the game
func _begin() -> void:
	_reads = WorkerThreadPool.add_task(_read)
	for f: String in ["near_faces.png", "near_lies.png", "shade_near_a.png", "shade_near_b.png", "land.glb"]:
		_wants.append(_folder + f)
	ResourceLoader.load_threaded_request(_wants[0])


func _exit_tree() -> void:
	if _reads >= 0:
		WorkerThreadPool.wait_for_task_completion(_reads)
		_reads = -1


## beside the game: only numbers
func _read() -> void:
	told = JSON.parse_string(FileAccess.get_file_as_string(_folder + "places.json"))
	_heights = FileAccess.get_file_as_bytes(_folder + "heights.bin").to_float32_array()
	var rows := FileAccess.get_file_as_bytes(_folder + "places.bin").to_float32_array()
	for c: Dictionary in told.crowds:
		c.squares = Throng.squares_of(c, rows)


func mat(what: String) -> ShaderMaterial:
	if not _mats.has(what):
		var m := country.new_mat(look, what, country.path(""), _folder, country.path(""))
		m.set_shader_parameter("near_at", Vector4((square.x + 0.5) * Country.SQUARE, (square.y + 0.5) * Country.SQUARE, Country.SQUARE, 1024.0 / 1025.0))
		country.shine(m)
		_mats[what] = m
	return _mats[what]


## goes on for `long` microseconds at most, but at least one step. True: it is all there
func go_on(long: int) -> bool:
	var began := Time.get_ticks_usec()
	while true:
		var t := Time.get_ticks_usec()
		var what := _step()
		if what == "":
			return there
		t = Time.get_ticks_usec() - t
		steps += 1
		if t > slowest:
			slowest = t
			slowest_was = what
		if Time.get_ticks_usec() - began > long:
			break
	return there


func _step() -> String:
	if _wants:                                               # one after the other, so that no frame has to take in more than one picture
		match ResourceLoader.load_threaded_get_status(_wants[0]):
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				return ""
			ResourceLoader.THREAD_LOAD_LOADED:
				_held.append(ResourceLoader.load_threaded_get(_wants.pop_front()))
				if _wants:
					ResourceLoader.load_threaded_request(_wants[0])
				return "take"
		push_error("no " + _wants[0])
		_wants.pop_front()
		return ""
	if _reads >= 0:
		if not WorkerThreadPool.is_task_completed(_reads):
			return ""
		WorkerThreadPool.wait_for_task_completion(_reads)
		_reads = -1
		_plan()
		return "plan"
	if _todo:
		_todo.pop_front().call()
		return "put"
	if not there:
		there = true
		visible = true
		country.shows(self)
		return "show"
	return ""


func _plan() -> void:
	var whole: Node = (_held.back() as PackedScene).instantiate()
	var paints := {}
	for n: MeshInstance3D in whole.find_children("*", "MeshInstance3D", true, false):
		var paint := String(n.mesh.surface_get_material(0).resource_name)
		n.get_parent().remove_child(n)
		n.owner = null
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.layers = 2
		_todo.append(func() -> void:
			n.material_override = mat(paint)
			add_child(n))
		paints[paint] = true
	whole.free()
	for c: Dictionary in told.crowds:
		for l: Array in c.lods:
			for part: String in l:
				paints[c.paint if part == "sprite" else country.kinds[part][1]] = true
	var first: Array[Callable] = []
	for p: String in paints:
		first.append(mat.bind(p))
	_todo = first + _todo
	for c: Dictionary in told.crowds:
		_todo.append(func() -> void:
			var one := Throng.new()
			one.set_up(c, PackedFloat32Array(), country.kinds, mat, [])
			add_child(one)
			crowds.append(one))
		_todo.append(func() -> void:
			crowds.back().see(country.eye()))


## takes itself apart, bit by bit. True: nothing is left
func take_down(long: int) -> bool:
	var began := Time.get_ticks_usec()
	if not goes:
		goes = true
		visible = false
		if there:
			country.hides(self)
		there = false
		crowds.clear()
		for m: ShaderMaterial in _mats.values():
			country.forget(m)
		_mats.clear()
	while get_child_count() and Time.get_ticks_usec() - began < long:
		get_child(get_child_count() - 1).free()
	return get_child_count() == 0


## the eye as its crowds count places
func eye() -> LandEye:
	return country.eye()


func ground(x: float, z: float) -> float:
	return Country.height(_heights, (Vector2(x, z) / Country.SQUARE - Vector2(square)))
