extends "res://tests/moving.gd"
## Somebody who was never told how wants to get rid of what is in their hand:
##   godot --headless --fixed-fps 60 res://tests/beginner.tscn [-- _far _near _up _table word ...]
## For one of every kind that can be taken: a click far away, on the ground before your feet, up at the trees, and on the counter among all the
## things there. Every time the hand has to be empty afterwards, or the thing at least where you clicked.

const OPEN := Vector2(1.6, 8.2)          # a free piece of the road


func tests() -> Array[Callable]:
	return [_all]


func kinds() -> Array[Item]:
	var seen := {}
	var out: Array[Item] = []
	for it in k.items:
		if seen.has(it.kind) or it.card.has("hangs") or it.card.has("fixed") or it.inside or it.carrier or it.holders:
			continue
		if it is Food and it.get("on_body"):
			continue
		seen[it.kind] = true
		out.append(it)
	return out


func _both_empty() -> void:
	f.grip = false
	for h: Hand in [f.other(), f.hand()]:
		if h.held:
			k.release(h)
	await wait(0.1)


## a place from which it can be seen and reached. True: now you have it
func fetch(it: Item) -> bool:
	for far: float in [0.75, 1.05]:
		for i in 12:
			var a := -PI / 2 + i * PI / 6 * (1 if i % 2 else -1)
			var p := Vector2(it.global_position.x, it.global_position.z) + Vector2.from_angle(a) * far
			if k.room_for(p, p, Clearing.high(p)).distance_to(p) > 0.02:
				continue
			await stand(p.x, p.y, it.global_transform * it.shapes_middle())
			if f.over == it and f.job == "take":
				await click()
				await wait(0.7)
				if f.hand().held == it:
					return true
				await _both_empty()
	return false


## the thing goes straight into the hand, wherever it was
func give(what: Variant) -> bool:
	if not is_instance_valid(what):
		return false
	var it: Item = what
	var h := f.hand()
	if it.inside or it.carrier:
		return false
	it.shelve(false) if it.shelved else null
	h.grip = it.easy_grip(h.side, Vector3.ZERO, Vector3.BACK)
	k.grab(h, it, h.grip)
	if it.card.has("two"):
		var o := f.other()
		o.grip = it.easy_grip(o.side, Vector3.RIGHT * o.side * it.wide(), Vector3.BACK)
		k.grab(o, it, o.grip)
	await wait(0.4)
	return f.hand().held == it


func gone(it: Variant) -> bool:
	return not is_instance_valid(it) or it.holders.is_empty()


func _all() -> void:
	var no := {take = [], far = [], near = [], up = [], table = []}
	var n := 0
	for thing_: Variant in kinds():
		if not is_instance_valid(thing_):
			continue
		var it: Item = thing_
		n += 1
		var name := it.kind
		var two: String = "*" if it.card.has("two") else ""
		if not await fetch(it):
			no.take.append(name + two)
		await _both_empty()
		for way: String in ["far", "near", "up", "table"]:
			if not is_instance_valid(it) or it.shelved:
				break
			await stand(OPEN.x, OPEN.y, Vector3(OPEN.x + 5.0, 0.9, OPEN.y))
			if not is_instance_valid(it):
				break
			if not await give(it):
				no[way].append(name + two + "(can't hold)")
				continue
			match way:
				"far":
					await stand(OPEN.x, OPEN.y, Vector3(OPEN.x + 6.0, 0.3, OPEN.y))
				"near":
					await stand(OPEN.x, OPEN.y, Vector3(OPEN.x + 1.0, 0.0, OPEN.y))
				"up":
					await stand(OPEN.x, OPEN.y, Vector3(OPEN.x + 5.0, 3.5, OPEN.y))
				"table":
					await stand(-0.2, -1.1, Vector3(-0.2, 1.0, 0.05))
			var job := f.job
			await click()
			await wait(0.9)
			print("  %s %s: %s -> %s" % [name, way, job, "gone" if gone(it) else "STILL THERE"])
			if not gone(it):
				no[way].append("%s%s(%s)" % [name, two, job])
			await _both_empty()
			if is_instance_valid(it) and not it.shelved:
				it.global_transform = it.home
				it.linear_velocity = Vector3.ZERO
	print("%d kinds" % n)
	for w: String in no:
		print("%s: %d don't: %s" % [w, no[w].size(), " ".join(no[w])])
	check("a click gets everything out of the hand", no.far.size() + no.near.size() + no.up.size() + no.table.size() == 0)
