class_name RollBoard
extends DolmaThing
## The board where leaves are laid out, filled and rolled, five at a time, or five vegetables stand, are cut open, filled and get their caps
## back. What lies on it is not made of things: it belongs to the board, and every player's board hears the same few words about it (see
## DolmaStation.tell).

const MANY := 5
const STEP := 0.130              # from one leaf to the next
const TOP := 0.0222
const STALK := 0.0800            # so far from the middle the stalks lie, on the cook's side
const FALL := 0.20               # seconds a leaf sails down
const ROW := 0.018               # where the vegetables stand, on the cook's side of the middle
const FLY := 0.34                # seconds a cap flies
const CORER := Vector3(0.225, 0.010, -0.119)             # the corer lies at the far edge

var wraps: Array = [null, null, null, null, null]        # Wrap or null
var s: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]          # how far each of them is rolled, as it is shown
var goal: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]       # and as it is; over 1 it is firm
var view: WrapsView
var worker := 0                  # who is rolling just now
var worked := 9.0                # seconds since
var hand_leaves := 0             # leaves still in somebody's hand here, to be drawn at `hand_at`
var hand_stuff := {}             # and filling
var hand_ml := 0.0
var hand_at := Transform3D()
var hand_kind := "leaf"          # what those in the hand are
var cups: VegView
var corer_at := Transform3D()    # the corer while somebody works with it
var corer_out := false
var _cap: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]       # 0 on it, 1 beside it
var _bits: Array = []            # what flies out: [seconds, from where, whose]
var _age: Array[float] = [9.0, 9.0, 9.0, 9.0, 9.0]
var _from: Array[Transform3D] = [Transform3D(), Transform3D(), Transform3D(), Transform3D(), Transform3D()]
var _shown: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]     # the filling as it grows
var _stir := true


func _dress() -> void:
	super._dress()
	view = WrapsView.new(MANY * 2 + 1)
	view.room(AABB(Vector3(-0.8, -0.05, -0.8), Vector3(1.6, 0.8, 1.6)))
	add_child(view)
	_first_cup()


static func slot(i: int) -> Vector3:
	return Vector3((i - 2) * STEP, TOP, STALK)


## there stands a vegetable, its open end up: x is its long way
static func stand(i: int, w: Wrap) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, (fract_(w.seed * 5.3) - 0.5) * 0.5) * Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)), Vector3((i - 2) * STEP, TOP + w.size().x, ROW))


## "" nothing on it, "leaf" what is rolled, "cup" vegetables
func group() -> String:
	for w: Wrap in wraps:
		if w:
			return "cup" if w.cup() else "leaf"
	return ""


## vegetables that nobody has cut open yet
func shut() -> int:
	return wraps.filter(func(w: Wrap) -> bool: return w != null and w.cup() and w.open < 0.5).size()


## how high the vegetables stand, over the board
func tall() -> float:
	var h := 0.0
	for w: Wrap in wraps:
		if w and w.cup():
			h = maxf(h, w.size().x * 2.0)
	return h


## the leaf under this place on the board
static func slot_at(x: float) -> int:
	return clampi(roundi(x / STEP) + 2, 0, MANY - 1)


func leaves() -> int:
	return wraps.filter(func(w: Wrap) -> bool: return w != null).size()


func filled() -> int:
	return wraps.filter(func(w: Wrap) -> bool: return w != null and w.ml() > 0.0).size()


## some of them are rolled already, or half
func begun() -> bool:
	return goal.any(func(g: float) -> bool: return g > 0.02)


## the filled ones nobody has rolled yet, from the cook's left to their right. `side`: 1 if the board's x is the cook's right, else -1
func loose(side: float) -> Array[int]:
	var out: Array[int] = []
	for k in MANY:
		var i := k if side > 0.0 else MANY - 1 - k
		if wraps[i] and wraps[i].ml() > 0.0 and goal[i] < 1.0:
			out.append(i)
	return out


## somebody else is at it
func busy(who: int) -> bool:
	return worker != who and worked < 1.0


## how high this one is, for hands
func thick(i: int) -> float:
	var w: Wrap = wraps[i]
	if w == null:
		return 0.02
	if w.cup():
		return w.size().x * 1.84 + 0.055 * (1.0 - smoothstep(0.0, 1.0, s[i])) + 0.012
	return w.girth() * 2.0 * smoothstep(0.0, 0.5, s[i]) + w.fat() * 1.6 * (1.0 - smoothstep(0.0, 0.5, s[i]))


