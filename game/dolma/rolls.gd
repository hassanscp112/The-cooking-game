class_name Rolls
extends DolmaThing
## A handful of finished rolls, stuffed vegetables or ribs: they lie in a little heap in your hand, and wherever you put them.

const MOST := 15
const GATHER := 0.14             # seconds until the heap lies still again, when one was laid onto it or taken away

var wraps: Array[Wrap] = []
var view: WrapsView
var cups: VegView
var _from: Array[Transform3D] = []
var _t := 9.0
var _shape: CollisionShape3D
var _drawn := false


func _dress() -> void:
	card = Cards.all[kind]
	ShapeMath.add_bodies(card.solid, self)
	for c in get_children():
		if c is CollisionShape3D:
			_shape = c
	skin = MeshInstance3D.new()
	skin.mesh = BoxMesh.new()
	skin.mesh.size = Vector3(0.09, 0.05, 0.08)
	skin.layers = 0                                          # only its children are to be seen
	add_child(skin)
	view = WrapsView.new(MOST)
	view.room(AABB(Vector3(-0.4, -0.02, -0.2), Vector3(0.8, 0.14, 0.4)))
	skin.add_child(view)
	_wide = 0.055


## `from`: where each of them lay until now, seen from here
func hold_these(what: Array[Wrap], from: Array[Transform3D] = []) -> void:
	wraps = what
	_from = from
	_t = 0.0 if from else 9.0
	_drawn = false
	if wraps.any(func(w: Wrap) -> bool: return not w.rolled()) and cups == null:
		cups = VegView.new(MOST)
		cups.room(AABB(Vector3(-0.4, -0.02, -0.2), Vector3(0.8, 0.24, 0.4)))
		skin.add_child(cups)
	for w in wraps:
		if w.fill:
			view.dress(w.fill)
			if cups:
				cups.dress(w.fill)
			break
	mass = 0.03 * maxi(wraps.size(), 1)
	_fit()


## one more is laid onto them, right out of a hand: `from` in the world
func add(w: Wrap, from: Variant) -> void:
	var was: Array[Transform3D] = []
	for i in wraps.size():
		was.append(place(i, wraps.size()))
	var all := wraps.duplicate()
	all.append(w)
	if from is Transform3D:
		was.append(global_transform.affine_inverse() * (from as Transform3D).orthonormalized() * Transform3D(Basis(), Vector3(0, -w.girth(), 0)))
	hold_these(all, was if was.size() == all.size() else [] as Array[Transform3D])


## the one that is taken next lies on top. Where it lies, seen from here: its middle
func top_one() -> Transform3D:
	var i := wraps.size() - 1
	return place(i, wraps.size()) * Transform3D(Basis(), Vector3(0, wraps[i].girth(), 0))


## the same words on every PC, see DolmaStation.tell
func does(what: String, a: Array, who: int) -> void:
	var carry := DolmaStation.at(kitchen).carry
	match what:
		"one":                                               # [hand]: takes the top one
			if a.size() == 1 and a[0] is int and wraps:
				var was: Array[Transform3D] = []
				for i in wraps.size() - 1:
					was.append(place(i, wraps.size()))
				carry.takes(who, a[0], "wrap", wraps[-1], global_transform * top_one())
				hold_these(wraps.slice(0, -1), was)
		"more":                                              # [hand]: lays what it has onto them
			if a.size() == 1 and a[0] is int and carry.wrap(who, a[0]) and wraps.size() < MOST:
				var w := carry.wrap(who, a[0])
				add(w, carry.gives(who, a[0]))
				Sfx.play("roll" if w.kind != "rib" else "slap", global_position, 0.25, 1.2)


