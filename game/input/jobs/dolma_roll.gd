extends HandJob
## What to do with leaves on the board: a swipe to the side lays filling along the row, slowly a thick finger of it, quickly a thin one.
## Pushing away from you rolls all of them up, as far as you push; further and they get firm. A short click does what comes next.
## Vegetables are filled the same way; the push puts their caps on and presses the filling down.

const FETCH := 0.30              # seconds into the bowl and out again
const RATE := 185.0              # millilitres a second fall out of the hand
const HAND := 330.0              # and so many fit into it
const CLICK := 0.60              # metres a second, if it goes by itself
const FIRM := 0.22               # how firm a click rolls
const PUSH := 4.8                # a push as high as the picture is so many times round

enum { WAIT, FILL, ROLL }

var _on: RollBoard
var _d: DolmaStation
var _bowl: Item
var _state := WAIT
var _next := FILL
var _t := 0.0
var _row := RowSwipe.new()
var _auto := false
var _has := {}                   # the handful
var _left := 0.0                 # millilitres of it that are left
var _slot := -1
var _due := 0.0                  # what the leaf under the hand gets and nobody has been told yet
var _pull := Vector2.ZERO        # how the press began
var _s := 0.0                    # how far it is rolled, and how far it should be
var _want := 0.0
var _tell := 0.0
var _creak := 0.0
var _r := Transform3D()
var _l := Transform3D()


func title() -> String:
	return "fill" if _next != ROLL else "close" if _on and _on.group() == "cup" else "roll"


func motion() -> String:
	return "side" if _next != ROLL else "up"


func spare(held: Item) -> bool:
	return held is Rolls and (held as Rolls).wraps.size() < Rolls.MOST


func fits(held: Item, hit: Dictionary) -> Item:
	if held != null or hit.is_empty() or not hit.collider is RollBoard:
		return null
	_d = DolmaStation.at(f.cook.kitchen)
	var b: RollBoard = hit.collider
	if _d == null or b.holders or b.busy(f.cook.peer) or b.leaves() == 0 or b.shut() > 0 or b.global_basis.y.y < 0.95 or not f.cook.kitchen.riders(b).is_empty():
		return null
	_bowl = _d.filling_for(b)
	var q := b.global_transform.affine_inverse() * (hit.position as Vector3)
	var under: Wrap = b.wraps[RollBoard.slot_at(q.x)]
	_next = ROLL if b.filled() > 0 and (b.goal > 0.02 or b.filled() == b.leaves() or under and under.ml() > 0.0 or _bowl == null) else FILL
	if _next == FILL and _bowl == null:
		return null
	_on = b
	return b


func begin(on: Item, _at: Vector3) -> void:
	_on = on as RollBoard
	_t = 0.0
	_auto = false
	_has = {}
	_left = 0.0
	_slot = -1
	_due = 0.0
	_pull = Vector2.ZERO
	_s = _on.goal
	_want = _s
	_tell = 0.0
	_state = FILL if _next == FILL else WAIT
	_row.start(RollBoard.STEP * 4.0 + 0.14, 0.95)


func _side() -> float:
	return 1.0 if _on.global_basis.x.dot(f.cook.facing().x) > 0.0 else -1.0


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	if _state == WAIT:                                       # filled leaves: away from you rolls them, to the side is one more layer
		_pull += drag
		if absf(_pull.y) > 0.012 and absf(_pull.y) >= absf(_pull.x):
			_state = ROLL
			_t = 0.0
			drag = _pull
		elif absf(_pull.x) > 0.04 and _on.goal < 0.05 and _bowl:
			_state = FILL
			_t = 0.0
			drag = _pull
	return _fill(dt, drag) if _state == FILL else _roll(dt, drag)


# ---------------------------------------------------------------- filling

