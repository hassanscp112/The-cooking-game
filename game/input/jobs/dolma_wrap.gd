extends DolmaByHand
## Dolma as they are made at home, one after the other. Press on the board and a hand takes a leaf from the dish and smooths it down before you.
## Towards you: a pinch of filling. Away from you: fold in the sides and roll it up, further is firmer. To the pot: it goes snug beside the last
## one. The same for onion shells and vegetables from the basket, these get their inside cut out and their cap put back on. Without a pot
## beside the board the finished ones gather in your other hand. A boiled onion in your other hand gives its shells too, one that isn't soft
## yet cracks.

const LONG := {lay = 0.85, core = 1.60, fill = 0.88, roll = 1.15, close = 0.80, pack = 1.00}          # seconds, the first time
const PINCH := {leaf = 38.0, onion = 30.0}      # millilitres
const MORE := 1.9                # held still in the bowl: up to so many times as much
const SHELLS := 5                # an onion of one's own has

static var _last := "leaf"       # what you wrapped last
static var _mix := 0

var _on: RollBoard
var _i := 1                      # the place on it
var _what := "leaf"
var _dish: Item
var _bowl: Item
var _back_to := ""               # out of which dish the one in the hand is, as long as it isn't on the board
var _own: Item                   # a boiled onion in the other hand
var _peeled := {}                # onion -> shells it has given
var _w: Wrap                     # what it is about
var _h := 1                      # which hand fetches it: 0 the working one, 1 the other
var _has := {}                   # the pinch
var _add := 0.0
var _firm := 0.2
var _rolls := 0.0                # movement away from you, all of it
var _back := 0.0                 # and towards you
var _tell := 0.0
var _creak := 0.0
var _new := 0                    # the number of the thing that is in your hand afterwards
var _side := false               # you stand on the other side of the board
var _stand := Vector2.INF


func _long(what: String) -> float:
	return LONG[what]


# ---------------------------------------------------------------- what comes next

func spare(held: Item) -> bool:
	return held is Rolls and (held as Rolls).wraps.size() < Rolls.MOST or _soft(held) > 0.15


## how far an onion is boiled, 0 if it is none
func _soft(it: Item) -> float:
	var m := Morsels.at(f.cook.kitchen)
	return m.of(it).done if it is Food and it.kind == "onion" and m else 0.0


func fits(held: Item, hit: Dictionary) -> Item:
	if held != null or hit.is_empty() or not hit.collider is DolmaThing or hit.collider.holders:
		return null
	_d = DolmaStation.at(f.cook.kitchen)
	if _d == null:
		return null
	var b := hit.collider as RollBoard
	var from: String = "" if b else hit.collider.gives(hit.position)
	if from == "" and b == null or from == "rib":
		return null
	if b == null:
		b = _board_by(hit.collider)
	if b == null or b.holders or b.global_basis.y.y < 0.95 or not f.cook.kitchen.riders(b).is_empty():
		return null
	var with: Item = f.other().held if f.hand().held == null else f.hand().held
	_own = with if _soft(with) > 0.15 else null
	var x := (b.global_transform.affine_inverse() * (hit.position as Vector3)).x if hit.collider == b else 0.0
	var i := b.begun(x, _me()) if from == "" else -1
	_i = i if i >= 0 else b.open_place(x, _me())
	if _i < 0:
		return null
	_ahead = _next_for(b, _i)
	_what = "onion" if _own else from if from else _last
	_dish = _own if _own else hit.collider if from else _d.leaves_for(b, _what)
	if _dish == null and _ahead == "lay":                    # the leaves are gone, but there are still onions
		for other: String in ["leaf", "cup", "onion"]:
			if _dish == null:
				_what = other
				_dish = _d.leaves_for(b, other)
	_bowl = _d.filling_for(b)
	if _ahead == "lay" and _dish == null or _ahead == "fill" and _bowl == null:
		return null
	_pot = _d.pot_for(b.global_position)
	_on = b
	return b


func _board_by(dish: Item) -> RollBoard:
	for it in f.cook.kitchen.items:
		if it is RollBoard and it.global_position.distance_to(dish.global_position) < 0.9:
			return it
	return null


