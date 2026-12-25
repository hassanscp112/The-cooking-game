class_name LimbCare
extends RefCounted
## What every loose piece of an animal needs, whoever cut it off: its way through the air, and that the kitchen hears how done it is.
## The animals have one, and the roast on its cord has one too, for a camp where nobody has bought the animals yet. Only one of them is at work.

var kitchen: Kitchen
var loose := []


func _init(k: Kitchen) -> void:
	kitchen = k


## something new is in the kitchen: is it a piece of a part?
func fresh(n: Node) -> void:
	if n is Limb and n.root != n.id:
		loose.append(n)
		if kitchen.host():
			after_cut.call_deferred(n)


## a piece that was cut from another has its own place in the crust, so it is as done as it is there
func after_cut(n: Limb) -> void:
	if not is_instance_valid(n) or not n.crust.touched:
		return
	n.judged()
	for it in kitchen.items:
		if it is Limb and it.root == n.root and it != n and it.on_body == null and it.crust == n.crust:
			it.judged()


func later(part: Food, piece: Food) -> void:
	for l: Variant in [part, piece]:
		if is_instance_valid(l) and l is Limb and l.crust.touched:
			l.judged()


## one step of the physics. Gives back those that lie or roll about somewhere, and are mine
func move(dt: float) -> Array[Limb]:
	var out: Array[Limb] = []
	for i in range(loose.size() - 1, -1, -1):
		var l: Variant = loose[i]
		if not is_instance_valid(l) or l.is_queued_for_deletion():
			loose.remove_at(i)
		elif l.homing > 0.0:
			l.home_in(dt)
		elif not l.freeze and l.mine() and l.holders.is_empty() and not l.sleeping:
			out.append(l)
	return out


## for a friend who comes later: [the crust, the numbers of all that share it, how brown the cut faces of each are]
func pack() -> Array:
	var out := []
	var seen: Array[RoastCrust] = []
	for it in kitchen.items:
		if it is Limb and it.crust.touched:
			var i := seen.find(it.crust)
			if i < 0:
				seen.append(it.crust)
				out.append([it.crust.pack(), [], []])
				i = seen.size() - 1
			out[i][1].append(it.id)
			out[i][2].append(it.seared)
	return out


func unpack(all: Array) -> void:
	for n: Array in all:
		var c := RoastCrust.new()
		c.unpack(n[0])
		for i in n[1].size():
			var l := kitchen.thing(n[1][i]) as Limb
			if l:
				l.take_crust(c)
				l.take_seared(n[2][i])
				l.had = l.by_crust()[0]