func _fill(dt: float, drag: Vector2) -> Transform3D:
	var see := f.cook.facing()
	var h := f.hand()
	_row.drag(drag.x)
	h.mood = "squeeze"
	if _t < FETCH:
		h.push = smoothstep(FETCH * 0.4, FETCH, _t)
		var g := Grains.at(f.cook.kitchen)
		var l := g.lot(_bowl) if g else null
		var top := _bowl.global_position.y + (l.heap.high_at(0, 0) if l else 0.03)
		return Transform3D(see * Basis(Vector3.RIGHT, -0.75), Vector3(_bowl.global_position.x, top + 0.055, _bowl.global_position.z) + see.z * 0.05)
	h.push = 0.55
	if _has.is_empty():
		var g := Grains.at(f.cook.kitchen)
		_has = g.grab(_bowl, HAND if _on.group() != "cup" else HAND * 1.35, Vector2.ZERO, 0.055)
		if _has.is_empty():
			_has = {ml = 0.0, parts = {}}
		_left = _has.ml
		Sfx.play("grain_mix", _bowl.global_position, 0.7)
		Sfx.buzz(10)
		if _has.ml > 0.0:
			_on.view.dress(_has)
		if _row.way == 0.0:
			_row.way = -signf((_bowl.global_position - _on.global_position).dot(see.x))
	if _t > FETCH + 0.10:
		_row.step(dt)
	var go := _row.place()
	var goal := Transform3D(see * Basis(Vector3.BACK, clampf(-_row.v * 0.3, -0.3, 0.3)) * Basis(Vector3.RIGHT, -0.55), _on.global_position + see.x * go + (see.z * (RollBoard.STALK - 0.045 + 0.055) if _on.group() != "cup" else _on.global_basis.z * RollBoard.ROW + see.z * 0.055) + Vector3.UP * (RollBoard.TOP + 0.092 + _on.tall()))
	var at := (h.aim.origin - _on.global_position).dot(see.x) * _side()
	var slot := RollBoard.slot_at(at)
	if absf(at - RollBoard.slot(slot).x) > RollBoard.STEP * 0.5 or absf(at - go * _side()) > 0.14 or _on.wraps[slot] == null:
		slot = -1
	if slot != _slot:
		_give()
		_slot = slot
	if slot >= 0 and _left > 0.0 and _row.at > 0.01:
		var w: Wrap = _on.wraps[slot]
		var out := minf(RATE * dt * (0.52 if w.kind == "onion" else 1.0 if w.rolled() else float(Wrap.BODY[w.kind][1]) / 32.0), _left)     # at a good pace a vegetable gets just full
		_left -= out
		_due += out
		_on._shown[slot] = clampf((_on.wraps[slot].ml() + _due) / 90.0, 0.0, 1.0)
		_on.pours(slot, _due, _has)
		_creak -= dt
		if _creak < 0.0:
			_creak = 0.13
			Sfx.play("grain_mix", h.aim.origin, 0.30, 1.15)
	_on.hand_ml = _left
	_on.hand_at = _on.global_transform.affine_inverse() * (h.aim * Transform3D(Basis(), Vector3(0, -0.050, 0.0)))
	_on.hand_at.basis = _on.hand_at.basis.orthonormalized()
	return goal


## what fell onto this leaf, told to everybody
func _give() -> void:
	if _slot >= 0 and _due > 0.5 and _has.ml > 0.0:
		var p := {}
		for k: String in _has.parts:
			p[k] = _has.parts[k] * _due / _has.ml
		_d.tell(_on, "fill", [_slot, p, _due])
		Sfx.buzz(6)
	_due = 0.0


func _end_fill() -> void:
	_give()
	_on.hand_ml = 0.0
	_on.shown_changes()
	if _left > 1.0 and is_instance_valid(_bowl) and _has.ml > 0.0:       # what is left goes back into the bowl
		var g := Grains.at(f.cook.kitchen)
		var part: float = _left / _has.ml
		var back := _has.duplicate(true)
		for k: String in back.parts:
			back.parts[k] *= part
		for k: String in ["ml", "drunk", "oil"]:
			back[k] = back.get(k, 0.0) * part
		g.give(_bowl, back, Vector2.ZERO, 0.05)
	_left = 0.0
	f.hand().push = 0.0
	f.hand().mood = "rest"


# ---------------------------------------------------------------- rolling