func _next_for(b: RollBoard, i: int) -> String:
	var w: Wrap = b.wraps[i]
	if w == null:
		return "lay"
	if w.cup() and w.open < 0.5:
		return "core"
	if w.ml() <= 0.0:
		return "fill"
	if b.goal[i] < 1.0:
		return "close" if w.cup() else "roll"
	return "pack"


func _then() -> String:
	if _new:
		return ""
	var next := _next_for(_on, _i)
	if next == "fill":
		_bowl = _d.filling_for(_on)
		if _bowl == null:
			return ""
	if next == "lay":
		_what = _last
		if _what == "onion" and f.other().held is Food:
			_own = f.other().held
		_dish = _own if is_instance_valid(_own) else _d.leaves_for(_on, _what)
		if _dish == null or _what == "onion" and _own == null and _dish.kind != "veg_basket":
			return ""
	if next == "pack":
		_pot = _d.pot_for(_on.global_position)
	return next


## nothing else is done on this board, and four swipes are one dolma: a finger needn't rest first
func glass() -> String:
	return "hand"


func motion() -> String:
	match title():
		"lay":
			return _way_to(_on.global_position, _dish.global_position) if _on and _dish else "side"
		"pack":
			return _way_to(_pot.global_position, _on.global_position) if _on and _pot else "side"
	return super.motion()


func begin(on: Item, _at: Vector3) -> void:
	_on = on as RollBoard
	_new = 0
	var q := _on.global_transform.affine_inverse() * Vector3(f.cook.place.x, _on.global_position.y, f.cook.place.y)
	_side = q.z < 0.0
	var way := -1.0 if _side else 1.0
	var x := (_i - 1) * RollBoard.STEP
	var stand := _on.global_transform * Vector3(clampf(q.x, x - 0.10, x + 0.10), 0, clampf(absf(q.z), 0.46, 0.60) * way)
	_stand = Vector2(stand.x, stand.z)
	_on_with_it(_ahead)


func stands() -> Variant:
	return _stand if _stand.distance_to(f.cook.place) < 0.8 else null


func lost() -> bool:
	if not is_instance_valid(_on) or _on.holders or _new == 0 and _step in ["fill", "core", "roll", "close"] and _on.wraps[_i] == null:
		undo()
		return true
	return false


func help() -> Item:
	match _step:
		"lay":
			return _dish if is_instance_valid(_dish) else null
		"fill":
			return _bowl if is_instance_valid(_bowl) else null
		"pack":
			return _pot if is_instance_valid(_pot) else null
	return null


func _starts(what: String) -> void:
	_looked = 0.0
	_w = _on.wraps[_i]
	_tell = 0.0
	if what != "lay":
		_d.tell(_on, "at", [_i])
	match what:
		"lay":
			_w = Wrap.new()
			_w.kind = _what
			if _what == "cup":
				_mix += 1
				_w.kind = Wrap.CUPS[(_mix * 3) % 4]
			_w.seed = Wrap.new_seed(_w.kind)
			_last = _what
			var there := (_dish.global_position - _on.global_position).dot(f.cook.facing().x)
			_h = 0 if f.other().held or there > 0.0 else 1       # the hand on that side, if it is free
		"fill":
			_has = {}
			_add = 0.0
		"roll":
			_rolls = 0.0
			_back = 0.0
			_firm = 0.20
		"pack":
			_h = 0


## from the place where the last one was laid down only the way back to the leaves begins the next
func _between(what: String, pull: Vector2) -> float:
	if what == "lay" and is_instance_valid(_dish) and is_instance_valid(_on):
		return pull.x * (1.0 if _way_to(_dish.global_position, _on.global_position) == "side" else -1.0)
	return super._between(what, pull)


func _stays(what: String) -> float:
	return 0.44 if what == "fill" else 1.0                   # it stays in the bowl and takes more, until you let go


func _work(dt: float, drag: Vector2) -> void:
	_to[0] = _along(0, [[0.35, _waits(1.0)]])
	_to[1] = _along(1, [[0.35, _waits(-1.0)]])
	for h: Hand in [f.hand(), f.other()]:
		if h.held == null:
			h.mood = "rest"
			h.push = 0.0
			h.reach_to = null
	_on.worked[_i] = 0.0
	match _step:
		"lay":
			_lay(dt)
		"core":
			_core()
		"fill":
			_fill(dt)
		"roll":
			_roll(dt, drag)
		"close":
			_close()
		"pack":
			_pack(dt, drag)


