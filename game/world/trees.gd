class_name Trees
extends Node3D
## All trees of the forest in a handful of draws, however many one sees: every shape in every fineness is one crowd, and before each picture
## the crowds are filled anew with the trees that stand in front of the eye. Weak phones can draw many trees at once, but only a few things one after another.

const CELL := 12.0                                           # metres. The land in squares: most trees are behind one's back, and those are asked by the square
const ROOM := 2.5                                            # so far outside the picture a tree still counts: what sways, and what comes in before anybody asks again
const SAME := 0.9994                                         # the eye may turn two degrees and move 20 cm until then: asking costs a phone up to a millisecond
const TOP := 13.5                                            # nothing grows higher, seen from its foot
const CROWN := 5.9                                           # and no bough reaches further
const STEPS := ["Near", "Fair", "Mid", "Far"]                # as it was made, the same trunk with fewer corners, with even fewer and with leaves that are not bent, and a much simpler tree
const NUMBERS := 20                                          # of one tree in its crowd: place 12, colour 4, custom 4
var eye: Callable                                            # () -> the camera that takes the picture, or null when none is taken
var ends := [[7.0, 13.0, 26.0], [7.0, 13.0, 31.0]]           # up to where a tree is Near, Fair and Mid; the camp's own stay what they are for as long as one can see them from there
var far := INF                                               # what is further away is not drawn

var _squares := []                                           # each: [its box, first tree, last tree + 1]
var _foot := PackedVector3Array()                            # where each tree stands, sorted by square
var _size := PackedFloat32Array()
var _shape := PackedInt32Array()
var _own := PackedInt32Array()                               # which row of `ends`
var _numbers: Array[PackedFloat32Array] = []
var _crowds := {}                                            # fineness * 4 + shape -> the MultiMeshInstance3D of its trunks
var _leaves := {}                                            # and [the one of its leaves, the finenesses that share them]: a Near and a Fair tree have the same leaves
var _was := PackedInt32Array()                               # what was drawn last: tree * 16 + its crowd
var _from := Transform3D()
var _lens := Vector3.ZERO
var _ends := []
var _reach := 1.0


## `at`: Array of [shape, place, 1 if it is one of the camp's own, 1 if its bark is pale]. Shape 3 is the old oak, which has only one fineness.
## `shapes`: the meshes, called Tree_Near_0, Leaves_Near_0 and so on. No `leaves`: the grey version. `only`: this fineness for all
func plant(at: Array, shapes: Dictionary, bark: Material, leaves: Material, on: int, only := "") -> void:
	var squares := {}
	var many := [0, 0, 0, 0]
	for t: Array in at:
		var o: Vector3 = t[1].origin
		(squares.get_or_add(Vector2i(floori(o.x / CELL), floori(o.z / CELL)), []) as Array).append(t)
		many[t[0]] += 1
	for key: Vector2i in squares:
		var box := AABB(squares[key][0][1].origin, Vector3.ZERO)
		var first := _foot.size()
		for t: Array in squares[key]:
			var p: Transform3D = t[1]
			var b := p.basis
			var size := b.y.length()
			box = box.merge(AABB(p.origin - Vector3(CROWN, 0.4, CROWN) * size, Vector3(CROWN * 2.0, TOP, CROWN * 2.0) * size))
			_foot.append(p.origin)
			_size.append(size)
			_shape.append(t[0])
			_own.append(t[2])
			_numbers.append(PackedFloat32Array([b.x.x, b.y.x, b.z.x, p.origin.x, b.x.y, b.y.y, b.z.y, p.origin.y, b.x.z, b.y.z, b.z.z, p.origin.z, 1.0, 1.0, 1.0, 1.0, t[3], 0.0, 0.0, 0.0]))
		_squares.append([box, first, _foot.size()])
	for shape in 4:
		if many[shape] == 0:
			continue
		for step in 4:
			if only and only != STEPS[step] or shape == 3 and step == 3:
				continue
			var called: String = "Oak" if shape == 3 else "%s_%d" % ["Far" if step == 3 else "Near", shape]
			_crowds[step * 4 + shape] = _crowd("Tree_" + called + ["", "_L1", "_L2", ""][step], shapes, bark, on, many[shape])
			if leaves and (step == 0 or step == 2 and shape != 3 or step == 3):
				var steps := [step * 4 + shape]
				if step == 0:
					steps = [shape, 4 + shape] if shape != 3 else [3, 7, 11]
				_leaves[step * 4 + shape] = [_crowd("Leaves_" + called + ["", "", "_L2", ""][step], shapes, leaves, on, many[shape]), steps]


