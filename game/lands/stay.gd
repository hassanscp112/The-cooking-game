class_name Stay
extends Plot
## A whole finished land in its square of the big map. It is put up bit by bit and goes again, like every square.

var land: Land
var which := ""


func _init(of: Country, at: Vector2i, name_: String) -> void:
	which = name_
	super(of, at, name_)


func _begin() -> void:
	_folder = "res://assets/lands/%s/" % which
	_reads = WorkerThreadPool.add_task(_read)
	for f in DirAccess.get_files_at(_folder):
		var n := f.trim_suffix(".import").trim_suffix(".remap")
		if n != f and not n.begins_with("far_faces") and not n.begins_with("shade_far") and not n.begins_with("horizon"):
			_wants.append(_folder + n)
	var more := (country as Realm).path("parts_%s.glb" % which)
	if ResourceLoader.exists(more):
		_wants.append(more)
	ResourceLoader.load_threaded_request(_wants[0])


func _read() -> void:
	var from := _folder
	told = JSON.parse_string(FileAccess.get_file_as_string(from + "places.json"))
	_heights = FileAccess.get_file_as_bytes(from + "heights.bin").to_float32_array()
	var rows := FileAccess.get_file_as_bytes(from + "places.bin").to_float32_array() if told.crowds else PackedFloat32Array()
	var stays := []
	for c: Dictionary in told.crowds:
		c.cells = c.cells.filter(func(q: Array) -> bool: return maxf(absf(q[0]), absf(q[2])) < 270.0 or not c.get("cell"))      # what is further away is the world's
		if c.cells:
			c.squares = Throng.squares_of(c, rows)
			stays.append(c)
	told.crowds = stays


func _plan() -> void:
	var r := country as Realm
	r.fetch_parts(which)
	land = Land.new(which)
	land.realm = r
	land.place = r.each[which].at
	land.owner_is = r.each[which].k
	add_child(land)
	land.set_process(false)                                  # only now: entering the tree switches it on
	land._place(told, _heights, PackedFloat32Array())
	_todo = land._todo
	_todo.append(func() -> void:
		crowds = land.crowds
		r._light_up(which, r._hour))
	for i: int in told.crowds.size():
		_todo.append(func() -> void:
			if i < crowds.size():
				crowds[i].see(eye()))


func eye() -> LandEye:
	return land.eye() if land else country.eye()


func ground(x: float, z: float) -> float:
	return land.ground(x - land.place.x, z - land.place.z) + land.place.y if land else Country.height(_heights, (Vector2(x, z) / Country.SQUARE - Vector2(square)))


func floor_at(x: float, z: float) -> float:
	return land.floor_at(x - land.place.x, z - land.place.z) + land.place.y


func take_down(long: int) -> bool:
	if land:
		crowds = []
		land.own = null
		var began := Time.get_ticks_usec()
		if not goes:
			goes = true
			visible = false
			if there:
				country.hides(self)
			there = false
		while land.get_child_count() and Time.get_ticks_usec() - began < long:
			land.get_child(land.get_child_count() - 1).free()
		if land.get_child_count():
			return false
		land.crowds.clear()
		land._mats.clear()
		land._all.clear()
		land.free()
		land = null
	return super(long)
