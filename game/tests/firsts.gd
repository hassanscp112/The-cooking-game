extends "res://tests/play.gd"
## Works through an evening with an empty shader cache and says when the graphics card has to prepare something in the middle of it:
## each of those is a picture that stands still. Start with an empty XDG_DATA_HOME, see tests/firsts.sh.

var _files := {}
var _doing := ""
var _since := 0
var late := 0
var _t := 0
var _usual := 60.0


func _ready() -> void:
	process_priority = 100
	main = Main.new()
	main.name = "Main"
	if OS.has_environment("REAL"):
		main.lively = true
	else:
		main.prepare = true
	_t = Time.get_ticks_usec()
	get_tree().root.add_child.call_deferred(main)
	RenderingServer.frame_post_draw.connect(_drawn)
	_doing = "title"
	while main.is_inside_tree() == false or main.warming():
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	_say("ready")
	for c in OS.get_cmdline_user_args()[1].split(";"):
		_doing = c.strip_edges()
		if _doing.begins_with("NOW"):
			_say(_doing)
			late = 0
		else:
			await _do(_doing)
	_say("end")
	get_tree().quit()


func _say(what: String) -> void:
	print("== %s: %d programs in the cache, %d of them late" % [what, _files.size(), late])


func _drawn() -> void:
	var now := Time.get_ticks_usec()
	var root := OS.get_user_data_dir() + "/shader_cache"
	var fresh := {}
	var names := ""
	for a in DirAccess.get_directories_at(root):
		for b in DirAccess.get_directories_at(root + "/" + a):
			for f in DirAccess.get_files_at(root + "/" + a + "/" + b):
				var long := FileAccess.get_size(root + "/" + a + "/" + b + "/" + f)      # an entry grows with every program it gets
				if _files.get(a + f, 28) != long:
					_files[a + f] = long
					names += " " + f.left(8)
					fresh[a] = int(fresh.get(a, 0)) + 1
	if fresh:
		for k: String in fresh:
			late += fresh[k]
		print("%7.0f ms  %-40s %s%s" % [(now - _t) / 1000.0, _doing, fresh, names])
	elif now - _t > 1000.0 * maxf(60.0, 1.9 * _usual):       # stood still, and no new program: a variant of one, those are not kept
		print("%7.0f ms  %-40s nothing new, usual %.0f" % [(now - _t) / 1000.0, _doing, _usual])
	_usual = lerpf(_usual, minf((now - _t) / 1000.0, 1.5 * _usual + 5.0), 0.05)
	_t = Time.get_ticks_usec()
