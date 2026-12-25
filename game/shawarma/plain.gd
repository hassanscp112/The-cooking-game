extends Item
## A thing of this station that is only a thing, painted from its picture


func _dress() -> void:
	super._dress()
	skin.material_override = Paint.mat(card.paint)
