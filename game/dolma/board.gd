class_name RollBoard
extends DolmaThing
## The board where dolma are made, one after the other: a leaf is laid on it, gets its filling and is rolled up, or a vegetable stands on it, is
## cut open, filled and closed. One cook uses the middle, a second one the place beside it. What lies on it is not made of things: it belongs
## to the board, and every player's board hears the same few words about it (see DolmaStation.tell).

const MANY := 3
const STEP := 0.130              # from one place to the next
const TOP := 0.0222
const STALK := 0.0800            # so far from the middle the stalk lies, on the side of whoever laid it
const ROW := 0.030               # where a vegetable stands, on the same side
const BESIDE := 0.072            # its cap lies so far behind it
const HALF := 0.205              # the board is twice as long
const CORER := Vector3(0.105, 0.010, -0.122)             # the corer lies at the far edge

var wraps: Array = [null, null, null]                    # Wrap or null
var s: Array[float] = [0.0, 0.0, 0.0]                    # how far each of them is rolled, as it is shown
var goal: Array[float] = [0.0, 0.0, 0.0]                 # and as it is; over 1 it is firm
var turned: Array[bool] = [false, false, false]          # laid from the other side of the table
var capped: Array[int] = [0, 0, 0]                       # 0 the cap is on it, 1 it lies behind it, 2 somebody has it
var worker: Array[int] = [0, 0, 0]                       # who works on it
var worked: Array[float] = [9.0, 9.0, 9.0]               # seconds since
var corer_away := 0.0                                    # seconds until it is back by itself, if nobody brings it
var view: WrapsView
var cups: VegView
var _settle: Array[float] = [9.0, 9.0, 9.0]              # seconds since it was laid down
var _from: Array[Transform3D] = [Transform3D(), Transform3D(), Transform3D()]
var _shown: Array[float] = [0.0, 0.0, 0.0]               # the filling as it grows
var _stir := true
static var _cut: ArrayMesh


func _dress() -> void:
	super._dress()
	if _cut == null:
		_cut = _shorter(skin.mesh, HALF)
	skin.mesh = _cut
	view = WrapsView.new(MANY)
	view.room(AABB(Vector3(-0.4, -0.05, -0.4), Vector3(0.8, 0.4, 0.8)))
	add_child(view)
	cups = VegView.new(MANY * 2 + 1)
	cups.room(AABB(Vector3(-0.4, -0.05, -0.4), Vector3(0.8, 0.4, 0.8)))
	add_child(cups)


## one leaf at a time needs no long board. Its ends stay as they are, what is between them is cut out, picture and all
static func _shorter(m: Mesh, half: float) -> ArrayMesh:
	var out := ArrayMesh.new()
	for i in m.get_surface_count():
		var a := m.surface_get_arrays(i)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var long := 0.0
		for p in v:
			long = maxf(long, absf(p.x))
		var by := long - half
		var new_uv := uv.duplicate()
		for k in range(0, ix.size(), 3):                     # each face has its picture lying straight on it: how that runs along x
			var o := ix[k]
			var e1 := v[ix[k + 1]] - v[o]
			var e2 := v[ix[k + 2]] - v[o]
			var n := e1.cross(e2)
			var d := n.length_squared()
			if d < 1e-16:
				continue
			var x := Vector3.RIGHT - n * (n.x / d)
			var g := (uv[ix[k + 1]] - uv[o]) * (x.cross(e2).dot(n) / d) + (uv[ix[k + 2]] - uv[o]) * (e1.cross(x).dot(n) / d)
			for c in 3:
				new_uv[ix[k + c]] = uv[ix[k + c]] - g * by * signf(v[ix[k + c]].x)
		for j in v.size():
			v[j].x -= by * signf(v[j].x)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_TEX_UV] = new_uv
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out


# ---------------------------------------------------------------- where things are on it