func _fit() -> void:
	var top := 0.0
	var wide := 0.0
	var long := 0.0
	for i in wraps.size():
		long = maxf(long, wraps[i].size().x)
		var p := place(i, wraps.size()).origin
		top = maxf(top, p.y + wraps[i].girth() * 2.0)
		wide = maxf(wide, absf(p.z) + wraps[i].wide())
	if _shape and _shape.shape is BoxShape3D and wraps:
		_shape.shape = _shape.shape.duplicate()
		_shape.shape.size = Vector3(long * 2.0, top, wide * 2.0)
		_shape.position.y = top * 0.5


## number i of n in the heap; the roll lies on y = 0 there
func place(i: int, n: int) -> Transform3D:
	var per := 3 if n <= 6 else 4 if n <= 10 else 5
	var g := 0.0
	var b := 0.0
	for w in wraps:
		g += w.girth()
		b += w.wide()
	g /= maxi(wraps.size(), 1)
	b /= maxi(wraps.size(), 1)
	if b > g * 1.5:                                          # chops: one on the other like cards, each a little further
		return Transform3D(Basis(Vector3.UP, 0.22 * sin(i * 2.4)) * Basis(Vector3.RIGHT, 0.10), Vector3(0.004 * sin(i * 1.7), g * 1.9 * (i % 6), (i / 6 - (n - 1) / 6 * 0.5) * b * 2.1 + (i % 6 - 2.0) * 0.006))
	var row := 0
	var k := i
	while k >= per - row and per - row > 1:
		k -= per - row
		row += 1
	var many := mini(per - row, n - (i - k))
	var r := RandomNumberGenerator.new()
	r.seed = int(wraps[i].seed * 1000.0) if i < wraps.size() else i
	return Transform3D(Basis(Vector3.UP, r.randf_range(-0.10, 0.10)), Vector3(r.randf_range(-0.006, 0.006), g * 1.74 * row, (k - (many - 1) * 0.5) * b * 2.04))


## a roll's own zero is where its stalk lay. Here it lies in the middle
static func middled(at: Transform3D, w: Wrap, spin := 0.0) -> Transform3D:
	var s := 1.0 + w.tight
	var r := w.girth()
	if not w.rolled():                                       # its zero is its middle
		return at * Transform3D(Basis(Vector3.RIGHT, spin + (w.seed * TAU if w.kind != "rib" else 0.0)), Vector3(0, r, 0))
	return at * Transform3D(Basis(Vector3.RIGHT, spin), Vector3(0, r, 0)) * Transform3D(Basis(), Vector3(0, -r, Wrap.LONG * w.scale() * minf(s, 1.0)))


func _process(dt: float) -> void:
	_t += dt
	if not _drawn:
		_drawn = _t > GATHER
		var e := smoothstep(0.0, 1.0, clampf(_t / GATHER, 0.0, 1.0))
		var n := 0
		var m := 0
		for i in wraps.size():
			var at := place(i, wraps.size())
			if i < _from.size() and e < 1.0:
				var a := _from[i]
				at = Transform3D(Basis(a.basis.get_rotation_quaternion().slerp(at.basis.get_rotation_quaternion(), e)), a.origin.lerp(at.origin, e))
			if wraps[i].rolled():
				view.put(n, middled(at, wraps[i]), wraps[i], 1.0 + wraps[i].tight)
				n += 1
			else:
				cups.put(m, middled(at, wraps[i]), wraps[i])
				m += 1
		view.count(n)
		if cups:
			cups.count(m)
	var lit := 1.0 if skin.material_overlay else 0.0
	if view.lit != lit:
		view.light_up(lit)
		if cups:
			cups.light_up(lit)


func one_of_many() -> bool:
	return true


func pack() -> PackedByteArray:
	return var_to_bytes(wraps.map(func(w: Wrap) -> Array: return w.pack()))


func unpack(data: PackedByteArray) -> void:
	var all: Variant = bytes_to_var(data) if data else []
	var out: Array[Wrap] = []
	if all is Array:
		for w: Variant in all:
			var o := Wrap.from(w) if w is Array else null
			if o:
				out.append(o)
	hold_these(out)
