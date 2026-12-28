class_name JourneyLoad
extends Item
## What one runs together for the first fire, on both arms: stones, leaves, sticks and wood in any order. It is one thing made of pieces that come
## flying one after the other. Laid down somewhere it stays as it is, and one can take it up again. See campfire.gd.

const MOST := 12

var has := PackedByteArray()                 # numbers in CampFire.scatter()
var shown: Array[MeshInstance3D] = []
var _hop := 1.0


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
	_wide = 0.2


func full() -> bool:
	return has.size() >= MOST


func count(what: String) -> int:
	var n := 0
	for i in has:
		n += int(CampFire.scatter()[i].kind == what)
	return n


## number `i` from the ground onto the pile. `fire`: it flies there; without one it is there already
func add(i: int, fire: CampFire = null) -> void:
	var n := has.size()
	has.append(i)
	var s := CampFire.scatter()[i]
	var m := MeshInstance3D.new()
	m.mesh = CampFire.thing(s.kind).mesh
	m.material_override = CampFire.thing(s.kind).mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.transform = spot(n)
	skin.add_child(m)
	shown.append(m)
	if fire == null:
		return
	m.visible = false
	fire.fly(CampFire.thing(s.kind), s.at, func() -> Transform3D: return skin.global_transform * m.transform if is_instance_valid(m) and m.is_inside_tree() else s.at, 0.24, 0.30, func() -> void:
		if not is_instance_valid(m):
			return
		m.visible = true
		_hop = 0.0
		Sfx.play({stone = "stone", leaf = "rustle", stick = "wood_knock", log = "wood_knock"}[s.kind], global_position, 0.6, 0.85 + 0.05 * n)
		Sfx.buzz(8))


func lose(i: int) -> void:
	var all := has.duplicate()
	all.remove_at(all.find(i))
	set_all(all)


func set_all(all: PackedByteArray) -> void:
	for m in shown:
		m.queue_free()
	shown.clear()
	has.clear()
	for i in all:
		add(i)


## how number `n` lies in the pile: four in a row, a little untidy. Wood lies across the arms
func spot(n: int) -> Transform3D:
	var kind_: String = CampFire.scatter()[has[n]].kind
	var row := n / 4
	var col := n % 4
	var y := 0.055 + 0.095 * row
	if kind_ in ["stick", "log"]:
		return Transform3D(Basis(Vector3.UP, 0.10 * sin(n * 2.1)) * Basis(Vector3.BACK, PI * 0.5), Vector3(0.03 * sin(n * 1.7), y, 0.075 * (col - 1.5)))
	return Transform3D(Basis(Vector3.UP, n * 1.7).scaled(Vector3.ONE * 0.66), Vector3(0.112 * (col - 1.5), y, 0.05 * sin(n * 2.6)))


func _process(dt: float) -> void:
	_hop = minf(1.0, _hop + dt / 0.22)
	var k := sin(TAU * _hop) * (1.0 - _hop)
	skin.scale = Vector3(1.0 + 0.07 * k, 1.0 - 0.13 * k, 1.0 + 0.07 * k)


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


func pack() -> PackedByteArray:
	return has.duplicate()


func unpack(data: PackedByteArray) -> void:
	if data != has:
		set_all(data)