## a hand that has nothing to do just now, beside the board on its side
func _waits(side: float) -> Transform3D:
	var see := f.cook.facing()
	return Transform3D(see * Basis(Vector3.UP, 0.35 * side) * Basis(Vector3.RIGHT, -0.25), _on.global_transform * Vector3((_i - 1) * RollBoard.STEP, 0.105, 0) + see * Vector3(0.205 * side, 0, 0.115))


func _spot() -> Transform3D:
	return _on.global_transform * _on.spot(_i, _side) if _on.wraps[_i] == null else _on.global_transform * _on.spot(_i)


# ---------------------------------------------------------------- one leaf

func _lay(_dt: float) -> void:
	var h: Hand = [f.hand(), f.other()][_h]
	var see := f.cook.facing()
	var up := Vector3.UP
	var cup := _w.cup()
	var from: Transform3D
	if _own and is_instance_valid(_own):
		from = Transform3D(see, _own.global_position + up * 0.035 + see.z * 0.05)
	else:
		from = (_dish as DolmaThing).next_one(_what, see)
	var s := _spot()
	if cup:
		_on.turned[_i] = _side
		var to := _on.global_transform * _on.stand(_i, _w)
		var yaw := SIDEWAYS if _h == 0 else -SIDEWAYS
		var on := DolmaCarry.hold("wrap", _w).origin
		_to[_h] = _along(_h, [
			[0.30, _there(from.origin, yaw, 0.35, on), 0.03],
			[0.34, _there(from.origin, yaw, 0.35, on)],
			[0.46, _there(from.origin + up * 0.07, yaw, 0.35, on)],
			[0.72, _there(to.origin + up * 0.012, yaw, 0.35, on), 0.03],
			[0.80, _there(to.origin, yaw, 0.35, on)],
			[1.00, _there(to.origin + up * 0.06 + see.z * 0.05, yaw, 0.30, on)]])
	else:
		var ahead := -s.basis.z
		var flat := s.basis * Basis(Vector3.RIGHT, -0.06)
		_to[_h] = _along(_h, [
			[0.28, _holds("leaf", _w, from), 0.03],
			[0.32, _holds("leaf", _w, from)],
			[0.42, _holds("leaf", _w, Transform3D(from.basis, from.origin + up * 0.075))],
			[0.70, _holds("leaf", _w, Transform3D(s.basis, s.origin + up * 0.052 - ahead * 0.006)), 0.02],
			[0.80, Transform3D(flat, s.origin + ahead * 0.015 + up * 0.036)],
			[0.96, Transform3D(flat, s.origin + ahead * 0.085 + up * 0.035)],
			[1.00, Transform3D(flat, s.origin + ahead * 0.080 + up * 0.050)]])
	match _did:
		0:
			_squeeze(h, 0.05 + 0.35 * smoothstep(0.24, 0.32, _p))
			if _p >= 0.31:
				_did = 1
				_d.tell_hand([h.number, "wrap" if cup else "leaf", _w.pack(), from])
				_back_to = "" if _own else _what
				if _back_to:
					_d.took(_what)
				Sfx.buzz(6)
		1:
			_squeeze(h, 0.40)
			if _p >= (0.79 if cup else 0.74):
				_did = 2
				_back_to = ""
				_d.tell(_on, "lay", [_i, _w.seed, _w.kind, _side, h.number])
				if _own and is_instance_valid(_own):
					_peel()
				Sfx.buzz(8)
		2:
			if cup:
				_squeeze(h, 0.15)
			else:
				h.mood = "press"
				h.push = 0.5


func _peel() -> void:
	var soft := _soft(_own)
	if soft < 0.55:
		_d.tell(_on, "crack", [_i, lerpf(0.8, 0.3, clampf(soft / 0.55, 0.0, 1.0))])
	_peeled[_own.id] = int(_peeled.get(_own.id, 0)) + 1
	if _peeled[_own.id] >= SHELLS:                           # nothing is left of it
		_peeled.erase(_own.id)
		f.cook.kitchen.vanish.call_deferred(_own)
		_own = null


# ---------------------------------------------------------------- the filling

