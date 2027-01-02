extends DolmaByHand
## Lamb chops for the bottom of the pot: press on their dish, and your hand takes one and lays it in. A click is one chop, a movement leads it to
## where you want it, and as long as you hold still it goes on with the next. Without a pot in reach they gather in your hands.

const AGAIN := 1.0                # seconds after a chop in which a click over the pot still means the next one

var _dish: DolmaThing
var _w: Wrap
var _new := 0
var _stand := Vector2.INF
var _laid := -9.0                 # when the last one was laid in


func _long(_what: String) -> float:
	return 1.05


func spare(held: Item) -> bool:
	return held is Rolls and (held as Rolls).wraps.size() < Rolls.MOST


func fits(held: Item, hit: Dictionary) -> Item:
	if held != null or hit.is_empty() or not hit.collider is DolmaThing:
		return null
	var on: DolmaThing = hit.collider
	if is_instance_valid(_dish) and on == _pot and _d and _d._t - _laid < AGAIN:       # your eyes aren't back at the dish yet
		on = _dish
	if on.kind != "rib_dish" or on.holders or not on.has("rib"):
		return null
	_d = DolmaStation.at(f.cook.kitchen)
	if _d == null:
		return null
	_dish = on
	_pot = _d.pot_for(_dish.global_position)
	_ahead = "pack"
	return _dish


func title() -> String:
	return "pack" if _pot else "take"


func motion() -> String:
	return _way_to(_pot.global_position, _dish.global_position) if _pot and is_instance_valid(_dish) else ""


func begin(_on: Item, _at: Vector3) -> void:
	_new = 0
	_stand = Vector2.INF
	if _pot:                                                 # beside the pot, so that it doesn't stand before the dish
		var way := f.cook.facing().z * Vector3(1, 0, 1)
		var p := _dish.global_position.lerp(_pot.global_position, 0.35)
		p += way.normalized() * maxf(0.44, (Vector3(f.cook.place.x, 0, f.cook.place.y) - p).dot(way.normalized()))
		_stand = Vector2(p.x, p.z)
	_on_with_it("pack")


func lost() -> bool:
	if is_instance_valid(_dish) and not _dish.holders and (_pot == null or is_instance_valid(_pot) and not _pot.holders):
		return false
	undo()
	return true


func help() -> Item:
	return _pot if is_instance_valid(_pot) else null


func _starts(_what: String) -> void:
	_looked = 0.0
	_w = Wrap.new()
	_w.kind = "rib"
	_w.seed = randf() * 0.98
	_w.tight = 0.4


func _work(dt: float, drag: Vector2) -> void:
	if _new:
		return
	_to[1] = _along(1, [[0.4, _from[1]]])
	if _pot == null and _heap() == null:                     # the first of a handful
		_new = f.cook.kitchen.new_id()
		_d.took("rib")
		_d.tell(_dish, "rib", [_new, _w.seed])
		_p = 1.0
		return
	var lies := _dish.next_one("rib", f.cook.facing())
	_packs(dt, drag, _w, lies, func(n: int) -> void:
		_d.took("rib")
		_d.tell_hand([n, "wrap", _w.pack(), lies]))


func _then() -> String:
	_laid = _d._t
	return "pack" if _new == 0 and _dish.has("rib") and (_pot == null or _d.takes_more(_pot)) and (_pot or _heap() and _heap().wraps.size() < Rolls.MOST) else ""


func _goes_on() -> bool:
	return true


## it has nothing to do here, so it hangs at your side
func left(_dt: float) -> Variant:
	return null


func undo() -> void:
	if _d.carry.has(_me(), f.hand().number):
		_d.tell_hand([f.hand().number])
		_d.took("rib", -1)
	_step = ""
	_leave()


func grabs() -> Item:
	return _gathers(_new)


func stands() -> Variant:
	return _stand if _stand.distance_to(f.cook.place) < 0.9 else null


## from the dish to the pot and back
func _over_the_pot() -> float:
	return smoothstep(0.20, 0.45, _p) * (1.0 - smoothstep(0.66, 0.88, _p)) if _step and is_instance_valid(_pot) else 0.0


func work_at() -> Vector3:
	return _dish.global_position.lerp(_pot.global_position if is_instance_valid(_pot) else _dish.global_position, 0.45 * _over_the_pot()) + Vector3.UP * 0.03


func elbows() -> float:
	return 1.0


func near() -> float:
	return 0.34


## down on a knee: one wants to see it from near
func low() -> float:
	return 0.10
