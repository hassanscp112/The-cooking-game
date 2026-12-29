class_name DolmaByHand
extends HandJob
## Work with the fingers at the rice table, one step after the other: take a leaf, a pinch of filling, roll it up, lay it into the pot. A short
## click does the next step. A movement in its direction does it as fast as you move, and without letting go the next movement is the next step.
## The hands go to everything themselves: what they hold comes along between the fingers and lies where they put it down (see DolmaCarry).

const NEED := 0.15               # a movement so long, 1 = the height of the picture, is a whole step
const BEGUN := 0.30              # let go after that much of a step: the hands finish it
const STILL := 0.22              # seconds a press waits for a movement before it counts as one
const QUICKER := 0.55            # so much faster are hands that have made a few
const WORDS := {lay = "side", core = "down", fill = "down", roll = "up", close = "down", pack = "side"}

static var made := 0             # pieces you have laid into a pot since you play

var _d: DolmaStation
var _step := ""                  # what the hands are doing
var _ahead := ""                 # and what they would do next
var _p := 0.0                    # how far that is, 0 .. 1
var _want := 0.0                 # and how far you want it
var _did := 0                    # what of it has happened already
var _down := true
var _fresh := true               # this press hasn't moved yet
var _again := false              # and it came while the last step was still going
var _held := 0.0
var _went := 0.0                 # movement since it began
var _clicks := 0
var _over := true
var _pull := Vector2.ZERO        # movement that waits for the next step
var _calm := 0.0                 # seconds since you last moved
var _from: Array[Transform3D] = [Transform3D(), Transform3D()]             # where both hands were when the step began: the working one, the other one
var _to: Array[Transform3D] = [Transform3D(), Transform3D()]
var _pot: Item
var _goal := Transform3D()       # the piece's place, in the pot or in the heap in your other hand
var _by := Vector2.ZERO          # so far beside the last one you want it
var _looked := 0.0
var _yaw := INF                  # how the hand over the pot is turned


# ---------------------------------------------------------------- what each kind of work says

## seconds it takes
func _long(_what: String) -> float:
	return 0.8


## how much of this movement belongs to that step
func _counts(what: String, drag: Vector2) -> float:
	match what:
		"lay", "pack":
			return absf(drag.x)
		"roll":
			return -drag.y
	return absf(drag.y)


## what comes after the step that is just over, "": nothing
func _then() -> String:
	return ""


func _starts(_what: String) -> void:
	pass


## the middle of what you work at
func _table_place() -> Vector3:
	return _pot.global_position - f.cook.facing().x * 0.09 + Vector3.UP * 0.04 if is_instance_valid(_pot) else f.over.global_position


## moves _to and does what has to be done, by _p
func _work(_dt: float, _drag: Vector2) -> void:
	pass


## you walked away in the middle of it: what is in the hand goes back to where it was
func undo() -> void:
	pass


# ---------------------------------------------------------------- the button

func title() -> String:
	return _step if _step else _ahead


func motion() -> String:
	return WORDS.get(title(), "")


func _on_with_it(what: String) -> void:
	_d.hands = self
	_step = ""
	_ahead = what
	_down = true
	_fresh = true
	_again = false
	_held = 0.0
	_went = 0.0
	_clicks = 0
	_over = false
	_pull = Vector2.ZERO
	_calm = 0.0
	_to[0] = f.hand().aim
	_to[1] = f.other().aim
	_begin_step(what)


func _begin_step(what: String) -> void:
	_step = what
	_p = 0.0
	_want = 0.0
	_did = 0
	_from[0] = f.hand().aim
	_from[1] = f.other().aim
	_starts(what)


func frame(dt: float, drag: Vector2) -> Transform3D:
	_button(dt, drag)
	if f.other().held is Rolls and not _over:                # the heap waits beside the work, low and near, so your arm needn't go far for it
		var see := f.cook.facing()
		var p := _table_place() - see.x * 0.175 + see.z * 0.115 + Vector3.UP * 0.075
		f._meet = Transform3D(f._turned(p, false, f.other()), p)
	if _step:
		_p = minf(_p + dt / maxf(_long(_step) / _quick(), 0.05), maxf(_want, _p))
		_work(dt, drag)
		if _step and _p >= 1.0:
			_finished()
	return _to[0]


static func _quick() -> float:
	return 1.0 + QUICKER * minf(made / 8.0, 1.0)


func _button(dt: float, drag: Vector2) -> void:
	var down := f._was
	_calm = 0.0 if drag.length() > 0.0015 else _calm + dt
	if down and not _down:
		_again = _step != ""
		_fresh = true
		_held = 0.0
		_went = 0.0
		_pull = Vector2.ZERO
	if down:
		_held += dt
		_went += drag.length()
		_fresh = _fresh and _went < 0.02
		if _again:                                           # it is meant for the next step
			_pull += drag
		elif _step == "":                                    # still held between two steps: a movement that fits begins the next one
			_pull += drag
			if _between(_ahead, _pull) > 0.014:
				_begin_step(_ahead)
				_want = _between(_ahead, _pull) / NEED
				_pull = Vector2.ZERO
		else:
			if _want >= 1.0:                                 # you are ahead of the hands: they remember what comes next
				_pull = Vector2(0.0 if _pull.x * drag.x < 0.0 else _pull.x, 0.0 if _pull.y * drag.y < 0.0 else _pull.y) + drag
			_want = clampf(_want + maxf(_counts(_step, drag), 0.0) / NEED, 0.0, 1.0)
			if _fresh and _held > STILL:
				_want = maxf(_want, _stays(_step))
	elif _down:
		if _again:
			_clicks = 1
		elif _step == "":
			_leave()
		elif _fresh or _want > BEGUN or _did > 0:
			_want = 1.0
		else:                                                # hardly begun: nothing has happened
			_step = ""
			_leave()
		_again = false
	_down = down


