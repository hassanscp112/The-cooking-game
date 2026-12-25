class_name UsedHood
extends Item
## What a cook has pulled off a fish. The cord is still tight, and nobody ever finds out what is in there. Good for throwing at friends.

var _old := 0.0


func _dress() -> void:
	super()
	if not one_of_many():
		skin.material_override = Paint.mat("res://fishing/art/tackle.png")
	else:
		wear(id % Catch.HOODS.size())
		skin.scale = Vector3.ONE * float(card.get("small", 1.0))


func wear(which: int) -> void:
	hue = which
	if one_of_many():
		skin.material_override = Catch.felt(Catch.HOODS[which])


var hue := 0


func pack() -> PackedByteArray:
	return PackedByteArray([hue])


func unpack(b: PackedByteArray) -> void:
	wear(b[0] % Catch.HOODS.size())


## on the ground it is gone for good after a while; on the table it may lie as a pot cloth
func _physics_process(dt: float) -> void:
	super(dt)
	if mine() and one_of_many() and holders.is_empty() and inside == null:
		_old += dt
		if _old > 45.0:
			kitchen.vanish(self)


func one_of_many() -> bool:
	return card.model == "Hood_Shut"                         # helmet and kettle are too good to lose
