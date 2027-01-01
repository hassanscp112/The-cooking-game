extends Node
## Starts the game, puts it away again and names what hangs nowhere and was never put away.
## A shape that is left over (MeshInstance3D) lets a finished release build crash while it closes.

func _ready() -> void:
	var m: Node = load("res://main.tscn").instantiate()
	add_child(m)
	await get_tree().create_timer(4.0).timeout
	Sfx.set_process(false)
	m.free()
	await get_tree().process_frame
	var bad := 0
	for id in Node.get_orphan_node_ids():
		var n := instance_from_id(id) as Node
		if n == null or n.get_parent():
			continue
		var drawn := n is VisualInstance3D or not n.find_children("*", "VisualInstance3D", true, false).is_empty()
		bad += 1 if drawn else 0
		print("%s %s %s %s" % ["WRONG" if drawn else "left over, does no harm:", n.get_class(), n.name, n.mesh.resource_path if n is MeshInstance3D and n.mesh else n.get_script().resource_path if n.get_script() else ""])
	print("ALL GOOD" if bad == 0 else "%d WRONG" % bad)
	get_tree().quit(1 if bad else 0)
