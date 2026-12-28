class_name JourneyKit
extends Item
## Four hoops, two boards and a roll of cloth: the roof for the open cart, as somebody brought it. One carries it upright on both arms and looks
## through the hoops. See roof.gd.


func _dress() -> void:
	card = Cards.all[kind].duplicate(true)
	skin = JourneyRoof.kit()
	add_child(skin)
	for s: Dictionary in card.solid:
		var c := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = (s.half as Vector3) * 2.0
		c.shape = b
		c.position = s.box
		add_child(c)
	_wide = 0.3


func under(side: float) -> Transform3D:
	return Transform3D(Basis(Vector3.BACK, PI) * Basis(Vector3.RIGHT, 0.10), Vector3(side * 0.20, -0.022, 0.035))


func grip_for(side: float, _near: Vector3, _arm: Vector3) -> Transform3D:
	return under(side)


func use_grip(side: float, _was: Transform3D, _arm: Vector3) -> Transform3D:
	return under(side)


func easy_grip(side: float, _near: Vector3, _arm: Vector3, _at := global_transform) -> Transform3D:
	return under(side)
