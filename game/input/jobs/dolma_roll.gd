extends HandJob
## What to do with leaves on the board: a swipe to the side lays filling along the row, slowly a thick finger of it, quickly a thin one.
## Pushing away from you rolls them, one after the other from left to right: a short push is one leaf, a long one goes on with the next and the
## next. A short click does what comes next, for the whole row. Vegetables are filled the same way; the push puts their caps on, one by one.

const FETCH := 0.30              # seconds into the bowl and out again
const RATE := 185.0              # millilitres a second fall out of the hand
const HAND := 330.0              # and so many fit into it
const CLICK := 0.60              # metres a second, if it goes by itself
const FIRM := 0.20               # so firm each one gets when it is rolled to its end
const PUSH := 8.5                # a push as high as the picture is so many leaves
const HOP := 0.15                # seconds from one to the next
const PACE := 1.30               # leaves a second for the first one, slow enough to see it close; with every one the hands get quicker
const QUICKER := 0.36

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
var _todo: Array[int] = []       # the leaves that wait to be rolled when the press began
var _pos := 0.0                  # how many of them are done, and how many should be
var _want := 0.0
var _hop := 9.0                  # seconds since the hands left the last one
var _last := -1                  # and which it was
var _done := 0.0                 # seconds since the whole row is closed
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
	_next = ROLL if b.filled() > 0 and (b.begun() or b.filled() == b.leaves() or under and under.ml() > 0.0 or _bowl == null) else FILL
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
	_todo = _on.loose(_side())
	_pos = clampf(_on.goal[_todo[0]] / (1.0 + FIRM), 0.0, 0.95) if _todo else 0.0
	_want = _pos
	_hop = 9.0
	_last = -1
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
		elif absf(_pull.x) > 0.04 and not _on.begun() and _bowl:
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
	var h := f.hand()
	var ahead := 1.0 if _on.global_basis.z.dot(f.cook.facing().z) > 0.0 else -1.0
	_hop += dt
	_done = _done + dt if _state == ROLL and _pos >= _todo.size() - 0.001 else 0.0
	if _state == ROLL:
		if not _auto:
			_want = clampf(_want - drag.y * ahead * PUSH, _pos, _todo.size())
		if _t > 0.16 and _hop > HOP and _pos < _todo.size():                    # the hands have to be there first
			var k := int(_pos)
			var i := _todo[k]
			var quick := PACE + QUICKER * k
			if not _auto and _want < k + 1.0:                # this one goes as fast as you push it
				quick = 3.0
			_pos = minf(move_toward(_pos, _want, dt * quick), k + 1.0)
			var s := (_pos - k) * (1.0 + FIRM)
			if absf(s - _on.goal[i]) > 0.002:
				_creak += absf(s - _on.goal[i])
				if _creak > 0.30:
					_creak = 0.0
					Sfx.play("roll", _on.global_transform * RollBoard.slot(i), 0.5)
					Sfx.buzz(6)
				_tell -= dt
				_on.worked = 0.0
				_on.worker = f.cook.peer
				if _pos >= k + 1.0:                          # closed: on to the next one
					_d.tell(_on, "roll", [i, 1.0 + FIRM])
					_tell = 0.0
					_last = i
					_hop = 0.0 if k + 1 < _todo.size() else 9.0
					Sfx.buzz(12)
				else:
					_on.goal[i] = s
					if _tell <= 0.0:
						_tell = 0.09
						_d.tell(_on, "roll", [i, s])
	h.mood = "press"
	var now := _todo[mini(int(_pos), _todo.size() - 1)] if _todo else 2
	h.push = 0.35 + 0.5 * clampf(_on.goal[now] - 0.9, 0.0, 0.5)
	var at := _at(now)
	if _hop < HOP:                                           # over what is done to the next one
		var e := smoothstep(0.0, HOP, _hop)
		at = _at(_last).lerp(at, e) + Vector3.UP * 0.028 * sin(PI * e)
	var see := f.cook.facing()
	var lean := see * Basis(Vector3.RIGHT, -0.12)
	_r = Transform3D(lean * Basis(Vector3.UP, TURNED), at + see.x * BESIDE)
	_l = Transform3D(lean * Basis(Vector3.UP, -TURNED), at - see.x * BESIDE)
	if f.second():                                           # the other one is full: this one does it alone
		_r = Transform3D(lean * Basis(Vector3.UP, TURNED), at + see.x * 0.070)
	return _r


const BESIDE := 0.110            # a hand at each end of it, so far from its middle: between them one sees it close
const TURNED := 0.80             # and so far turned towards each other


## behind this one, where the hands push it
func _at(i: int) -> Vector3:
	var see := f.cook.facing()
	return _on.global_position + _on.global_basis.x * RollBoard.slot(i).x + _on.global_basis.z * (_on.front(i) + 0.004) + see.z * (0.068 + 0.045 * (1.0 - smoothstep(0.0, 0.35, _on.goal[i]))) \
			+ Vector3.UP * ((RollBoard.TOP + _on.thick(i)) * 0.6 + 0.026)


func left(_dt: float) -> Variant:
	if _state == FILL:
		return null
	var o := f.other()
	o.reach_to = null
	o.mood = "press"
	o.push = f.hand().push
	return [_l, maxf(0.02, 0.24 - _t)]


func work_at() -> Vector3:
	var at := _on.global_position + f.cook.facing().z * -0.03
	if _state == ROLL and _pos < _todo.size():               # your eyes go along with the one in your hands
		at += _on.global_basis.x * RollBoard.slot(_todo[int(_pos)]).x * 0.28
	return at


func near() -> float:
	return 0.33 if _state == ROLL and _pos < _todo.size() else 0.40


## down on a knee: one wants to see it from near
func low() -> float:
	return 0.46 if _state == ROLL and _pos < _todo.size() else 0.40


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
				_want = _todo.size()
		ROLL:
			if _want - floorf(_want) > 0.30:                 # more than begun: the hands finish it
				_want = ceilf(_want)
			_auto = _pos < _want - 0.001 or _pos >= _todo.size()
			if not _auto:
				f.hand().push = 0.0
				f.hand().mood = "rest"


func busy() -> bool:
	if not _auto:
		return false
	if _state == FILL:
		if _t < FETCH + 1.4 and not (_row.over() and _t > FETCH + 0.3):
			return true
		_end_fill()
		return false
	if _pos < _want - 0.001:
		return true
	if _pos >= _todo.size() - 0.001 and _done < 0.22:        # one look over the row before you take it
		return true
	if _pos >= _todo.size() - 0.001:
		_finish()
	else:                                                    # some are still open: they wait for the next push
		f.hand().push = 0.0
		f.hand().mood = "rest"
	return false


## the row is done, and it is in your hand: nobody has to pick it up
func _finish() -> void:
	f.hand().push = 0.0
	f.hand().mood = "rest"
	var has := f.other().held as Rolls
	if has and has.wraps.size() + _on.filled() <= Rolls.MOST:
		_d.tell(_on, "done", [has.id])
		return
	var id := f.cook.kitchen.new_id()
	_d.tell(_on, "done", [id])
	var it := f.cook.kitchen.thing(id)
	if it:
		it.set_boss(f.cook.kitchen.me())
		f._start_take.call_deferred(it)
