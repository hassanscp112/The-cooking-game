class_name Handcart
extends Node3D
## The trader's cart: eight boxes of goods in a low bed, two shafts somebody walks between, and a board that is pulled out behind it when it is a shop.
## Zero is the ground under its axle, and who pulls it stands at -Z. The shapes: tools/art/trader.py, change both.
##   goes(axle, yaw)            it stands there now, its wheels have turned by as much as it has moved
##   load(3, ["tomato"])        what is in the fourth box, [] nothing. Only to look at: what is for sale is a Shelf, see stand.gd
##   out = true                 the board is out

const MODEL := "res://trader/art/trader.glb"
const PAINT := "res://wood/barrow.png"
const SHAFTS := 1.30                                         # from the axle to whoever walks between them
const GRIP := Vector3(0.367, 0.806, -1.34)                   # the middle of a hand round the right one
const AXLE := 0.430
const WHEEL := 0.560
const FLOOR := 0.600
const HALF := Vector3(0.190, 0.063, 0.158)                   # half of a box
const BOXES := 8
const SIDE := 0.200                                          # a row of four on each side, so far from the middle
const FRONT := -0.452                                        # the first one's middle
const NEXT := 0.346
const COUNTER := Vector3(0.0, 0.600, 1.055)                  # the middle of the board when it is pulled out
const STOWED := Vector3(0.0, 0.5585, 0.400)
const WIDE := 0.66                                           # with its wheels, half
const LOW := -0.026                                          # its shafts let down onto the legs, radians
const ROUND := [Vector2(0.45, 0.62), Vector2(-0.35, 0.62), Vector2(-1.15, 0.40)]      # what nobody walks through: so far behind the axle (before it, below 0), and how far round that
const FAR := 26.0                                            # metres: from there on one doesn't see what is in the boxes

var kitchen: Kitchen
var out := false
var down := 1.0                                              # 1 stands on its legs, 0 is held
var yaw := 0.0
var boxes: Array[Node3D] = []
var _heaps: Array[Node3D] = []
var _holds: Array = []
var _wheels: Array[Node3D] = []
var _board: Node3D
var _slid := 0.0
var _was := Vector3.INF
var _blocks: Array[Vector3] = []


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var wood := Paint.mat(PAINT)
	var part := func(what: String, at: Vector3) -> Node3D:
		var n := Paint.part(MODEL, what)
		n.material_override = wood
		n.position = at
		add_child(n)
		return n
	part.call("Cart", Vector3.ZERO)
	for s: float in [1.0, -1.0]:
		_wheels.append(part.call("Disc", Vector3(s * WHEEL, AXLE, 0)))
	_wheels[1].rotation.x = 0.31
	_board = part.call("Board", STOWED)
	var mat := Paint.mat("res://assets/scans/wood.png", 0.0, Color(1.25, 1.02, 0.80))
	for i in BOXES:
		var b := Node3D.new()
		b.transform = place(i)
		var m := MeshInstance3D.new()
		m.mesh = Pantry._box()
		m.material_override = mat
		m.scale = HALF / Pantry.HALF
		b.add_child(m)
		add_child(b)
		boxes.append(b)
		_heaps.append(null)
		_holds.append([])


## where the box with this number stands: 0 to 3 at its right side from the front, 4 to 7 at its left
static func place(i: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, 0.02 * sin(i * 2.7)), Vector3(SIDE if i < 4 else -SIDE, FLOOR, FRONT + NEXT * (i % 4)))


## and where one stands to take it, seen from the cart
static func beside(i: int) -> Vector3:
	return Vector3(1.02 if i < 4 else -1.02, 0, FRONT + NEXT * (i % 4))


# ------------------------------------------------------------ where it is

func goes(axle: Vector2, to: float) -> void:
	yaw = to
	var ahead := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(-ahead.y, ahead.x)
	var at := func(f: float, s: float) -> float:
		var p: Vector2 = axle + ahead * f + right * s
		return Clearing.high(p)
	var l: float = at.call(0.0, -WHEEL)
	var r: float = at.call(0.0, WHEEL)
	var mid := (l + r) * 0.5
	var tip := atan2(at.call(0.80, 0.0) - mid, 0.80) * 0.5 + atan2(at.call(1.3, 0.0) - mid, 1.3) * 0.5 - LOW * (1.0 - down)
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, atan2(r - l, WHEEL * 2.0)) * Basis(Vector3.RIGHT, tip)
	var p := Vector3(axle.x, mid, axle.y)
	if _was != Vector3.INF and is_inside_tree():
		var gone := Vector2(p.x - _was.x, p.z - _was.z).dot(ahead)
		if absf(gone) < 1.0:
			for w in _wheels:
				w.rotation.x = fposmod(w.rotation.x - gone / AXLE, TAU)
	_was = p
	global_transform = Transform3D(b, p)
	_stands(axle, ahead)


