extends HandJob
## An egg goes back to the others in the nest: point at them and press.

const SPOTS := 0.105             # metres round the middle of the store that still mean it

var _s: PanStore
var _busy := false
var _t := 0.0


func title() -> String:
	return "put"


func fits(held: Item, hit: Dictionary) -> Item:
	_busy = _busy and held != null and is_instance_valid(_s)
	if _busy:
		return held
	if held == null or hit.is_empty() or held.get("cracked"):
		return null
	var fry := f.cook.kitchen.get_node_or_null("Frying") as Frying
	if fry == null:
		return null
	for s in fry.stores:
		var d: Vector3 = hit.position - s.crate.global_position
		if s.kind == held.kind and s.crate.room() > 0 and Vector2(d.x, d.z).length() < SPOTS and absf(d.y) < 0.2:
			_s = s
			return held
	return null


func begin(_on: Item, _at: Vector3) -> void:
	_busy = true
	_t = 0.0


func hover(dt: float) -> Variant:
	return frame(dt, Vector2.ZERO) if _busy else null


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var held := f.hand().held
	var to := _s.crate.places[0].translated(Vector3.UP * (0.058 + 0.05 * smoothstep(0.35, 0.0, _t)))
	if held and (_t > 1.2 or _t > 0.35 and held.global_position.distance_to(to.origin) < 0.012):
		_busy = false
		f.cook.kitchen.knock(held, held.card.sound, 0.12)
		f.cook.kitchen.release.call_deferred(f.hand())
	return to


func work_at() -> Vector3:
	return _s.crate.global_position + Vector3.UP * 0.04


func pace() -> float:
	return 0.12