func _fill(dt: float) -> void:
	var h := f.hand()
	var see := f.cook.facing()
	var up := Vector3.UP
	if not is_instance_valid(_bowl):
		return
	var g := Grains.at(f.cook.kitchen)
	var l := g.lot(_bowl) if g else null
	var flank := see.z * 0.040 - see.x * 0.012                # on the side of the heap that looks at you
	var in_it := _bowl.global_basis.inverse() * flank
	var dip := _bowl.global_position + flank + up * ((l.heap.high_at(in_it.x, in_it.z) if l else 0.03) + 0.010)
	var on := DolmaCarry.hold("stuff", null).origin
	var line: Vector3
	var side := see.x * 0.020
	if _w.cup():
		line = _on.global_transform * _on.stand(_i, _w).origin + up * (_w.size().x + 0.016)
		side = Vector3.ZERO
	else:
		line = _spot() * Vector3(0, 0.026, -0.046)
	var yaw := SIDEWAYS if _w.cup() else 0.10
	if _w.cup():
		_keeps_it()
	_to[0] = _along(0, [
		[0.28, _there(dip + up * 0.012, 0.15, 0.80, on), 0.02],
		[0.35, _there(dip, 0.15, 0.80, on)],
		[0.44, _there(dip + up * 0.004, 0.30, 0.70, on)],
		[0.52, _there(dip + up * 0.045, 0.15, 0.65, on)],
		[0.72, _there(line + up * 0.010 - side, yaw, 0.60, on), 0.015],
		[0.90, _there(line + side, yaw, 0.60, on)],
		[1.00, _there(line + side + up * 0.05 + see.z * 0.03, yaw, 0.55, on)]])
	if f.other().held == null and not _w.cup():              # the other one keeps the leaf where it is
		var edge := _spot() * Vector3(0.0, 0.0, -0.075) - see.x * 0.092 + up * 0.034
		_to[1] = _along(1, [[0.30, Transform3D(see * Basis(Vector3.UP, -0.75) * Basis(Vector3.RIGHT, -0.10), edge)]])
		f.other().mood = "press"
		f.other().push = 0.3 * smoothstep(0.2, 0.3, _p)
	if _did == 0:
		_squeeze(h, 0.05)
		if _p >= 0.35:
			_did = 1
			_has = g.grab(_bowl, _pinch(), Vector2.ZERO, 0.045) if g else {}
			if _has:
				_d.tell_hand([h.number, "stuff", [_has.parts, float(_has.ml)], Transform3D(see, dip)])
				_on.view.dress(_has)
			Sfx.play("grain_mix", dip, 0.6)
			Sfx.buzz(10)
	elif _did == 1:
		_squeeze(h, 0.30 + 0.25 * smoothstep(0.35, 0.44, _p))
		if _p >= 0.43 and _p < 0.47 and _has:                # as long as it stays in there it gets more
			_add += _pinch() * dt * 0.9
			if _add > 5.0 and float(_has.ml) < _pinch() * MORE:
				_more(g.grab(_bowl, _add, Vector2.ZERO, 0.045), Transform3D(see, dip))
				_add = 0.0
		if _p >= 0.76:
			_did = 2
			_d.tell_hand([h.number])
			if _has and float(_has.ml) > 0.5:
				_d.tell(_on, "fill", [_i, _has.parts, float(_has.ml)])
				Sfx.play("grain_mix", line, 0.35, 1.2)
			_has = {}
			Sfx.buzz(8)
	else:
		_squeeze(h, 0.40 - 0.25 * smoothstep(0.80, 0.90, _p))


func _pinch() -> float:
	return PINCH[_w.kind] if PINCH.has(_w.kind) else float(Wrap.BODY[_w.kind][1]) * 0.95


func _more(h: Dictionary, there: Transform3D) -> void:
	if h.is_empty() or float(h.ml) <= 0.0:
		return
	for k: String in h.parts:
		_has.parts[k] = float(_has.parts.get(k, 0.0)) + float(h.parts[k])
	_has.ml = float(_has.ml) + float(h.ml)
	_d.tell_hand([f.hand().number, "stuff", [_has.parts, float(_has.ml)], _d.carry.at(_me(), f.hand().number) if _d.carry.has(_me(), f.hand().number) else there])
	Sfx.play("grain_mix", there.origin, 0.3, 1.2)
	Sfx.buzz(5)


