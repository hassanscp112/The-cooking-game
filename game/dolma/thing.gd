class_name DolmaThing
extends Item
## A thing of the rice and dolma station: like any other, only painted from its own picture. `scale` in its card makes all of it smaller.

func _dress() -> void:
	card = Cards.all[kind]
	var s: float = card.get("scale", 1.0)
	if s != 1.0 and not card.has("scaled"):
		card = _smaller(card, s)
		Cards.all[kind] = card
	super._dress()
	if card.has("paint"):
		skin.material_override = Paint.mat(card.paint, 0.0, card.get("tint", Color.WHITE))
	skin.scale = Vector3.ONE * s
	_wide *= s


## the same card for a smaller thing
static func _smaller(c: Dictionary, s: float) -> Dictionary:
	var out := c.duplicate(true)
	out.scaled = true
	for w: Array in out.get("holds", []):
		w[0] *= s
		w[1] *= s
	for o: Dictionary in out.solid:
		for w: Array in o.get("wall", []):
			w[0] *= s
			w[1] *= s
		for k: String in ["thick", "floor", "to_y", "r"]:
			if o.has(k):
				o[k] *= s
	for g: Dictionary in out.grips:
		for k: String in ["rim", "y"]:
			if g.has(k):
				g[k] *= s
	return out