## A leaf's own space there: its stalk is the zero, and it runs away from whoever laid it
func spot(i: int, over := false) -> Transform3D:
	var way := -1.0 if turned[i] or over else 1.0
	return Transform3D(Basis(Vector3.UP, 0.0 if way > 0.0 else PI), Vector3((i - 1) * STEP, TOP, STALK * way))


## there stands a vegetable, its open end up: x is its long way
func stand(i: int, w: Wrap) -> Transform3D:
	var way := -1.0 if turned[i] else 1.0
	return Transform3D(Basis(Vector3.UP, (fract_(w.seed * 5.3) - 0.5) * 0.5) * UPRIGHT, Vector3((i - 1) * STEP, TOP + w.size().x, ROW * way))


const UPRIGHT := Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1))


## its cap, on it or behind it
func cap_at(i: int, w: Wrap, off: bool) -> Transform3D:
	var t := stand(i, w)
	if off:
		return Transform3D(t.basis, Vector3(t.origin.x, TOP + 0.0005, t.origin.z - BESIDE * (-1.0 if turned[i] else 1.0)))
	return t * Transform3D(Basis(), Vector3(VegView.rim(w.kind), 0, 0))


## the middle of what is rolled up there, or of the vegetable
func middle(i: int) -> Transform3D:
	var w: Wrap = wraps[i]
	if w.cup():
		return stand(i, w)
	return spot(i) * Transform3D(Basis(), Vector3(0, w.girth(), -Wrap.LONG * w.scale()))


## the place under this point of the board
static func slot_at(x: float) -> int:
	return clampi(roundi(x / STEP) + 1, 0, MANY - 1)


func leaves() -> int:
	return wraps.filter(func(w: Wrap) -> bool: return w != null).size()


func filled() -> int:
	return wraps.filter(func(w: Wrap) -> bool: return w != null and w.ml() > 0.0).size()


## somebody else is at it
func busy(i: int, who: int) -> bool:
	return worker[i] != 0 and worker[i] != who and worked[i] < 1.5


## where this cook goes on: with what lies there and nobody else works on, the nearest to `x` first. -1: nothing is begun
func begun(x: float, who: int) -> int:
	var best := -1
	var least := INF
	for i in MANY:
		if wraps[i] and not busy(i, who) and absf(x - (i - 1) * STEP) < least:
			least = absf(x - (i - 1) * STEP)
			best = i
	return best


## where the next one goes: into the middle, and beside it while somebody else works there. -1: the board is full
func open_place(x: float, who: int) -> int:
	var best := -1
	var least := INF
	for i in MANY:
		var cost := absf(x - (i - 1) * STEP) * 0.1 + (0.0 if i == 1 else 1.0)
		for k in MANY:
			if k != i and absi(k - i) == 1 and busy(k, who):
				cost += 0.5
		if wraps[i] == null and not busy(i, who) and cost < least:
			least = cost
			best = i
	return best


## how high this one is, for hands
func thick(i: int) -> float:
	var w: Wrap = wraps[i]
	if w == null:
		return 0.02
	if w.cup():
		return w.size().x * 2.0
	return w.girth() * 2.0 * smoothstep(0.0, 0.5, s[i]) + w.fat() * 1.6 * (1.0 - smoothstep(0.0, 0.5, s[i]))


## how far from the stalk its front is now, while it is rolled
func front(i: int) -> float:
	var w: Wrap = wraps[i]
	return Wrap.LONG * maxf(clampf(s[i], 0.0, 1.0), 0.27) * (w.scale() if w else 1.0)


# ---------------------------------------------------------------- what happens to it, the same words on every PC

func _has(a: Array, kinds: Array) -> bool:
	if a.size() != kinds.size():
		return false
	for i in a.size():
		if typeof(a[i]) != kinds[i] or a[i] is float and not is_finite(a[i]):
			return false
	return a[0] is int and a[0] >= 0 and a[0] < MANY and wraps[a[0]] != null


