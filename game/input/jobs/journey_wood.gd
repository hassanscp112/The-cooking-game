extends EasyJob
## The wood of the first fire: with the armful in one arm, hold the button. You go down on your knees by the ring, and your other hand takes one piece after
## the other out of it and lays it into the ring: the dry leaves, then sticks and logs that lean on them. See journey/campfire.gd, load.gd

const TAKES := 0.10              # seconds until the hand is at the next piece
const LIES := 0.31               # and until that lies in the fire
const STAND := 0.94              # metres from the middle, where you kneel

var _j: Journey
var _slot := -1
var _piece := -1
var _s := 0.0
var _has := false                # it is in the hand
var _side := Vector2.ZERO        # from the fire to where you kneel


func word() -> String:
	return "Lay the wood"


func one() -> bool:
	return true


func knocks() -> int:
	return CampFire.slots() - CampFire.NEED.stone


func _fire() -> CampFire:
	return (f.cook.kitchen.get_node("Journey") as Journey).fire


func part() -> float:
	var n := 0
	for i in range(CampFire.NEED.stone, CampFire.slots()):
		n += int(not _fire().is_open(i))
	return n / float(knocks())


func laden(held: Item, _hit: Dictionary) -> bool:
	if not (held is FireLoad and not held.stones()):
		return false
	var d := _fire().global_position - f.cook.head
	var flat := Vector2(d.x, d.z)
	return flat.length() < 4.2 and (flat.length() < 0.5 or flat.normalized().dot(Vector2(-f.cook.facing().z.x, -f.cook.facing().z.z)) > 0.72)


func there() -> bool:
	return f.cook.place.distance_to(spot()) < (0.45 if at_it else 0.30)


func _load() -> FireLoad:
	return f.hand().held as FireLoad


func starts() -> void:
	_j = f.cook.kitchen.get_node("Journey")
	_side = (_stand_by(_mid(), (f.cook.place - _mid()).normalized(), STAND, 1.2) - _mid()).normalized()
	_next()


func _next() -> void:
	_s = 0.0
	_has = false
	_slot = -1
	_piece = -1
	var l := _load()
	for i: int in l.pieces() if l else []:
		_slot = _j.fire.gap(CampFire.slot_kind(i), f.cook.place)
		if _slot >= 0:
			_piece = i
			return
	_stop()


func _mid() -> Vector2:
	var p := _fire().global_position
	return Vector2(p.x, p.z)


func spot() -> Variant:
	return _mid() + (_side if on else (f.cook.place - _mid()).normalized()) * STAND


func stands() -> Variant:
	return _about(_mid(), 1.2, spot()) if on else null


func works(dt: float) -> void:
	if _load() == null:
		_stop()
		return
	if _slot < 0 or not _j.fire.is_open(_slot):
		_drop()
		_next()
		return
	_s += dt
	if not _has and _s >= TAKES:
		_has = true
		_j.act("pass", [_piece, _slot, f.other().number])
	if _has:
		_j.fire.aim(_slot, true)
	if _s >= LIES:
		var p := _piece
		var i := _slot
		_has = false
		_j.act("pass", [-1, -1, 0])
		_j.fire.set_down(i, p)
		_j.lay(p, i)
		_next()


func _drop() -> void:
	if _has:
		_has = false
		_j.act("pass", [-1, -1, 0])


func stops() -> void:
	_drop()


## the armful is before your chest, on the side of the arm that has it
func thing(_dt: float) -> Transform3D:
	var l := _load()
	if not on or not at_it:
		return l.carried(f.cook, f.hand().side)
	var b := f.cook.facing()
	return Transform3D(b * Basis(Vector3.UP, f.hand().side * 0.35), f.cook.head + b * Vector3(f.hand().side * 0.24, -0.46, -0.40))


func holds(h: Hand) -> Variant:
	var l := _load()
	if h == f.hand() or l == null or _slot < 0 or not at_it:
		return null
	var k := smoothstep(TAKES, LIES, _s)
	var at := _j.fire.on_its_way(_piece, _slot, k if _has else 0.0, l.piece_at(_piece))
	if _has:
		_j.fire.passing(f.cook.peer, at)
	var along := at.basis.y if CampFire.slot_kind(_piece) != "leaf" else f.cook.facing().x
	return h.clasp(at * CampFire.held_at(_piece), along, 0.022 if CampFire.slot_kind(_piece) == "stick" else 0.036)


func looks() -> Vector3:
	return _fire().global_position + Vector3.UP * 0.10


func near() -> float:
	return 0.55


func low() -> float:
	return 0.22 if on else 0.0


func pace() -> float:
	return 0.06 if at_it else 0.20