## cooks, cats and the horses' carts go round it
func _stands(axle: Vector2, ahead: Vector2) -> void:
	if kitchen == null:
		return
	_gone()
	if visible:
		for c: Vector2 in ROUND:
			var q := axle - ahead * c.x
			_blocks.append(Vector3(q.x, q.y, c.y + 0.0001 * _blocks.size() + 0.00002))
		kitchen.blocks.append_array(_blocks)


func _gone() -> void:
	for b in _blocks:
		kitchen.blocks.erase(b)
	_blocks.clear()


func _exit_tree() -> void:
	if kitchen:
		_gone()


func hides(yes: bool) -> void:
	if visible == yes:
		visible = not yes
		if yes and kitchen:
			_gone()


func _process(dt: float) -> void:
	_slid = move_toward(_slid, 1.0 if out else 0.0, dt / 0.7)
	_board.position = STOWED.lerp(Vector3(0, STOWED.y, COUNTER.z), smoothstep(0.0, 0.8, _slid)).lerp(COUNTER, smoothstep(0.8, 1.0, _slid))


func grip(s: int) -> Vector3:
	return global_transform * Vector3(GRIP.x * Puppet.SIGN[s], GRIP.y, GRIP.z)


# ------------------------------------------------------------ what is in the boxes

func load(i: int, kinds: Array) -> void:
	if _holds[i] == kinds:
		return
	_holds[i] = kinds.duplicate()
	if _heaps[i]:
		_heaps[i].queue_free()
		_heaps[i] = null
	if kinds:
		_heaps[i] = heap(kinds, HALF)
		boxes[i].add_child(_heaps[i])


func holds(i: int) -> Array:
	return _holds[i]


## so many of what is in it are gone
func left(i: int, share: float) -> void:
	for m: MultiMeshInstance3D in _heaps[i].get_children() if _heaps[i] else []:
		m.multimesh.visible_instance_count = ceili(m.multimesh.instance_count * clampf(share, 0.0, 1.0))


## A box full of these, in turn, each at a place of its own. Food lies as in the crates at the camp, bags and flasks stand
static func heap(kinds: Array, half: Vector3) -> Node3D:
	var out_ := Node3D.new()
	var by := {}
	for l: Array in lies(kinds, half):
		(by.get_or_add(l[0], []) as Array).append(l[1])
	for kind: String in by:
		var g := Gather.model(kind)
		var m := MultiMeshInstance3D.new()
		m.multimesh = MultiMesh.new()
		m.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		m.multimesh.mesh = g.mesh
		m.multimesh.instance_count = by[kind].size()
		for i: int in by[kind].size():
			m.multimesh.set_instance_transform(i, by[kind][i])
		m.material_override = g.mat
		m.visibility_range_end = FAR
		m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		out_.add_child(m)
	return out_


## [[kind, where], ...], the lowest first
static func lies(kinds: Array, half: Vector3) -> Array:
	var loose := kinds.filter(func(k: String) -> bool: return Foods.has(k))
	return _stand(kinds, half) if loose.is_empty() else _lie(loose, half)


static func _lie(kinds: Array, half: Vector3) -> Array:
	var high := func(k: String) -> float: return Foods.skin(k).get_aabb().size.y
	var big: String = kinds[0]
	for k: String in kinds:
		if high.call(k) > high.call(big):
			big = k
	var plan := CrateHeap.plan(big, half)
	var out_ := []
	for i in plan.size():
		var k: String = kinds[i % kinds.size()]
		var t: Transform3D = plan.at[i]
		t.origin.y -= (high.call(big) - high.call(k)) * 0.4
		out_.append([k, t])
	return out_


static func _stand(kinds: Array, half: Vector3) -> Array:
	var out_ := []
	var wide := 0.0
	for k: String in kinds:
		var b: Vector3 = Gather.model(k).mesh.get_aabb().size
		wide = maxf(wide, maxf(b.x, b.z))
	var room := Vector2(half.x, half.z) * 2.0 - Vector2(0.03, 0.03)
	var nx := maxi(1, int(room.x / (wide + 0.004)))
	var nz := maxi(1, int(room.y / (wide + 0.004)))
	for i in nx * nz:
		var k: String = kinds[i % kinds.size()]
		var b: AABB = Gather.model(k).mesh.get_aabb()
		var p := Vector3(((i % nx) + 0.5) / nx - 0.5, 0, ((i / nx) + 0.5) / nz - 0.5) * Vector3(room.x, 0, room.y)
		var turn := Basis(Vector3.UP, 2.1 * i)
		out_.append([k, Transform3D(turn, Vector3(p.x, 0.016 - b.position.y, p.z) - turn * Vector3(b.get_center().x, 0, b.get_center().z))])
	return out_