func does(what: String, a: Array, who: int) -> void:
	var carry := DolmaStation.at(kitchen).carry
	if a and a[0] is int and a[0] >= 0 and a[0] < MANY and what != "corer":
		worker[a[0]] = who
		worked[a[0]] = 0.0
	match what:
		"at":                                                # [slot]: somebody works there now
			pass
		"lay":                                               # [slot, seed, what, from the other side, the hand that lays it or -1]
			if a.size() == 5 and a[0] is int and a[0] >= 0 and a[0] < MANY and a[1] is float and is_finite(a[1]) and a[2] is String and a[3] is bool and a[4] is int and (a[2] == "leaf" or a[2] == "onion" or a[2] in Wrap.CUPS):
				var from: Variant = carry.gives(who, a[4]) if a[4] >= 0 else null
				if wraps[a[0]]:
					return
				var w := Wrap.new()
				w.kind = a[2]
				w.seed = clampf(a[1], 0.0, 3.999)
				_put(a[0], w, a[3], from, 0.0)
				if w.cup():
					Sfx.play("wood", global_transform * spot(a[0]).origin, 0.16, randf_range(1.25, 1.5))
					Sfx.play("knead", global_transform * spot(a[0]).origin, 0.35, 1.3)
				else:
					Sfx.play("leaf" if w.kind == "leaf" else "squish", global_transform * spot(a[0]).origin, 0.5 if w.kind == "leaf" else 0.25, randf_range(0.92, 1.1))
		"crack":                                             # [slot, how much]: an onion that wasn't boiled long enough
			if _has(a, [TYPE_INT, TYPE_FLOAT]) and wraps[a[0]].kind == "onion":
				wraps[a[0]].burst = clampf(a[1], 0.0, 0.8)
				Sfx.play("snap", global_transform * spot(a[0]).origin, 0.4, 1.3)
		"cap":                                               # [slot, 0 onto it, 1 behind it, 2 into the hand; which hand]
			if _has(a, [TYPE_INT, TYPE_INT, TYPE_INT]) and wraps[a[0]].cup() and a[1] >= 0 and a[1] <= 2:
				if a[1] == 2:
					carry.takes(who, a[2], "cap", wraps[a[0]], global_transform * cap_at(a[0], wraps[a[0]], capped[a[0]] == 1))
				elif carry.what(who, a[2]) == "cap":
					carry.gives(who, a[2])
				capped[a[0]] = a[1]
				if a[1] == 1:
					Sfx.play("wood", global_transform * spot(a[0]).origin, 0.12, 1.6)
		"corer":                                             # [the hand that takes it, or -1 - hand: it lies there again]
			if a.size() == 1 and a[0] is int:
				if a[0] >= 0:
					carry.takes(who, a[0], "corer", null, global_transform * corer_place())
					corer_away = 4.0
				else:
					carry.gives(who, -1 - a[0])
					corer_away = 0.0
				Sfx.play("wood", global_transform * CORER, 0.25, 1.4)
		"core":                                              # [slot, the hand with the corer or -1]: its inside comes out
			if _has(a, [TYPE_INT, TYPE_INT]) and wraps[a[0]].cup() and wraps[a[0]].open < 0.5:
				var w: Wrap = wraps[a[0]]
				w.open = 1.0
				carry.plug(who, a[1], Wrap.CUPS.find(w.kind))
				if a[1] < 0:
					capped[a[0]] = 1
				Sfx.play("knife_crisp" if w.kind != "tomato" else "knife_wet", global_transform * spot(a[0]).origin, 0.5, randf_range(0.95, 1.15))
				Sfx.play("plop", global_transform * spot(a[0]).origin, 0.55, randf_range(1.2, 1.5))
		"plug":                                              # [slot, hand]: and falls beside the table
			if _has(a, [TYPE_INT, TYPE_INT]):
				carry.plug(who, a[1], -1)
		"fill":                                              # [slot, parts, ml]
			if _has(a, [TYPE_INT, TYPE_DICTIONARY, TYPE_FLOAT]) and Grains._fair({parts = a[1], ml = a[2], share = Color(), tint = Color()}):
				var w: Wrap = wraps[a[0]]
				var parts: Dictionary = w.fill.get("parts", {}).duplicate()
				for k: String in a[1]:
					parts[k] = parts.get(k, 0.0) + a[1][k]
				var l := Lot.look_of(parts)
				w.fill = {parts = parts, ml = minf(w.ml() + a[2], 160.0), share = l[0], tint = l[1]}
				_dye(w.fill)
		"roll":                                              # [slot, how far]
			if _has(a, [TYPE_INT, TYPE_FLOAT]):
				if goal[a[0]] < 1.0 and a[1] >= 1.0:         # this one is closed
					Sfx.play("squish" if not wraps[a[0]].cup() else "wood", global_transform * spot(a[0]).origin, 0.35, randf_range(1.15, 1.35))
				goal[a[0]] = clampf(a[1], 0.0, 1.4)
		"take":                                              # [slot, hand]: the finished one is in that hand
			if _has(a, [TYPE_INT, TYPE_INT]) and wraps[a[0]].ml() > 0.0:
				var from := global_transform * middle(a[0])
				carry.takes(who, a[1], "wrap", _closed(a[0]), from)
		"back":                                              # [slot, hand, from the other side]: it was only looked at
			if a.size() == 3 and a[0] is int and a[0] >= 0 and a[0] < MANY and a[1] is int and a[2] is bool and wraps[a[0]] == null and carry.wrap(who, a[1]):
				var w := carry.wrap(who, a[1])
				var from: Transform3D = carry.gives(who, a[1])
				_put(a[0], w, a[2], from * Transform3D(Basis(), Vector3(0, -w.girth(), Wrap.LONG * w.scale())) if w.rolled() else from, 1.0 + w.tight)
				_shown[a[0]] = clampf(w.ml() / 90.0, 0.0, 1.0)
				_dye(w.fill)
		"done":                                              # [slot, number of the thing it becomes]
			if _has(a, [TYPE_INT, TYPE_INT]) and wraps[a[0]].ml() > 0.0 and kitchen.thing(a[1]) == null:
				var at := global_transform * middle(a[0])
				var w := _closed(a[0])
				if w.cup():
					at = Transform3D(global_basis, at.origin)
				var it := kitchen.make("rolls", a[1], at.translated(Vector3.DOWN * (w.girth() - 0.001))) as Rolls
				it.hold_these([w] as Array[Wrap])
	_stir = true


