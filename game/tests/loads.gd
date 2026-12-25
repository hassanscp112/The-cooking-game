extends Node
## Does every script still load? The first thing to ask after branches were joined, it takes a few seconds:
##   godot --headless res://tests/loads.tscn


func _ready() -> void:
	var todo := ["res://"]
	var n := 0
	var bad := 0
	while todo:
		var d: String = todo.pop_back()
		if d.contains("addons"):
			continue
		for s in DirAccess.get_directories_at(d):
			todo.append(d.path_join(s))
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				n += 1
				var g: Script = load(d.path_join(f))
				if g == null or not g.can_instantiate() and not g.is_abstract():
					bad += 1
					print("WRONG  ", d.path_join(f), " doesn't load")
	print("%d checks fine, %d wrong" % [n - bad, bad])
	get_tree().quit(1 if bad else 0)
