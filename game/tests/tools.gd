extends "res://tests/sweeping.gd"
## The rest beside the board, changing tools with one click, and the cleaver:   godot --headless --fixed-fps 60 res://tests/tools.tscn

const Beast := preload("res://tests/beast.gd")

var _off := []


func _all() -> Array:
	return [_take_and_swap, _thrown_down, _wrong_tool, _whole_leg, _through_the_bone, _big_ones, _by_finger_too, _hollow]


func tool(kind: String) -> Item:
	return (k.get_node("Tools") as ToolRest).tool_of(kind)


func home(kind: String) -> bool:
	return tool(kind).shelved and tool(kind).global_position.distance_to(ToolRest.home(kind).origin) < 0.001


func _take_and_swap() -> void:
	check("all lie in their places", home("knife") and home("cleaver"))
	await click(tool("cleaver").global_position)
	await wait(0.7)
	check("a click takes the cleaver", f.hand().held == tool("cleaver"), f.hand().held)
	await click(tool("knife").global_position)
	await wait(0.9)
	check("one click changes them", f.hand().held == tool("knife") and home("cleaver"), f.hand().held)
	await click(ToolRest.AT + Vector3(-0.10, Kitchen.TOP + 0.04, -0.08))
	await wait(0.7)
	check("a click on the rest puts it back", f.hand().held == null and home("knife"), f.hand().held)
	await click(ToolRest.AT + Vector3(0.12, Kitchen.TOP + 0.03, -0.15))
	await wait(0.7)
	check("and an empty hand gets the nearest one", f.hand().held == tool("knife"), f.hand().held)


## laid down somewhere else it stays there; let go close to its place it finds it
func _thrown_down() -> void:
	var it := tool("cleaver")
	it.shelve(false)
	it.global_transform = Transform3D(ToolRest.home("cleaver").basis, ToolRest.home("cleaver").origin + Vector3(0.03, 0.05, -0.02))
	it.linear_velocity = Vector3.ZERO
	await wait(0.8)
	check("dropped beside its place it slides in", home("cleaver"), it.global_position)
	await click(it.global_position)
	await wait(0.6)
	await click(Vector3(0.24, Kitchen.TOP, -0.62))
	await wait(0.8)
	check("laid on the table it stays there", f.hand().held == null and it.holders.is_empty() and not it.shelved and it.global_position.x > 0.0, it.global_position)
	await click(tool("knife").global_position)
	await wait(0.7)
	await click(it.global_position)
	await wait(1.0)
	check("changing works there too, the knife goes home", f.hand().held == it and home("knife"), f.hand().held)


func _beast(at := Vector3(-0.30, Kitchen.TOP + 0.002, -0.40)) -> Item:
	_off.clear()
	for it in k.items.duplicate():                          # room for it
		if it.id < 100 and it.kind in ["pot", "lid", "carrot", "onion", "mushroom", "meat", "jug", "bowl", "walnut", "board"]:
			it.shelve(true)
			it.global_position.z += 40.0
	var b: Item = Beast.bring(k, Transform3D(Basis(Vector3.UP, PI / 2), at))
	var cuts: Node = k.get_node("Cuts")
	if not cuts.off_body.is_connected(_heard):
		cuts.off_body.connect(_heard)
	return b


func _heard(body: Item, part: Food, piece: Food) -> void:
	_off.append([body, part, piece])


func leg(i: int) -> Food:
	return k.thing(Beast.BODY + 1 + i) as Food


func _clear() -> void:
	for it in k.items.duplicate():
		if it.shelved and it.global_position.z > 20.0:
			it.shelve(false)
			it.global_position.z -= 40.0
		if it is Food and it.kind == "limb" or it.kind == "beast":
			k.remove_item(it.id)


