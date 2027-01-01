extends HandJob
## The basket on your arm is tipped out over the table, one hand on its handle and the other under it: everything rolls out as a heap. Hold and move, and you spread it.

const EVERY := 0.075
const BACK := 0.34               # so long the hands stay on it after that, seconds
const EDGE := 0.26               # so far from the edge of the table the heap lands: what rolls still stays up there

var _g: Gather
var _on: Variant                 # the basket, it may be gone by now
var _aim := Vector3.ZERO
var _t := 0.0
var _wait := 0.0
var _most := 0                   # so many were in it
var _back := 0.0                 # seconds since the last thing rolled out
var _side := Vector3.RIGHT
var _held := Transform3D()


func title() -> String:
	return "pour"


func glass() -> String:
	return "look"


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or hit.collider is Item and not _board(hit.collider) or hit.collider is Pantry.Crate:
		return null
	_g = f.cook.kitchen.get_node_or_null("Gather")
	var t := _g.trug_of(f.cook.kitchen.me()) if _g else null
	if t == null or t.things.is_empty():
		return null
	var p: Vector3 = hit.position
	var on := f.cook.kitchen.table_at(Vector2(p.x, p.z))
	if on.spot.begins_with("shop_"):                         # on the balance of a shop it is weighed as it is
		return null
	if hit.normal.y < 0.8 or absf(p.y - on.top) > (0.02 if not hit.collider is Item else 0.06) or on.gap(Vector2(p.x, p.z)) > 0.0:
		return null
	_on = t
	_aim = p
	return t


## straight onto a cutting board, where it will be cut, or onto a tray
func _board(it: Item) -> bool:
	return (it.kind == "board" or it.card.has("takes")) and it.holders.is_empty() and it.inside == null and it.carrier == null


func begin(_o: Item, _at: Vector3) -> void:
	_t = 0.0
	_back = 0.0
	_most = _on.things.size()
	_wait = 0.24
	_side = f.cook.facing().x * -1.0


func work_at() -> Vector3:
	return _aim + Vector3.UP * 0.06


func near() -> float:
	return 0.58


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var k := f.cook.kitchen
	_aim += f.cook.facing() * Vector3(drag.x, 0, drag.y) * 0.8
	_aim = k.table_at(Vector2(_aim.x, _aim.z)).keep(_aim, EDGE + 0.05 * clampf((_most - 8) / 10.0, 0.0, 1.0))      # a big heap needs more room around it
	if _on.things.is_empty():                                  # empty: both hands lift it off and turn it back a little
		_back += dt
	var off := smoothstep(0.05, BACK, _back)
	var at := Gather.tipped(_aim + Vector3.UP * 0.015, _side, smoothstep(0.05, 0.45, _t) * (1.0 - 0.32 * off))
	at.origin += (_side * 0.16 + Vector3.UP * 0.09 + f.cook.facing().z * 0.10) * smoothstep(0.0, 0.8, off)      # first off the heap, or it would stand on it
	_on.tip_at(at, 0.35 if _back <= 0.0 else 0.07)            # empty, it goes back to its arm together with the hand
	_wait -= dt
	if _wait <= 0.0 and not _on.things.is_empty():
		_wait = EVERY
		var e: Dictionary = _on.things[-1]
		if e.air:
			_wait = 0.03
		else:
			var from := Transform3D(Basis(Vector3.UP, randf() * TAU) * (e.turn as Basis), _aim + Vector3(randf_range(-0.09, 0.09), 0.17, randf_range(-0.07, 0.07)))
			from.origin -= from.basis * (Gather.model(e.kind).mid as Vector3)
			_g.act("take_out", [_on.id, e.kind, e.data, k.new_id(), from, -_side * randf_range(0.0, 0.16) + Vector3(0, -0.3, randf_range(-0.05, 0.05))])
	_held = at
	return f.hand().clasp(at * Vector3(-0.108, 0.300, 0), at.basis * Vector3(0.35, 0.94, 0), 0.012)


## under its bottom, from the side it came from
func left(_dt: float) -> Variant:
	return f.other().clasp(_held * Vector3(-0.118, 0.012, 0.03), _held.basis.z, 0.014)


func lost() -> bool:
	return not is_instance_valid(_on)


func busy() -> bool:
	return is_instance_valid(_on) and _back < BACK and _t < 6.0
