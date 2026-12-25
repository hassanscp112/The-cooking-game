class_name RollBoard
extends DolmaThing
## The board where leaves are laid out, filled and rolled, five at a time. What lies on it is not made of things: it belongs to the board,
## and every player's board hears the same few words about it (see DolmaStation.tell).

const MANY := 5
const STEP := 0.130              # from one leaf to the next
const TOP := 0.0222
const STALK := 0.0800            # so far from the middle the stalks lie, on the cook's side
const FALL := 0.20               # seconds a leaf sails down

var wraps: Array = [null, null, null, null, null]        # Wrap or null
var s := 0.0                     # how far the filled ones are rolled, as it is shown
var goal := 0.0                  # and as it is
var view: WrapsView
var worker := 0                  # who is rolling just now
var worked := 9.0                # seconds since
var hand_leaves := 0             # leaves still in somebody's hand here, to be drawn at `hand_at`
var hand_stuff := {}             # and filling
var hand_ml := 0.0
var hand_at := Transform3D()
var _age: Array[float] = [9.0, 9.0, 9.0, 9.0, 9.0]
var _from: Array[Transform3D] = [Transform3D(), Transform3D(), Transform3D(), Transform3D(), Transform3D()]
var _shown: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]     # the filling as it grows
var _stir := true


func _dress() -> void:
	super._dress()
	view = WrapsView.new(MANY * 2 + 1)
	view.room(AABB(Vector3(-0.8, -0.05, -0.8), Vector3(1.6, 0.8, 1.6)))
	add_child(view)


static func slot(i: int) -> Vector3:
	return Vector3((i - 2) * STEP, TOP, STALK)


## the leaf under this place on the board
static func slot_at(x: float) -> int:
	return clampi(roundi(x / STEP) + 2, 0, MANY - 1)


func leaves() -> int:
	return wraps.filter(func(w: Wrap) -> bool: return w != null).size()


func filled() -> int:
	return wraps.filter(func(w: Wrap) -> bool: return w != null and w.ml() > 0.0).size()


## somebody else is at it
func busy(who: int) -> bool:
	return worker != who and worked < 1.0


## how high it is there, for hands
func thick() -> float:
	var t := 0.0
	for w: Wrap in wraps:
		if w:
			t = maxf(t, w.girth() * 2.0 * smoothstep(0.0, 0.5, s) + w.fat() * 1.6 * (1.0 - smoothstep(0.0, 0.5, s)))
	return t


## where the roll's front is now
func front() -> float:
	return STALK - Wrap.LONG * maxf(clampf(s, 0.0, 1.0), 0.27)


# ---------------------------------------------------------------- what happens to it, the same words on every PC

func does(what: String, a: Array, who: int) -> void:
	worker = who
	worked = 0.0
	match what:
		"lay":                                               # [slot, seed, from where]
			if a.size() == 3 and a[0] is int and a[0] >= 0 and a[0] < MANY and a[1] is float and a[2] is Transform3D and wraps[a[0]] == null:
				var w := Wrap.new()
				w.seed = clampf(a[1], 0.0, 1.999)
				wraps[a[0]] = w
				_age[a[0]] = 0.0
				_from[a[0]] = a[2]
				_shown[a[0]] = 0.0
				if filled() == 0:
					s = 0.0
					goal = 0.0
				Sfx.play("leaf", global_transform * slot(a[0]), 0.5, randf_range(0.92, 1.1))
		"fill":                                              # [slot, parts, ml]
			if a.size() == 3 and a[0] is int and a[0] >= 0 and a[0] < MANY and wraps[a[0]] and a[1] is Dictionary and a[2] is float and Grains._fair({parts = a[1], ml = a[2], share = Color(), tint = Color()}):
				var w: Wrap = wraps[a[0]]
				var parts: Dictionary = w.fill.get("parts", {}).duplicate()
				for k: String in a[1]:
					parts[k] = parts.get(k, 0.0) + a[1][k]
				var l := Lot.look_of(parts)
				w.fill = {parts = parts, ml = minf(w.ml() + a[2], 120.0), share = l[0], tint = l[1]}
				view.dress(w.fill)
				w.salt = parts.get("~salt", 0.0)
		"roll":                                              # [how far]
			if a.size() == 1 and a[0] is float and is_finite(a[0]):
				goal = clampf(a[0], 0.0, 1.4)
		"done":                                              # [number of the new thing, how firm]
			if a.size() == 2 and a[0] is int and a[1] is float and filled() > 0 and kitchen.thing(a[0]) == null:
				_finish(a[0], clampf(a[1], 0.0, 0.4))
	_more = {}
	_stir = true


