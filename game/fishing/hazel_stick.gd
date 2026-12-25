class_name HazelStick
extends Item
## A long hazel stick with a few leaves still on it, out of the forest. In an empty fork by the pond, with a line wound round it, it becomes a rod.


func _dress() -> void:
	super()
	skin.material_override = Paint.mat("res://fishing/art/tackle.png")
