extends HandJob
## Powder between your fingers, or on the spoon. Aim at food, a bowl or a pot: a click lets one pinch fall, keep pressing and it
## goes on snowing, and you move your hand about over it. You see every speck, and how much is left.

const HIGH := 0.125              # so far above it: the fall is worth seeing
const MOUSE := 0.42
const FINGER := 0.60
const A_CLICK := 0.24            # grams
const RATE := {pinch = 0.75, mixing_spoon = 2.2}             # grams a second
const BEAT := 0.07               # seconds between two little clouds

var _spot := Vector3.ZERO        # what it falls on
var _shift := Vector2.ZERO
var _on: Item
var _t := 0.0
var _beat := 0.0
var _fell := 0.0                 # grams in this press
var _let := false
var _far := Vector3.ZERO


func _loads() -> Loads:
	var m := f.cook.kitchen.get_node_or_null("Mortars") as Mortars
	return m.loads if m else null


func title() -> String:
	return "sprinkle"


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or hit.is_empty() or _loads() == null or not _loads().has(held) or not _loads().of(held).dry() or not RATE.has(held.kind):
		return null
	var it := hit.collider as Item
	var v := it if it and it.is_vessel() else f.cook.kitchen.vessel_at(hit.position, held)
	if v and not (it and it != v and it.card.get("food", false)):
		it = v
	if it == null or it == held:
		if held.kind != "pinch" or (hit.normal as Vector3).y < 0.4:                    # a spoon may be laid down as it is
			return null
		it = null
	_on = it
	_spot = hit.position
	_shift = Vector2.ZERO
	return it if it else held


func begin(_o: Item, _at: Vector3) -> void:
	_t = 0.0
	_beat = 0.0
	_fell = 0.0
	_let = false


func hover(dt: float) -> Variant:
	if _on == null:
		return null
	_t = 0.0
	return _pose(dt)


## the point it falls on, moved about with the hand
func _aim() -> Vector3:
	var p := _spot + f.cook.facing() * Vector3(_shift.x, 0, _shift.y)
	if _on and is_instance_valid(_on) and _on.is_vessel():
		var q := (p - _on.global_position) * Vector3(1, 0, 1)
		q = q.limit_length(_on.round_part() * 0.72)
		var m := _loads().part.bed(_on)
		return Vector3(_on.global_position.x + q.x, m.vessel.global_position.y + 0.03 if m else f.cook.kitchen.rim_of(_on) - 0.02, _on.global_position.z + q.z)
	return p


func _pose(_dt: float) -> Transform3D:
	var it := f.hand().held
	var p := _aim()
	var high := p.y + HIGH
	if _on and is_instance_valid(_on) and _on.is_vessel():
		high = maxf(high, f.cook.kitchen.rim_of(_on) + 0.075)
	p.y = high
	var on := smoothstep(0.0, 0.12, _t) * (0.0 if _let else 1.0)
	if it.kind == "pinch":                                    # the fingers rub against each other
		var see := f.cook.facing()
		p += see * Vector3(sin(_t * 31.0) * 0.0035, cos(_t * 23.0) * 0.002, sin(_t * 27.0 + 1.0) * 0.003) * on
		return Transform3D(f._turned(p, false), p)
	var z := f._arm(p, 1.0)
	z.y = 0.0
	z = (z.normalized() + Vector3.UP * 0.22).normalized()
	var x := Vector3.UP.cross(z).normalized()
	var b := Basis(x, z.cross(x), z)
	return Transform3D(Basis(z, -(0.42 + 0.10 * sin(_t * 30.0)) * on) * b, p)


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	if not _let:
		_shift += drag * (FINGER if f.by_finger else MOUSE)
	var it := f.hand().held
	if it == null or not _loads().has(it):
		return f.hand().aim
	var there := it.global_position.distance_to(_pose(0.0).origin) < 0.09 or _t > 0.35
	if there and (not _let or _fell < A_CLICK):
		_beat += dt
		if _beat >= BEAT:
			var g: float = RATE[it.kind] * (1.6 if _fell < A_CLICK else 1.0) * _beat
			_beat = 0.0
			_fell += g
			_loads().sprinkle(it, _aim(), g)
	return _pose(dt)


func work_at() -> Vector3:
	return _aim()


func near() -> float:
	return 0.42


func low() -> float:
	return 0.12


func end(_moved: float, _seconds: float) -> void:
	_let = true


func busy() -> bool:
	return _fell < A_CLICK and _t < 0.9 and f.hand().held != null and _loads().has(f.hand().held)
