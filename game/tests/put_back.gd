extends "res://tests/beginner.gd"
## Somebody takes a thing off its station by accident and wants to put it back where it was. Hassan, 2027-01-01: "you hardly put it back because there's
## something in the way":
##   godot --headless --fixed-fps 60 res://tests/put_back.tscn      [TABLES=back_right,cart,ground] [KINDS=bowl,salt] in the environment: only these
## Everything that stands on a table, on a station or beside one: take it, then look at six points: where its middle was, at its foot, and 5 cm round that.
## Every time a click has to lay it where it was. Once it is really clicked.

const OFF := 0.05                # so far beside its place a beginner points
const NEAR := 0.045              # and so near to where it was it has to come


func tests() -> Array[Callable]:
	return [_all]


func _on(it: Item) -> String:
	var p := Vector2(it.global_position.x, it.global_position.z)
	var t := k.table_at(p)
	if t.gap(p) < 0.02 and it.global_position.y > t.top - 0.1:
		return t.spot if t.spot else "cart"
	return "ground"


func _all() -> void:
	var tables := OS.get_environment("TABLES").split(",", false)
	var only := OS.get_environment("KINDS").split(",", false)
	var all := {}                # table -> [tries that came back, tries, lines]
	var seen := {}
	for it: Variant in k.items.duplicate():
		if not is_instance_valid(it):
			continue
		if it.card.has("hangs") or it.card.has("fixed") or it.inside or it.carrier or it.holders or it.shelved or it is Food or it.one_of_many():
			continue
		var on := _on(it)
		var d: Vector3 = it.global_position
		if Vector2(d.x, d.z).length() > 16.0 or tables and on not in tables or only and it.kind not in only:
			continue
		if it.kind == "sauce_crock" and (k.get_node_or_null("Pizzas") as Pizzas).in_crock():      # a click there takes its ladle, that is meant
			continue
		if seen.has([it.kind, on]) and on == "ground":
			continue
		seen[[it.kind, on]] = true
		var a: Array = all.get_or_add(on, [0, 0, []])
		var r: Array = await _one(it)
		a[0] += r[0]
		a[1] += r[1]
		if r[0] < r[1]:
			a[2].append("%s %d/%d %s" % [it.kind if is_instance_valid(it) else "?", r[0], r[1], r[2]])
		await _both_empty()
		k.tidy()
		await wait(0.25)
	for on: String in all:
		print("== %s: %d of %d" % [on, all[on][0], all[on][1]])
		for l: String in all[on][2]:
			print("     ", l)
		check("everything goes back on " + on, all[on][0] == all[on][1], "%d of %d" % [all[on][0], all[on][1]])


func _one(it: Item) -> Array:
	var was := it.global_transform
	var mid := it.global_transform * it.shapes_middle()
	if k.items.any(func(o: Item) -> bool: return o != it and o.kind == it.kind and Vector2(o.global_position.x - was.origin.x, o.global_position.z - was.origin.z).length() < 0.02):
		return [0, 0, ""]                                      # a pile of the same: pressing there again takes the next one, that is meant
	if not await fetch(it):
		return [0, 0, ""] if it.holders else _not(it)
	var no := []
	var n := 0
	var foot := Vector3(mid.x, was.origin.y + 0.005, mid.z)
	var by := OFF
	for o in k.items:
		if o != it and not o.inside and not o.holders and absf(o.global_position.y - was.origin.y) < 0.15:
			by = minf(by, 0.4 * Vector2(o.global_position.x - mid.x, o.global_position.z - mid.z).length())
	var aims := {"middle": mid, "foot": foot, "left": foot + c.facing() * Vector3(-by, 0, 0), "right": foot + c.facing() * Vector3(by, 0, 0), "behind": foot + c.facing() * Vector3(0, 0, -by), "before": foot + c.facing() * Vector3(0, 0, by)}
	for a: String in aims:
		f.look_to(aims[a])
		await wait(0.12)
		if a == "middle":
			n += 1
		else:
			n += 1
		var what := f.job
		var off := INF
		if f.job == "put":
			f._place_for = Vector3.INF
			f._find_place(true)
			off = f._place.origin.distance_to(was.origin) if f._place_ok else INF
			what = "%.0f cm" % (off * 100.0)
		elif f.job == "empty":                               # held still it runs out there, a click puts it back
			off = f.empty.back.distance_to(was.origin)
		if off > NEAR and not (it is Dough and f.job == "pull"):      # holding pulls it, also over its own place. A click puts it down, see below
			no.append("%s: %s%s" % [a, what, " " + f.over.kind if f.over else ""])
	f.look_to(mid)
	await wait(0.12)
	await click()
	await wait(0.9)
	n += 1
	if not is_instance_valid(it) or it.holders or it.global_position.distance_to(was.origin) > NEAR:
		no.append("click: " + ("still held" if is_instance_valid(it) and it.holders else "%.0f cm" % (it.global_position.distance_to(was.origin) * 100.0) if is_instance_valid(it) else "gone"))
	return [n - no.size(), n, "; ".join(no)]


## something lies on it or is done with it there, so nobody takes it by accident either
func _not(it: Item) -> Array:
	print("     %s can't be taken, there one can: %s %s" % [it.kind, f.job, f.over.kind if f.over else ""])
	return [0, 0, ""]
