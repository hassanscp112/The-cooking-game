extends HandJob
## A hoop, the shelf or the roll of cloth goes onto the open cart: point at the cart, click, and both hands lift it over, let it down and hold it until it
## stands. Nothing flies. Which place it gets: Journey.roof_gap(). See journey/roof_part.gd

const UP := 0.42                 # seconds until it is high enough,
const OVER := 0.86               # over its place,
const EYES := 0.46               # metres
const DOWN := 1.30               # and down

var _j: Journey
var _t := 0.0
var _done := false
var _slot := -1
var _side := 1.0                 # you stand at the road's side: 1, at the camp's: -1
var _from := Transform3D()
var _to := Transform3D()
var _at := Vector3.ZERO
var _stand := Vector2.ZERO


func title() -> String:
	return "lay"


func motion() -> String:
	return "hold"


func either() -> bool:
	return true


func before(_it: Item) -> bool:
	return true


func fits(held: Item, hit: Dictionary) -> Item:
	if not Journey.on or hit.is_empty() or not held is RoofPart:
		return null
	_j = f.cook.kitchen.get_node("Journey")
	var i := _j.roof_gap(held, hit.position)
	if i < 0 or not f._near(hit.position):
		return null
	_slot = i
	_side = 1.0 if f.cook.place.y > OpenCart.PARKED.origin.z or i == 4 else -1.0
	_aim()
	if Vector2(_stand.x, _stand.y).distance_to(f.cook.place) > 1.5:      # one step you do by yourself, see stands()
		return null
	_j.aim(i)
	return held


## where it belongs, and where you stand for that: always right before it, never in the cart
func _aim() -> void:
	_to = JourneyRoof.place(_slot, _side)
	var front := OpenCart.PARKED.origin.z + OpenCart.HALF.y
	var back := OpenCart.PARKED.origin.z - OpenCart.HALF.y
	var z := front + 0.77
	match _slot:
		4:
			_at = _to.origin + Vector3(0, 0.1, 0.18)
			z = front + 1.01
		5:
			_at = _to.origin
			z = front + 0.57
		_:
			_at = _to.origin + Vector3(0, 0.55, _side * 0.6)
			if _side < 0.0:
				z = back - 0.71
	if _slot == 5 and _side < 0.0:
		z = back - 0.57
	_stand = Vector2(_to.origin.x + (0.10 if _slot < 4 else 0.0) * -_side, z)


func begin(o: Item, _p: Vector3) -> void:
	_t = 0.0
	_done = false
	_aim()
	_from = o.global_transform
	if _slot < 4 and (o as RoofPart).turned_to(f.hand().use) != _side:      # the leg you have comes down on your side, and no arm goes across the other
		_to.basis = _to.basis * Basis(Vector3.UP, PI)


func stands() -> Variant:
	return _stand


func lost() -> bool:
	return f.hand().held == null


func work_at() -> Vector3:
	return _at


func near() -> float:
	return 0.80


func sure() -> bool:
	return true


func pace() -> float:
	return 0.14


func knows_its_way() -> bool:
	return true


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var it := f.hand().held as RoofPart
	if it == null:
		return _to
	_j.aim(_slot, _t > OVER)
	var a := smoothstep(0.0, UP, _t)                          # up,
	var b := smoothstep(UP * 0.6, OVER, _t)                   # over,
	var c := smoothstep(OVER * 0.92, DOWN, _t)                # and down
	if _slot == 4:                                           # the shelf first away from you, then up: its boards don't pass right before your eyes
		a = smoothstep(0.16, OVER, _t)
		b = smoothstep(0.0, OVER * 0.72, _t)
	var q := _from.basis.get_rotation_quaternion().slerp(_to.basis.get_rotation_quaternion(), smoothstep(0.0, OVER, _t))
	var o := _from.origin.lerp(_to.origin, b)
	o.y = lerpf(lerpf(_from.origin.y, _to.origin.y + _lift(it), a), _to.origin.y, c)
	var t := Transform3D(Basis(q), o)
	if it.hoop():                                            # its far leg goes high over everything on the table: it leans back round the hand
		var tip := 0.30 * a * (1.0 - c)
		var grip := t * it._leg(it.turned_to(f.hand().use), RoofPart.LOW)
		var lean := Basis(Vector3.RIGHT, tip * _side)
		t = Transform3D(lean * t.basis, grip + lean * (t.origin - grip))
		var ahead := (f.cook.head.z - (t * it._leg(it.turned_to(f.hand().use), RoofPart.HIGH)).z) * _side
		t.origin.z -= maxf(0.0, EYES - ahead) * _side           # and never so near that your own arm hides everything
	elif _slot == 5:
		t.origin.z += _side * 0.16 * a * (1.0 - c)              # past the hoops, and then against them
		var ahead := (f.cook.head.z - t.origin.z) * _side       # up before your face, not through it
		t.origin.z -= maxf(0.0, EYES - 0.02 - ahead) * _side * smoothstep(0.0, 0.16, _t) * (1.0 - c)
	else:
		t.origin.z += 0.08 * a * (1.0 - c)
	if _t > DOWN + 0.08 and not _done:
		_done = true
		_j.put(it.id, _slot, _side)
	return t


func _lift(it: RoofPart) -> float:
	return 0.16 if it.hoop() else 0.10 if _slot == 4 else 0.03


func end(_moved: float, _seconds: float) -> void:
	pass


func busy() -> bool:
	return f.hand().held != null and _t < DOWN + 1.25
