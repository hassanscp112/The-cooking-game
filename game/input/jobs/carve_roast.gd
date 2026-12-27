extends HandJob
## A knife on what hangs on the cord. It waits over the side you see; press and pull down, and one long slice comes off and falls into the pan.
## Up again, and the next one is ready. A short click does one stroke by itself, and so does simply holding it. The wheel or a second finger turns the meat.
## Near the bone there is nothing more to take: turn it, there is more on the other side.

const PULL := 0.95               # metres down for a movement as high as the picture
const THICK := [0.0100, 0.0135, 0.0175, 0.0220, 0.0270, 0.0330]      # a slice is as thin as it can be and still something to eat
const GOOD := 0.130              # kilos: from this weight on it is
const LEAST := 0.0045            # a thinner one isn't worth it
const BONE := 0.013              # so near to the bone the knife doesn't go
const OVER := 0.022              # it waits so high over the slice
const CREEPS := 0.26             # metres a second, while you only hold it
const FAST := 1.05               # at most
const SAWS := 0.045              # to and fro meanwhile

enum { READY, DOWN, BACK }

const LEANS := [0.0, 0.10, 0.20, 0.30, 0.42, -0.10, -0.22]      # radians: the cut follows the meat, which gets thicker further down

var _r: Roast
var _n := Vector3.BACK           # towards the cook: the slice is on this side
var _up := Vector3.UP            # the way of the stroke, along the cut
var _t := Vector3.RIGHT          # and across it
var _lean := 0.0
var _d := 0.0                    # where the cut is along _n
var _prey: Array[Food] = []
var _high := Vector2.ZERO        # the slice's lowest and highest place along _up
var _mid := Vector3.ZERO         # a place in the cut, at 0 along _up
var _y := 1.0                    # where the edge is along _up
var _v := 0.0
var _state := READY
var _pressed := false
var _owes := false               # a click: one stroke by itself
var _pull := 0.0                 # so far the hand is ahead
var _rest := 0.0                 # seconds since the hand moved
var _saw := 0.0
var _stroke := 0.0
var _wait := 0.0
var _skins := {}                 # part -> [its shape, places on its skin, the way each looks and how large it is], see _skin()


func title() -> String:
	return "carve"


func motion() -> String:
	return "down"


func _cuts() -> Node:
	return f.cook.kitchen.get_node_or_null("Cuts")


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or not held.kind in _cuts_with() or _cuts() == null or held.cargo:
		return null
	_r = Roast.at(f.cook.kitchen)
	if _r == null or _r.hung == null:
		return null
	if _state != READY:                                          # the stroke of a click runs to its end
		return _r.hung
	return _r.hung if _r.meant(hit, f.cook.head) else null


func _cuts_with() -> Array:
	return ["knife", "long_knife", "cleaver"]


# ------------------------------------------------------------ where the slice is

## The side you see, and how much one can take there. Of all ways to lean the blade, and of all depths, the one that gives the broadest slice
func _find() -> void:
	var c := _r.hook.global_position
	var see := f.cook.head - c
	var flat := Vector3(see.x, 0, see.z).normalized()
	var parts := _r.parts()
	var pts: Array[PackedVector3Array] = []
	var skins: Array[Array] = []
	for l in parts:
		pts.append(l.global_transform * l._pts)
		var s := _skin(l)
		skins.append([l.global_transform * (s[1] as PackedVector3Array), Transform3D(l.global_basis, Vector3.ZERO) * (s[2] as PackedVector3Array)])
	_t = flat.cross(Vector3.UP)
	_prey.clear()
	var best := 0.0
	for lean: float in LEANS:
		best = _try(flat, lean, parts, pts, skins, best)


## The skin of a part in about a hundred pieces, as large as two fingers: enough to know what a slice weighs before it is cut
func _skin(l: Limb) -> Array:
	if _skins.has(l) and _skins[l][0] == l.lump:
		return _skins[l]
	var at := {}
	var way := {}
	var big := {}
	var m := l.lump
	for i in range(0, m.t.size(), 3):
		var a := l.form * (m.p[m.t[i]] - l.mid)
		var b := l.form * (m.p[m.t[i + 1]] - l.mid)
		var c := l.form * (m.p[m.t[i + 2]] - l.mid)
		var w := (b - a).cross(c - a) * 0.5
		var s := w.length()
		var k := Vector3i(((a + b + c) / 3.0 / 0.022).round())
		at[k] = at.get(k, Vector3.ZERO) + (a + b + c) / 3.0 * s
		way[k] = way.get(k, Vector3.ZERO) + w
		big[k] = big.get(k, 0.0) + s
	var places := PackedVector3Array()
	var ways := PackedVector3Array()
	for k: Vector3i in at:
		if big[k] > 0.0:
			places.append(at[k] / big[k])
			ways.append(way[k])
	for o: Variant in _skins.keys():
		if not is_instance_valid(o):
			_skins.erase(o)
	_skins[l] = [m, places, ways]
	return _skins[l]


