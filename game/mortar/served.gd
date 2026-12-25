class_name Served
extends Item
## A flat plate or a mixing bowl: what somebody eats from it disappears out of it. See travelers/ware.gd


## so much of what lay in it is gone, 0 to 1. Called on every device
func eaten_to(share: float) -> void:
	var part := kitchen.get_node_or_null("Mortars") as Mortars
	if part:
		part.eaten_from(self, share)
