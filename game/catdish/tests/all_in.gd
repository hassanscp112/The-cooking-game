extends "res://tests/moving.gd"
## Does everything one can carry go into the cats' dish with one press, standing where one would stand?
##   godot --headless --fixed-fps 60 res://catdish/tests/all_in.tscn -- [PART/OF] [KIND ...]
## PART/OF: only every so manieth kind, to run several side by side (0/4 1/4 2/4 3/4)

const NOT := ["haul", "shift", "catdish"]        # these are no things
var d: CatDish


func tests() -> Array[Callable]:
	return [_each]


func _each() -> void:
	d = k.get_node("CatDish")
	(k.get_node("Cats") as Cats).set_process(false)
	for x in (k.get_node("Cats") as Cats).cats:
		x.set_process(false)
	var part := 0
	var of := 1
	var only: Array[String] = []
	for a in OS.get_cmdline_user_args():
		if "/" in a:
			part = int(a.get_slice("/", 0))
			of = int(a.get_slice("/", 1))
		elif a != "_each":
			only.append(a)
	var kinds := Cards.all.keys()
	kinds.sort()
	var said := {}
	for i in kinds.size():
		var kind: String = kinds[i]
		if i % of != part or only and kind not in only or kind in NOT or not Cards.all[kind].get("solid") and kind != "dough" or Cards.all[kind].get("fixed", false) or Cards.all[kind].get("hangs", false):
			continue
		var it := k.make(kind, k.new_id(), Transform3D(Basis(), Vector3(2.2, 1.4, -0.9)))
		await get_tree().process_frame
		if not is_instance_valid(it):
			continue
		await stand(d.position.x, d.position.z - 0.78, d.global_position + Vector3(0, 0.05, 0))
		k.grab(f.hand(), it, it.use_grip(f.hand().side, Grips.best(it.card, f.hand().side, Vector3(0.05, 0.05, 0), Vector3(0, 0, 1)), Vector3(0, 0, 1)))
		await wait(0.5)
		f.look_to(d.global_position + Vector3(0, 0.05, 0))
		await wait(0.12)
		var job := f.job
		await click()
		var t := 0.0
		while t < 2.5 and (f.hand().held or is_instance_valid(it) and not it.sleeping and it.linear_velocity.length() > 0.05 or t < 0.3):
			await wait(0.1)
			t += 0.1
		var there: bool = is_instance_valid(it) and f.hand().held != it and d.holds(it)
		var line := "%s %-20s job %-8s %s %s" % ["in  " if there else "OUT ", kind, job, "food" if d.scraps(it) else "-", "held" if is_instance_valid(it) and f.hand().held == it else "" if there else str(it.global_position.snappedf(0.01) - d.global_position) if is_instance_valid(it) else "gone"]
		print(line)
		good += int(there)
		bad += int(not there)
		for h in c.hands:
			if h.held:
				k.release(h)
		for o in k.items.duplicate():
			if o.id >= 7000 and o.id < 35000 and Vector2(o.global_position.x - d.position.x, o.global_position.z - d.position.z).length() < 1.6:
				k.remove_item(o.id)
		await wait(0.1)