## The thinnest good slice with the blade leaning like this. If it is a broader one than the best so far, it is the one. Gives back how broad the best is
func _try(flat: Vector3, lean: float, parts: Array[Limb], pts: Array[PackedVector3Array], skins: Array[Array], best: float) -> float:
	var n := (flat * cos(lean) + Vector3.UP * sin(lean)).normalized()
	var up := _t.cross(n)
	var front := -INF
	var fronts := PackedFloat32Array()
	for w in pts:
		var most := -INF
		for p in w:
			most = maxf(most, p.dot(n))
		fronts.append(most)
		front = maxf(front, most)
	var bone := -INF
	for i in parts.size():
		if fronts[i] > front - 0.03:                                 # what lies deeper is not in this slice, and its bone in nobody's way
			for b: Vector3 in parts[i].traits.get("bone", []):
				bone = maxf(bone, (parts[i].global_transform * (parts[i].form * (b - parts[i].mid))).dot(n))
	var room := front - bone - BONE if bone > -INF else INF
	if room < LEAST:
		return best
	var high_ := PackedFloat32Array()                                # how far each piece of skin stands out over the deepest cut, and how much meat is behind it
	var much := PackedFloat32Array()
	for i in parts.size():
		var places: PackedVector3Array = skins[i][0]
		var ways: PackedVector3Array = skins[i][1]
		for k in places.size():
			var h := front - places[k].dot(n)
			if h < THICK[-1]:
				high_.append(h)
				much.append(ways[k].dot(n) * parts[i].density)
	var deep := 0.0
	var kilos := 0.0
	for thick: float in THICK:
		deep = minf(thick, room)
		kilos = 0.0
		for k in high_.size():
			if high_[k] < deep:
				kilos += (deep - high_[k]) * much[k]
		if kilos >= GOOD or thick >= room:
			break
	var broad := kilos / deep * minf(1.0, kilos / GOOD) * (1.12 if lean == _lean else 1.0)      # it doesn't swing to and fro between two that are as good
	if broad <= best:
		return best
	var d := front - deep
	var lo := Vector2(INF, INF)
	var hi := -lo
	var prey: Array[Food] = []
	for i in parts.size():
		if fronts[i] - d < LEAST * 0.6 or parts[i].volume() < Food.LEAST:
			continue
		var back := INF
		for p in pts[i]:
			back = minf(back, p.dot(n))
			if p.dot(n) > d - 0.003:
				var q := Vector2(p.dot(_t), p.dot(up))
				lo = lo.min(q)
				hi = hi.max(q)
		if d - back > 0.006:
			prey.append(parts[i])
	if prey.is_empty():
		return best
	_lean = lean
	_n = n
	_up = up
	_d = d
	_prey = prey
	_high = Vector2(lo.y, hi.y)
	_mid = _t * (lo.x + hi.x) * 0.5 + n * d
	return broad


func _place() -> Vector3:
	return _mid + _up * _y


func hover(dt: float) -> Variant:
	if _r == null or _r.hung == null:
		return null
	_pressed = false
	if _state != READY or _owes:
		_run(dt)
		return _pose()
	if f.turn != 0.0:
		_r.flick(f.turn * 1.6)
	_find()
	_pull = 0.0
	if _prey.is_empty():
		_mid = _r.hook.global_position + _n * 0.20
		_up = Vector3.UP
		_y = -0.05
		_high = Vector2(-0.40, -0.10)
		return _pose()
	for l in _prey:
		_cuts().mark(l, _n, _place())
	_y = _high.y + OVER
	return _pose()


func begin(_on: Item, _at: Vector3) -> void:
	_pressed = true
	_owes = true
	_pull = 0.0
	_rest = 0.0
	if _state == READY:
		_y = maxf(_y, _high.y + 0.004)


func frame(dt: float, drag: Vector2) -> Transform3D:
	if _r.hung == null:
		return _pose()
	if drag.length() > 0.0005:
		_rest = 0.0
	_rest += dt
	_pull = clampf(_pull + drag.y * PULL, -0.10, 0.10)
	_stroke += drag.x * 0.25
	if f.turn != 0.0 and _state != DOWN:
		_r.flick(f.turn * 1.6)
	_run(dt)
	return _pose()