func _finish(id: int, tight: float) -> void:
	var out: Array[Wrap] = []
	var from: Array[Transform3D] = []
	for i in MANY:
		var w: Wrap = wraps[i]
		if w == null or w.ml() <= 0.0:
			continue
		w.tight = tight
		if w.ml() > Wrap.MOST:                               # too much of it: the leaf splits and some is left on the board
			w.burst = clampf(0.35 + (w.ml() - Wrap.MOST) / 40.0, 0.35, 1.0)
			var keep := Wrap.MOST / w.ml()
			for k: String in w.fill.parts:
				w.fill.parts[k] *= keep
			w.fill.ml = Wrap.MOST
		out.append(w)
		from.append(Transform3D(Basis(), slot(i) - Vector3(0, TOP, Wrap.LONG)))
		wraps[i] = null
	var it := kitchen.make("rolls", id, global_transform * Transform3D(Basis(), Vector3(0, TOP + 0.001, 0))) as Rolls
	it.hold_these(out, from)
	s = 0.0
	goal = 0.0


# ---------------------------------------------------------------- what one sees

func _process(dt: float) -> void:
	worked += dt
	var moving := absf(goal - s) > 0.0005
	s = goal if not moving else lerpf(s, goal, 1.0 - exp(-dt * 26.0))
	for i in MANY:
		var w: Wrap = wraps[i]
		if w:
			_age[i] += dt
			var g := clampf(w.ml() / 90.0, 0.0, 1.0)
			moving = moving or _age[i] < FALL + 0.1 or absf(_shown[i] - g) > 0.001
			_shown[i] = lerpf(_shown[i], g, 1.0 - exp(-dt * 20.0))
	if not moving and not _stir and hand_leaves == 0 and hand_ml <= 0.0:
		return
	_stir = false
	var n := 0
	for i in MANY:
		var w: Wrap = wraps[i]
		if w == null:
			continue
		var t := clampf(_age[i] / FALL, 0.0, 1.0)
		var at := Transform3D(Basis(Vector3.UP, (fract_(w.seed * 7.7) - 0.5) * 0.16 * (1.0 - smoothstep(0.0, 0.4, s))), slot(i))
		if t < 1.0:
			var e := 1.0 - (1.0 - t) * (1.0 - t)
			at = Transform3D(Basis(_from[i].basis.get_rotation_quaternion().slerp(at.basis.get_rotation_quaternion(), e)), _from[i].origin.lerp(at.origin, e) + Vector3.UP * 0.02 * sin(t * PI))
		var full := w.ml()
		if _more and _more.slot == i:                        # it is just falling
			full += _more.ml
			w = Wrap.new()
			w.seed = wraps[i].seed
			w.fill = {ml = full}
		view.put(n, at, w, s if full > 0.0 else 0.0, sqrt(clampf(_shown[i] * 90.0 / maxf(full, 0.01), 0.0, 1.0)) if full > 0.0 else 0.0)
		n += 1
	for k in hand_leaves:                                    # still in the hand
		var w := Wrap.new()
		w.seed = (k % 2) + 0.13 + k * 0.17
		view.put(n, hand_at * Transform3D(Basis(Vector3.UP, (k - 2) * 0.16), Vector3(0, -0.0015 * k, 0)), w, 0.0, 0.0)
		n += 1
	if hand_ml > 1.0:
		var w := Wrap.new()
		w.fill = {ml = hand_ml * 0.55}
		view.put(n, hand_at, w, 0.0)
		view.hide_leaf(n)
		n += 1
	view.count(n)
	var lit := 1.0 if skin.material_overlay else 0.0
	if view.lit != lit:
		view.light_up(lit)


## while it falls: what the others hear a moment later
var _more := {}


func pours(i: int, ml: float, what: Dictionary) -> void:
	_more = {slot = i, ml = ml, what = what}
	_stir = true


static func fract_(x: float) -> float:
	return x - floorf(x)


func shown_changes() -> void:
	_stir = true


func clear() -> void:
	wraps = [null, null, null, null, null]
	s = 0.0
	goal = 0.0
	hand_leaves = 0
	hand_ml = 0.0
	_stir = true


func pack() -> PackedByteArray:
	return var_to_bytes([goal, wraps.map(func(w: Wrap) -> Variant: return w.pack() if w else null)])


func unpack(data: PackedByteArray) -> void:
	clear()
	var all: Variant = bytes_to_var(data) if data else null
	if all is Array and all.size() == 2 and all[1] is Array and all[1].size() == MANY:
		goal = clampf(float(all[0]), 0.0, 1.4)
		s = goal
		for i in MANY:
			wraps[i] = Wrap.from(all[1][i]) if all[1][i] is Array else null
			_age[i] = 9.0
			if wraps[i]:
				_shown[i] = clampf(wraps[i].ml() / 90.0, 0.0, 1.0)
				if wraps[i].fill:
					view.dress(wraps[i].fill)
