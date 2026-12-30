class_name Traces
extends Node3D
## What the second horse pulls with. It walks beside the first, and needs no shafts: a rope runs along each of its flanks from the collar to a short wooden bar
## behind it, and the bar hangs with its ring in the chain on the front of the cart. On its way to the cart it carries the bar on its back, the ropes wound round
## the bar's two ends. A cook takes the bar off its back and draws it to the cart, and the ropes run off it (input/jobs/a_travel_bar.gd). Worked out after the horse
## has made its step, like travel/harness.gd.

const HALF := 0.33                               # of the bar
const RESTS := Vector3(0, 1.462, 0.50)           # there it lies on the horse's back, in its skeleton at rest: -z is to its head
const OVER := Vector3(0, 1.62, 1.12)             # over its hind part it goes
const HOOK := Vector3(OpenCart.HALF.x - 0.02, 0.66, -0.62)      # the iron the chain hangs on, seen from the cart
const CHAIN := 0.54                              # so long it is
const LINKS := 13
const LAYER := 4.0                               # so many turns lie side by side
const ROUND := 0.037                             # the middle of a rope that is wound round the bar
const STRAP := 0.63                              # the rope between the two horses: from the ring on this one's collar to that on the first one's. In a bend one is ahead
const DOWN := [Vector3(0.262, 1.24, -0.515), Vector3(0.302, 1.00, -0.50)]      # so it hangs over its collar until then

var train: Train
var drawn := 0.0                                 # 0 on its back, 1 at the cart: follows train.bar softly
var done := 0.0                                  # 1 its ring is in the chain
var strapped := 0.0                              # 1 the two horses are tied together
var _catch := MeshInstance3D.new()               # the iron at its end
var _strap_end := Vector3.ZERO
var _bar := Node3D.new()
var _ropes := Cords.new()
var _chain: Array[MeshInstance3D] = []
var _iron_on_cart: MeshInstance3D
var _iron: ShaderMaterial


func _init(of: Train, night: Night) -> void:
	name = "Traces"
	process_priority = 101
	train = of
	_iron = Tripod.iron()
	if night:
		night.lit(_iron)
	var wood := of.t.wood
	var c := CylinderMesh.new()
	c.top_radius = 0.021
	c.bottom_radius = 0.021
	c.height = HALF * 2.0
	c.radial_segments = 9
	wood.put(_bar, c, Vector3.ZERO, 0.62).rotation.z = PI * 0.5
	var thick := CylinderMesh.new()                          # a little thicker in the middle, where the ring goes round it
	thick.top_radius = 0.026
	thick.bottom_radius = 0.026
	thick.height = 0.16
	thick.radial_segments = 9
	wood.put(_bar, thick, Vector3.ZERO, 0.52).rotation.z = PI * 0.5
	var band := MeshInstance3D.new()
	band.mesh = Pieces.rods(_ring(Vector3.ZERO, Vector3.UP, Vector3.BACK, 0.030, 0.006) + _ring(Vector3(0, 0, -0.052), Vector3.UP, Vector3.BACK, 0.024, 0.0055))
	_metal(band, _bar)
	add_child(_bar)
	add_child(_ropes)
	_catch.mesh = Pieces.rods(_ring(Vector3.ZERO, Vector3.UP, Vector3.BACK, 0.021, 0.0055))
	_metal(_catch, self)
	var link := Harness.chain_link(0.052, 0.031, 0.0045)
	for i in LINKS:
		var l := MeshInstance3D.new()
		l.mesh = link
		_metal(l, self)
		_chain.append(l)
	_iron_on_cart = MeshInstance3D.new()                       # an iron strap down from the edge of the bed, its end bent up to a hook
	_iron_on_cart.name = "Pull_Hook"
	var h := HOOK
	_iron_on_cart.mesh = Pieces.rods([[Vector3(h.x - 0.05, 0.95, h.z), Vector3(h.x - 0.02, 0.72, h.z), 0.012], [Vector3(h.x - 0.02, 0.72, h.z), Vector3(h.x - 0.01, 0.645, h.z), 0.011],
		[Vector3(h.x - 0.01, 0.645, h.z), Vector3(h.x + 0.015, 0.635, h.z), 0.010], [Vector3(h.x + 0.015, 0.635, h.z), Vector3(h.x + 0.028, 0.665, h.z), 0.009]])
	_metal(_iron_on_cart, of.t.cart)


