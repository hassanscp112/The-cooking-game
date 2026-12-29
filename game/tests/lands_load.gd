extends SceneTree
## How long a land takes to come: read from the disk (that may happen beside the game) and put up (that may not).
##   godot --headless -s res://tests/lands_load.gd -- LAND
func _init() -> void:
	for i in 5:                                                 # the game's own start is not the land's
		await process_frame
	var which := OS.get_cmdline_user_args()[0]
	var folder := "res://assets/lands/%s/" % which
	var t := Time.get_ticks_usec()
	var kept := []
	for f in DirAccess.get_files_at(folder):
		if f.ends_with(".import"):
			kept.append(ResourceLoader.load(folder + f.trim_suffix(".import"), "", ResourceLoader.CACHE_MODE_IGNORE_DEEP))
	print("read ", (Time.get_ticks_usec() - t) / 1000, " ms, ", kept.size(), " files")
	var bytes := 0
	for k: Variant in kept:
		if k is Texture2D:
			bytes += (k as Texture2D).get_image().get_data_size()
	print("pictures ", bytes / 1048576, " MB in the graphics memory")
	t = Time.get_ticks_usec()
	Land.new(which).free()
	print("scripts, once ", (Time.get_ticks_usec() - t) / 1000, " ms")
	t = Time.get_ticks_usec()
	var l := Land.new(which)
	root.add_child(l)
	print("put up ", (Time.get_ticks_usec() - t) / 1000, " ms, ", l.crowds.size(), " crowds, ", l.get_child_count(), " pieces")
	t = Time.get_ticks_usec()
	for i in 100:
		l.show_hour(i * 0.24)
	print("one change of the hour ", (Time.get_ticks_usec() - t) / 100, " us")
	quit()
