extends Item
## A pot of honey as it stands in the shop: closed with a cloth.


func _dress() -> void:
	super()
	var m := Paint.part(Market.MODEL, "Cloth")
	m.material_override = Paint.mat(Market.PAINT)
	skin.add_child(m)
