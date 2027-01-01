class_name GoodsCart
extends Node3D
## A cart full of open boxes, each tilted towards whoever stands beside it: the trader's small one and the farmer's big one. The shapes, and the same measures:
## tools/art/trader.py. Zero is the ground under the axle, and it goes to -Z.
##   GoodsCart.new(GoodsCart.SMALL)
##   goes(axle, yaw)            it stands there now, its wheels have turned by as much as it has moved
##   load(3, ["ware_tomato"])   what is in the fourth box, [] nothing. Only to look at: what is for sale at the camp is a Shelf, see stand.gd
##   takes(3, where)            somebody has the fourth box in the hands, there in the world. stands(3): it is back

const MODEL := "res://trader/art/trader.glb"
const PAINT := "res://wood/barrow.png"
const HALF := Vector3(0.190, 0.063, 0.158)                   # half of a box
const NEXT := 0.325                                          # from one to the next along the cart
const FAR := 45.0                                            # metres: from there on one doesn't see what is in the boxes
## rows: [how far out the middle of a box stands, how high its bottom is there, to which side it is low]. ahead: from the axle to whoever or whatever pulls it.
## round: what nobody walks through: [so far behind the axle (before it, below 0), how far round that the middle of a cook stays]
const SMALL := {cart = "Small", disc = "Disc_small", axle = 0.330, wheel = 0.475, ahead = 2.15, legs = -0.026, first = -1.2275, long = 5,
	rows = [[-0.205, 0.632, -1.0], [0.195, 0.767, -1.0]], tilt = 0.20, grip = Vector3(0.331, 0.803, -2.20),
	rests = 0.0, round = [[0.78, 0.64], [0.38, 0.66], [0.0, 0.76], [-0.38, 0.66], [-0.76, 0.66], [-1.14, 0.66], [-1.60, 0.52], [-2.05, 0.50]]}
const BIG := {cart = "Big", disc = "Disc_big", axle = 0.560, wheel = 0.835, ahead = 2.45, legs = 0.0, first = -0.975, long = 7,
	rows = [[0.545, 0.800, 1.0], [0.178, 0.980, 1.0], [-0.545, 0.800, -1.0], [-0.178, 0.980, -1.0]], tilt = 0.28, grip = Vector3(0.404, 0.988, -2.98),
	round = [[0.92, 0.98], [0.45, 1.00], [0.0, 1.14], [-0.45, 1.00], [-0.92, 0.98], [-1.55, 0.62], [-2.05, 0.60], [-2.55, 0.60], [-3.00, 0.60]],
	rests = -0.31}                                           # the last four: the horse, or the shafts alone. rests: without it the cart lies on them

var kind := {}
var kitchen: Kitchen
var down := 1.0                                              # 1 stands on its legs, 0 is held
var rest := 0.0                                              # 1: its shafts lie on the ground
var yaw := 0.0
var boxes: Array[Node3D] = []
var _crates: MultiMeshInstance3D
var _heaps: Array[Node3D] = []
var _holds: Array = []
var _wheels: Array[Node3D] = []
var _was := Vector3.INF
var _blocks: Array[Vector3] = []


func _init(what := SMALL) -> void:
	kind = what
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	part(kind.cart, self)
	for s: float in [1.0, -1.0]:
		var w := part(kind.disc, self)
		w.position = Vector3(s * kind.wheel, kind.axle, 0)
		_wheels.append(w)
	_wheels[1].rotation.x = 0.31
	_crates = MultiMeshInstance3D.new()
	_crates.multimesh = MultiMesh.new()
	_crates.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_crates.multimesh.mesh = Pantry._box()
	_crates.multimesh.instance_count = size()
	_crates.multimesh.custom_aabb = AABB(Vector3(-14, -3, -14), Vector3(28, 6, 28))      # one of them may be on its way into a shop
	_crates.material_override = Paint.mat("res://assets/scans/wood.png", 0.0, Color(1.95, 1.72, 1.38))
	_crates.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_crates)
	for i in size():
		var b := Node3D.new()
		add_child(b)
		boxes.append(b)
		_heaps.append(null)
		_holds.append([])
		stands(i)


