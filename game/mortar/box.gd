extends Item
## The box that fills the mortar's bowls again. Poured out (Stock.opens), its little bags hang slack


func runs_empty() -> void:
	await get_tree().create_timer(Stock.SWEEP * 0.75).timeout
	var m := Paint.part(card.file, "Spice_Box_Empty")
	skin.mesh = m.mesh
	m.free()