## where its front is now
func front(i: int) -> float:
	var w: Wrap = wraps[i]
	if w and w.cup():
		return ROW - 0.07 * (1.0 - smoothstep(0.0, 1.0, s[i]))         # from where the caps lie onto the vegetables
	return STALK - Wrap.LONG * maxf(clampf(s[i], 0.0, 1.0), 0.27) * (Wrap.SHELL if w and w.kind == "onion" else 1.0)


# ---------------------------------------------------------------- what happens to it, the same words on every PC

func does(what: String, a: Array, who: int) -> void:
	worker = who
	worked = 0.0
	match what:
		"lay":                                               # [slot, seed, from where, what]
			if a.size() == 4 and a[0] is int and a[0] >= 0 and a[0] < MANY and a[1] is float and a[2] is Transform3D and a[3] is String and (a[3] == "leaf" or a[3] == "onion" or a[3] in Wrap.CUPS) and wraps[a[0]] == null:
				var w := Wrap.new()
				w.kind = a[3]
				if group() != "" and (group() == "cup") != w.cup():
					return
				w.seed = clampf(a[1], 0.0, 3.999)
				_cap[a[0]] = 0.0
				wraps[a[0]] = w
				_age[a[0]] = 0.0
				_from[a[0]] = a[2]
				_shown[a[0]] = 0.0
				s[a[0]] = 0.0
				goal[a[0]] = 0.0
				if w.cup():
					Sfx.play("wood", global_transform * slot(a[0]), 0.16, randf_range(1.25, 1.5))
					Sfx.play("knead", global_transform * slot(a[0]), 0.35, 1.3)
				else:
					Sfx.play("leaf" if w.kind == "leaf" else "squish", global_transform * slot(a[0]), 0.5 if w.kind == "leaf" else 0.25, randf_range(0.92, 1.1))
		"crack":                                             # [slot, how much]: an onion that wasn't boiled long enough
			if a.size() == 2 and a[0] is int and a[0] >= 0 and a[0] < MANY and a[1] is float and wraps[a[0]] and wraps[a[0]].kind == "onion":
				wraps[a[0]].burst = clampf(a[1], 0.0, 0.8)
				Sfx.play("snap", global_transform * slot(a[0]), 0.4, 1.3)
		"core":                                              # [slot]: the cap flies off and its inside comes out
			if a.size() == 1 and a[0] is int and a[0] >= 0 and a[0] < MANY and wraps[a[0]] and wraps[a[0]].cup() and wraps[a[0]].open < 0.5:
				var w: Wrap = wraps[a[0]]
				w.open = 1.0
				_bits.append([0.0, stand(a[0], w).origin + Vector3.UP * w.size().x, Wrap.CUPS.find(w.kind)])
				Sfx.play("knife_crisp" if w.kind != "tomato" else "knife_wet", global_transform * slot(a[0]), 0.5, randf_range(0.95, 1.15))
				Sfx.play("plop", global_transform * slot(a[0]), 0.55, randf_range(1.2, 1.5))
		"fill":                                              # [slot, parts, ml]
			if a.size() == 3 and a[0] is int and a[0] >= 0 and a[0] < MANY and wraps[a[0]] and a[1] is Dictionary and a[2] is float and Grains._fair({parts = a[1], ml = a[2], share = Color(), tint = Color()}):
				var w: Wrap = wraps[a[0]]
				var parts: Dictionary = w.fill.get("parts", {}).duplicate()
				for k: String in a[1]:
					parts[k] = parts.get(k, 0.0) + a[1][k]
				var l := Lot.look_of(parts)
				w.fill = {parts = parts, ml = minf(w.ml() + a[2], 160.0), share = l[0], tint = l[1]}
				_dye(w.fill)
		"roll":                                              # [slot, how far]
			if a.size() == 2 and a[0] is int and a[0] >= 0 and a[0] < MANY and a[1] is float and is_finite(a[1]) and wraps[a[0]]:
				if goal[a[0]] < 1.0 and a[1] >= 1.0:         # this one is closed
					Sfx.play("squish" if not wraps[a[0]].cup() else "wood", global_transform * slot(a[0]), 0.35, randf_range(1.15, 1.35))
				goal[a[0]] = clampf(a[1], 0.0, 1.4)
		"done":                                              # [number of the new thing]
			if a.size() == 1 and a[0] is int and filled() > 0 and (kitchen.thing(a[0]) == null or kitchen.thing(a[0]) is Rolls):
				_finish(a[0])
	_more = {}
	_stir = true


