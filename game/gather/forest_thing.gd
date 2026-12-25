class_name ForestThing
extends Item
## Something out of the forest that is no food to cut: it wears the picture of this part.


func _dress() -> void:
	super()
	skin.material_override = Paint.mat(Gather.PAINT)