# ---------------------------------------------------------------- rolling

const BESIDE := 0.110            # a hand at each end of it, so far from its middle: between them one sees it close
const TURNED := 0.80             # and so far turned towards each other


func _roll(dt: float, drag: Vector2) -> void:
	_rolls += maxf(-drag.y, 0.0)
	_back = _back + drag.y if _down and not _again and _want < 0.10 and _p < 0.10 else 0.0
	if _back > 0.035 and _on.goal[_i] < 0.02 and is_instance_valid(_d.filling_for(_on)):       # towards you once more: another pinch
		_bowl = _d.filling_for(_on)
		_begin_step("fill")
		_want = _back / NEED
		_back = 0.0
		return
	if _down and not _fresh and not _again and _p < 0.94:
		_firm = 0.10 + 0.30 * smoothstep(NEED, NEED * 2.4, _rolls)
	var how := (0.46 * clampf((_p - 0.20) / 0.34, 0.0, 1.0) + (0.54 + _firm) * smoothstep(0.54, 0.94, _p))          # first the sides come in, then it is rolled
	var h := f.hand()
	if how > _on.goal[_i] + 0.002:
		_creak += how - _on.goal[_i]
		if _creak > 0.30:
			_creak = 0.0
			Sfx.play("roll", _spot().origin, 0.5)
			Sfx.buzz(6)
		_tell -= dt
		if how >= 1.0 + _firm - 0.002:
			_d.tell(_on, "roll", [_i, 1.0 + _firm])
			Sfx.buzz(12)
		elif _tell <= 0.0:
			_tell = 0.09
			_d.tell(_on, "roll", [_i, how])
		else:
			_on.goal[_i] = how
	var see := f.cook.facing()
	var g := _on.goal[_i]
	var at := _spot() * Vector3(0, 0, -_on.front(_i)) + see.z * (0.064 + 0.045 * (1.0 - smoothstep(0.0, 0.35, g))) + Vector3.UP * (_on.thick(_i) * 0.6 + 0.039)
	var lean := see * Basis(Vector3.RIGHT, -0.12)
	var firm := 0.35 + 0.5 * clampf(g - 0.9, 0.0, 0.5)
	var fold := smoothstep(0.08, 0.44, g)                    # they bring the sides in with them
	var wide := lerpf(BESIDE + 0.040, BESIDE, fold)
	at += -see.z * 0.035 * (1.0 - smoothstep(0.30, 0.55, g)) + Vector3.UP * 0.030 * sin(PI * fold)
	var hands := [Transform3D(lean * Basis(Vector3.UP, TURNED), at + see.x * (0.070 if f.other().held else wide)), Transform3D(lean * Basis(Vector3.UP, -TURNED), at - see.x * wide)]
	for n in 2:
		var o: Hand = [h, f.other()][n]
		if o.held == null:
			_to[n] = _along(n, [[0.20, hands[n], 0.015], [2.0, hands[n]]]) if _p < 0.20 else hands[n]
			o.mood = "press"
			o.push = firm * smoothstep(0.1, 0.2, _p)


# ---------------------------------------------------------------- vegetables

const SIDEWAYS := 0.70           # the hand comes from its own side, so one sees what it does
const DEEP := 0.046              # so deep the corer goes in
const BLADE := 0.070             # from its middle to its end