func _finish(id: int) -> void:
	var out: Array[Wrap] = []
	var from: Array[Transform3D] = []
	for i in MANY:
		var w: Wrap = wraps[i]
		if w == null or w.ml() <= 0.0:
			continue
		w.tight = clampf(goal[i] - 1.0, 0.0, 0.4)
		s[i] = 0.0
		goal[i] = 0.0
		if w.ml() > w.most():                                # too much of it: the leaf splits and some is left on the board
			if w.rolled():
				w.burst = clampf(0.35 + (w.ml() - w.most()) / 40.0, 0.35, 1.0)
			var keep := w.most() / w.ml()
			for k: String in w.fill.parts:
				w.fill.parts[k] *= keep
			w.fill.ml = w.most()
		out.append(w)
		from.append(Transform3D(Basis(), slot(i) - Vector3(0, TOP, Wrap.LONG * w.scale())) if w.rolled() else Transform3D(Basis(), Vector3(0, -TOP - w.girth(), 0)) * stand(i, w))
		wraps[i] = null
	var here := global_transform * Transform3D(Basis(), Vector3(0, TOP + 0.001, 0))
	var it := kitchen.thing(id) as Rolls
	if it:                                                   # they come to the others in your other hand
		var way := it.global_transform.affine_inverse() * here
		for i in from.size():
			from[i] = way * from[i]
		it.add(out, from)
	else:
		it = kitchen.make("rolls", id, here) as Rolls
		it.hold_these(out, from)


# ---------------------------------------------------------------- what one sees

func _dye(h: Dictionary) -> void:
	view.dress(h)
	if cups:
		cups.dress(h)


