extends SceneTree
## the ground between the lands as a pack of its own beside TestMap.pck: one file would be too big to hand over.   godot --headless -s tests/pack_world.gd


func _init() -> void:
	var p := PCKPacker.new()
	p.pck_start("res://build/map/World.pck")
	var many := _all("res://assets/lands/world", p)
	p.flush()
	print("World.pck: %d files" % many)
	quit()


func _all(at: String, p: PCKPacker) -> int:
	var many := 0
	for d in DirAccess.get_directories_at(at):
		many += _all(at.path_join(d), p)
	for f in DirAccess.get_files_at(at):
		var from := at.path_join(f)
		if f.ends_with(".import"):
			var c := ConfigFile.new()
			c.load(from)
			for k in c.get_section_keys("remap"):
				if k.begins_with("path"):
					p.add_file(c.get_value("remap", k), c.get_value("remap", k))
					many += 1
		elif FileAccess.file_exists(from + ".import"):
			continue
		p.add_file(from, from)
		many += 1
	return many