func _core() -> void:
	var see := f.cook.facing()
	var up := Vector3.UP
	var b := _on.global_transform
	var two := f.other().held == null
	var lifts: Hand = f.other() if two else f.hand()
	var c := 1 if two else 0
	var on := b * _on.cap_at(_i, _w, false)
	var off := b * _on.cap_at(_i, _w, true)
	var hold := DolmaCarry.hold("cap", _w).origin
	var turn := 0.0 if not two else -0.2
	var begins := 0.10 if two else 0.36
	var q := clampf((_p - begins) / (1.0 - begins), 0.0, 1.0)
	if _p < 0.36 or two:                                     # the cap comes off and lies down behind it
		_to[c] = _along(c, [
			[0.15, _there(on.origin, turn, 0.50, hold), 0.02],
			[0.17, _there(on.origin, turn, 0.50, hold)],
			[0.24, _there(on.origin + up * 0.035, turn, 0.50, hold)],
			[0.34, _there(off.origin, turn, 0.50, hold), 0.02],
			[0.46, _beside_it() if two else _there(off.origin + up * 0.05, turn, 0.50, hold), 0.03]])
		_squeeze(lifts, 0.45 if _on.capped[_i] == 2 else 0.20)
		if _on.capped[_i] == 0 and _p >= 0.16 and _p < 0.33:
			_d.tell(_on, "cap", [_i, 2, lifts.number])
		elif _on.capped[_i] == 2 and _p >= 0.34:
			_d.tell(_on, "cap", [_i, 1, lifts.number])
	if q <= 0.0:
		return
	var h := f.hand()
	var lies := b * RollBoard.corer_place()
	var grip := DolmaCarry.hold("corer", null).origin
	var mouth := b * _on.stand(_i, _w) * Vector3(_w.size().x, 0, 0) + up * BLADE
	var edge := b * Vector3((_i - 1) * RollBoard.STEP + 0.02, 0, 0) + see.z * 0.215 + up * 0.150
	var spin := 0.45 * sin(clampf((q - 0.44) / 0.24, 0.0, 1.0) * TAU * 1.5)
	if not two and _did == 0 and _p < 0.40:
		_from[0] = _to[0]
	_to[0] = _along(0, [
		[0.18, _there(lies.origin, SIDEWAYS, 0.15, grip), 0.02],
		[0.22, _there(lies.origin, SIDEWAYS, 0.15, grip)],
		[0.42, _there(mouth + up * 0.022, SIDEWAYS, 0.15, grip), 0.04],
		[0.52, _there(mouth - up * DEEP, SIDEWAYS + spin, 0.15, grip)],
		[0.62, _there(mouth - up * DEEP, SIDEWAYS + spin, 0.15, grip)],
		[0.70, _there(mouth + up * 0.040, SIDEWAYS + spin * 0.3, 0.15, grip)],
		[0.82, _there(edge, SIDEWAYS, 0.15, grip), 0.02],
		[0.86, _there(edge - up * 0.012, SIDEWAYS, 0.15, grip)],
		[0.98, _there(lies.origin, SIDEWAYS, 0.15, grip), 0.05],
		[1.00, _there(lies.origin + up * 0.02, SIDEWAYS, 0.15, grip)]], q)
	h.mood = "fist"
	h.push = 0.0
	match _did:
		0:
			if q >= 0.20:
				_did = 1
				_d.tell(_on, "corer", [h.number])
		1:
			if q >= 0.60:
				_did = 2
				_d.tell(_on, "core", [_i, h.number])
				Sfx.buzz(14)
		2:
			if q >= 0.855:
				_did = 3
				_d.tell(_on, "plug", [_i, h.number])
		3:
			_d.carry.eases(_me(), h.number, lies, smoothstep(0.88, 0.975, q))
			if q >= 0.98:
				_did = 4
				_d.tell(_on, "corer", [-1 - h.number])


## the cap goes back on, and a thumb presses it down
func _close() -> void:
	var h := f.hand()
	var up := Vector3.UP
	var b := _on.global_transform
	var on := b * _on.cap_at(_i, _w, false)
	var off := b * _on.cap_at(_i, _w, true)
	var hold := DolmaCarry.hold("cap", _w).origin
	_to[0] = _along(0, [
		[0.26, _there(off.origin, SIDEWAYS, 0.45, hold), 0.02],
		[0.30, _there(off.origin, SIDEWAYS, 0.45, hold)],
		[0.40, _there(off.origin + up * (on.origin.y - off.origin.y + 0.040), SIDEWAYS, 0.45, hold)],
		[0.62, _there(on.origin + up * 0.020, SIDEWAYS, 0.45, hold)],
		[0.78, _there(on.origin, SIDEWAYS, 0.45, hold)],
		[0.88, _there(on.origin - up * 0.004, SIDEWAYS, 0.45, hold)],
		[1.00, _there(on.origin + up * 0.05, SIDEWAYS, 0.45, hold)]])
	_squeeze(h, 0.45 if _did == 1 else 0.25)
	_keeps_it()
	if _did == 0 and _p >= 0.29:
		_did = 1
		_d.tell(_on, "cap", [_i, 2, h.number])
	elif _did == 1 and _p >= 0.78:
		_did = 2
		_d.tell(_on, "cap", [_i, 0, h.number])
		_d.tell(_on, "roll", [_i, 1.20])
		Sfx.buzz(12)


