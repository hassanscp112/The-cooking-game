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
			if f.over == it:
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


## a place on the cart's counter where nothing else is meant: the one with the most free wood round it
func _free_wood() -> Vector3:
	var best := Vector3.ZERO
	var most := 0
	var row := 0
	for i in 61:
		var p := Vector3(-1.5 + i * 0.05, Kitchen.TOP, -0.12)
		await stand(p.x, -0.95, p)
		var hit: Object = f._hit.get("collider")
		row = row + 1 if f.over == null and f.job == "" and not hit is Item else 0
		if row > most:
			most = row
			best = p - Vector3(0.025 * (row - 1), 0, 0)
	return best


func _all() -> void:
	var no := {take = [], far = [], near = [], up = [], table = [], hurl = [], over = []}
	var n := 0
	var part := OS.get_environment("PART").split("/")         # PART=0/3: every third one, to run three of these side by side
	var only := OS.get_environment("KINDS").split(",", false)      # KINDS=rod,egg: only these
	var nth := -1
	var wood: Vector3 = await _free_wood()
	print("free wood at %.2v" % wood)
	for thing_: Variant in kinds():
		nth += 1
		if only and is_instance_valid(thing_) and thing_.kind not in only:
			continue
		if part.size() == 2 and nth % int(part[1]) != int(part[0]):
			continue
		if not is_instance_valid(thing_):
			continue
		var it: Item = thing_
		n += 1
		var name := it.kind
		var two: String = "*" if it.card.has("two") else ""
		if not await fetch(it):
			no.take.append(name + two)
			print("  %s can't be taken: %s %s at %s, seen %s" % [name, f.job, f.over, it.global_position, f._hit.get("collider")])
		await _both_empty()
		for way: String in ["far", "near", "up", "table", "hurl", "over"]:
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
				"hurl":                                                  # the throwing button
					await stand(OPEN.x, OPEN.y, Vector3(OPEN.x + 6.0, 0.3, OPEN.y))
				"over":                                                  # and over the full counter
					await stand(wood.x, -0.95, wood)
				"table":
					await stand(wood.x, -0.95, wood)
			var job := f.job
			if way in ["hurl", "over"]:
				f.hurl = true
				await wait(0.05)
				f.hurl = false
			else:
				await click()
			await wait(0.9)
			print("  %s %s: %s -> %s" % [name, way, job, "gone" if gone(it) else "STILL THERE"])
			if not gone(it):
				no[way].append("%s%s(%s)" % [name, two, job])
			await _both_empty()
			k.tidy()                                         # what lay in it, too: things stay on the ground now
			await wait(0.1)
	print("%d kinds" % n)
	for w: String in no:
		print("%s: %d don't: %s" % [w, no[w].size(), " ".join(no[w])])
	check("a click gets everything out of the hand", no.far.size() + no.near.size() + no.up.size() + no.table.size() == 0)
	check("and the throwing button too", no.hurl.size() + no.over.size() == 0)
