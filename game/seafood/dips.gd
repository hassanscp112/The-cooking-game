class_name Dips
extends Node
## A brush or a spoon (sauce_tool.gd) goes into a vessel and comes out full: everybody sees that, and the host takes it out of the vessel.
## A child of whoever has such a tool: the sauces of the masgouf, and the roast on its cord.

var kitchen: Kitchen


func _liquids() -> Liquids:
	return kitchen.get_node_or_null("Liquids") as Liquids


## what so much of a brew is made of
static func poured(b: Brew, ml: float) -> Dictionary:
	var what := {}
	var pulp := 0.0
	var body := 0.0
	if b and b.amount() > 0.1:
		var share := ml / b.amount()
		for k: String in b.parts:
			what[k] = float(b.parts[k]) * share
			pulp += float(b.parts[k]) / b.amount() * float(Brew.KINDS[k].get("pulp", 0.0))
			body += float(b.parts[k]) / b.amount() * float(Brew.KINDS[k].get("thick", 0.0))
		for k: String in b.melted:
			what[k] = float(b.melted[k]) * share
	return {what = what, pulp = clampf(pulp, 0.0, 1.0), body = body}


func dip(tool: SauceTool, v: Item) -> void:
	var l := _liquids()
	if l == null or not l.pours(v):
		return
	var b: Brew = l.brews[v.id]
	var ml := minf(tool.holds(), b.amount())
	var p := poured(b, ml)
	_dipped(tool.id, v.id, p.what, ml, b.colour(), p.pulp, b.heat)
	if kitchen.linked() and not multiplayer.get_peers().is_empty():
		_say_dipped.rpc(tool.id, v.id, p.what, ml, b.colour(), p.pulp, b.heat)


func _dipped(tool: int, v: int, what: Dictionary, ml: float, hue: Color, pulp: float, heat: float) -> void:
	var t := kitchen.thing(tool) as SauceTool
	var from := kitchen.thing(v)
	if t == null or from == null:
		return
	var more := maxf(0.0, ml - t.ml)
	t.take(what, ml, hue, pulp, heat)
	Sfx.play("drip", from.global_position, 0.5, 0.8)
	var l := _liquids()
	if l:
		if l.tops.has(v):
			var top: Surface = l.tops[v]
			top.ring(top.spot(t.global_position).limit_length(0.5), 0.05)
		if kitchen.host():
			l.soak(from, more)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_dipped(tool: int, v: int, what: Dictionary, ml: float, hue: Color, pulp: float, heat: float) -> void:
	if not kitchen.cooks.has(multiplayer.get_remote_sender_id()) or not is_finite(ml + pulp + heat) or what.size() > 40:
		return
	for k: Variant in what:
		if not k is String or not (what[k] is float) or not is_finite(what[k]) or what[k] < 0.0 or what[k] > 200.0 or not (Brew.KINDS.has(k) or k.begins_with("~")):
			return
	_dipped(tool, v, what, clampf(ml, 0.0, 100.0), hue, clampf(pulp, 0.0, 1.0), heat)
