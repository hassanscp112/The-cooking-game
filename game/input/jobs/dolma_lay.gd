extends HandJob
## Vine leaves: press on the empty board (or on the dish with the leaves) and swipe. Your hand fetches a stack by itself and the leaves
## fall one beside the other wherever it passes, like cards. A short click does the whole row.

const FETCH := 0.26              # seconds to the dish

var _on: RollBoard
var _d: DolmaStation
var _dish: Item
var _t := 0.0
var _row := RowSwipe.new()
var _x := 0.0
var _got := false


func title() -> String:
	return "lay"


func fits(held: Item, hit: Dictionary) -> Item:
	if held != null or hit.is_empty() or not hit.collider is Item:
		return null
	_d = DolmaStation.at(f.cook.kitchen)
	if _d == null:
		return null
	var b := hit.collider as RollBoard
	if b == null and hit.collider.kind == "leaf_dish":
		for it in f.cook.kitchen.items:
			if it is RollBoard and it.global_position.distance_to(hit.collider.global_position) < 0.9:
				b = it
	if b == null or b.holders or b.busy(f.cook.peer) or b.global_basis.y.y < 0.95:
		return null
	if hit.collider == b:                                    # a free place on it
		var q := b.global_transform.affine_inverse() * (hit.position as Vector3)
		if b.wraps[RollBoard.slot_at(q.x)] != null or b.goal > 0.02:
			return null
	elif b.leaves() == RollBoard.MANY or b.goal > 0.02:
		return null
	_dish = _d.leaves_for(b)
	if _dish == null or not f.cook.kitchen.riders(b).is_empty():
		return null
	return b


func help() -> Item:
	return null


func begin(on: Item, _at: Vector3) -> void:
	_on = on as RollBoard
	_t = 0.0
	_got = false
	_row.start(RollBoard.STEP * 4.0 + 0.10, 1.35)


## seen from the cook, is the board's right side at the right?
func _side() -> float:
	return 1.0 if _on.global_basis.x.dot(f.cook.facing().x) > 0.0 else -1.0


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	_row.drag(drag.x)
	var see := f.cook.facing()
	var h := f.hand()
	h.mood = "press"
	h.push = 0.0
	if _t < FETCH:
		var p := _dish.global_position + Vector3.UP * (0.075 - 0.02 * smoothstep(0.0, FETCH, _t))
		return Transform3D(see * Basis(Vector3.RIGHT, -0.35), p + see * Vector3(0, 0, 0.055))
	if not _got:
		_got = true
		_on.hand_leaves = RollBoard.MANY - _on.leaves()
		Sfx.play("leaf", _dish.global_position, 0.7)
		if _row.way == 0.0:                                  # from the dish across the board
			_row.way = -signf((_dish.global_position - _on.global_position).dot(see.x))
		_x = h.aim.origin.dot(see.x) - _on.global_position.dot(see.x)
	if _t > FETCH + 0.05:
		_row.step(dt)
	var go := _row.place()
	var hand := Transform3D(see * Basis(Vector3.BACK, clampf(-_row.v * 0.22, -0.3, 0.3)) * Basis(Vector3.RIGHT, -0.10), _on.global_position + see.x * go + see.z * 0.055 + Vector3.UP * (RollBoard.TOP + 0.085))
	_on.hand_at = _on.global_transform.affine_inverse() * (h.aim * Transform3D(Basis(), Vector3(0, -0.036, -0.02)))
	_on.hand_at.basis = _on.hand_at.basis.orthonormalized()
	var now := (h.aim.origin - _on.global_position).dot(see.x)
	if absf(now - go) < 0.16:
		for i in RollBoard.MANY:
			var there := RollBoard.slot(i).x * _side()
			if _on.wraps[i] == null and _on.hand_leaves > 0 and minf(_x, now) - 0.02 <= there and there <= maxf(_x, now) + 0.02 and _row.at > 0.02:
				_on.hand_leaves -= 1
				_d.tell(_on, "lay", [i, float(randi() % 2) + randf() * 0.98, _on.hand_at * Transform3D(Basis(), Vector3(0, 0, 0.05))])
				Sfx.buzz(8)
		_x = now
	return hand


func work_at() -> Vector3:
	return _on.global_position + f.cook.facing().z * -0.03


func near() -> float:
	return 0.44


func end(moved: float, seconds: float) -> void:
	if not _row.let_go(moved < 0.04 and seconds < 0.30):
		_done()


func _done() -> void:
	_on.hand_leaves = 0
	_on.shown_changes()
	f.hand().mood = "rest"


func busy() -> bool:
	if not _row.auto:
		return false
	if _t > FETCH + 0.9 or _got and (_on.hand_leaves == 0 or _row.over() and _t > FETCH + 0.3):
		_done()
		return false
	return true
