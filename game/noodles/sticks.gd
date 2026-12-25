class_name NoodleSticks
extends Item
## The long cooking sticks. Noodles hang over their tips.


func load_() -> NoodleBundle:
	for it: NoodleBundle in kitchen.every(NoodleBundle):
		if it.on == id:
			return it
	return null


## how far what hangs on it hangs down
func drops() -> float:
	return 0.13 if load_() else 0.0


func _process(_dt: float) -> void:
	if holders.is_empty() and mine():                        # let go of, thrown: they fall off
		var b := load_()
		if b:
			Noodles.at(kitchen).say("lay", [b.id, Transform3D(Basis(), b.global_position)])
