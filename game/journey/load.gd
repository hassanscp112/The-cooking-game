class_name JourneyLoad
extends Item
## Both arms full: the stones for the ring round the fire, or dry leaves, sticks and wood. It is one thing, made of pieces that come flying one after
## the other. Laid down somewhere it stays as it is, and one can take it up again. See campfire.gd.

const EVERY := 0.07

var pieces: Array[Dictionary] = []           # {mesh, mat, at: in here}
var shown: Array[MeshInstance3D] = []
var _from := Transform3D.IDENTITY
var _wait := 0.0
var _next := 0


func what() -> String:
	return "stones" if kind == "stone_load" else "kindling"


func _dress() -> void:
	card = Cards.all[kind].duplicate(true)
	skin = MeshInstance3D.new()                              # one sees the pieces; this box only says how big it all is
	var all := BoxMesh.new()
	all.size = (card.solid[0].half as Vector3) * 2.0
	skin.mesh = all
	skin.layers = 0
	add_child(skin)
	for s: Dictionary in card.solid:
		var c := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = (s.half as Vector3) * 2.0
		c.shape = b
		c.position = s.box
		add_child(c)
	pieces = CampFire.pieces(what())
	for p in pieces:
		var m := MeshInstance3D.new()
		m.mesh = p.mesh
		m.material_override = p.mat
		m.transform = p.at
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		skin.add_child(m)
		shown.append(m)
	_wide = 0.2


## they come from this heap
func comes_from(at: Transform3D) -> void:
	_from = at
	_next = 0
	for m in shown:
		m.visible = false


func full() -> bool:
	return _next >= pieces.size() or _from == Transform3D.IDENTITY


func _process(dt: float) -> void:
	if full():
		return
	_wait -= dt
	if _wait > 0.0:
		return
	_wait = EVERY
	var i := _next
	_next += 1
	var journey := kitchen.get_node("Journey") as Journey
	journey.fire.fly(pieces[i], _from.translated_local(Vector3(0.22 * sin(i * 2.4), 0.12, 0.22 * cos(i * 2.4))), func() -> Transform3D: return skin.global_transform * (pieces[i].at as Transform3D) if is_inside_tree() else _from,
			0.26, 0.22, func() -> void:
		if is_instance_valid(self) and i < shown.size():
			shown[i].visible = true
			Sfx.play("stone" if kind == "stone_load" else ["rustle", "wood_knock"][int(i % 3 == 0)], global_position, 0.5, randf_range(0.9, 1.15)))
	if full():
		_from = Transform3D.IDENTITY


## palm up, fingers away from the cook, like an armful of wood
func under(side: float) -> Transform3D:
	return Transform3D(Basis(Vector3.BACK, PI) * Basis(Vector3.RIGHT, 0.10), Vector3(side * 0.115, -0.022, 0.035))


func grip_for(side: float, _near: Vector3, _arm: Vector3) -> Transform3D:
	return under(side)


func use_grip(side: float, _was: Transform3D, _arm: Vector3) -> Transform3D:
	return under(side)


func easy_grip(side: float, _near: Vector3, _arm: Vector3, _at := global_transform) -> Transform3D:
	return under(side)


func one_of_many() -> bool:
	return true