static func part(what: String, on: Node3D, paint := PAINT) -> MeshInstance3D:
	var n := Paint.part(MODEL, what)
	n.material_override = Paint.mat(paint)
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	on.add_child(n)
	return n


func size() -> int:
	return kind.rows.size() * int(kind.long)


## Where the box with this number stands: row after row, each from the front. The small cart has two, the lower one first. The big one has four: the right side,
## low and high, and the left side
static func place(what: Dictionary, i: int) -> Transform3D:
	var row: Array = what.rows[i / int(what.long)]
	var b := Basis(Vector3.BACK, -what.tilt * row[2]) * Basis(Vector3.UP, 0.02 * sin(i * 2.7))
	return Transform3D(b, Vector3(row[0], row[1], what.first + NEXT * (i % int(what.long))))


## and where one stands to take it, seen from the cart
static func beside(what: Dictionary, i: int) -> Vector3:
	var row: Array = what.rows[i / int(what.long)]
	return Vector3(row[2] * 1.20, 0, what.first + NEXT * (i % int(what.long)))


func takes(i: int, where: Transform3D) -> void:
	boxes[i].global_transform = where
	_crates.multimesh.set_instance_transform(i, boxes[i].transform.scaled_local(HALF / Pantry.HALF))


func stands(i: int) -> void:
	boxes[i].transform = place(kind, i)
	_crates.multimesh.set_instance_transform(i, boxes[i].transform.scaled_local(HALF / Pantry.HALF))


# ------------------------------------------------------------ where it is

func goes(axle: Vector2, to: float) -> void:
	yaw = to
	var ahead := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(-ahead.y, ahead.x)
	var at := func(f: float, s: float) -> float:
		var p: Vector2 = axle + ahead * f + right * s
		return Clearing.high(p)
	var l: float = at.call(0.0, -kind.wheel)
	var r: float = at.call(0.0, kind.wheel)
	var mid := (l + r) * 0.5
	var tip := atan2(at.call(kind.ahead * 0.6, 0.0) - mid, kind.ahead * 0.6) * 0.5 + atan2(at.call(kind.ahead, 0.0) - mid, kind.ahead) * 0.5 - float(kind.legs) * (1.0 - down) + float(kind.rests) * rest
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, atan2(r - l, kind.wheel * 2.0)) * Basis(Vector3.RIGHT, tip)
	var p := Vector3(axle.x, mid, axle.y)
	if _was != Vector3.INF and is_inside_tree():
		var gone := Vector2(p.x - _was.x, p.z - _was.z).dot(ahead)
		if absf(gone) < 1.0:
			for w in _wheels:
				w.rotation.x = fposmod(w.rotation.x - gone / kind.axle, TAU)
	if p.distance_to(_was) > 0.01 or _blocks.is_empty():
		_was = p
		_stands(axle, ahead)
	global_transform = Transform3D(b, p)


## cooks, cats and the horses' carts go round it
func _stands(axle: Vector2, ahead: Vector2) -> void:
	if kitchen == null:
		return
	_gone()
	if visible:
		for c: Array in kind.round:
			var q := axle - ahead * float(c[0])
			_blocks.append(Vector3(q.x, q.y, float(c[1]) + 0.0001 * _blocks.size() + 0.00002))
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


## where a hand has the right shaft (0) or the left one (1)
func grip(s: int) -> Vector3:
	return global_transform * (kind.grip * Vector3(Puppet.SIGN[s], 1, 1))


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
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		out_.add_child(m)
	return out_


## [[kind, where], ...], the lowest first
static func lies(kinds: Array, half: Vector3) -> Array:
	kinds = kinds.map(func(k: String) -> String: return k.trim_prefix("ware_") if Foods.has(k.trim_prefix("ware_")) else k)      # a tomato not paid looks like one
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
