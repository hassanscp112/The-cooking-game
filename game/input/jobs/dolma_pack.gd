extends DolmaByHand
## A handful of dolma goes into a pot: press over it, and your free hand takes one after the other from the heap in the other one and lays it
## beside the last. A click is one, a movement leads it to where you want it, and as long as you hold still it goes on with the next.

var _on: Item
var _w: Wrap


func _long(_what: String) -> float:
	return 0.90


func title() -> String:
	return "pack"


func motion() -> String:
	return "hold"


func spare(held: Item) -> bool:
	return held is Rolls


func fits(held: Item, hit: Dictionary) -> Item:
	if held != null or hit.is_empty():
		return null
	var with: Item = f.other().held if f.hand().held == null else f.hand().held
	if not with is Rolls or (with as Rolls).wraps.is_empty():
		return null
	_d = DolmaStation.at(f.cook.kitchen)
	var v: Item = hit.collider if hit.collider is Item and hit.collider.is_vessel() else f.cook.kitchen.vessel_at(hit.position, with)
	if _d == null or v == null or not v.card.get("packs", false) or v.holders or not _d.takes_more(v):
		return null
	_ahead = "pack"
	return v


func begin(on: Item, _at: Vector3) -> void:
	_on = on
	_pot = on
	_on_with_it("pack")


func lost() -> bool:
	if is_instance_valid(_on) and not _on.holders and (_heap() or _d.carry.has(_me(), f.hand().number)):
		return false
	undo()
	return true


func help() -> Item:
	return _on


func _starts(_what: String) -> void:
	_looked = 0.0
	_w = _heap().wraps[-1] if _heap() and _heap().wraps else null
	if _w == null:
		_step = ""


func _work(dt: float, drag: Vector2) -> void:
	var heap := _heap()
	var lies := heap.global_transform * heap.top_one() if heap and heap.wraps and _did == 0 else _from[0]
	_packs(dt, drag, _w, lies, func(n: int) -> void:
		_d.tell(heap, "one", [n])
		if heap.wraps.is_empty():
			f.cook.kitchen.vanish.call_deferred(heap))


func _then() -> String:
	return "pack" if is_instance_valid(_heap()) and _heap().wraps and _d.takes_more(_on) else ""


func _goes_on() -> bool:
	return true


func undo() -> void:
	var w := _d.carry.wrap(_me(), f.hand().number)
	if w:
		if _heap() and _heap().wraps.size() < Rolls.MOST:
			_d.tell(_heap(), "more", [f.hand().number])
		else:
			_d.tell_hand([f.hand().number])
	_step = ""
	_leave()


func work_at() -> Vector3:
	return _on.global_position + Vector3.UP * 0.10 if is_instance_valid(_on) else f._spot


func elbows() -> float:
	return 1.0


func near() -> float:
	return 0.30


## down on a knee: one wants to see it from near
func low() -> float:
	return 0.10
