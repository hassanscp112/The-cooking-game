extends Node
## The very first thing that runs: the pictures and models are read in beside everything else, on the processor's other cores. The scripts
## take what they need with load() as ever, and find it there already. main.gd says when the menu is open.

var _asked: PackedStringArray = []


func _init() -> void:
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


## what nobody has taken by now may go again
func done() -> void:
	for f in _asked:
		ResourceLoader.load_threaded_get(f)
	_asked.clear()
	queue_free()
