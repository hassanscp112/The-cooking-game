extends "res://dough/tests/loaves.gd"
## How long every kind of bread gives you: from the moment it is good until it starts to burn.
##   godot --headless --fixed-fps 60 res://dough/tests/times.tscn [-- names]

const Play := preload("res://tests/play.gd")


func tests() -> Array[Callable]:
	loaves = bakery.loaves
	return [_oven, _iron, _fire]


## `how`: gives (done 0..1, brown, burnt). Says when it was good, when the first of it was burnt, and when it was spoilt
func _watch(what: String, how: Callable, least: float, each := Callable()) -> void:
	var t := 0.0
	var good := 0.0
	var first := 0.0
	var spoilt := 0.0
	var line := ""
	while t < 200.0 and spoilt == 0.0:
		if each:
			each.call()
		await get_tree().process_frame
		t += 1.0 / 60.0
		var v: Vector3 = how.call()
		if good == 0.0 and v.x > 0.92:
			good = t
			line += "good: brown %.2f " % v.y
		if first == 0.0 and v.z > 0.05:
			first = t
		if spoilt == 0.0 and v.z > 0.20:
			spoilt = t
	print("TIME %s good after %.0f s, first black %.0f s, spoilt %.0f s" % [what, good, first, spoilt])
	check("%s: time enough to take it out" % what, good > 0.0 and first - good > least, [good, first, spoilt, line])


func _oven() -> void:
	for how: Array in [["bun", 80.0, 0.0], ["samoon", 130.0, 0.14], ["loaf", 420.0, 0.20]]:
		clear()
		hot_oven()
		await stand()
		var o := oven()
		var s: ShapedDough = buns(how[1], how[2], [Vector2.ZERO])[0]
		s.shelve(true)
		s.global_position = o.spot(o.room.to_global(Vector3(0.16, 0.0, -0.05)), s.flat_round())
		var it := [s]
		await _watch(how[0], func() -> Vector3:
			if not is_instance_valid(it[0]) or it[0].is_queued_for_deletion() or k.thing(it[0].id) == null:
				it[0] = k.of("loaf").back()
			var b: Crusting = it[0].baking
			return Vector3(b.heart, b.sum_up().x, b.sum_up().y), 35.0)
	clear()


func _iron() -> void:
	clear()
	await stand()
	var plate := thing("iron_plate")
	k.get_node("Frying").irons[plate.id].heat = 0.85
	for turns: bool in [false, true]:
		Play.sheet(k, plate.global_position + Vector3(-0.03, 0.013, 0.0), 210.0, 0.135)
		var b: Flatbread = null
		while b == null:
			await wait(0.1)
			for it in k.items:
				if it is Flatbread and not it.shelved:
					b = it
		var o := b.own_baking()
		var side := [0.0]
		if turns:
			await _watch("flat bread, turned over every 8 s", func() -> Vector3: return o.sum_up(), 15.0, func() -> void:
				side[0] += 1.0 / 60.0
				if side[0] > 8.0:
					side[0] = 0.0
					o.turn())
		else:
			await _watch("flat bread, one side", func() -> Vector3: return Vector3(o.mean(o.done, 1), o.sum_up().y, o.sum_up().z), 8.0)
		k.vanish(b)


func _fire() -> void:
	clear()
	await stand()
	var b := thing("bread_stick") as BreadStick
	bakery.sticks.wound(b, 110.0, 0.45)
	b.freeze = true
	b.shelve(true)
	var at := Transform3D(Basis(Vector3.RIGHT, -0.05), Clearing.FIRE + Vector3(0.0, 0.20, 0.52))
	await _watch("bread on a stick, turned all the time", func() -> Vector3: return Vector3(b.done / BreadStick.RAW, b.sum_up().x, b.sum_up().y), 25.0, func() -> void:
		b.global_transform = at
		b.spin += 1.6 / 60.0)