func _put(i: int, w: Wrap, over: bool, from: Variant, how_far: float) -> void:
	wraps[i] = w
	turned[i] = over
	capped[i] = 0
	s[i] = how_far
	goal[i] = how_far
	_shown[i] = 0.0
	_settle[i] = 9.0
	if from is Transform3D:
		_settle[i] = 0.0
		_from[i] = global_transform.affine_inverse() * (from as Transform3D)


## it is finished and leaves the board, as it is now
func _closed(i: int) -> Wrap:
	var w: Wrap = wraps[i]
	w.tight = clampf(goal[i] - 1.0, 0.0, 0.4)
	if w.ml() > w.most():                                    # too much of it: the leaf splits and some is left on the board
		if w.rolled():
			w.burst = clampf(0.35 + (w.ml() - w.most()) / 40.0, 0.35, 1.0)
		var keep := w.most() / w.ml()
		for k: String in w.fill.parts:
			w.fill.parts[k] *= keep
		w.fill.ml = w.most()
	wraps[i] = null
	s[i] = 0.0
	goal[i] = 0.0
	capped[i] = 0
	return w


static func corer_place() -> Transform3D:
	return Transform3D(Basis(), CORER + Vector3.UP * TOP)


# ---------------------------------------------------------------- what one sees

func _dye(h: Dictionary) -> void:
	view.dress(h)
	cups.dress(h)


