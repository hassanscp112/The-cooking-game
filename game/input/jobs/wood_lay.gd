extends HandJob
## Laying wood and its tools down: an armful onto the stack or anywhere on the ground, a log upright onto the block,
## and the axe into the block, where it belongs.

const EVERY := 0.07

var _where := ""                 # stack, ground, block, stick, floor
var _stack: Node3D                # a stack, or the wheelbarrow
var _spot := Vector3.ZERO
var _t := 0.0
var _wait := 0.0
var _over := true


func _woods() -> Woods:
	return f.cook.kitchen.get_node_or_null("Woods")


func title() -> String:
	return "put"


func glass() -> String:
	return "look"


func fits(held: Item, hit: Dictionary) -> Item:
	if hit.is_empty() or not (held is Armful or held is WoodTool) or not f._near(hit.position):
		return null
	var w := _woods()
	var o: Object = hit.collider
	var ground: bool = not o is Item and hit.normal.y > 0.7 and hit.position.y - Clearing.high(Vector2(hit.position.x, hit.position.z)) < 0.3
	_where = ""
	if held is Armful:
		if held.parts.is_empty():
			return null
		if (o is WoodStack or o is Barrow) and o.takes(held.parts[-1]):
			_where = "stack"
			_stack = o
		elif o == w.block and w.standing().is_empty() and held.parts[-1].slim() > 0.05:
			_where = "block"
		elif ground and o != w.block:
			_where = "ground"
	elif o == w.block and w.standing().is_empty() and held.kind == "axe":      # nothing else, or two handles would stand there crossed
		_where = "stick"
	elif ground and o != w.block:
		_where = "floor"
	if _where == "":
		return null
	_spot = hit.position
	return held


func begin(_on: Item, at: Vector3) -> void:
	_t = 0.0
	_wait = 0.0
	_over = false
	_spot = at
	var feet := Vector2(f.cook.place.x, f.cook.place.y)
	var way := Vector2(at.x, at.z) - feet
	if _where in ["ground", "floor"]:
		var p := feet + way.normalized() * clampf(way.length(), 0.55, 0.95)
		_spot = Vector3(p.x, Clearing.high(p), p.y)
	elif _where == "stick":
		var top := _woods().block_top.origin
		var q := Vector3(at.x - top.x, 0, at.z - top.z).limit_length(0.10)
		_spot = top + q


func work_at() -> Vector3:
	return _spot + Vector3.UP * 0.1


func near() -> float:
	return 0.62


func _pose() -> Transform3D:
	var c := f.cook
	var way := Vector3(_spot.x - c.place.x, 0, _spot.z - c.place.y).normalized()
	var b := Basis(way.cross(Vector3.UP), Vector3.UP, -way)
	match _where:
		"stick":
			return _woods()._stuck_at(_spot, atan2(-way.x, -way.z) - 0.25)
		"floor":
			return Transform3D(b * Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, PI * 0.5), _spot + Vector3.UP * 0.026)
		"stack":
			return Transform3D(b, _stack.top() + Vector3.UP * 0.24 - way * 0.16)
		"block":
			return Transform3D(b, _woods().block_top.origin + Vector3.UP * 0.42 - way * 0.18)
	return Transform3D(b, _spot + Vector3.UP * 0.09)


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var it := f.hand().held
	if it == null or _over:
		_over = true
		return f.hand().aim
	var goal := _pose()
	var there := it.global_position.distance_to(goal.origin) < 0.05 and _t > 0.12 or _t > 0.55
	if _where == "stick" and _t < 0.16:                       # a short swing into it
		return Transform3D(goal.basis * Basis(Vector3.RIGHT, 0.5), goal.origin + Vector3.UP * 0.22)
	if not there:
		return goal
	var w := _woods()
	var k := f.cook.kitchen
	match _where:
		"stick":
			_over = true
			w.act("stick", [it.id, goal])
		"floor":
			_over = true
			f._let_go_left()
			k.knock(it, "wood", 0.3)
			k.release(f.hand())
		"ground":
			_over = true
			w.act("spill", [it.id, it.global_transform, _numbers((it as Armful).parts.size())])
		"block":
			_over = true
			w.act("upright", [it.id, k.new_id()])
		"stack":
			_wait -= dt
			if _wait <= 0.0:
				_wait = EVERY
				var a := it as Armful
				if not _stack.takes(a.parts[-1]):
					_over = true
				else:
					var last := a.parts.size() == 1
					w.act("stack", [a.id, _stack.number])
					_over = last
	return goal


func _numbers(n: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var k := f.cook.kitchen
	for i in n:
		out.append(k.new_id())
	return out


func end(_moved: float, _seconds: float) -> void:
	pass


func busy() -> bool:
	return not _over and _t < 2.2