static func _ring(at: Vector3, a: Vector3, b: Vector3, r: float, thick: float) -> Array:
	var out := []
	for i in 10:
		out.append([at + (a * cos(TAU * i / 10.0) + b * sin(TAU * i / 10.0)) * r, at + (a * cos(TAU * (i + 1) / 10.0) + b * sin(TAU * (i + 1) / 10.0)) * r, thick])
	return out


func _metal(m: MeshInstance3D, to: Node3D) -> void:
	m.material_override = _iron
	m.layers = 2
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(m)


func _exit_tree() -> void:
	if is_instance_valid(_iron_on_cart):
		_iron_on_cart.queue_free()


func jump() -> void:
	drawn = train.bar
	done = float(train.tied)
	strapped = float(train.strap)


## where it is hung in: the ring at the left of the first horse's collar
func ring_of_first() -> Vector3:
	return train.t.harness.on_collar(Harness.HAME * Vector3(-1, 1, 1))


func ring_of_second() -> Vector3:
	return on_collar(Harness.HAME)


## where its end hangs as long as nobody has it: from there a hand begins
func held_first() -> Vector3:
	return on_collar(DOWN[1])


## the end of the rope between the two, where a hand has it
func strap_end() -> Vector3:
	return _strap_end


## a place on its collar, as it moves now
func on_collar(p: Vector3) -> Vector3:
	var h := train.horse()
	return h.global_transform * h.bones.carried("neck_a", p).lerp(h.bones.carried("front", p), 0.28)


func on_back(p: Vector3) -> Vector3:
	var h := train.horse()
	return h.global_transform * h.bones.carried("body", p)


func hook() -> Vector3:
	return train.t.cart.global_transform * HOOK


## where the bar is when the horse pulls: on the line from the hook to its chest
func pulled() -> Transform3D:
	var h := train.horse()
	var from := hook()
	var to := on_collar(Harness.RING * Vector3(0, 1, 1))
	var z := (from - to).normalized()                          # to the cart
	var x := (h.global_basis.x - z * h.global_basis.x.dot(z)).normalized()
	return Transform3D(Basis(x, z.cross(x), z), from - z * (CHAIN + 0.045))


## the bar, `k` of the way from the horse's back to the cart
func bar_at(k: float) -> Transform3D:
	var h := train.horse()
	var rest := Transform3D(h.global_basis, on_back(RESTS))
	var end := pulled()
	var over := on_back(OVER)
	var u := clampf(k, 0.0, 1.0)
	var a := rest.origin.lerp(over, u).lerp(over.lerp(end.origin + Vector3.UP * 0.10, u), u)      # a bow over its hind part
	var p := a.lerp(end.origin, smoothstep(0.75, 1.0, u))
	return Transform3D(rest.basis.slerp(end.basis, smoothstep(0.2, 1.0, u)), p)


## where a hand has the bar. `far`: from its middle, metres
func grip(far: float) -> Vector3:
	return _bar.global_transform * Vector3(far, 0, 0)


func along() -> Vector3:
	return _bar.global_basis.x


## the free end of the chain, or where it is while a hand brings it to the ring
func chain_end() -> Vector3:
	return _end


var _end := Vector3.ZERO


