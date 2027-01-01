extends SceneTree
## The lands' pictures and shapes as they lie in an unpacked game: only what was made of them (.godot/imported), not the files they were made from. So they can't be exported again and go into
## a pack of their own.   godot --headless -s pack_lands.gd -- GAME_COPY OUT.pck LAND...


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var p := PCKPacker.new()
	assert(p.pck_start(a[1]) == OK)
	var files := PackedStringArray(["assets/place/crowns.png", "assets/place/sun.png", "assets/scans/moss.png", "assets/village/horizon.png"])
	for d: String in ["assets/lands"] + Array(a.slice(2)).map(func(l: String) -> String: return "assets/lands/" + l):
		for f in DirAccess.get_files_at(a[0].path_join(d)):
			files.append(d.path_join(f))
	var n := 0
	var done := {}
	for f in files:
		f = f.trim_suffix(".import")
		if done.has(f):
			continue
		done[f] = true
		if not FileAccess.file_exists(a[0].path_join(f + ".import")):
			p.add_file("res://" + f, a[0].path_join(f))
			n += 1
			continue
		p.add_file("res://" + f + ".import", a[0].path_join(f + ".import"))
		var c := ConfigFile.new()
		c.load(a[0].path_join(f + ".import"))
		for k in c.get_section_keys("remap"):
			if k.begins_with("path"):
				var at: String = c.get_value("remap", k)
				p.add_file(at, a[0].path_join(at.trim_prefix("res://")))
				n += 1
	p.flush()
	print(n, " files in ", a[1])
	quit()
