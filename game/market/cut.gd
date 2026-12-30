extends Item
## Today's cut as it lies at the butcher's, not paid yet: it looks like itself, but no knife goes into it. Paid, it is the food of the same name


func _dress() -> void:
	card = Cards.all[kind]
	var food := kind.trim_prefix("ware_")
	skin = MeshInstance3D.new()
	skin.mesh = Foods.skin(food)
	var m := Foods.look(food)                                # every call makes a new one
	if Foods.ALL[food].has("net"):                           # it has a crust of its own, see animals/limb.gd
		m.shader = Limb.LOOK
		m.set_shader_parameter("sheet", Foods.ALL[food].sheet)
		m.set_shader_parameter("crust", RoastCrust.new().picture())
	m.set_shader_parameter("warmth", Foods.ALL[food].shade)
	skin.material_override = m
	add_child(skin)
	ShapeMath.add_bodies(card.solid, self)
