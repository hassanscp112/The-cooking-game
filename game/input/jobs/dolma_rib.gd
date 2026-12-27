extends HandJob
## Lamb ribs for the bottom of the pot: press on their dish and you have a handful of them.

const REACH := 0.18              # seconds down to them

var _on: Item
var _d: DolmaStation
var _t := 0.0
var _id := 0


func title() -> String:
	return "take"


func fits(held: Item, hit: Dictionary) -> Item:
	if held != null or hit.is_empty() or not hit.collider is DolmaThing or hit.collider.kind != "rib_dish" or hit.collider.holders:
		return null
	_d = DolmaStation.at(f.cook.kitchen)
	return hit.collider if _d else null


func begin(on: Item, _at: Vector3) -> void:
	_on = on
	_t = 0.0
	_id = 0


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var see := f.cook.facing()
	f.hand().mood = "squeeze"
	f.hand().push = smoothstep(REACH * 0.5, REACH, _t)
	if _t >= REACH and _id == 0:
		_id = f.cook.kitchen.new_id()
		_d.tell(_on, "ribs", [_id, randi() % 100000])
		Sfx.buzz(10)
	return Transform3D(see * Basis(Vector3.RIGHT, -0.5), _on.global_position + see.z * 0.045 + Vector3.UP * (0.085 + 0.05 * (1.0 - smoothstep(0.0, REACH, _t))))


func work_at() -> Vector3:
	return _on.global_position


func near() -> float:
	return 0.46


## down on a knee: one wants to see it from near
func low() -> float:
	return 0.22


func busy() -> bool:
	if _id == 0 and _t < 0.6:
		return true
	f.hand().push = 0.0
	f.hand().mood = "rest"
	return false


func grabs() -> Item:
	return f.cook.kitchen.thing(_id) if _id else null