## held still without a movement: so far it goes all the same
func _stays(_what: String) -> float:
	return 1.0


## Without letting go: which movements begin the next step? For the way back to the leaves only the one that leads there
func _between(what: String, pull: Vector2) -> float:
	return _counts(what, pull)


func _finished() -> void:
	_step = ""
	_ahead = _then()
	if _ahead == "":
		_leave()
	elif _down and _again:
		_again = false
		_begin_step(_ahead)
		_want = clampf(maxf(_counts(_step, _pull), 0.0) / NEED, 0.0, 1.0)
	elif _down:
		var on := _between(_ahead, _pull)
		_pull = Vector2.ZERO
		if _fresh and _goes_on() or on > 0.05:
			_begin_step(_ahead)
			_want = clampf(on / NEED, 0.0, 1.0)
	elif _clicks > 0:
		_clicks = 0
		_begin_step(_ahead)
		_want = 1.0
	else:
		_leave()


## held without moving: does it take the next one by itself, as long as you hold?
func _goes_on() -> bool:
	return false


func _leave() -> void:
	_over = true
	_d.hands = null
	for h: Hand in [f.hand(), f.other()]:
		if h.held == null:
			h.push = 0.0
			h.mood = "rest"


func busy() -> bool:
	return not _over


func pace() -> float:
	return 0.05


func left(dt: float) -> Variant:
	return null if f.other().held or _over else [_to[1], dt]


# ---------------------------------------------------------------- the hands

func _me() -> int:
	return f.cook.peer


## the hand whose fingers are there: turned to the left by `yaw`, its fingers pointing down by `down`. `at`: which place of the hand
func _there(p: Vector3, yaw := 0.25, down := 0.75, at := DolmaCarry.TIPS) -> Transform3D:
	var b := f.cook.facing() * Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -down)
	return Transform3D(b, p - b * at)


## holding something there
func _holds(what: String, w: Wrap, there: Transform3D) -> Transform3D:
	return there.orthonormalized() * DolmaCarry.hold(what, w).affine_inverse()


## along these places, [when, where, how high over the straight way], from where the hand was
func _along(n: int, keys: Array, p := -1.0) -> Transform3D:
	if p < 0.0:
		p = _p
	var a := _from[n]
	var was := 0.0
	for k: Array in keys:
		if p < float(k[0]):
			var e := smoothstep(0.0, 1.0, (p - was) / (float(k[0]) - was))
			var b: Transform3D = k[1]
			return Transform3D(Basis(a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), e)), a.origin.lerp(b.origin, e) + Vector3.UP * (float(k[2]) if k.size() > 2 else 0.0) * sin(PI * e))
		a = k[1]
		was = k[0]
	return a


func _squeeze(h: Hand, how: float) -> void:
	h.mood = "squeeze"
	h.push = how


# ---------------------------------------------------------------- one more into the pot

## the handful your other hand has
func _heap() -> Rolls:
	return f.other().held as Rolls


## The first of a handful, which has just become a thing. Your left hand takes it and keeps them, the right one goes on
func _gathers(id: int) -> Item:
	if id == 0 or f.hand().held:
		return null
	if f.lead == 0 and f.other().held == null:
		f._lead_with(1)
	return f.cook.kitchen.thing(id)


## Its place: beside the last one, or where you lead it
func _find_place(w: Wrap) -> void:
	if _pot == null:
		var heap := _heap()
		if heap:
			heap.wraps.append(w)
			_goal = heap.place(heap.wraps.size() - 1, heap.wraps.size()) * Transform3D(Basis(), Vector3(0, w.girth(), 0))
			heap.wraps.pop_back()
		return
	var p := _d.pack_of(_pot)
	var far := _in_pot(Vector2(0.08, -0.10))
	var near := far
	for i in range(p.what.size() - 1, -1, -1):
		if (p.what[i].kind == "rib") == (w.kind == "rib"):
			near = Vector2(p.at[i].origin.x, p.at[i].origin.z)
			near = near.rotated(0.60 / maxf(near.length() / 0.13, 0.5)) if near.length() > 0.02 else far
			break
	if _by != Vector2.ZERO:
		near = (near + _in_pot(_by)).limit_length(p.r)
	_goal = p.place(w, near, fmod(w.seed * 7.31, 1.0))


func _in_pot(q: Vector2) -> Vector2:
	var p := _pot.global_basis.inverse() * (f.cook.facing() * Vector3(q.x, 0, q.y))
	return Vector2(p.x, p.z)