func _process(dt: float) -> void:
	var h := train.horse()
	visible = h != null and h.bones != null and train.two()
	_iron_on_cart.visible = train.two()
	if not visible:
		return
	drawn = lerpf(drawn, train.bar, 1.0 - exp(-18.0 * dt)) if absf(drawn - train.bar) > 0.002 else train.bar
	done = move_toward(done, float(train.tied), dt / 0.34)
	_bar.global_transform = bar_at(drawn)
	_bar.reset_physics_interpolation()
	var ropes := []
	var full := on_collar(Harness.RING * Vector3(1, 1, 1)).distance_to(pulled() * Vector3(HALF - 0.05, 0, 0)) + TAU * ROUND * 1.5      # one turn and a half stays round it
	for side: float in [-1.0, 1.0]:
		var ring := on_collar(Harness.RING * Vector3(side, 1, 1))
		var off := _bar.global_transform * Vector3(side * (HALF - 0.045), ROUND, 0)
		var far := ring.distance_to(off)
		var turns := clampf((full - far) / (TAU * ROUND), 1.5, 9.0)
		var p := Cords.bow(ring, off, far + lerpf(0.030, 0.004, drawn), 10)
		if drawn < 0.6:                                         # while it lies on its back the rope goes round the flank, not through it
			for i in p.size():
				var u := i / float(p.size() - 1)
				p[i] += h.global_basis.x * side * 0.030 * sin(PI * u) * (1.0 - drawn / 0.6)
		var n := int(turns * 9.0)
		for i in range(1, n + 1):                                # and round and round the bar, in two layers
			var a := TAU * i / 9.0
			var w := i / 9.0
			var over := smoothstep(LAYER - 0.3, LAYER, w)
			var along_ := w if w < LAYER else 2.0 * LAYER - w
			p.append(_bar.global_transform * Vector3(side * (HALF - 0.045 - 0.0215 * along_), cos(a) * (ROUND + 0.019 * over), sin(a) * (ROUND + 0.019 * over)))
		ropes.append(p)
	ropes.append(_between(dt))
	_ropes.show_ropes(train.t.cart.global_position, ropes)
	# the chain: from the hook on the cart it hangs down, or goes to the ring on the bar
	var from := hook() + train.t.cart.global_basis.x * 0.02
	var ground := Clearing.high(Vector2(from.x, from.z)) + 0.015
	var hangs := from + Vector3.DOWN * minf(CHAIN, from.y - ground)
	var ring_ := _bar.global_transform * Vector3(0, 0, 0.034)
	var e := smoothstep(0.0, 1.0, done)
	_end = hangs.lerp(ring_, e) + train.t.cart.global_basis.x * 0.10 * sin(PI * e)
	var line := Cords.bow(from, _end, CHAIN, LINKS)
	for k in LINKS:
		var a := line[k]
		var b := line[k + 1]
		var y := (b - a).normalized()
		var x := y.cross(train.t.cart.global_basis.z).normalized()
		var basis_ := Basis(x, y, x.cross(y))
		if k % 2:
			basis_ = basis_ * Basis(Vector3.UP, PI * 0.5)
		_chain[k].global_transform = Transform3D(basis_ * Basis.from_scale(Vector3(1, clampf(a.distance_to(b) / 0.0425, 0.7, 1.25), 1)), (a + b) * 0.5)


## The rope between the two horses. It hangs from the inner ring on this one's collar, a hand brings its end over, and then it is tied to the first one
func _between(dt: float) -> PackedVector3Array:
	strapped = move_toward(strapped, float(train.strap), dt / 0.22)
	var c: Cook = train.kitchen.cooks.get(train.strap_of)
	var from := on_collar(Harness.HAME)
	var knee := on_collar(DOWN[0])
	var rests := on_collar(DOWN[1])
	var to := rests
	if c:
		to = c.hands[0].shown * Vector3(0, -0.02, -0.02)
	if strapped > 0.0:
		to = to.lerp(ring_of_first() + Vector3.DOWN * 0.018, smoothstep(0.0, 1.0, strapped))
	_strap_end = _strap_end.lerp(to, 1.0 - exp(-24.0 * dt)) if strapped < 1.0 and dt > 0.0 and _strap_end.distance_to(to) < 1.0 else to
	var free := clampf(_strap_end.distance_to(rests) / 0.25, 0.0, 1.0)      # how far it is off the collar
	var straight := Cords.bow(from, _strap_end, STRAP, 12)
	var p := PackedVector3Array()
	for i in straight.size():
		var u := i / float(straight.size() - 1)
		var over := from.lerp(knee, u * 2.0) if u < 0.5 else knee.lerp(_strap_end, u * 2.0 - 1.0)
		p.append(over.lerp(straight[i], smoothstep(0.0, 1.0, free)))
	var y := (p[-2] - p[-1]).normalized()
	var x := y.cross(train.t.cart.global_basis.x).normalized() if absf(y.dot(train.t.cart.global_basis.x)) < 0.95 else y.cross(Vector3.UP).normalized()
	_catch.global_transform = Transform3D(Basis(x, y, x.cross(y)), _strap_end - y * 0.012)
	return p
