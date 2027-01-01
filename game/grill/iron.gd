class_name GrillThing
extends Item
## What belongs to the grill: its grate, the long turner, the round boards, the bowl with the spices. They are painted like the grill itself.


func _dress() -> void:
	super()
	skin.material_override = Grill.stuff()
	skin.layers = 2                                          # its light is worked out in its own picture
	if card.has("heap"):
		var h := Paint.part(card.file, card.heap)
		h.material_override = Grill.powder(card.dust)
		h.layers = 2
		skin.add_child(h)
