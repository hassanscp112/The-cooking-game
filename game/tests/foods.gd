extends "res://tests/tools.gd"
## Foods the knife does something of its own to:   godot --headless --fixed-fps 60 res://tests/foods.tscn


func _all() -> Array:
	return [_burst_and_crush, _held_it_cuts, _swept_up_whole, _crush_by_finger, _leaves_fall_apart, _leaves_by_finger, _off_the_bone, _bone_by_finger, _nothing_flies, _only_knocks, _knocked_empty, _every_piece]


func _garlic() -> Food:
	_room()
	return k.make("garlic", k.new_id(), Transform3D(Basis(), Vector3(-0.40, Kitchen.TOP + 0.045, -0.47))) as Food


## nothing else on the board
func _room() -> void:
	for it in k.items.duplicate():
		if it is Food and it.id < 100 and not it.shelved:
			it.shelve(true)
			it.global_position.z += 40.0


func _all_of(root: int) -> Array:
	return k.items.filter(func(it: Item) -> bool: return it is Food and it.root == root)


func _burst_and_crush() -> void:
	var g := _garlic()
	await wait(0.4)
	await click(tool("knife").global_position)
	await wait(0.8)
	await click(g.global_transform * Vector3(0, 0.02, 0))
	await wait(0.9)
	var all := _all_of(g.id)
	check("one smack, and the bulb bursts into five cloves", all.size() == 5, all.size())
	check("they lie close together on the board", all.all(func(o: Food) -> bool: return Vector2(o.global_position.x + 0.40, o.global_position.z + 0.47).length() < 0.11 and o.global_position.y < Kitchen.TOP + 0.08 and o.linear_velocity.length() < 0.05), all.map(func(o: Food) -> Vector3: return o.global_position.snappedf(0.001)))
	check("the paper lies about", k.get_node("Cuts").flakes.multimesh.visible_instance_count > 0)
	await click(Vector3(-0.40, Kitchen.TOP + 0.025, -0.47))
	await wait(1.6)
	check("the next click goes over all five", all.all(func(o: Food) -> bool: return not o.smashes() and o.dice != null and o.dice.chips.size() >= 4), all.map(func(o: Food) -> int: return o.ops.size()))
	check("they are flat now, one may lean on the next", all.filter(func(o: Food) -> bool: return o.top() - o.low() < 0.0125).size() >= 3 and all.all(func(o: Food) -> bool: return o.top() - o.low() < 0.025), all.map(func(o: Food) -> float: return snappedf(o.top() - o.low(), 0.0001)))
	check("and hotter than sliced ones", all.all(func(o: Food) -> bool: return Morsels.at(k).of(o).fine >= 0.7), all.map(func(o: Food) -> float: return Morsels.at(k).of(o).fine))
	check("the knife waits again", f.state == FlatHands.CARRY and not f._job.busy() if f._job else f.state == FlatHands.CARRY, f.state)
	var most: int = all.map(func(o: Food) -> int: return o.dice.chips.size()).max()
	await look(all[0].global_position)
	f.grip = true
	await wait(0.35)
	for i in 4:
		await swipe(-0.2 if i % 2 else 0.2, 0.5)
	f.grip = false
	await wait(0.6)
	check("holding chops it finer", all.map(func(o: Food) -> int: return o.dice.chips.size()).max() > most + 3, all.map(func(o: Food) -> int: return o.dice.chips.size()))
	await wait(5.5)
	check("the paper is gone", k.get_node("Cuts").flakes.multimesh.visible_instance_count == 0)


## hold instead, and the knife goes through it like through everything
func _held_it_cuts() -> void:
	var g := _garlic()
	await wait(0.4)
	await click(tool("knife").global_position)
	await wait(0.8)
	await look(g.global_transform * Vector3(0, 0.02, 0))
	f.grip = true
	await wait(0.8)
	f.grip = false
	await wait(0.6)
	var all := _all_of(g.id)
	check("held, it cuts the bulb", all.size() > 5 and g.cuts > 0 and all.all(func(o: Food) -> bool: return o.form == Basis()), all.size())


