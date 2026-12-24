extends "res://tests/moving.gd"
## What never runs out:   godot --headless --fixed-fps 60 res://tests/pantry.tscn
## (the hands and the walking come from tests/moving.gd)

var pantry: Pantry


func tests() -> Array[Callable]:
	pantry = k.get_node("Pantry")
	return [_taking, _putting_back, _on_the_ground, _many, _starting_over, _eaten]


func crate(kind: String) -> Pantry.Crate:
	for c_ in pantry.crates:
		if c_.kind == kind:
			return c_
	return null


func full() -> bool:
	return pantry.crates.all(func(c_: Pantry.Crate) -> bool: return c_.ids.all(func(i: int) -> bool: return k.thing(i) and k.thing(i).shelved))


func from_crate(kind: String) -> Item:
	var b := crate(kind)
	await stand(b.global_position.x - 0.1, -1.10, b.global_position + Vector3.UP * 0.08)
	await click()
	await wait(0.6)
	return f.hand().held


func _taking() -> void:
	check("every crate is full", full())
	for kind: String in ["carrot", "onion", "mushroom", "meat"]:
		var before := crate(kind).ids.duplicate()
		var it: Item = await from_crate(kind)
		check("takes one out of the crate: " + kind, it and it.kind == kind and not it.shelved and it.id in before, it)
		await wait(0.8)
		check("the next one lies there: " + kind, full() and crate(kind).ids != before, crate(kind).ids)
		if it:
			k.release(f.hand())
			await wait(0.3)


func _putting_back() -> void:
	var n := k.items.size()
	var it: Item = await from_crate("onion")
	await wait(0.8)
	check("one more than before", k.items.size() == n + 1, [n, k.items.size()])
	var id := it.id
	await stand(1.3, -1.10, crate("onion").global_position + Vector3(0, 0.10, 0))
	await click()
	await wait(2.5)
	check("laid back into the crate it is part of the heap again", k.thing(id) == null and k.items.size() == n and full(), [n, k.items.size(), k.thing(id)])


func _on_the_ground() -> void:
	var it: Item = await from_crate("carrot")
	var id := it.id
	await stand(-3.0, 1.9, Vector3(-4.5, 0.0, 1.9))
	await click()
	await wait(4.5)
	check("what falls on the ground is gone, there are more", k.thing(id) == null)
	var old := thing("carrot", 0) as Food
	old.global_position = Vector3(-3.0, 0.3, 2.2)
	old.sleeping = false
	await wait(3.5)
	check("what lay on the table from the start comes home", is_instance_valid(old) and old.global_position.y > 0.9)


func _many() -> void:
	var seen := {}
	var ok := true
	for i in 40:
		var it := crate("carrot").gives(Vector3.ZERO)
		if it == null:
			await wait(0.5)
			it = crate("carrot").gives(Vector3.ZERO)
		if it == null or seen.has(it.id):
			ok = false
			continue
		seen[it.id] = true
		k.vanish(it)
		await wait(0.25)
	await wait(1.0)
	check("forty carrots later the crate is still full, and no number came twice", ok and full(), seen.size())
	var cuts := k.get_node("Cuts")
	var a := k.new_id()
	var o := thing("onion", 0) as Food
	var d := o.lump.along(Vector3.UP)
	var p: Food = cuts._split(o, Vector3.RIGHT, 0.0, a, true, 1)
	check("a cut onion is two things", p and p.id == a and cuts.knows(a), d)
	var rest: int = cuts.pack().size()
	k.remove_item(o.id)
	check("a piece whose other half is eaten is still told to friends", cuts.pack().size() == rest, rest)
	k.remove_item(a)
	check("and forgotten when all of it is eaten", cuts.pack().size() == rest - 1)
	check("its number is not given again", k.new_id() != a)


func _starting_over() -> void:
	var it: Item = await from_crate("mushroom")
	await stand(0.2, -1.10, Vector3(0.25, 1.0, -0.6))
	await click()
	await wait(1.0)
	check("a mushroom from the crate lies on the table", is_instance_valid(it) and it.global_position.y > 0.9 and not it.shelved, it)
	var id := it.id
	k.remove_item(thing("meat", 0).id)
	k.tidy()
	await wait(1.0)
	check("starting over puts it back into the crate", k.thing(id) == null and full())
	var there := {}
	for i in k.items:
		there[i.id] = true
	check("and what was eaten lies on the table again", k._laid.all(func(p: Array) -> bool: return there.has(p[1])))


## a friend who comes now has to get the same table, also when half of something is eaten
func _eaten() -> void:
	var cuts := k.get_node("Cuts")
	var o := thing("carrot", 1) as Food
	var root := o.id
	var a := k.new_id()
	cuts._split(o, Vector3.BACK, 0.0, a, true, 1)
	var b := k.new_id()
	cuts._split(k.thing(a), Vector3.BACK, -0.04, b, true, 1)
	k.remove_item(root)
	var it: Item = await from_crate("meat")
	k.release(f.hand())
	await wait(0.6)
	var w: Dictionary = bytes_to_var(var_to_bytes(k.whole()))
	var want := _list(k)
	var other := Kitchen.new()
	other.view = k.view
	add_child(other)
	other.become(w)
	var got := _list(other)
	check("a friend who comes late has the same things", want == got, [want.size(), got.size(), _less(want, got), _less(got, want)])
	check("among them half a carrot whose rest is eaten", other.thing(a) and other.thing(b) and other.thing(root) == null)
	check("cut the same", other.thing(b) and absf((other.thing(b) as Food).volume() - (k.thing(b) as Food).volume()) < 1e-9)
	other.queue_free()
	await wait(0.2)
	check("the beef too", is_instance_valid(it))


func _list(kk: Kitchen) -> Array:
	var out := []
	for i in kk.items:
		out.append("%d %s" % [i.id, i.kind])
	out.sort()
	return out


func _less(a: Array, b: Array) -> Array:
	return a.filter(func(x: String) -> bool: return x not in b)