func _wrong_tool() -> void:
	_beast()
	await wait(0.3)
	await click(tool("knife").global_position)
	await wait(0.7)
	var l := leg(1)
	await click(l.global_transform * Vector3(0, 0.03, 0.18))
	await wait(1.0)
	check("the knife does not cut a leg off, a click brings the cleaver", l.cuts == 0 and l.on_body != null and f.hand().held == tool("cleaver") and home("knife"), f.hand().held)
	_clear()
	k.tidy()
	await wait(0.8)
	var c := thing("carrot") as Food
	await click(c.global_position + Vector3(0, 0.02, 0))
	await wait(1.0)
	check("and the cleaver is not for a carrot", c.cuts == 0 and f.hand().held == tool("knife") and home("cleaver"), f.hand().held)


func _whole_leg() -> void:
	var b := _beast()
	await wait(0.3)
	await click(tool("cleaver").global_position)
	await wait(0.7)
	for i in [0, 1]:                                          # the two on the cook's side of it
		var l := leg(i)
		var was := l.volume()
		var root := l.global_position
		await click(l.global_transform * Vector3(0, 0.05, 0.03))
		await wait(1.4)
		check("one chop near the joint, and the whole leg is off", l.on_body == null and l.cuts == 0 and l.volume() == was and _off.size() == i + 1 and _off[-1] == [b, l, l], [l.on_body, l.cuts, _off.size()])
		check("it lies on the table, not in the animal", l.global_position.y > Kitchen.TOP and l.global_position.y < Kitchen.TOP + 0.15 and not l.shelved, l.global_position - root)
	check("the others are still on it", leg(2).on_body == b and leg(3).on_body == b)
	check("a friend who comes now hears of it", k.get_node("Cuts").came_off(leg(0).id) and not k.get_node("Cuts").came_off(leg(2).id))
	_clear()


func _through_the_bone() -> void:
	var b := _beast()
	await wait(0.3)
	await click(tool("cleaver").global_position)
	await wait(0.7)
	var l := leg(1)
	var was := l.volume()
	await click(l.global_transform * Vector3(0, 0.04, 0.20))
	await wait(1.4)
	check("further out it goes right through, where you aim", l.on_body == b and l.cuts == 1 and _off.size() == 1 and _off[0][1] == l, [l.cuts, _off.size()])
	if _off.is_empty():
		_clear()
		return
	var p: Food = _off[0][2]
	check("the stump stays, the end is a piece of its own", p != l and p.on_body == null and l.volume() + p.volume() > was * 0.99 and l.lump.along(Vector3(0, 0, 1)).x < 0.001, "%.0f + %.0f ml" % [l.volume() * 1e6, p.volume() * 1e6])
	check("cut where I aimed", absf(l.lump.along(Vector3(0, 0, 1)).y - 0.20) < 0.035, l.lump.along(Vector3(0, 0, 1)).y)
	b.global_position += Vector3(0.05, 0.02, 0.0)
	await wait(0.2)
	check("the stump goes with the animal", (l.global_transform * (-l.mid)).distance_to(b.global_transform * Beast.place(1).origin) < 0.002)
	_clear()


## off the animal, a leg falls in chunks with the button held; the kitchen knife slices those
func _big_ones() -> void:
	_beast()
	await wait(0.2)
	var l := leg(1)
	k.get_node("Cuts").take_off(l)
	k.remove_item(Beast.BODY)
	for i in [0, 2, 3]:
		k.remove_item(leg(i).id)
	await wait(1.0)
	l.linear_velocity = Vector3.ZERO
	l.angular_velocity = Vector3.ZERO
	l.global_transform = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-0.50, Kitchen.TOP + 0.075, -0.45))
	await wait(0.8)
	await click(tool("cleaver").global_position)
	await wait(0.7)
	await look(l.global_transform * (Vector3(0, 0.05, 0.05) - l.mid))
	f.grip = true
	await wait(0.4)
	await swipe(-0.5 * signf((l.global_transform.basis * Vector3(0, 0, 1)).x), 2.6)
	f.grip = false
	await wait(1.0)
	var all := slices(l.id) + [l]
	check("held, it falls in chunks", all.size() >= 3 and all.size() <= 7, all.map(func(o: Food) -> int: return int(o.volume() * 1e6)))
	_clear()