## one frame of the stroke
func _run(dt: float) -> void:
	_stroke *= exp(-4.0 * dt)
	match _state:
		READY:
			_find()
			if _prey.is_empty():
				_owes = false
				return
			var calm := _r.still(dt)
			_y = lerpf(_y, _high.y + OVER * 0.4, 1.0 - exp(-14.0 * dt))
			for l in _prey:
				_cuts().mark(l, _n, _place())
			_wait += dt
			if (_owes or _pressed and (_pull > 0.004 or _rest > 0.45)) and calm and (_here() or _wait > 0.5):
				_state = DOWN
				_owes = false
				_wait = 0.0
				_v = 0.0
				_saw = 0.0
				_cuts().new_stroke()
				for l in _prey:
					f.cook.kitchen.claim(l)
					_cuts().prepare(l, _n, _place())
		DOWN:
			_r.still(dt)
			var mine: Array[Food] = []
			for l in _prey:
				if is_instance_valid(l):
					mine.append(l)
			_cuts().mean_it(mine, -_n, _n, _place(), Vector3.UP, true)
			var go := CREEPS * 1.5 if not _pressed else CREEPS if _rest > 0.25 else 0.0
			if _pressed:
				go += _pull * 14.0
				_pull = move_toward(_pull, 0.0, absf(_pull) * 14.0 * dt)
			_v = lerpf(_v, clampf(go, -FAST, FAST), 1.0 - exp(-22.0 * dt))
			var by := _v * dt
			_y = minf(_y - by, _high.y + OVER)
			_saw += absf(by)
			if _y < _lowest() - (0.055 if _cuts().bite() else 0.012):
				_state = BACK
				_wait = 0.0
				_pull = 0.0
			elif _y > _high.y + OVER * 0.8 and _pull < -0.02:           # pulled out again
				_state = READY
		BACK:
			_wait += dt
			if _pressed and _pull > 0.0:
				_pull = 0.0
			var up := 1.0 if _wait > 0.30 or _pull < -0.01 else 0.0
			_y += up * minf(FAST, 0.5 - _pull * 14.0) * dt
			_pull = move_toward(_pull, 0.0, absf(_pull) * 8.0 * dt)
			if not _pressed and _wait > 0.35 or _y >= _high.y:
				_state = READY
				_wait = 0.0


## How deep the stroke has to go. _find() goes by the corners of the skin, and a flat side between two of them can reach a hand further down:
## the cut itself knows, as soon as the blade is in it
func _lowest() -> float:
	var y := _high.x
	for l in _prey:
		var s: Variant = _cuts().slits.get(l.id) if is_instance_valid(l) else null
		if s:
			for q: Vector3 in s.rim:
				y = minf(y, (l.global_transform * (l.form * (q - l.mid))).dot(_up))
	return y


func _edge() -> Vector3:
	var e: Array = _cuts().edge_of(f.hand().held)
	return f.hand().held.global_transform * (e[0] as Vector3).lerp(e[1], 0.55)


func _here() -> bool:
	var off := _edge() - _place()
	return absf(off.dot(_n)) < 0.006 and off.length() < 0.05


## the blade across the picture, its tip to the left, its edge down. On the way back it stands off the meat
func _pose() -> Transform3D:
	var knife := f.hand().held
	var e: Array = _cuts().edge_of(knife)
	var tip := _t if _t.dot(f.cook.facing().x) < 0.0 else -_t      # to the cook's left
	var nod := 0.20 * smoothstep(_high.x, _high.x + 0.12, _y)       # its tip hangs a little, and at the end it lies level
	var z := -(tip * cos(nod) - _up * sin(nod))
	var x := _up.cross(z).normalized()
	var own := Basis(Quaternion(((e[1] as Vector3) - (e[0] as Vector3)).normalized(), Vector3.FORWARD))
	var b := Basis(x, z.cross(x), z) * own
	var c := (e[0] as Vector3).lerp(e[1], 0.55)
	var off := _n * (0.035 * smoothstep(0.0, 0.2, _wait) if _state == BACK else 0.0)
	return Transform3D(b, _place() + off + tip * (_stroke + SAWS * sin(_saw * TAU / 0.16) if _state == DOWN else _stroke) - b * c)


func work_at() -> Vector3:
	return _mid + _up * lerpf(_high.x, _high.y, 0.45)


func near() -> float:
	return 0.66


func low() -> float:
	return 0.25


func end(_moved: float, _seconds: float) -> void:
	_pressed = false
	if _state == READY and _prey.is_empty():
		_owes = false