## swiped between the cloves the knife picks them up as they are: whole ones are good in a soup
func _swept_up_whole() -> void:
	var g := _garlic()
	await wait(0.4)
	await click(tool("knife").global_position)
	await wait(0.8)
	await click(g.global_transform * Vector3(0, 0.02, 0))
	await wait(0.9)
	await look(Vector3(-0.40, Kitchen.TOP + 0.022, -0.47))
	f.grip = true
	for i in 4:
		await swipe(-0.24 if i % 2 else 0.24, 0.4)
	f.grip = false
	await wait(0.5)
	var on: Array = _all_of(g.id).filter(func(o: Food) -> bool: return o in f.hand().held.cargo)
	check("a swipe takes whole cloves along", on.size() >= 3 and on.all(func(o: Food) -> bool: return o.smashes()), on.size())


func _crush_by_finger() -> void:
	f.by_finger = true
	f.at = f.view_size * 0.5
	var g := _garlic()
	await wait(0.4)
	await tap(tool("knife").global_position)
	await wait(0.9)
	await tap(g.global_transform * Vector3(0, 0.02, 0))
	await wait(1.1)
	var all := _all_of(g.id)
	check("a tap bursts it too", all.size() == 5, all.size())
	await tap(all[0].global_position)
	await wait(1.8)
	check("and the next one crushes them", all.all(func(o: Food) -> bool: return not o.smashes()), all.map(func(o: Food) -> int: return o.ops.size()))
	f.by_finger = false


func _bunch(kind: String) -> Food:
	_room()
	return k.make(kind, k.new_id(), Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.40, Kitchen.TOP + 0.045, -0.47))) as Food


func _litres(all: Array) -> float:
	return all.reduce(func(sum: float, o: Food) -> float: return sum + o.volume(), 0.0)


## a bunch doesn't become slices: what is cut off falls into a loose heap of strips, which holding on makes finer and finer
func _leaves_fall_apart() -> void:
	for kind: String in ["spinach", "parsley", "dill"]:
		var b := _bunch(kind)
		await wait(0.4)
		var much := b.volume()
		if f.state != FlatHands.CARRY:
			await click(tool("knife").global_position)
			await wait(0.8)
		await look(Vector3(-0.51, Kitchen.TOP + 0.03, -0.47))
		f.grip = true
		await wait(0.35)
		await swipe(-0.44, 2.4)
		f.grip = false
		await wait(0.8)
		k.get_node("Cuts").mincer.finish()
		var all := _all_of(b.id)
		check(kind + ": one swipe takes the whole bunch apart", all.size() >= 5 and all.all(func(o: Food) -> bool: return o.dice != null), all.map(func(o: Food) -> int: return o.dice.chips.size() if o.dice else 0))
		check(kind + ": nothing of it is lost", absf(_litres(all) / much - 1.0) < 0.03, _litres(all) / much)
		check(kind + ": it lies low on the board", all.all(func(o: Food) -> bool: return o.top() < Kitchen.TOP + 0.11 and o.low() > Kitchen.TOP + 0.01 and o.linear_velocity.length() < 0.05), all.map(func(o: Food) -> float: return snappedf(o.top() - Kitchen.TOP, 0.001)))
		var many: int = all.reduce(func(sum: int, o: Food) -> int: return sum + o.dice.chips.size(), 0)
		await look(Vector3(-0.40, Kitchen.TOP + 0.03, -0.47))
		f.grip = true
		await wait(0.35)
		for i in 6:
			await swipe(-0.2 if i % 2 else 0.2, 0.5)
		f.grip = false
		await wait(0.8)
		k.get_node("Cuts").mincer.finish()
		all = _all_of(b.id)
		var now: int = all.reduce(func(sum: int, o: Food) -> int: return sum + o.dice.chips.size(), 0)
		check(kind + ": holding on makes it finer", now > many * 2, [many, now])
		check(kind + ": it is still all there", absf(_litres(all) / much - 1.0) < 0.03, _litres(all) / much)
		for o: Food in all:
			k.vanish(o)
		await wait(0.2)


func _leaves_by_finger() -> void:
	f.by_finger = true
	f.at = f.view_size * 0.5
	var b := _bunch("parsley")
	await wait(0.4)
	await tap(tool("knife").global_position)
	await wait(0.8)
	await look(Vector3(-0.51, Kitchen.TOP + 0.03, -0.47))
	f.grip = true
	await wait(0.35)
	await swipe(-0.44, 2.4)
	f.grip = false
	await wait(0.8)
	var all := _all_of(b.id)
	check("a finger does the same", all.size() >= 5 and all.all(func(o: Food) -> bool: return o.dice != null), all.size())
	f.by_finger = false


# ---------------------------------------------------------------- a leg and its bone