## the other hand keeps it where it is
func _keeps_it() -> void:
	if f.other().held:
		return
	_to[1] = _along(1, [[0.25, _beside_it(), 0.015]])
	_squeeze(f.other(), 0.18)


func _beside_it() -> Transform3D:
	var see := f.cook.facing()
	var s := _w.size()
	var at := _on.global_transform * _on.stand(_i, _w).origin
	return Transform3D(see * Basis(Vector3.UP, -1.0) * Basis(Vector3.RIGHT, -0.30), at - see.x * (s.y + 0.062) + see.z * 0.046 + Vector3.UP * 0.030)


# ---------------------------------------------------------------- and into the pot

func _pack(dt: float, drag: Vector2) -> void:
	if _pot == null and _heap() == null and _did == 0:       # no pot here: it is the first of a handful
		_did = 9
		_new = f.cook.kitchen.new_id()
		_d.tell(_on, "done", [_i, _new])
		var it := f.cook.kitchen.thing(_new)
		if it:
			it.set_boss(f.cook.kitchen.me())
		_p = 1.0
		return
	if _did == 9 or _pot and not is_instance_valid(_pot):
		return
	if _did == 0 and _looked == 0.0:
		var w: Wrap = _on.wraps[_i]
		w.tight = clampf(_on.goal[_i] - 1.0, 0.0, 0.4)
	_packs(dt, drag, _w, _on.global_transform * _on.middle(_i) if _on.wraps[_i] else _from[0], func(n: int) -> void: _d.tell(_on, "take", [_i, n]))


func grabs() -> Item:
	return _gathers(_new)


## you walk away in the middle of it
func undo() -> void:
	var carry := _d.carry
	for h: Hand in f.cook.hands:
		match carry.what(_me(), h.number):
			"leaf":
				_d.tell_hand([h.number])
			"stuff":
				_d.tell_hand([h.number])
				if _has and is_instance_valid(_bowl):
					Grains.at(f.cook.kitchen).give(_bowl, _has, Vector2.ZERO, 0.05)
				_has = {}
			"cap":
				if is_instance_valid(_on) and _on.wraps[_i]:
					_d.tell(_on, "cap", [_i, 1 if _on.wraps[_i].open > 0.5 else 0, h.number])
			"corer":
				if is_instance_valid(_on):
					_d.tell(_on, "corer", [-1 - h.number])
			"wrap":
				if is_instance_valid(_on) and carry.wrap(_me(), h.number).ml() > 0.0 and _on.wraps[_i] == null:
					_d.tell(_on, "back", [_i, h.number, _side])
				else:
					_d.tell_hand([h.number])
	if _back_to:                                             # it lies in its dish again
		_d.took(_back_to, -1)
	_back_to = ""
	_step = ""
	_leave()


# ---------------------------------------------------------------- the eyes

func work_at() -> Vector3:
	var at := _on.global_position + _on.global_basis.x * (_i - 1) * RollBoard.STEP * 0.5
	var over := _over_the_pot()
	if over > 0.0:
		return at.lerp(_pot.global_position + Vector3.UP * 0.08, 0.50 * over)
	if _step == "fill" and is_instance_valid(_bowl):                             # a short look at the bowl
		return at.lerp(_bowl.global_position + Vector3.UP * 0.05, 0.42 * smoothstep(0.0, 0.25, _p) * (1.0 - smoothstep(0.50, 0.75, _p)))
	return at


func _table_place() -> Vector3:
	return _on.global_position + _on.global_basis.x * (_i - 1) * RollBoard.STEP


## your eyes go along to the pot, and come back to the board
func _over_the_pot() -> float:
	return smoothstep(0.15, 0.40, _p) * (1.0 - smoothstep(0.86, 1.0, _p)) if _step == "pack" and _pot and is_instance_valid(_pot) else 0.0


func elbows() -> float:
	return 1.0 if _step in ["pack", "fill", "core", "close"] or _step == "lay" and _w and _w.cup() else 0.0


func near() -> float:
	return lerpf(0.25, 0.32, _over_the_pot())


## down on a knee: one wants to see it from near
func low() -> float:
	return lerpf(0.27, 0.10, _over_the_pot())