func _crowd(called: String, shapes: Dictionary, dress: Material, on: int, many: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true                                     # white for all: without it this renderer paints a crowd with custom data black
	mm.use_custom_data = true
	mm.mesh = shapes[called]
	mm.instance_count = many
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = dress
	n.name = called
	n.layers = on
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 60, 400))      # what is behind one's back is never in it
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	n.visible = false
	add_child(n)
	return n


func _enter_tree() -> void:
	RenderingServer.frame_pre_draw.connect(_look)            # after everybody has moved the camera, just before the picture


func _exit_tree() -> void:
	RenderingServer.frame_pre_draw.disconnect(_look)


## all of them at once, as fine as they are: for baking the shade
func show_all() -> void:
	eye = Callable()
	var now := PackedInt32Array()
	for i in _foot.size():
		now.append(i * 16 + _shape[i])
	_fill(now)


func _look() -> void:
	if not eye.is_valid():
		return
	var cam: Camera3D = eye.call()
	if cam == null or not cam.is_inside_tree():
		return
	var at := cam.get_camera_transform()
	var over := cam.get_viewport()
	var lens := Vector3(cam.fov, far, over.get_visible_rect().size.aspect())
	if lens == _lens and ends == _ends and _reach == Fineness.reach and at.origin.distance_squared_to(_from.origin) < 0.04 and at.basis.z.dot(_from.basis.z) > SAME and at.basis.x.dot(_from.basis.x) > SAME:
		return
	_from = at
	_lens = lens
	_ends = ends
	_reach = Fineness.reach
	# the sides of the picture, and how much each one has to give because a tree is tall
	var sides: Array[Plane] = []
	if over.use_xr:                                          # two eyes, and glasses that see far to the side: only what is behind is left out
		sides.append(Plane(at.basis.z.normalized(), at.origin))
	else:
		sides = cam.get_frustum().slice(2, 6)                # left, top, right, bottom
	var give := PackedFloat32Array()
	for p in sides:
		give.append(minf(0.0, p.normal.y * TOP * 1.2) - ROOM)
	var sharp := 0.5 if over.use_xr else 1.0 / _reach         # glasses show finer dots
	var now := PackedInt32Array()
	for s: Array in _squares:
		var box: AABB = s[0]
		var out := false
		for p in sides:
			if p.distance_to(box.get_support(-p.normal)) > ROOM:
				out = true
				break
		if out:
			continue
		for i in range(s[1], s[2]):
			var o := _foot[i]
			var way := at.origin.distance_to(o)
			if way >= far:
				continue
			var r := CROWN * _size[i]
			out = false
			for k in sides.size():
				if sides[k].distance_to(o) + give[k] > r:
					out = true
					break
			if out:
				continue
			var e: Array = ends[_own[i]]
			way *= sharp
			var step := 0 if way < e[0] else 1 if way < e[1] else 2 if way < e[2] or _shape[i] == 3 else 3
			now.append(i * 16 + step * 4 + _shape[i])
	if now != _was:
		_fill(now)


func _fill(now: PackedInt32Array) -> void:
	_was = now
	var all := {}
	for key: int in _crowds:
		all[key] = PackedFloat32Array()
	for v in now:
		all[v % 16].append_array(_numbers[v / 16])            # no `as` here: that would fill a copy
	for key: int in _leaves:
		var both := PackedFloat32Array()
		for k: int in _leaves[key][1]:
			both.append_array(all.get(k, both.slice(0, 0)))
		_show(_leaves[key][0], both)
	for key: int in _crowds:
		_show(_crowds[key], all[key])


func _show(n: MultiMeshInstance3D, full: PackedFloat32Array) -> void:
	var many := full.size() / NUMBERS
	n.visible = many > 0
	if many:
		full.resize(n.multimesh.instance_count * NUMBERS)
		n.multimesh.buffer = full
		n.multimesh.visible_instance_count = many