func _leg_at(turn: float) -> Food:
	_room()
	return k.make("chicken", k.new_id(), Transform3D(Basis(Vector3.UP, turn), Vector3(-0.40, Kitchen.TOP + 0.045, -0.47))) as Food


## what became of it: [the two halves, the bone], and all of it checked
func _opened(what: String, leg: Food, much: float) -> Array:
	var all := _all_of(leg.id)
	var meat := all.filter(func(o: Food) -> bool: return o.kind == "chicken")
	var bones := all.filter(func(o: Food) -> bool: return o.kind == "chicken_bone")
	check(what + ": two pieces of meat and a bare bone", meat.size() == 2 and bones.size() == 1, all.map(func(o: Food) -> String: return o.kind))
	if meat.size() != 2 or bones.size() != 1:
		return [meat, null]
	check(what + ": together as much as the leg", absf(_litres(all) / much - 1.0) < 0.03, _litres(all) / much)
	check(what + ": the meat lies with its inside up", meat.all(func(o: Food) -> bool: return (o.global_basis * (Vector3.LEFT if o != leg else Vector3.RIGHT)).y > 0.6), meat.map(func(o: Food) -> float: return snappedf((o.global_basis * (Vector3.LEFT if o != leg else Vector3.RIGHT)).y, 0.01)))
	check(what + ": everything lies on the board", all.all(func(o: Food) -> bool: return absf(o.low() - all[0].low()) < 0.004 and o.linear_velocity.length() < 0.05), all.map(func(o: Food) -> float: return snappedf(o.low() - Kitchen.TOP, 0.001)))
	check(what + ": the bone lies between them", (meat[0].global_position - bones[0].global_position).dot(meat[1].global_position - bones[0].global_position) < 0.0)
	return [meat, bones[0]]


func _off_the_bone() -> void:
	_room()
	await wait(0.2)
	for turn: float in [0.3, 1.9, 4.0]:
		var leg := _leg_at(turn)
		await wait(0.4)
		var much := leg.volume()
		if f.state != FlatHands.CARRY:
			await click(tool("knife").global_position)
			await wait(0.8)
		await look(leg.global_transform * leg.heart())
		check("the knife means the bone", f.job == "bone", f.job)
		f.grip = true
		await wait(0.3)
		await swipe(0.3, 0.5)
		if turn < 1.0:                                         # wait halfway for longer than it takes a friend to give up
			Settings.now.helps = false                            # else the knife goes on by itself
			await wait(3.4)
			Settings.now.helps = true
			check("it stays half open as long as you hold", k.get_node("Cuts").boning._open.size() == 1 and not leg.skin.visible)
			await swipe(0.4, 0.6)
		elif turn > 3.0:
			f.grip = false                                     # let go halfway: the hand finishes it
			await wait(1.4)
		else:
			await swipe(0.4, 0.6)
		await wait(0.3)
		f.grip = false
		await wait(0.8)
		check("nothing is left of the half open one", k.get_node("Cuts").boning._open.is_empty() and leg.skin.visible)
		var got: Array = _opened("turned by %.1f" % turn, leg, much)
		check("the knife waits again", f.state == FlatHands.CARRY and not (f._job and f._job.busy()), f.state)
		if turn < 1.0 and got[1]:
			var o: Food = got[0][0]
			await look(o.global_transform * o.heart())
			check("the meat is there to be sliced", f.job == "cut" and f.over == o, [f.job, f.over])
			f.grip = true
			await wait(0.3)
			await swipe(-0.2, 1.2)
			f.grip = false
			await wait(0.6)
			check("and falls into slices", _all_of(leg.id).size() >= 6, _all_of(leg.id).size())
		for o: Food in _all_of(leg.id):
			k.vanish(o)
		await wait(0.2)
	var leg := _leg_at(1.0)
	await wait(0.4)
	await click(leg.global_transform * leg.heart())
	await wait(3.6)
	check("a mere click takes nothing off", _all_of(leg.id).size() == 1 and leg.skin.visible and k.get_node("Cuts").boning._open.is_empty())


func _bone_by_finger() -> void:
	f.by_finger = true
	f.at = f.view_size * 0.5
	_room()
	await wait(0.2)
	var leg := _leg_at(2.6)
	await wait(0.4)
	var much := leg.volume()
	await tap(tool("knife").global_position)
	await wait(0.8)
	await stroke(leg.global_transform * leg.heart(), 0.32, 0.6)
	await wait(1.6)
	_opened("by finger", leg, much)
	f.by_finger = false


