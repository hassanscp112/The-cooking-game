class_name MortarRows
extends Node3D
## Ten little bowls, five deep ones, three jugs: every shape is drawn in one go, wherever its things stand
## or are carried. The things themselves stay as they are, only their own picture is switched off.

class Row:
	var mm := MultiMesh.new()
	var things: Array[Item] = []
	var last: Array[Transform3D] = []


var _rows := {}                                              # mesh -> Row


func _init() -> void:
	name = "MortarRows"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 100                                   # after the hands: nothing trails behind them


func add(it: Item) -> void:
	var mesh := it.skin.mesh
	if not _rows.has(mesh):
		var row := Row.new()
		row.mm.transform_format = MultiMesh.TRANSFORM_3D
		row.mm.mesh = mesh
		var n := MultiMeshInstance3D.new()
		n.multimesh = row.mm
		n.material_override = it.skin.material_override
		if Labels.THINGS.has(it.kind):                       # the jugs look alike: each has its own word on it
			row.mm.use_custom_data = true
			n.material_override = Labels.many(it)
		add_child(n)
		_rows[mesh] = row
	it.skin.layers = 0
	(_rows[mesh] as Row).things.append(it)


func _process(_dt: float) -> void:
	for mesh: Mesh in _rows:
		var row: Row = _rows[mesh]
		for i in range(row.things.size() - 1, -1, -1):
			if not is_instance_valid(row.things[i]) or row.things[i].is_queued_for_deletion():
				row.things.remove_at(i)
				row.last.clear()
		if row.last.size() != row.things.size():
			row.mm.instance_count = row.things.size()        # forgets where they were
			row.last.resize(row.things.size())
			if row.mm.use_custom_data:
				for i in row.things.size():
					row.mm.set_instance_custom_data(i, Labels.which(row.things[i]))
			row.last.fill(Transform3D(Basis(), Vector3.INF))
		for i in row.things.size():
			var it := row.things[i]
			var alone := it.skin.material_overlay != null        # the one that is aimed at shines a little: that one is drawn by itself
			it.skin.layers = 1 if alone else 0
			var at := it.drawn() * it.skin.transform if it.skin.is_visible_in_tree() and not alone else Transform3D(Basis.from_scale(Vector3.ZERO), it.global_position)
			if at != row.last[i]:
				row.last[i] = at
				row.mm.set_instance_transform(i, at)
