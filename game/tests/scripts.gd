extends Node
## Can every script still be read? Two parts that were joined may each be fine and have the same name for something: then a hand job is missing, or a cook
## has no hands at all. Run it after every join, it takes half a minute:
##   godot --headless res://tests/scripts.tscn


func _ready() -> void:
	var todo := ["res://"]
	var many := 0
	var bad := 0
	while todo:
		var d: String = todo.pop_back()
		for s in DirAccess.get_directories_at(d):
			if not s.begins_with(".") and s != "addons":
				todo.append(d.path_join(s))
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd") and not f.begins_with("zz_"):
				many += 1
				var g := load(d.path_join(f)) as GDScript
				if g == null or not g.can_instantiate() and not g.is_abstract():
					bad += 1
					print("WRONG  ", d.path_join(f))
	print(many - bad, " checks fine, ", bad, " wrong")
	get_tree().quit(int(bad > 0))
