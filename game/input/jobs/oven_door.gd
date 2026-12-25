extends HandJob
## The door stands in the oven's mouth and your hands are full: a nudge with whatever you hold, and it tips out and leans on the wagon again.
## With an empty hand one takes it, as anything else.

var _d: OvenDoor
var _t := 0.0
var _from := Transform3D()
var _busy := false
var _did := false


func title() -> String:
	return "open"


func either() -> bool:
	return true


func fits(held: Item, hit: Dictionary) -> Item:
	if _busy:
		return held
	var d := hit.get("collider") as OvenDoor
	if held == null or held is OvenDoor or d == null or not d.stands or f.one_free() or Vector2(hit.position.x - f.cook.place.x, hit.position.z - f.cook.place.y).length() > 1.9:
		return null
	_d = d
	return d


func begin(_on: Item, _at: Vector3) -> void:
	if _busy:
		return
	_busy = true
	_did = false
	_t = 0.0
	_from = f.hand().aim


func work_at() -> Vector3:
	return _d.global_position if is_instance_valid(_d) else f._spot


func near() -> float:
	return 1.15


func pace() -> float:
	return 0.08


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	if not is_instance_valid(_d):
		_busy = false
		return f.hand().aim
	if _t > 0.16 and not _did:
		_did = true
		f.cook.kitchen.claim(_d)
		_d.tip_out()
		Sfx.buzz(15)
	if _t > 0.42:
		_busy = false
	var push := f.cook.facing().z * -0.10 * smoothstep(0.0, 0.14, _t) * smoothstep(0.40, 0.18, _t)
	return Transform3D(_from.basis, _from.origin + push)


func busy() -> bool:
	return _busy
