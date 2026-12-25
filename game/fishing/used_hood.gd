class_name UsedHood
extends Item
## What a cook has pulled off a fish. The cord is still tight, and nobody ever finds out what is in there. Good for throwing at friends.

var _old := 0.0


func _dress() -> void:
	super()
	if card.model == "Helmet":
		skin.material_override = Paint.mat("res://fishing/art/tackle.png")
	else:
		skin.material_override = Catch.felt(Catch.HOODS[id % Catch.HOODS.size()])
		skin.scale = Vector3.ONE * float(card.get("small", 1.0))


## on the ground it is gone for good after a while; on the table it may lie as a pot cloth
func _physics_process(dt: float) -> void:
	super(dt)
	if mine() and card.model != "Helmet" and holders.is_empty() and inside == null:
		_old += dt
		if _old > 45.0:
			kitchen.vanish(self)


func one_of_many() -> bool:
	return card.model != "Helmet"