## the light bone must not be thrown about by the meat that lands beside it
func _nothing_flies() -> void:
	_room()
	await wait(0.2)
	var far := 0.0
	for i in 40:
		var turn := i * 0.7
		var at := Transform3D(Basis(Vector3.UP, turn), Vector3(-0.40, Kitchen.TOP + 0.0185, -0.47))
		var leg := k.make("chicken", k.new_id(), at) as Food
		for n in i % 3 + 1:
			await get_tree().process_frame
		leg.global_transform = at
		k.get_node("Cuts").boning.finish(leg)
		var all := _all_of(leg.id)
		var was := all.map(func(o: Food) -> Vector3: return o.global_position)
		for n in 24:
			await get_tree().physics_frame
		for n in all.size():
			far = maxf(far, (all[n].global_position - was[n]).length())
		for o: Food in all:
			k.vanish(o)
		await get_tree().physics_frame
	check("forty legs, and no piece jumps away", far < 0.03, far)


func _only_knocks() -> void:
	_room()
	await wait(0.2)
	var bone := k.make("bone", k.new_id(), Transform3D(Basis(Vector3.UP, 1.2), Vector3(-0.40, Kitchen.TOP + 0.045, -0.47))) as Food
	await wait(0.4)
	await click(tool("knife").global_position)
	await wait(0.8)
	var made: int = k.get_node("Cuts").made
	await look(bone.global_transform * bone.heart())
	check("the knife waits over it", f.job == "cut" and f.over == bone, f.job)
	f.grip = true
	var low := INF
	var cut: HandJob = f.jobs.filter(func(j: HandJob) -> bool: return (j.get_script() as Script).resource_path.ends_with("/cut.gd"))[0]
	for i in 50:
		await get_tree().process_frame
		low = minf(low, cut._edge().y - cut._top)
	for i in 3:
		await swipe(-0.1 if i % 2 else 0.1, 0.3)
	f.grip = false
	await wait(0.4)
	check("it comes down as far as the bone and no further", absf(low) < 0.002 and cut._top > bone.top() - 0.015, [low, cut._top - bone.top()])
	check("and the bone stays whole", bone.cuts == 0 and k.get_node("Cuts").made == made and _all_of(bone.id).size() == 1)


