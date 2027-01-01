extends "res://evening/tests/save.gd"
## The endless game with the journey switched off: no piece of the journey is there, on the first day and on the rainy one.
##   godot --headless --fixed-fps 60 res://journey/tests/endless.tscn
## LIST=FILE in the environment writes down all that stands in the camp. It names no class of the journey, so that it runs in a game
## without one too: the two lists have to be the same.

func tests() -> Array[Callable]:
	super()
	return [_first_day, _every_job, _second_day, _clean_up]


func _begin() -> void:
	Saved.start_new(false)
	main.to_front()
	await wait(0.2)
	await start_again()
	await wait(1.0)


func _first_day() -> void:
	await _begin()
	_nothing("the first morning")
	_write("first")


class Errors extends Logger:
	var seen: Array[String] = []

	func _log_error(_function: String, file: String, line: int, _code: String, _why: String, _notify: bool, _type: int, _traces: Array[ScriptBacktrace]) -> void:
		seen.append("%s:%d" % [file.get_file(), line])


## Carrying salt past a carrot asks EVERY job for its title, also those of the journey. One that answers with an error shuts the phone's game.
func _every_job() -> void:
	var errors := Errors.new()
	OS.add_logger(errors)
	for j: HandJob in k.flat.jobs:
		for ask: String in ["title", "motion", "either", "walks", "needs_room", "on_tray", "last", "click_takes", "only_carries"]:
			j.call(ask)
	OS.remove_logger(errors)
	check("every job answers in the endless game too", k.flat.jobs.size() > 50 and errors.seen.is_empty(), [k.flat.jobs.size(), errors.seen])


func _second_day() -> void:
	(k.get_node("Day") as Day).set_to(16.5, 2)
	await wait(3.0)
	_nothing("the second evening")
	_write("second")


func _nothing(when: String) -> void:
	var j: Node = k.get_node_or_null("Journey")
	var there: Array[String] = []
	for n in k.get_parent().find_children("*", "", true, false):
		var s := n.get_script() as Script
		if s and s.resource_path.begins_with("res://journey/") and n != j and not s.resource_path.contains("/tests/") or n.has_meta("heap") or n.has_meta("poles") and not n.get_parent() is Tripod or n.has_meta("cover"):
			there.append(str(n.get_path()))
	check(when + ": no piece of the journey", there.is_empty() and (j == null or not j.on and j.get_child_count() == 0), [there, j.get_children() if j else []])
	check(when + ": no bundle and no roof to buy", k.items.all(func(it: Item) -> bool: return not it.kind in ["build_load"] + RoofPart.KINDS) and e.gifts.next_one() != "roof", e.gifts.next_one())
	var h: Hearth = k.get_parent().find_children("*", "Hearth", true, false)[0]
	check(when + ": the fire burns by itself, the cooking cart stands there", h.flame > 0.3 and k.tables[0].half == Kitchen.TABLE and k.of("cauldron").map(func(i: Item) -> int: return i.id) == [Tripod.POT, CampTripod.BIG], [h.flame, k.tables[0].half])


func _write(when: String) -> void:
	var file := OS.get_environment("LIST")
	if file == "":
		return
	var out: Array[String] = []
	for it in k.items:
		out.append("item %d %s %s" % [it.id, it.kind, it.home.origin.snappedf(0.01)])
	for t in k.tables:
		out.append("table %s %s %s" % [t.spot, t.at.snappedf(0.01), t.half])
	for n: CollisionShape3D in k.get_parent().find_children("*", "CollisionShape3D", true, false):
		if n.get_parent() is StaticBody3D:
			out.append("solid %s %s %s %s" % [n.shape.get_class(), n.global_position.snappedf(0.01), n.disabled, n.get_parent().collision_layer])
	for n: Light3D in k.get_parent().find_children("*", "Light3D", true, false):
		out.append("light %s %s" % [n.get_class(), n.is_visible_in_tree()])
	for n: MeshInstance3D in k.get_parent().find_children("*", "MeshInstance3D", true, false):
		if n.is_visible_in_tree() and n.mesh:
			out.append("seen %s %s" % [n.global_position.snappedf(0.1), n.mesh.get_aabb().size.snappedf(0.01)])
	out.append("gift %s, coins %d" % [e.gifts.next_one(), e.coins])
	out.sort()
	FileAccess.open(file + "_" + when, FileAccess.WRITE).store_string("\n".join(out))