func _process(dt: float) -> void:
	corer_away = maxf(0.0, corer_away - dt)
	var moving := corer_away > 0.0
	for i in MANY:
		worked[i] += dt
		var off_by := absf(goal[i] - s[i])
		moving = moving or off_by > 0.0005
		s[i] = goal[i] if off_by <= 0.0005 else lerpf(s[i], goal[i], 1.0 - exp(-dt * 26.0))
		if wraps[i]:
			_settle[i] += dt
			var g := clampf(wraps[i].ml() / 90.0, 0.0, 1.0)
			moving = moving or _settle[i] < DolmaCarry.SETTLES + 0.1 or absf(_shown[i] - g) > 0.001
			_shown[i] = move_toward(_shown[i], g, dt * 3.4)
	var on := 1.0 if skin.material_overlay else 0.0
	if view.lit != on:
		view.light_up(on)
		cups.light_up(on)
	if not moving and not _stir:
		return
	_stir = moving
	var n := 0
	var m := 0
	for i in MANY:
		var w: Wrap = wraps[i]
		if w == null:
			continue
		var at := spot(i) * Transform3D(Basis(Vector3.UP, (fract_(w.seed * 7.7) - 0.5) * 0.16 * (1.0 - smoothstep(0.0, 0.4, s[i]))), Vector3.ZERO) if w.rolled() else stand(i, w)
		var e := smoothstep(0.0, 1.0, clampf(_settle[i] / DolmaCarry.SETTLES, 0.0, 1.0))
		if e < 1.0:
			at = _from[i].orthonormalized().interpolate_with(at, e)
		var full := w.ml()
		var part := clampf(_shown[i] * 90.0 / maxf(full, 0.01), 0.0, 1.0) if full > 0.0 else 0.0
		if w.cup():
			cups.put(m, at, w, capped[i] > 0, w.level() * part)
			m += 1
			if capped[i] == 1:
				cups.cap(m, cap_at(i, w, true), w)
				m += 1
			continue
		view.put(n, at, w, s[i] if full > 0.0 else 0.0, sqrt(part), e)
		n += 1
	if corer_away <= 0.0:
		cups.thing(m, corer_place(), "corer")
		m += 1
	view.count(n)
	cups.count(m)


static func fract_(x: float) -> float:
	return x - floorf(x)


func clear() -> void:
	for i in MANY:
		wraps[i] = null
		s[i] = 0.0
		goal[i] = 0.0
		worker[i] = 0
		worked[i] = 9.0
		capped[i] = 0
	corer_away = 0.0
	_stir = true


func pack() -> PackedByteArray:
	return var_to_bytes([PackedFloat32Array(goal), wraps.map(func(w: Wrap) -> Variant: return w.pack() if w else null), turned, capped])


func unpack(data: PackedByteArray) -> void:
	clear()
	var all: Variant = bytes_to_var(data) if data else null
	if not all is Array or all.size() != 4 or not all[0] is PackedFloat32Array or all[0].size() != MANY:
		return
	for k in range(1, 4):
		if not all[k] is Array or all[k].size() != MANY:
			return
	for i in MANY:
		goal[i] = clampf(all[0][i], 0.0, 1.4) if is_finite(all[0][i]) else 0.0
		s[i] = goal[i]
		wraps[i] = Wrap.from(all[1][i]) if all[1][i] is Array else null
		turned[i] = all[2][i] is bool and all[2][i]
		capped[i] = clampi(all[3][i], 0, 1) if all[3][i] is int else 0
		_settle[i] = 9.0
		if wraps[i]:
			_shown[i] = clampf(wraps[i].ml() / 90.0, 0.0, 1.0)
			if wraps[i].fill:
				_dye(wraps[i].fill)
