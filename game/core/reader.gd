extends Node
## The very first thing that runs: the pictures and models are read in beside everything else, on the processor's other cores. The scripts
## take what they need with load() as ever, and find it there already. main.gd says when the menu is open.
## Behind the menu it goes on with what the hands can do: some 200 scripts, which took a second and a half in one go when one began to cook
## or came to a friend, and on a phone much longer.

const JOBS := "res://input/jobs/"
const A_BIT := 5000              # so many microseconds of every picture, but at least one script,
const SHARE := 0.2               # and more when the pictures take long anyway

var _asked: PackedStringArray = []
var _jobs: Array[Resource] = []  # kept, or they would be forgotten again


func _init() -> void:
	_leave_out()
	if OS.get_processor_count() > 2:
		_ask("res://")


func _ask(dir: String) -> void:
	for f in ResourceLoader.list_directory(dir):
		if f.ends_with("/"):
			if f not in ["tests/", "addons/", "online/", "ui/"] and not f.begins_with("."):
				_ask(dir + f)
		elif f.ends_with(".png") or f.ends_with(".glb"):
			if ResourceLoader.load_threaded_request(dir + f) == OK:
				_asked.append(dir + f)


## What nobody has taken by now may go again. `learn`: only in the real game. The checks with several players count on their clocks that
## who comes to a friend is a second and a half late
func done(learn: bool) -> void:
	for f in _asked:
		ResourceLoader.load_threaded_get(f)
	_asked.clear()
	for f in ResourceLoader.list_directory(JOBS) if learn else PackedStringArray():
		if f.ends_with(".gd"):
			_asked.append(JOBS + f)
	set_process(true)


func _ready() -> void:
	set_process(false)


func _process(dt: float) -> void:
	var t := Time.get_ticks_usec()
	var much := maxi(A_BIT, int(dt * 1e6 * SHARE))
	while not _asked.is_empty() and Time.get_ticks_usec() - t < much:
		_jobs.append(load(_asked[-1]))
		_asked.remove_at(_asked.size() - 1)
	if _asked.is_empty():
		set_process(false)


const STORE := "user://shader_cache/SceneShaderGLES3/"
const TIDIED := "user://paints_1"


## Whenever the engine meets a paint for the first time it lets the graphics card prepare four big programs, ready for every sort of
## light, that are never used: the picture always asks for smaller ones. On Hassan's PC that was a good part of three minutes. It doesn't
## do so when it finds the paint in its store, so an empty entry is laid there for each one, and only what is asked for gets
## prepared. If a name is not right any more (a changed shader, another engine) it just takes as long as before.
func _leave_out() -> void:
	if Engine.get_version_info().hex != 0x040800 or not DirAccess.dir_exists_absolute(STORE):
		return
	var tidy := not FileAccess.file_exists(TIDIED)            # what versions up to 0.12 left there is ten times too big to read
	var empty := StreamPeerBuffer.new()
	empty.put_data("GLSC".to_ascii_buffer())
	for n: int in [3, 4, 0, 0, 0, 0]:                         # the store's own version, four sorts, nothing of each
		empty.put_u32(n)
	for d in DirAccess.get_directories_at(STORE):
		var there := {}
		for f in DirAccess.get_files_at(STORE + d):
			if tidy and f.ends_with(".cache"):
				DirAccess.remove_absolute(STORE + d + "/" + f)
			else:
				there[f] = true
		for names: String in Paints.NAMES.values():
			for i in names.length() / 40:
				var f := names.substr(i * 40, 40) + ".cache"
				if not there.has(f):
					var to := FileAccess.open(STORE + d + "/" + f, FileAccess.WRITE)
					if to:
						to.store_buffer(empty.data_array)
	if tidy:
		var mark := FileAccess.open(TIDIED, FileAccess.WRITE)
		if mark:
			mark.store_line("ok")