func _place() -> Transform3D:
	return (_pot if _pot else _heap() as Item).global_transform * _goal


## Takes the piece that lies at `lies` and lays it down. `take`: says that it is in the hand now
func _packs(dt: float, drag: Vector2, w: Wrap, lies: Transform3D, take: Callable) -> void:
	var h := f.hand()
	if _did == 0 and _looked == 0.0:
		_by = Vector2.ZERO
		_yaw = INF
		_find_place(w)
	_looked += dt
	var steers := _down and not _again and not _fresh and _calm < 0.10
	if _p > 0.50 and _p < 0.60 and steers and _pot:          # over the pot it follows you, and goes down where you stop
		_p = minf(_p, 0.56)
		_by = (_by + drag * 0.7).limit_length(0.30)
		_find_place(w)
	var to := _place()
	var see := f.cook.facing()
	var x := see.inverse() * to.basis.x
	var yaw := atan2(-x.z, x.x)
	if _yaw == INF:
		for i in 2:
			yaw = yaw + PI if yaw < -0.75 else yaw - PI if yaw > 1.45 else yaw
	else:                                                    # you look round meanwhile: the hand stays on the side it began with
		yaw = _yaw + wrapf(yaw - _yaw, -PI / 2.0, PI / 2.0)
	_yaw = yaw
	yaw = clampf(yaw, -0.40, 1.15)
	if w.rolled() and (see * Basis(Vector3.UP, yaw)).x.dot(to.basis.x) < 0.0:       # a roll has no front
		to.basis = to.basis * Basis(Vector3.UP, PI)
	var up := Vector3.UP
	var over := maxf(DolmaStation._rim(_pot) + _pot.global_position.y - to.origin.y, 0.0) + 0.045 if _pot else 0.05
	var on := DolmaCarry.hold("wrap", w).origin
	var first := 0.35 if w.cup() else 0.75
	var steep := 1.10 if _pot else 0.7
	var out := (lies.origin - to.origin) * Vector3(1, 0, 1)
	var off := _off_the_wall(_there(to.origin, yaw, steep))
	_to[0] = _along(0, [
		[0.20, _there(lies.origin, 0.25, first, on), 0.015],
		[0.24, _there(lies.origin, 0.25, first, on)],
		[0.36, _there(lies.origin + up * 0.075, 0.25, first, on)],
		[0.58, _there(to.origin + off + up * over, lerpf(0.25, yaw, 0.8), steep, on.lerp(DolmaCarry.TIPS, 0.5)), 0.015],
		[0.78, _there(to.origin + off, yaw, steep)],
		[0.84, _there(to.origin + off - up * 0.003, yaw, steep)],
		[0.91, _there(to.origin + off + up * over, yaw, steep)],
		[1.00, _there(to.origin + off + up * (over + 0.02) + out.limit_length(0.06), lerpf(yaw, 0.25, 0.35), steep - 0.15)]])
	var n := h.number
	match _did:
		0:
			_squeeze(h, 0.10 + 0.25 * smoothstep(0.16, 0.24, _p))
			if _p >= 0.22:
				_did = 1
				take.call(n)
				Sfx.buzz(6)
		1:
			_squeeze(h, 0.35)
			_d.carry.eases(_me(), n, to, smoothstep(0.60, 0.78, _p))
			if _p >= 0.78:
				_did = 2
				_lay_down(n)
				Sfx.buzz(12)
		2:
			_squeeze(h, 0.30 - 0.25 * smoothstep(0.82, 0.88, _p))


## how far towards the middle a hand has to be so that no finger is in the pot's wall, down there where the piece lies
func _off_the_wall(t: Transform3D) -> Vector3:
	if _pot == null:
		return Vector3.ZERO
	var r := _d.pack_of(_pot).r - 0.014
	var rim := DolmaStation._rim(_pot)
	var into := _pot.global_transform.affine_inverse()
	var off := Vector2.ZERO
	for i in 3:
		var worst := Vector2.ZERO
		for z: float in [-0.10, -0.06, -0.02, 0.02]:
			for x: float in [-0.028, 0.028]:
				var q := into * (t * Vector3(x, -0.01, z))
				var l := Vector2(q.x, q.z) + off
				if q.y < rim and l.length() - r > worst.length():
					worst = l - l.limit_length(r)
		off -= worst
	return _pot.global_basis * Vector3(off.x, 0, off.y)


func _lay_down(n: int) -> void:
	var w := _d.carry.wrap(_me(), n)
	if w == null:
		return
	made += 1
	if _pot:
		var q := _goal.basis.get_rotation_quaternion()
		_d.tell_pot(_pot, "add", [n, [w.pack()], PackedFloat32Array([_goal.origin.x, _goal.origin.y, _goal.origin.z, q.x, q.y, q.z, q.w])])
	elif _heap():
		_d.tell(_heap(), "more", [n])


## to which side of you that is, for the little picture
func _way_to(p: Vector3, from: Vector3) -> String:
	return "side" if (p - from).dot(f.cook.facing().x) > 0.0 else "left"