## a pomegranate: one cut, one click on each half, and its seeds lie there
func _knocked_empty() -> void:
	_room()
	var p := k.make("pomegranate", k.new_id(), Transform3D(Basis(Vector3.UP, 1.2), Vector3(-0.40, Kitchen.TOP + 0.045, -0.47))) as Food
	await wait(0.4)
	await click(tool("knife").global_position)
	await wait(0.8)
	await click(p.global_transform * p.heart())
	await wait(1.3)
	var all := _all_of(p.id)
	check("a click cuts it in two", all.size() == 2 and p.cuts == 1, all.size())
	var knocking: Knocking = k.get_node("Cuts").knocking
	check("both can be knocked on now", all.all(func(o: Food) -> bool: return knocking.can(o)))
	var weight := p.volume()
	await click(p.global_transform * p.heart())
	await wait(0.2)
	check("its other hand picks it up", knocking.time(p) > 0.0 and f.job == "smash", [knocking.time(p), f.job])
	await wait(1.7)
	all = _all_of(p.id)
	var rind: Food = all.filter(func(o: Food) -> bool: return o.kind == "pomegranate_rind")[0] if all.size() == 3 else null
	check("a heap of seeds and an empty rind", p.seeds and p.dice != null and p.dice.chips.size() >= 30 and rind != null, [all.size(), p.dice.chips.size() if p.dice else 0])
	check("every seed is one, none was cut", p.dice.chips.all(func(c: Dice.Chip) -> bool: return Array(c.uv).all(func(u: Vector2) -> bool: return u.x > 0.0)))
	check("nothing was added", p.volume() + rind.volume() < weight, [p.volume(), rind.volume(), weight])
	check("the heap lies low on the board", p.top() - p.low() < 0.03 and p.low() < Kitchen.TOP + 0.035, [p.top() - p.low(), p.low() - Kitchen.TOP])
	await wait(0.4)                                          # it is round below and rocks a little first
	check("the rind lies beside it, not in it", Vector2(rind.global_position.x - p.global_position.x, rind.global_position.z - p.global_position.z).length() > 0.09 and rind.linear_velocity.length() < 0.05, [rind.global_position - p.global_position, rind.linear_velocity.length()])
	check("the knife waits again", f.state == FlatHands.CARRY and not (f._job and f._job.busy()), f.state)
	check("nothing more comes out of a rind", not knocking.can(rind))
	var other: Food = all.filter(func(o: Food) -> bool: return o != p and o != rind)[0]
	await click(other.global_transform * other.heart())
	await wait(1.9)
	all = _all_of(p.id)
	check("the other half too", all.size() == 4 and other.seeds, all.size())
	var from := (p if p.global_position.x < other.global_position.x else other).global_position
	await look(Vector3(from.x - 0.09, Kitchen.TOP + 0.022, from.z))
	f.grip = true
	await wait(0.2)
	await swipe(-0.33, 0.7)
	f.grip = false
	await wait(0.9)
	check("a swipe takes the seeds up", p in f.hand().held.cargo and other in f.hand().held.cargo, f.hand().held.cargo.map(func(o: Item) -> String: return o.kind))
	check("and leaves the empty peels lying", f.hand().held.cargo.size() == 2 and all.all(func(o: Food) -> bool: return o.seeds or o.carrier == null and o.global_position.y > Kitchen.TOP), f.hand().held.cargo.size())
	await click(thing("pot").global_position + Vector3.UP * 0.1)
	await wait(2.6)                                          # and they stop bobbing
	check("a click tips the seeds into the pot", p.inside == thing("pot") and other.inside == thing("pot"), p.inside)
	var soup := k.get_node("Liquids") as Liquids
	var deep := [p, other].map(func(o: Food) -> float: return soup.top_at(thing("pot"), o.global_transform * o.heart()).y - (o.global_transform * o.heart()).y)
	check("they have sunk to the bottom like real ones, each for itself", p.scattered > 0.9 and deep.all(func(d: float) -> bool: return d > 0.03 and d < 0.13), deep)
	await click(rind.global_transform * rind.heart())
	await wait(1.4)
	check("a click on a peel takes it up", rind in f.hand().held.cargo, f.hand().held.cargo.size())


## held instead of clicked it is sliced, and what is sliced can still be knocked on. Whatever the cuts were, no seed gets lost or comes twice
func _every_piece() -> void:
	_room()
	var cuts: Node = k.get_node("Cuts")
	var whole: int = Foods.body("pomegranate", "Pomegranate_Seeds").islands().size()
	for turn: float in [0.0, 0.6, 1.57, 2.4]:
		var p := k.make("pomegranate", k.new_id(), Transform3D(Basis(Vector3.UP, turn), Vector3(-0.40, Kitchen.TOP + 0.045, -0.47))) as Food
		await wait(0.2)
		check("a whole one keeps its seeds", not cuts.knocking.can(p))
		cuts.part(p, Vector3(1, 0.2, 0.1).normalized(), p.global_transform * p.heart() + Vector3(0.012, 0, 0))
		cuts.part(p, Vector3(0.1, 0.3, 1).normalized(), p.global_transform * p.heart())
		var sum := 0
		for o: Food in _all_of(p.id):
			var sides := Knocking.open_sides(o.lump)
			sum += Knocking.seeds_in("pomegranate", sides).islands().size()
			var r := Knocking.rind_in("pomegranate", sides)
			check("the rind is a closed body, smaller than the piece", r.volume > 1e-6 and r.volume < o.volume(), [r.volume, o.volume()])
			check("knocking on it works", cuts.knocking.open(o, Vector3.RIGHT, Vector3.BACK))
		check("all seeds are there", sum == whole, "%d of %d" % [sum, whole])
		await wait(1.6)
		for o: Food in _all_of(p.id):
			k.vanish(o)
	_room()
	var q := k.make("pomegranate", k.new_id(), Transform3D(Basis(Vector3.UP, 1.2), Vector3(-0.40, Kitchen.TOP + 0.045, -0.47))) as Food
	await wait(0.4)
	await click(tool("knife").global_position)
	await wait(0.8)
	await look(q.global_transform * q.heart() + Vector3(0.03, 0.02, 0))
	f.grip = true
	await wait(0.3)
	await swipe(0.25, 2.4)
	f.grip = false
	await wait(0.6)
	check("held, it is sliced", _all_of(q.id).size() > 3 and not _all_of(q.id).any(func(o: Food) -> bool: return o.seeds), _all_of(q.id).size())
