class_name DolmaCarry
extends Node3D
## What cooks have between their fingers at the rice table: one leaf, a pinch of filling, a finished roll, a cap, the corer. It is no thing of
## its own yet. It hangs at the hand that holds it, on every PC, until that hand lays it down: nothing ever flies from one place to another.

const SETTLES := 0.12            # seconds until it lies in the fingers as they like it
const DROPS := 0.70              # so long one sees what falls beside the table

var kitchen: Kitchen
var leaves := WrapsView.new(10)
var cups := VegView.new(16)
var _has := {}                   # peer * 2 + hand -> {cook, n, what, wrap, off, t, to, share}
var _falls: Array = []           # [seconds, from where, whose inside]


func _ready() -> void:
	top_level = true
	global_transform = Transform3D()
	add_child(leaves)
	add_child(cups)


## how it lies in a hand that works: seen from the hand, whose fingers point to -z and whose back is up. A leaf's own zero is its stalk, of all
## others it is their middle
static func hold(what: String, w: Wrap) -> Transform3D:
	match what:
		"leaf":
			return Transform3D(Basis(Vector3.RIGHT, 0.30), Vector3(0, -0.034, -0.066))
		"stuff":
			return Transform3D(Basis(), Vector3(0, -0.050, -0.034))
		"corer":                                             # it hangs under the fist, its blade down
			return Transform3D(Basis(Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)), Vector3(0, -0.012, -0.030))
		"cap":
			return Transform3D(Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)), Vector3(0, -0.070, -0.062))
	if w and w.cup():                                        # it stands under the palm, the fingers round its top
		return Transform3D(Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)), Vector3(0, -0.040 - w.size().x * 0.62, -0.046))
	return Transform3D(Basis(), TIPS)


const TIPS := Vector3(0, -0.046, -0.066)      # between the fingertips


static func key(peer: int, n: int) -> int:
	return peer * 2 + n


## This hand has it from now on. `from`: where it lay until now, in the world
func takes(peer: int, n: int, what: String, w: Wrap, from: Variant = null) -> void:
	var c: Cook = kitchen.cooks.get(peer)
	if c == null or n < 0 or n > 1:
		return
	var off := hold(what, w)
	var was := off
	if from is Transform3D:
		was = c.hands[n].shown.affine_inverse() * (from as Transform3D)
		was = Transform3D(was.basis.orthonormalized(), was.origin.limit_length(0.5))
	_has[key(peer, n)] = {cook = c, n = n, what = what, wrap = w, was = was, off = off, t = 0.0, to = Transform3D(), share = 0.0, plug = -1}
	if w and w.fill:
		leaves.dress(w.fill)
		cups.dress(w.fill)


func has(peer: int, n: int) -> bool:
	return _has.has(key(peer, n))


func what(peer: int, n: int) -> String:
	return _has[key(peer, n)].what if has(peer, n) else ""


func wrap(peer: int, n: int) -> Wrap:
	return _has[key(peer, n)].wrap if has(peer, n) else null


## where it is right now, in the world. null: this hand has nothing
func at(peer: int, n: int) -> Variant:
	var o: Dictionary = _has.get(key(peer, n), {})
	if o.is_empty() or not is_instance_valid(o.cook):
		return null
	var t: Transform3D = o.cook.hands[n].shown.orthonormalized() * _off(o)
	if o.share > 0.0:
		t = t.interpolate_with(o.to, o.share)
	return t


func _off(o: Dictionary) -> Transform3D:
	var e := smoothstep(0.0, 1.0, clampf(o.t / SETTLES, 0.0, 1.0))
	return (o.was as Transform3D).interpolate_with(o.off, e) if e < 1.0 else o.off


## The hand that has it lays it down there: `share` 0 it still hangs in the hand .. 1 it lies there. Only for one's own hand, friends see it settle
func eases(peer: int, n: int, to: Transform3D, share: float) -> void:
	if has(peer, n):
		var o: Dictionary = _has[key(peer, n)]
		o.to = to.orthonormalized()
		o.share = clampf(share, 0.0, 1.0)


## the hand is empty again. Gives back where it was, in the world, or null
func gives(peer: int, n: int) -> Variant:
	var t: Variant = at(peer, n)
	_has.erase(key(peer, n))
	return t


## the corer has cut out the inside of that kind, and it hangs in it. -1: it falls out
func plug(peer: int, n: int, whose: int) -> void:
	if not has(peer, n):
		return
	var o: Dictionary = _has[key(peer, n)]
	if whose < 0 and o.plug >= 0:
		_falls.append([0.0, (at(peer, n) as Transform3D) * PLUG, o.plug])
	o.plug = whose


const PLUG := Transform3D(Basis(), Vector3(0.060, 0, 0))        # where it hangs in the corer


func clear() -> void:
	_has.clear()
	_falls.clear()


func _process(dt: float) -> void:
	var n := 0
	var m := 0
	for k: int in _has.keys():
		var o: Dictionary = _has[k]
		if not is_instance_valid(o.cook) or not o.cook.is_inside_tree():
			_has.erase(k)
			continue
		o.t += dt
		var t: Transform3D = at(k / 2, k % 2)
		var w: Wrap = o.wrap
		match o.what:
			"leaf":
				var hangs := smoothstep(0.02, 0.16, o.t) * (0.45 if w.kind == "onion" else 1.0)
				leaves.put(n, t, w, 0.0, 0.0, 1.0 - hangs)
				n += 1
			"stuff":
				leaves.put(n, t, w, 0.0)
				leaves.hide_leaf(n)
				n += 1
			"corer":
				if o.plug >= 0:
					cups.thing(m, t * PLUG, "core", 0.0, o.plug)
					m += 1
				cups.thing(m, t, "corer")
				m += 1
			"cap":
				cups.cap(m, t, w)
				m += 1
			_:
				if w.rolled():
					leaves.put(n, t * Transform3D(Basis(), Vector3(0, -w.girth(), Wrap.LONG * w.scale())), w, 1.0 + w.tight)
					n += 1
				else:
					cups.put(m, t, w)
					m += 1
	for b: Array in _falls:
		b[0] += dt
		var q: Transform3D = b[1]
		q.origin += Vector3.DOWN * 4.9 * float(b[0]) * float(b[0])
		cups.thing(m, q.rotated_local(Vector3(0, 0, 1), float(b[0]) * 3.0), "core", 0.0, b[2])
		m += 1
	_falls = _falls.filter(func(b: Array) -> bool: return b[0] < DROPS)
	if n + m > 0 or visible:
		visible = n + m > 0
		leaves.count(n)
		cups.count(m)
		if _has or _falls:
			var c := (_has.values()[0].cook as Cook).head if _has else (_falls[0][1] as Transform3D).origin
			leaves.room(AABB(c - Vector3.ONE * 4.0, Vector3.ONE * 8.0))
			cups.room(AABB(c - Vector3.ONE * 4.0, Vector3.ONE * 8.0))
