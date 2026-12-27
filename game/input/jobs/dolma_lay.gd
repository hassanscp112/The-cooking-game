extends HandJob
## Vine leaves: press on the empty board (or on the dish with the leaves) and swipe. Your hand fetches a stack by itself and the leaves
## fall one beside the other wherever it passes, like cards. A short click does the whole row. Pressed on the boiled onions in the basket it
## is an onion that you squeeze, and its shells slide out; pressed on the vegetables there they are set down in a row.
## A boiled onion in your own hand does the same: press with it on the board. One that isn't soft yet cracks.

const FETCH := 0.26              # seconds to the dish

var _on: RollBoard
var _d: DolmaStation
var _dish: Item
var _t := 0.0
var _row := RowSwipe.new()
var _x := 0.0
var _got := false
var _what := "leaf"
var _soft := 1.0                 # an onion of one's own: how far it is boiled
var _own: Item
var _mix := 0


func title() -> String:
	return "lay"


func motion() -> String:
	return "side"


func spare(held: Item) -> bool:
	return held is Rolls and (held as Rolls).wraps.size() < Rolls.MOST


func fits(held: Item, hit: Dictionary) -> Item:
	if hit.is_empty() or not hit.collider is Item:
		return null
	_own = null
	if held != null:
		if not held is Food or held.kind != "onion" or not hit.collider is RollBoard or Morsels.at(f.cook.kitchen) == null:
			return null
		_own = held
		_soft = Morsels.at(f.cook.kitchen).of(held).done
	_d = DolmaStation.at(f.cook.kitchen)
	if _d == null:
		return null
	var b := hit.collider as RollBoard
	var from: String = hit.collider.gives(hit.position) if hit.collider is DolmaThing and b == null and hit.collider.has_method("gives") else ""
	if b == null and from != "" and from != "rib" and hit.collider.holders.is_empty():
		for it in f.cook.kitchen.items:
			if it is RollBoard and it.global_position.distance_to(hit.collider.global_position) < 0.9:
				b = it
	if b == null or b.holders or b.busy(f.cook.peer) or b.global_basis.y.y < 0.95:
		return null
	_what = "onion" if _own else from if from != "" else "cup" if b.group() == "cup" else "leaf"
	if b.group() != "" and (b.group() == "cup") != (_what == "cup"):         # rolls and vegetables are two kinds of work
		return null
	if hit.collider == b:                                    # a free place on it
		var q := b.global_transform.affine_inverse() * (hit.position as Vector3)
		if b.wraps[RollBoard.slot_at(q.x)] != null or b.goal > 0.02:
			return null
	elif b.leaves() == RollBoard.MANY or b.goal > 0.02:
		return null
	_dish = _own if _own else hit.collider if from != "" else _d.leaves_for(b, "leaf_dish" if _what == "leaf" else "veg_basket")
	if _dish == null or not f.cook.kitchen.riders(b).is_empty():
		return null
	return b


func help() -> Item:
	return null


func begin(on: Item, _at: Vector3) -> void:
	_on = on as RollBoard
	_t = FETCH if _own else 0.0
	_got = false
	_mix = randi() % 4
	_row.start(RollBoard.STEP * 4.0 + 0.10, 1.35)


## seen from the cook, is the board's right side at the right?
func _side() -> float:
	return 1.0 if _on.global_basis.x.dot(f.cook.facing().x) > 0.0 else -1.0


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	_row.drag(drag.x)
	var see := f.cook.facing()
	var h := f.hand()
	h.mood = "press" if _what == "leaf" else "squeeze"
	h.push = 0.0 if _what == "leaf" else 0.5
	if _t < FETCH:
		var p := _dish.global_position + Vector3.UP * (0.075 - 0.02 * smoothstep(0.0, FETCH, _t))
		return Transform3D(see * Basis(Vector3.RIGHT, -0.35), p + see * Vector3(0, 0, 0.055))
	if not _got:
		_got = true
		_on.hand_kind = _what
		_on.hand_leaves = RollBoard.MANY - _on.leaves()
		Sfx.play({leaf = "leaf", onion = "squish", cup = "wicker"}[_what], _dish.global_position, 0.7 if _what == "leaf" else 0.45)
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
				var k: String = _what if _what != "cup" else Wrap.CUPS[(i + _mix) % 4]           # never the same twice side by side
				_d.tell(_on, "lay", [i, Wrap.new_seed(k), _on.hand_at * Transform3D(Basis(), Vector3(0, 0, 0.05 if _what == "leaf" else 0.02)), k])
				if _own and _soft < 0.55:
					_d.tell(_on, "crack", [i, lerpf(0.8, 0.3, clampf(_soft / 0.55, 0.0, 1.0))])
				Sfx.buzz(8)
		_x = now
	return hand


func work_at() -> Vector3:
	return _on.global_position + f.cook.facing().z * -0.03


func near() -> float:
	return 0.40


## down on a knee: one wants to see it from near
func low() -> float:
	return 0.36


func end(moved: float, seconds: float) -> void:
	if not _row.let_go(moved < 0.04 and seconds < 0.30):
		_done()


func _done() -> void:
	_on.hand_leaves = 0
	_on.shown_changes()
	f.hand().mood = "rest"
	f.hand().push = 0.0
	if _own and is_instance_valid(_own) and _on.leaves() > 0:            # nothing is left of it
		f.cook.kitchen.vanish.call_deferred(_own)


func busy() -> bool:
	if not _row.auto:
		return false
	if _t > FETCH + 0.9 or _got and (_on.hand_leaves == 0 or _row.over() and _t > FETCH + 0.3):
		_done()
		return false
	return true
