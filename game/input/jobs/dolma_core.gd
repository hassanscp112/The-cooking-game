extends HandJob
## Vegetables that stand on the board: a swipe along the row takes the corer from the board's edge and opens one after the other. It goes in,
## turns round and comes out with the inside, and the cap flies off. A short click does the whole row.

const FETCH := 0.24              # seconds to the corer
const OVER := 0.050              # so high it goes from one to the next, over their tops
const DEEP := 0.045              # and so deep into them

var _on: RollBoard
var _d: DolmaStation
var _t := 0.0
var _row := RowSwipe.new()
var _x := 0.0
var _got := false
var _spin := 0.0
var _in := 0.0                   # how far it is in one of them


func title() -> String:
	return "core"


func motion() -> String:
	return "side"


func spare(held: Item) -> bool:
	return held is Rolls and (held as Rolls).wraps.size() < Rolls.MOST


func fits(held: Item, hit: Dictionary) -> Item:
	if held != null or hit.is_empty() or not hit.collider is RollBoard:
		return null
	_d = DolmaStation.at(f.cook.kitchen)
	var b: RollBoard = hit.collider
	if _d == null or b.holders or b.busy(f.cook.peer) or b.shut() == 0 or b.global_basis.y.y < 0.95:
		return null
	if b.leaves() < RollBoard.MANY:                          # there is still room where you look: another one goes there first
		var q := b.global_transform.affine_inverse() * (hit.position as Vector3)
		if b.wraps[RollBoard.slot_at(q.x)] == null:
			return null
	return b


func begin(on: Item, _at: Vector3) -> void:
	_on = on as RollBoard
	_t = 0.0
	_got = false
	_spin = 0.0
	_row.start(RollBoard.STEP * 4.0 + 0.10, 0.72)


func _side() -> float:
	return 1.0 if _on.global_basis.x.dot(f.cook.facing().x) > 0.0 else -1.0


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	_row.drag(drag.x)
	var see := f.cook.facing()
	var h := f.hand()
	h.mood = "fist"
	h.push = 0.0
	if _t < FETCH:
		var p := _on.global_transform * (RollBoard.CORER + Vector3(-0.045, RollBoard.TOP, 0))
		return Transform3D(see * Basis(Vector3.RIGHT, -0.35), p + Vector3.UP * 0.030 + see.z * 0.035)
	if not _got:
		_got = true
		_on.corer_out = true
		Sfx.play("wood", _on.global_transform * RollBoard.CORER, 0.25, 1.4)
		if _row.way == 0.0:                                  # from where the corer lies across the row
			_row.way = -signf((_on.global_basis * RollBoard.CORER).dot(see.x))
		_x = -INF
	if _t > FETCH + 0.10:
		_row.fastest = lerpf(1.7, 0.36, _in)                 # quickly from one to the next, and a moment in each
		_row.step(dt)
	var go := _row.place()
	var near := INF
	for i in RollBoard.MANY:                                 # it dips into each of them
		var w: Wrap = _on.wraps[i]
		if w and w.cup():
			near = minf(near, absf(go - RollBoard.slot(i).x * _side()))
	var in_ := 1.0 - smoothstep(0.022, 0.060, near)
	_in = in_
	_spin += dt * (3.0 + 22.0 * in_)
	var y := RollBoard.TOP + _on.tall() + lerpf(OVER, -DEEP, in_) + 0.080
	var at := _on.global_position + _on.global_basis.z * RollBoard.ROW + see.x * go + Vector3.UP * y
	# the corer hangs under the fist, its blade down
	_on.corer_at = _on.global_transform.affine_inverse() * Transform3D(Basis(Vector3.UP, _spin) * Basis(Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)), h.aim * Vector3(0, -0.012, -0.030))
	_on.shown_changes()
	var now := go * _side()
	for i in RollBoard.MANY:
		var w: Wrap = _on.wraps[i]
		if w and w.cup() and w.open < 0.5 and in_ > 0.6 and absf(now - RollBoard.slot(i).x) < 0.03 and (_row.way == 0.0 or signf(now - RollBoard.slot(i).x) == signf(_row.way * _side())):      # on its way out
			_d.tell(_on, "core", [i])
			Sfx.buzz(14)
	_x = now
	return Transform3D(see * Basis(Vector3.UP, sin(_spin) * 0.25 * in_) * Basis(Vector3.RIGHT, -0.15), at + see.z * 0.030 + Vector3.UP * 0.012)


func work_at() -> Vector3:
	return _on.global_position + Vector3.UP * 0.05


func near() -> float:
	return 0.42


## as low over the board as for everything else there
func low() -> float:
	return 0.36


func end(moved: float, seconds: float) -> void:
	if not _row.let_go(moved < 0.04 and seconds < 0.30):
		_done()


func _done() -> void:
	_on.corer_out = false
	_on.shown_changes()
	f.hand().mood = "rest"


func busy() -> bool:
	if not _row.auto:
		return false
	if _t > FETCH + 2.4 or _row.over() and _t > FETCH + 0.3:
		_done()
		return false
	return true