func _roll(dt: float, drag: Vector2) -> Transform3D:
	var see := f.cook.facing()
	var h := f.hand()
	var ahead := 1.0 if _on.global_basis.z.dot(see.z) > 0.0 else -1.0
	if _state == ROLL:
		if not _auto:
			_want = clampf(_want - drag.y * ahead * (PUSH if _want < 1.0 else PUSH * 0.5), 0.0, 1.4)
		if _t > 0.16:                                        # the hands have to be there first
			_s = move_toward(_s, _want, dt * (1.15 if _auto else 1.7))         # slow enough to see the leaf close round it
		if absf(_s - _on.goal) > 0.002:
			_creak += absf(_s - _on.goal)
			if _creak > 0.30:
				_creak = 0.0
				Sfx.play("roll", _on.global_position, 0.6)
				Sfx.buzz(8)
			_tell -= dt
			_on.goal = _s
			_on.worked = 0.0
			_on.worker = f.cook.peer
			if _tell <= 0.0:
				_tell = 0.09
				_d.tell(_on, "roll", [_s])
	h.mood = "press"
	h.push = 0.35 + 0.5 * clampf(_s - 0.9, 0.0, 0.5)
	var top := RollBoard.TOP + _on.thick()
	var lean := see * Basis(Vector3.RIGHT, -0.12)
	var row := _on.global_position + _on.global_basis.z * (_on.front() + 0.004) + see.z * (0.068 + 0.045 * (1.0 - smoothstep(0.0, 0.35, _s))) + Vector3.UP * (top * 0.6 + 0.026)
	_r = Transform3D(lean * Basis(Vector3.UP, 0.10), row + see.x * 0.130)
	_l = Transform3D(lean * Basis(Vector3.UP, -0.10), row - see.x * 0.130)
	if f.second():                                           # the other one is full: this one does it from the middle, going to and fro a little
		_r.origin = row + see.x * 0.05 * sin(_s * 5.0)
	return _r


func left(_dt: float) -> Variant:
	if _state == FILL:
		return null
	var o := f.other()
	o.reach_to = null
	o.mood = "press"
	o.push = f.hand().push
	return [_l, maxf(0.02, 0.24 - _t)]


func work_at() -> Vector3:
	return _on.global_position + f.cook.facing().z * -0.03


func near() -> float:
	return 0.40


## down on a knee: one wants to see it from near
func low() -> float:
	return 0.40


func end(moved: float, seconds: float) -> void:
	var click := moved < 0.04 and seconds < 0.30
	match _state:
		FILL:
			_auto = _row.let_go(click)
			if click:
				_row.fastest = CLICK if _on.group() != "cup" else 0.80
			if not _auto:
				_end_fill()
		WAIT:
			if click:
				_state = ROLL
				_t = 0.0
				_auto = true
				_want = 1.0 + FIRM
		ROLL:
			_auto = _want > 0.45                             # a good push finishes it, no firmer than one pushed
			if _auto:
				_want = maxf(_want, 1.0)
			else:
				_d.tell(_on, "roll", [_s])
				f.hand().push = 0.0


func busy() -> bool:
	if not _auto:
		return false
	if _state == FILL:
		if _t < FETCH + 1.4 and not (_row.over() and _t > FETCH + 0.3):
			return true
		_end_fill()
		return false
	if _s < _want - 0.001:
		return true
	_finish()
	return false


## the row is done, and it is in your hand: nobody has to pick it up
func _finish() -> void:
	f.hand().push = 0.0
	f.hand().mood = "rest"
	var has := f.other().held as Rolls
	if has and has.wraps.size() + _on.filled() <= Rolls.MOST:
		_d.tell(_on, "done", [has.id, clampf(_s - 1.0, 0.0, 0.4)])
		return
	var id := f.cook.kitchen.new_id()
	_d.tell(_on, "done", [id, clampf(_s - 1.0, 0.0, 0.4)])
	var it := f.cook.kitchen.thing(id)
	if it:
		it.set_boss(f.cook.kitchen.me())
		f._start_take.call_deferred(it)