func _by_finger_too() -> void:
	f.by_finger = true
	f.at = f.view_size * 0.5
	_beast()
	await wait(0.3)
	await click(tool("cleaver").global_position)
	await wait(0.7)
	await click(leg(1).global_transform * Vector3(0, 0.05, 0.02))
	await wait(1.4)
	check("a tap does the same", leg(1).on_body == null and leg(1).cuts == 0)
	f.by_finger = false
	_clear()


## A frame cut out of the middle of a hollow pepper, and a stick out of the middle of that: two loose ends, not one thing with air between
func _hollow() -> void:
	var cuts: Node = k.get_node("Cuts")
	var p := k.make("pepper", 6950, Transform3D(Basis(), Vector3(0.1, Kitchen.TOP + 0.01, -0.5))) as Food
	var was := p.volume()
	var ids: Array[int] = [p.id]
	var cut := func(o: Food, n: Vector3, d: float) -> Food:
		var id := k.new_id()
		var piece: Food = cuts._split(o, n, d, id, true, k.me())
		cuts._part_ways(o)
		cuts._part_ways(piece)
		return piece
	cut.call(p, Vector3.RIGHT, -0.008)
	var side: Food = cut.call(p, Vector3.LEFT, -0.010)                                 # p is a flat frame now
	check("the stalk stays where it grows", p.volume() + side.volume() < was and cuts._story.all(func(s: Array) -> bool: return s.size() == 7), cuts._story.size())
	cut.call(p, Vector3.BACK, -0.012)
	cut.call(p, Vector3.FORWARD, -0.004)
	var all := k.items.filter(func(it: Item) -> bool: return it is Food and it.root == 6950)
	var bars := all.filter(func(o: Food) -> bool: return o.lump.along(Vector3.BACK).y - o.lump.along(Vector3.BACK).x < 0.017)
	check("a stick out of the middle is two", bars.size() == 2 and bars.all(func(o: Food) -> bool: return o.lump.islands().size() == 1), bars.size())
	check("and nothing is lost", absf(all.reduce(func(sum: float, o: Food) -> float: return sum + o.volume(), 0.0) / was - 1.0) < 0.004)
	var before := {}
	for o: Food in all:
		before[o.id] = roundi(o.volume() * 1e9)
	cuts.unpack(cuts.pack())
	var same := k.items.filter(func(it: Item) -> bool: return it is Food and it.root == 6950)
	check("a friend who comes now gets the same pieces", same.size() == all.size() and same.all(func(o: Food) -> bool: return before.get(o.id, 0) == roundi(o.volume() * 1e9)), "%d, %d" % [all.size(), same.size()])
	_clear()
	var q := k.make("pepper", 6951, Transform3D(Basis(), Vector3(0.1, Kitchen.TOP + 0.01, -0.5))) as Food
	cut.call(q, Vector3.BACK, 0.0)
	var ring: Food = cut.call(q, Vector3.FORWARD, -0.006)
	var o: Food = q if q.volume() < ring.volume() else ring
	for x: float in [-0.012, 0.0, 0.012]:
		cuts.mincer.chop([o] as Array[Food], (o.global_basis * Vector3.RIGHT).normalized(), o.global_transform * Vector3(x, 0, 0))
	cuts.mincer.finish()
	check("sticks out of a ring come one by one", o.dice.chips.size() >= 6 and o.dice.chips.all(func(c: Dice.Chip) -> bool: return Dice.islands(c).size() == 1), o.dice.chips.size())
	check("and weigh what the ring weighed", absf(o.dice.chips.reduce(func(sum: float, c: Dice.Chip) -> float: return sum + c.volume, 0.0) / o.volume() - 1.0) < 0.02)
	_clear()
