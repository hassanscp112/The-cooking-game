class_name Stains
extends Node3D
## What beetroot and tomato leave where they were cut: juice that has gone into the wood. It stays with the board, wherever
## the board goes, and fades over a few minutes. One draw for each board that has any.

const MANY := 28
const LASTS := 200.0             # seconds
const LOOK := preload("res://cutting/stain.gdshader")

var kitchen: Kitchen
var _on := {}                    # number of the board (-1: the table) -> [node, marks]. A mark: [place, size, colour, how fresh]


## a cut has gone through: a line where the edge stood, and the print of what fell over. `way`: to which side it fell
func mark(food: Food, dir: Vector3, d: float, way: Vector3) -> void:
	var c: Color = food.traits.stain
	var side := food.side_from_whole(dir)
	var flat := Vector3(side.x, 0, side.z)
	if flat.length() < 0.5:                                  # cut flat, nothing of it touches the wood
		return
	var base := _under(food)
	var line := flat.normalized().cross(Vector3.UP)
	var on := food.global_transform * (food.form * (dir * d - food.mid))      # a place in the cut
	var c0 := food.global_transform * food.heart()
	var from := c0 + flat.normalized() * (on - c0).dot(side) / maxf(side.dot(flat.normalized()), 0.5)
	var span := food.span(line)
	var long := (span.y - span.x) * 0.5
	var r := RandomNumberGenerator.new()
	r.seed = food.id * 71 + food.cuts                        # the same for everybody
	_add(base, from, line, Vector2(long * r.randf_range(0.75, 1.0) + 0.004, r.randf_range(0.006, 0.010)), c, 1.0)
	_add(base, from + way * long * 0.8 + line * r.randfn() * 0.004, line.rotated(Vector3.UP, r.randf_range(-0.6, 0.6)), Vector2(long, long) * r.randf_range(0.7, 0.95), c, 0.62)


## the board it lies on, if it is one
func _under(food: Food) -> Item:
	var at := food.global_transform * food.heart()
	for it in kitchen.items:
		if it.card.has("tray"):
			var p := it.global_transform.affine_inverse() * at - Vector3(0, it.card.tray.y, 0)
			if absf(p.x) < it.card.tray.x and absf(p.z) < it.card.tray.z and p.y > -0.01 and p.y < 0.12:
				return it
	return null


## `size`: half of it, along the line and across
func _add(base: Item, at: Vector3, line: Vector3, size: Vector2, c: Color, strong: float) -> void:
	var key := base.id if base else -1
	if not _on.has(key):
		_on[key] = [_node(base), []]
	var n: MultiMeshInstance3D = _on[key][0]
	var y: float = base.card.tray.y if base else kitchen.top_at(Vector2(at.x, at.z))
	var inv := base.global_transform.affine_inverse() if base else Transform3D()
	var p := inv * at
	var x := (inv.basis * line * Vector3(1, 0, 1)).normalized() if base else line
	var marks: Array = _on[key][1]
	if marks.size() >= MANY:
		marks.pop_front()
	var grow := 1.0 / 0.72                                   # the ragged edge has to stay away from the edge of its own square
	marks.append([Transform3D(Basis(x * size.x * grow, Vector3.UP, x.cross(Vector3.UP) * size.y * grow), Vector3(p.x, y + 0.0006, p.z)), c, strong])
	_draw(n, marks)


func _node(base: Item) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	var q := PlaneMesh.new()
	q.size = Vector2(2, 2)
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = q
	mm.instance_count = MANY
	mm.visible_instance_count = 0
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = LOOK
	m.set_shader_parameter("grit", preload("res://liquid/art/grit.png"))
	if base:
		m.set_shader_parameter("board", Vector2(base.card.tray.x, base.card.tray.z) - Vector2.ONE * 0.003)
	m.render_priority = -1                                   # under everything that is wet
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if base:
		base.add_child(n)
	else:
		add_child(n)
	return n


func _draw(n: MultiMeshInstance3D, marks: Array) -> void:
	n.multimesh.visible_instance_count = marks.size()
	for i in marks.size():
		var c: Color = marks[i][1]
		n.multimesh.set_instance_transform(i, marks[i][0])
		n.multimesh.set_instance_color(i, Color(c.r, c.g, c.b, clampf(marks[i][2], 0.0, 1.0)))


var _tick := 0.0


func _process(dt: float) -> void:
	_tick += dt
	if _tick < 0.5:
		return
	for key: int in _on.keys():
		if not is_instance_valid(_on[key][0]):               # the board is gone, and they with it
			_on.erase(key)
			continue
		var marks: Array = _on[key][1]
		if marks.is_empty():
			continue
		for m: Array in marks:
			m[2] -= _tick / LASTS
		while marks and marks[0][2] <= 0.0:
			marks.pop_front()
		_draw(_on[key][0], marks)
	_tick = 0.0


func clean() -> void:
	for key: int in _on:
		if is_instance_valid(_on[key][0]):
			_on[key][1].clear()
			_draw(_on[key][0], [])
