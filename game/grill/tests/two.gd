extends "res://tests/play.gd"
## Like tests/play.tscn, with a few words more for the grill, for several players at once. See two.sh
##   meats KIND:MM ... (each of them lies on the grate; the same numbers come out at everybody who hears of it), dip, brush N, rub N, turn N, off N, say NAME, mark NAME, after NAME


func grill() -> Grill:
	return main.kitchen.get_node("Grill")


## the n-th thing on the grate, as they came
func _nth(n: int) -> Food:
	var on := main.kitchen.items.filter(func(i: Item) -> bool: return i is Food and i.id >= 7000 and i.id < 7100)
	on.sort_custom(func(p: Item, q: Item) -> bool: return p.id < q.id)
	return on[n]


func _do(line: String) -> void:
	var w := line.split(" ", false)
	if w.is_empty():
		return
	var k := main.kitchen
	match w[0]:
		"mark":
			FileAccess.open(out + "/mark_" + w[1], FileAccess.WRITE).store_string("x")
		"after":
			while not FileAccess.file_exists(out + "/mark_" + w[1]):
				await get_tree().create_timer(0.05).timeout
		"hot":
			for n in 400:
				grill().iron().warm(0.95, 0.1)
		"both":                                              # both N KIND X Z: this lies on the grate there
			var o := k.make(w[2], int(w[1]), Transform3D(Basis(), grill().grate.global_position + Vector3(float(w[3]), 0.06, float(w[4]))))
			if o is Food:
				var box := (o as Food).box()
				var up := o.global_basis * (box[1] as Basis)[(box[0] as Vector3).min_axis_index()]
				o.global_basis = Basis(Quaternion(up.normalized(), Vector3.UP)) * o.global_basis
			o.set_boss(1)
			o.freeze = false
		"dip":
			grill().glaze.dips.dip(_brush(), k.items.filter(func(i: Item) -> bool: return i.kind == "bbq_pot")[0])
		"brush":
			await _paint(_nth(int(w[1])))
		"rub":
			var o := _nth(int(w[1]))
			for n in 8:
				Morsels.at(k).strew(o, "meat_rub", 1.1, Vector3(0.02 * cos(n), 0.0, 0.02 * sin(n)))
				await get_tree().create_timer(0.1).timeout
		"turn":
			var f := grill().frying()
			var o := _nth(int(w[1]))
			f.turn(grill().grate, PackedInt32Array([o.id]), Vector3(1, 0, 0.1))
		"say":
			var all := {}
			for n in 9:
				var o := k.thing(7000 + n) as Food
				if o == null:
					continue
				var m := Morsels.at(k).of(o)
				var b := grill().iron().t.find(o.id)
				var p := grill().grate.to_local(o.global_position)
				var s: Skillet.Sear = grill().frying().sears.get(o.id)
				all["%s%d" % [o.kind, n]] = {
					place = [p.x, p.y, p.z], on = [float(b != null)], side = [float(b.side) if b else -1.0],
					done = [m.done], brown = [m.brown], sides = Array(s.brown) if s and not o is Limb else [],
					crust = [(o as Limb).crust.brown_all(), Array((o as Limb).crust.coat).max(), Array((o as Limb).crust.coat).reduce(func(s_: float, c: float) -> float: return s_ + c) / 40.0] if o is Limb else [],
					glaze = Array(o.glazed[1]) if o.glazed else [], dust = [o.dusted.a], bars = o.barred.map(func(x: Array) -> float: return x[0].w),
					}
			print("GRILL %s %s" % [w[1], JSON.stringify(all)])
		_:
			await super._do(line)


func _brush() -> SauceTool:
	for it in main.kitchen.items:
		if it is SauceTool and it.id >= Grill.FIRST and it.id < Grill.FIRST + 20:
			return it
	return null


## from above, to and fro
func _paint(o: Food) -> void:
	var tool := _brush()
	var wide: float = o.wide()
	var mid: Vector3 = o.global_transform * o.heart()
	for row in 7:
		var last := Vector3.INF
		for n in 11:
			var p := mid + Vector3((n / 5.0 - 1.0) * wide, 0.2, (row / 3.0 - 1.0) * wide)
			var q := PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 0.4, Item.LAYER | Item.CARRIED)
			var hit := get_viewport().world_3d.direct_space_state.intersect_ray(q)
			if hit.is_empty() or hit.collider != o:
				last = Vector3.INF
				continue
			var l: Vector3 = o.global_transform.affine_inverse() * hit.position
			if last != Vector3.INF:
				grill().glaze.stroke(tool, o, last, l, (o.global_basis.inverse() * hit.normal).normalized())
			last = l
		await get_tree().create_timer(0.06).timeout
