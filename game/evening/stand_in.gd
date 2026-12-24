class_name DishStandIn
## Says what is in a bowl in the words of Dish.of(), as long as cooking/dish.gd isn't there. It knows soup and bread and no salt.
## Goes to the archive when the real one has come.

const PIECE := 9.0                           # grams of a small piece that is only a picture


static func of(kitchen: Kitchen, it: Item) -> Dictionary:
	var kinds := {}
	var weights := {raw = 0.0, right = 0.0}
	var biggest := 0.0
	var liquids := kitchen.get_node_or_null("Liquids")
	var b: Brew = liquids.brews.get(it.id) if liquids else null
	var wet := b != null and not b.empty()
	var d := {}
	if wet:
		for k: String in b.parts:
			kinds[k] = float(b.parts[k])
		for k: String in b.bits:
			kinds[k.substr(1)] = float(kinds.get(k.substr(1), 0.0)) + PIECE * int(b.bits[k])
			weights.right += PIECE * int(b.bits[k])
			biggest = maxf(biggest, 3.0)
		d = {heat = b.heat, thick = clampf(b.thick(), 0.0, 1.0), cloud = clampf(b.cloud(), 0.0, 1.0), colour = b.colour()}
	var things: Array = kitchen.riders(it) if it.cargo.is_empty() else it.cargo
	if wet:
		for id: int in liquids.bits.of_things(it.id):
			var o := kitchen.thing(id)
			if o and o not in things:
				things.append(o)
	for o: Item in things:
		var g := o.mass * 1000.0
		kinds[o.kind] = float(kinds.get(o.kind, 0.0)) + g
		var given: float = liquids._given.get(o.id, 0.0) if liquids else 1.0
		weights["right" if given > 0.35 or o.kind.begins_with("loaf") or o.kind == "walnut" else "raw"] += g
		biggest = maxf(biggest, o.skin.mesh.get_aabb().get_longest_axis_size() * 100.0 if o.skin.mesh else 0.0)
	var all := 0.0
	for k: String in kinds:
		all += kinds[k]
	if all <= 0.5:
		return {}
	for k: String in kinds:
		kinds[k] /= all
	var solid: float = weights.raw + weights.right
	d.merge({what = "soup" if wet else "bread" if Judge.share({kinds = kinds}, "bread") > 0.6 else "cold", how = "pot" if wet else "none", grams = all, kinds = kinds, biggest = biggest,
		raw = weights.raw / all, right = (all - weights.raw) / all, over = 0.0, burnt = 0.0, bad = ""})
	if solid > 0.0 and weights.raw > 0.0:                      # a raw lump in it is no less raw because there is much soup around it
		d.raw = weights.raw / solid * minf(1.0, solid / 60.0)
	if not wet:
		d.cool = true
	for o: Item in things:                                     # and raw meat nobody can eat
		if o.kind == "meat" and float(liquids._given.get(o.id, 0.0) if liquids else 0.0) < 0.35:
			d.bad = "raw"
	return d