func _process(dt: float) -> void:
	worked += dt
	var moving := not _bits.is_empty() or corer_out
	for i in MANY:
		var off_by := absf(goal[i] - s[i])
		moving = moving or off_by > 0.0005
		s[i] = goal[i] if off_by <= 0.0005 else lerpf(s[i], goal[i], 1.0 - exp(-dt * 26.0))
		var w: Wrap = wraps[i]
		if w:
			_age[i] += dt
			var g := clampf(w.ml() / 90.0, 0.0, 1.0)
			moving = moving or _age[i] < FALL + 0.1 or absf(_shown[i] - g) > 0.001
			_shown[i] = lerpf(_shown[i], g, 1.0 - exp(-dt * 20.0))
			if w.cup():
				var off := w.open * (1.0 - smoothstep(0.0, 1.0, clampf(s[i] * 1.25, 0.0, 1.0)))
				if absf(_cap[i] - off) > 0.001:
					moving = true
				_cap[i] = move_toward(_cap[i], off, dt / (FLY if goal[i] < 0.01 else 0.07))
	if not moving and not _stir and hand_leaves == 0 and hand_ml <= 0.0:
		return
	_stir = false
	var n := 0
	var m := 1                                               # the corer is the first
	for i in MANY:
		var w: Wrap = wraps[i]
		if w == null:
			continue
		var t := clampf(_age[i] / (FALL if w.rolled() else FALL * 1.3), 0.0, 1.0)
		var at := Transform3D(Basis(Vector3.UP, (fract_(w.seed * 7.7) - 0.5) * 0.16 * (1.0 - smoothstep(0.0, 0.4, s[i]))), slot(i)) if w.rolled() else stand(i, w)
		if t < 1.0:
			var e := 1.0 - (1.0 - t) * (1.0 - t)
			at = Transform3D(Basis(_from[i].basis.get_rotation_quaternion().slerp(at.basis.get_rotation_quaternion(), e)), _from[i].origin.lerp(at.origin, e) + Vector3.UP * 0.02 * sin(t * PI))
		var full := w.ml()
		if _more and _more.slot == i:                        # it is just falling
			full += _more.ml
			w = Wrap.new()
			w.kind = wraps[i].kind
			w.open = wraps[i].open
			w.burst = wraps[i].burst
			w.seed = wraps[i].seed
			w.fill = {ml = full}
		if w.cup():
			cups.put(m, at, w, _cap[i], w.level() * clampf(_shown[i] * 90.0 / maxf(full, 0.01), 0.0, 1.0) if full > 0.0 else 0.0)
			m += 1
			continue
		view.put(n, at, w, s[i] if full > 0.0 else 0.0, sqrt(clampf(_shown[i] * 90.0 / maxf(full, 0.01), 0.0, 1.0)) if full > 0.0 else 0.0)
		n += 1
	for k in hand_leaves:                                    # still in the hand
		var w := Wrap.new()
		if hand_kind == "cup":
			w.kind = Wrap.CUPS[(k * 3 + leaves()) % 4]
			w.seed = 0.13 + k * 0.17
			cups.put(m, hand_at * Transform3D(Basis(Vector3.UP, 0.9 + k * 1.2), Vector3((k % 2) * 0.05 - 0.025, -0.012 + 0.03 * (k / 2), 0.02 * (k % 3) - 0.02)), w)
			m += 1
			continue
		if hand_kind == "onion":
			continue
		w.seed = (k % 2) + 0.13 + k * 0.17
		view.put(n, hand_at * Transform3D(Basis(Vector3.UP, (k - 2) * 0.16), Vector3(0, -0.0015 * k, 0)), w, 0.0, 0.0)
		n += 1
	if hand_kind == "onion" and hand_leaves > 0:             # an onion that gets smaller with every shell
		cups.thing(m, hand_at * Transform3D(Basis(Vector3.UP, 0.5).scaled(Vector3.ONE * (0.72 + 0.10 * hand_leaves)), Vector3.ZERO), "bulb", 0.3)
		m += 1
	if hand_ml > 1.0:
		var w := Wrap.new()
		w.fill = {ml = hand_ml * 0.55}
		view.put(n, hand_at, w, 0.0)
		view.hide_leaf(n)
		n += 1
	view.count(n)
	if cups:
		for b: Array in _bits:                               # what comes out flies over the bowls and off the table
			b[0] += dt
			var q: Vector3 = b[1] + Vector3(0.10 * (fract_(b[1].x * 37.0) - 0.5), 1.6, -1.05) * float(b[0]) + Vector3.DOWN * 3.2 * float(b[0]) * float(b[0])
			cups.thing(m, Transform3D(Basis(Vector3(0.3, 0.2, 1).normalized(), 1.4 + float(b[0]) * 14.0), q), "core", 0.0, b[2])
			m += 1
		_bits = _bits.filter(func(b: Array) -> bool: return b[0] < 0.62)
		cups.thing(0, corer_at if corer_out else Transform3D(Basis(), CORER + Vector3.UP * TOP), "corer")
		cups.count(m)
	var on := 1.0 if skin.material_overlay else 0.0
	if view.lit != on:
		view.light_up(on)
		if cups:
			cups.light_up(on)


func _first_cup() -> void:
	cups = VegView.new(MANY * 3 + 2)
	cups.room(AABB(Vector3(-0.8, -0.35, -1.0), Vector3(1.6, 1.1, 1.8)))
	add_child(cups)
	for w: Wrap in wraps:
		if w and w.fill:
			cups.dress(w.fill)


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
	_bits.clear()
	corer_out = false
	s.fill(0.0)
	goal.fill(0.0)
	hand_leaves = 0
	hand_ml = 0.0
	_stir = true


func pack() -> PackedByteArray:
	return var_to_bytes([PackedFloat32Array(goal), wraps.map(func(w: Wrap) -> Variant: return w.pack() if w else null)])


func unpack(data: PackedByteArray) -> void:
	clear()
	var all: Variant = bytes_to_var(data) if data else null
	if all is Array and all.size() == 2 and all[1] is Array and all[1].size() == MANY:
		for i in MANY:
			goal[i] = clampf(all[0][i], 0.0, 1.4) if all[0] is PackedFloat32Array and all[0].size() == MANY else 0.0
			s[i] = goal[i]
			wraps[i] = Wrap.from(all[1][i]) if all[1][i] is Array else null
			_age[i] = 9.0
			if wraps[i]:
				_shown[i] = clampf(wraps[i].ml() / 90.0, 0.0, 1.0)
				_cap[i] = wraps[i].open
				if wraps[i].fill:
					_dye(wraps[i].fill)
