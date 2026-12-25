class_name Kebab
extends Item
## The meat without its iron: it was pulled off on to a board or a plate, or it lies in a bread. Zero is in its middle, it is as long as
## it was on the skewer, its tip looks to -Z. It can be eaten from the hand.

var meat := Meat.new()
var long := 0.20
var _box := BoxShape3D.new()
var _body := CollisionShape3D.new()


func _dress() -> void:
	card = Cards.all[kind].duplicate(true)
	skin = meat
	meat.least = 0.0
	add_child(meat)
	_box.margin = 0.002
	_body.shape = _box
	add_child(_body)
	_fit()


## it is this meat now, as Meat.pack() gives it
func becomes(w: Dictionary) -> void:
	meat.unpack(w)
	_fit()


## how big it is follows from the meat
func _fit() -> void:
	var s := meat.span()
	long = maxf(s.y - s.x, 0.03)
	var t := meat.thick((s.x + s.y) * 0.5) if s.y > 0.0 else Vector2(0.02, 0.01)
	meat.position = Vector3(0, 0, (s.x + s.y) * 0.5)
	_box.size = Vector3(t.x * 1.9, t.y * 1.9, long)
	_wide = long * 0.5
	mass = maxf(meat.grams() * 0.001, 0.05)
	card.solid = [{box = Vector3.ZERO, half = _box.size * 0.5}]
	card.grips = [{bar = Vector3(0, 0, long * 0.30), to = Vector3(0, 0, long * 0.05), r = t.y, back = Vector3(0, 1, 0), diag = 20.0, any = true}]
	card.eaten = {how = "bite", from = Vector3(0, 0, -long * 0.5), to = Vector3(0, 0, long * 0.5), sound = "bite", loud = 0.6}


func half_high() -> float:
	return _box.size.y * 0.5


func round_part() -> float:
	return minf(_wide, 0.05)


func shapes_middle() -> Vector3:
	return Vector3.ZERO


func light(on: bool) -> void:
	meat.paint.set_shader_parameter("lit", 1.0 if on else 0.0)


## a traveler has eaten so much of it, see travelers/ware.gd
func eaten_to(share: float) -> void:
	meat.bitten(share)


func pack() -> PackedByteArray:
	return var_to_bytes(meat.pack())


func unpack(data: PackedByteArray) -> void:
	if data.size():
		becomes(bytes_to_var(data))
