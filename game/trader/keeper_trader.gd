class_name KeeperTrader
extends Keeper
## The trader while it sells: the same figure behind its own scale. All that a keeper does when somebody buys it does too (villagers/keeper.gd). When nobody is there
## it tidies what lies in its boxes, and looks at the camp.

var _box := 0


static func at(stand: CartStand, kitchen_: Kitchen) -> KeeperTrader:
	var k := KeeperTrader.new(531)
	k.dress(Figure.build(Trader.KIND), Trader.KIND)
	k.kitchen = kitchen_
	k.shop = stand
	stand.add_child(k)
	k._settle()
	return k


func _habit(run: int) -> void:
	for s in 2:
		if _free_hand(s):
			hangs(s, 0.8)
	lean = Vector3.ZERO
	if not await _looks_about(_luck.randf_range(4.0, 9.0), run): return
	_box = _luck.randi_range(8, 9)                           # those one reaches from there
	see(_lies_there)
	lean = Vector3(0.14, 0, 0)
	hands[0].go(_on_heap, 0.7, Vector3(0, 0.08, 0))
	close.x = 0.3
	for i in _luck.randi_range(2, 4):
		if not await rest(0.55, run): return
		_hear("soft", hands[0].now.origin, 0.16)
	hangs(0, 0.6)
	close.x = 0.35
	lean = Vector3.ZERO
	see(null)
	await rest(0.8, run)


func _lies_there() -> Vector3:
	return (shop as CartStand).cart.boxes[_box].global_position + Vector3.UP * 0.10


func _on_heap() -> Transform3D:
	var p := mine(_lies_there()) + Vector3(0.04 * sin(beat * 3.0), 0.05 + 0.02 * sin(beat * 6.0), 0.03)
	var from := arm_root(0)
	p = from + (p - from).limit_length(puppet.arm_length() * ARM)
	return grip(0, p, Vector3(p.x - from.x, -0.45, minf(-0.3, p.z - from.z)), Vector3(0, -1, -0.2))


func _drops_habit() -> void:
	super()
	hangs(0, 0.4)
